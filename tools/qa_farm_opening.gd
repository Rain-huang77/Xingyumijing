extends Node
## 独立目视 farm_opening_scene_v1：地面/路/篱笆/镇口/树冠/池岸，并复核 18 格与屋顶。
## 场景启动，不在解析期引用 Autoload 标识符。截图落到 farm_opening_qa，不覆盖程序目录。

const SHOT_REL := ["grokbot工作目录", "种田", "xingyu_runtime_shots", "farm_opening_qa"]

var _desk: String = ""
var _failed: PackedStringArray = []


func _ready() -> void:
	if get_parent() != get_tree().root or self == get_tree().current_scene:
		var persist := Node.new()
		persist.name = "QaFarmOpeningPersist"
		persist.set_script(get_script())
		get_tree().root.add_child.call_deferred(persist)
		return
	call_deferred("_run")


func _run() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 900))
	var clock := get_tree().root.get_node_or_null("GameClock")
	if clock != null:
		clock.set("minute", 12.0 * 60.0)
	_desk = _shot_dir()
	DirAccess.make_dir_recursive_absolute(_desk)
	print("OPENING_QA_DIR=", _desk)

	var sr := get_tree().root.get_node_or_null("SceneRouter")
	if sr != null:
		sr.call("goto", "farm")
	else:
		get_tree().change_scene_to_file("res://scenes/farm/farm.tscn")
	await _wait(90)

	var farm := get_tree().current_scene as Node3D
	if farm == null or not str(farm.name).contains("Farm"):
		push_error("QA FAIL no farm")
		get_tree().quit(1)
		return
	print("FARM_SCENE=", farm.name)
	await _wait(16)
	farm.set_process(false)

	var cam := farm.get_node_or_null("Camera3D") as Camera3D
	var player := farm.get_node_or_null("Player") as Node3D
	if cam == null:
		push_error("QA FAIL no camera")
		get_tree().quit(1)
		return

	var plot_n := 0
	if "plots" in farm:
		plot_n = farm.plots.size()
	print("PLOT_COUNT=", plot_n)
	if plot_n != 18:
		_failed.append("plot_count_%d" % plot_n)
	if "plots" in farm and farm.plots.size() >= 15 and farm.has_method("_refresh_plot"):
		farm.plots[0]["state"] = "bare"
		farm.plots[1]["state"] = "cleared"
		farm.plots[2]["state"] = "tilled"
		farm.plots[3]["state"] = "wet"
		farm.plots[4]["state"] = "sprout"
		for i in range(5):
			farm.call("_refresh_plot", farm.plots[i])
		print("PLOTS_SET five states")

	_audit(farm)

	var cabin := farm.get_node_or_null("Cabin") as Node3D
	var pond := farm.get_node_or_null("Pond") as Node3D
	var door := farm.get_node_or_null("Cabin/farm_socket_cabin_door") as Node3D
	var gate := farm.get_node_or_null("farm_socket_gate_town") as Node3D
	var decor := farm.get_node_or_null("Decor") as Node3D
	var cpos := cabin.global_position if cabin else Vector3(-4, 0, -6)
	var ppos := pond.global_position if pond else Vector3(11.5, 0, 4.5)
	var dpos := door.global_position if door else cpos
	var gpos := gate.global_position if gate else Vector3(3, 0, 10)
	print("POS cabin=", cpos, " door=", dpos, " pond=", ppos, " gate=", gpos)

	var fence: Node3D = farm.get_node_or_null("Fence") as Node3D
	if fence == null and decor != null:
		fence = decor.get_node_or_null("Fence") as Node3D
	# 尝试找篱笆节点
	var fence_look := cpos + Vector3(3, 0.4, 3)
	if fence != null:
		fence_look = fence.global_position + Vector3(0, 0.4, 0)
		print("POS fence=", fence.global_position, " name=", fence.name)
	else:
		var fnames := _find_names(farm, "fence")
		print("FENCE_CANDIDATES=", ",".join(fnames))
		if fnames.size() > 0:
			var fn: Node3D = farm.get_node_or_null(fnames[0]) as Node3D
			if fn:
				fence_look = fn.global_position + Vector3(0, 0.4, 0)

	# 1 全景（官方机位风格）
	if player != null:
		player.global_position = Vector3(3.2, player.global_position.y, 3.0)
	_aim(cam, Vector3(3.2, 0.0, 2.0), 45.0, -50.0, 26.0, 36.0)
	await _shot("01_overview.png")
	_aim(cam, Vector3(3.2, 0.0, 2.0), 45.0, -50.0, 12.0, 18.0)
	await _shot("02_walk_size12.png")

	# 2 中景屋田塘
	_aim(cam, Vector3(3.5, 0.3, 0.5), 45.0, -42.0, 16.0, 22.0)
	await _shot("03_walk_cabin_pond_field.png")

	# 3 路 + 镇口走一圈
	if player != null:
		player.global_position = Vector3(3.0, player.global_position.y, 7.5)
	_aim(cam, Vector3(3.0, 0.4, 7.2), 45.0, -36.0, 12.0, 16.0)
	await _shot("04_walk_road_gate.png")

	# 4 地面近景（田边草地）
	_aim(cam, Vector3(0.5, 0.05, 4.5), 50.0, -35.0, 4.5, 8.0)
	await _shot("05_ground_close.png")

	# 5 泥路近景
	_aim(cam, Vector3(3.0, 0.05, 8.0), 45.0, -40.0, 5.0, 8.0)
	await _shot("06_road_close.png")

	# 6 篱笆近景（屋侧/路边）
	if player != null:
		player.global_position = Vector3(fence_look.x + 1.5, player.global_position.y, fence_look.z + 1.2)
	_aim(cam, fence_look, 80.0, -20.0, 5.5, 9.0)
	await _shot("07_fence_close.png")
	_aim(cam, Vector3(6.0, 0.4, 6.5), 30.0, -22.0, 8.0, 12.0)
	await _shot("08_fence_road.png")

	# 7 镇口门架近景
	if player != null:
		player.global_position = Vector3(gpos.x, player.global_position.y, gpos.z - 2.2)
	_aim(cam, gpos + Vector3(0, 1.2, 0), 45.0, -18.0, 6.0, 10.0)
	await _shot("09_gate_close.png")
	_aim(cam, gpos + Vector3(0, 1.4, 0), 20.0, -10.0, 7.0, 11.0)
	await _shot("10_gate_front.png")

	# 8 池岸
	if player != null:
		player.global_position = Vector3(ppos.x - 2.0, player.global_position.y, ppos.z)
	_aim(cam, ppos + Vector3(0, 0.35, 0), 68.0, -22.0, 5.5, 9.0)
	await _shot("11_pond_shore.png")
	_aim(cam, ppos + Vector3(0, 0.2, 0), 45.0, -40.0, 5.0, 8.0)
	await _shot("12_pond_water.png")

	# 9 树冠（几棵）
	var tree: Node3D = null
	if decor != null:
		tree = decor.get_node_or_null("TreeE") as Node3D
		if tree == null:
			tree = decor.get_node_or_null("TreeA") as Node3D
	if tree != null:
		var tp := tree.global_position
		if player != null:
			player.global_position = Vector3(tp.x + 1.6, player.global_position.y, tp.z + 1.6)
		_aim(cam, tp + Vector3(0, 1.8, 0), 40.0, -12.0, 4.5, 8.0)
		await _shot("13_tree_canopy.png")
		_aim(cam, tp + Vector3(0, 1.2, 0), 120.0, -18.0, 5.5, 9.0)
		await _shot("14_tree_canopy_b.png")
	else:
		_failed.append("no_tree")

	# 10 田格 18 + 五态
	_aim(cam, Vector3(3.0, 0.0, 1.5), 45.0, -80.0, 7.5, 10.0)
	await _shot("15_plots_topdown.png")
	_aim(cam, Vector3(3.0, 0.0, 1.5), 45.0, -50.0, 8.0, 16.0)
	await _shot("16_plots_oblique.png")

	# 11 屋顶脊在上 + 门朝向
	if player != null:
		player.global_position = Vector3(dpos.x + 2.0, player.global_position.y, dpos.z + 1.6)
	_aim(cam, cpos + Vector3(0, 2.4, 0), 70.0, -28.0, 5.0, 9.0)
	await _shot("17_cabin_ridge.png")
	_aim(cam, cpos + Vector3(0, 1.6, 0), 110.0, -16.0, 6.0, 10.0)
	await _shot("18_cabin_side.png")
	_aim(cam, dpos + Vector3(0, 1.2, 0), 28.0, -18.0, 5.5, 9.0)
	await _shot("19_cabin_front_door.png")

	var report := _desk.path_join("qa_opening_capture.txt")
	var f := FileAccess.open(report, FileAccess.WRITE)
	if f:
		f.store_string("PLOT_COUNT=%d\n" % plot_n)
		if _failed.is_empty():
			f.store_string("CAPTURE=OK\n")
		else:
			f.store_string("CAPTURE_NOTES=" + " | ".join(_failed) + "\n")
		f.close()
	print("QA_FARM_OPENING_CAPTURE_OK plots=", plot_n)
	get_tree().quit(0 if plot_n == 18 else 2)


func _audit(farm: Node) -> void:
	var lines: PackedStringArray = []
	_walk(farm, farm, lines)
	var path := _desk.path_join("qa_material_audit.txt")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string("\n".join(lines) + "\n")
		f.close()
	for ln in lines:
		print("MAT ", ln)


func _walk(root_n: Node, n: Node, lines: PackedStringArray) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var mat: Material = mi.material_override
		if mat == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
			mat = mi.get_active_material(0)
		var rec := "%s ov=%s " % [str(root_n.get_path_to(mi)), str(mi.material_override != null)]
		if mat is StandardMaterial3D:
			var sm := mat as StandardMaterial3D
			var tex := ""
			if sm.albedo_texture != null:
				tex = str(sm.albedo_texture.resource_path)
			rec += "vcol=%s filter=%s tex=%s" % [str(sm.vertex_color_use_as_albedo), str(sm.texture_filter), tex]
		else:
			rec += "mat=" + str(mat)
		lines.append(rec)
	for c in n.get_children():
		_walk(root_n, c, lines)


func _find_names(n: Node, needle: String) -> PackedStringArray:
	var out := PackedStringArray()
	_find_names_rec(n, needle.to_lower(), "", out)
	return out


func _find_names_rec(n: Node, needle: String, path: String, out: PackedStringArray) -> void:
	var p := path + "/" + n.name if path != "" else String(n.name)
	if String(n.name).to_lower().contains(needle):
		out.append(p)
	for c in n.get_children():
		_find_names_rec(c, needle, p, out)


func _aim(cam: Camera3D, look: Vector3, yaw_deg: float, pitch_deg: float, size: float, dist: float) -> void:
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = size
	cam.near = 0.05
	cam.far = 80.0
	var yaw := deg_to_rad(yaw_deg)
	var pitch := deg_to_rad(pitch_deg)
	var offset := Vector3(
		sin(yaw) * cos(pitch) * dist,
		-sin(pitch) * dist,
		cos(yaw) * cos(pitch) * dist
	)
	cam.global_position = look + offset
	cam.look_at(look, Vector3.UP)


func _shot(fname: String) -> void:
	for j in range(14):
		await get_tree().process_frame
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		push_error("SHOT_FAIL " + fname)
		return
	img.save_png(_desk.path_join(fname))
	print("SAVED ", fname)


func _shot_dir() -> String:
	var p := OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP)
	for seg in SHOT_REL:
		p = p.path_join(seg)
	return p


func _wait(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame
