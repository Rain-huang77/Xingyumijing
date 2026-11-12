extends Node
## 独立目视：开局农场屋塘树第一版贴图。场景启动（不用 -s），挂到 root。
## 截图落到桌面 种田/xingyu_runtime_shots/farm_tex_qa/，不覆盖程序 farm_tex_v1。

const SHOT_REL := ["grokbot工作目录", "种田", "xingyu_runtime_shots", "farm_tex_qa"]

var _sr: Node
var _desk: String = ""
var _failed: PackedStringArray = []
var _notes: PackedStringArray = []


func _ready() -> void:
	if get_parent() != get_tree().root or self == get_tree().current_scene:
		var persist := Node.new()
		persist.name = "QaFarmTexPersist"
		persist.set_script(get_script())
		get_tree().root.add_child.call_deferred(persist)
		return
	call_deferred("_run")


func _run() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 900))
	_sr = get_tree().root.get_node_or_null("SceneRouter")
	var clock := get_tree().root.get_node_or_null("GameClock")
	if clock != null:
		clock.set("minute", 12.0 * 60.0) # 正午，贴图更清楚
	_desk = _shot_dir()
	DirAccess.make_dir_recursive_absolute(_desk)
	print("FARM_TEX_QA_DIR=", _desk)

	if _sr != null:
		_sr.call("goto", "farm")
	else:
		var err := get_tree().change_scene_to_file("res://scenes/farm/farm.tscn")
		print("change_scene farm err=", err)
	await _wait(90)

	var farm := get_tree().current_scene as Node3D
	if farm == null or not (str(farm.name).contains("Farm") or str(farm.name) == "FarmOpening"):
		push_error("QA FAIL no farm scene name=" + str(farm.name if farm else "null"))
		get_tree().quit(1)
		return
	print("FARM_SCENE=", farm.name)
	# 等 _ready 完成后再锁 process，避免相机被拽走
	await _wait(20)
	if farm.has_method("set_process"):
		farm.set_process(false)

	var cam := farm.get_node_or_null("Camera3D") as Camera3D
	var player := farm.get_node_or_null("Player") as Node3D
	if cam == null:
		push_error("QA FAIL no camera")
		get_tree().quit(1)
		return

	# 露出田格五态贴图（不跑完整锄浇种，只切状态看贴图有没有回退）
	if "plots" in farm and farm.plots.size() >= 15:
		farm.plots[0]["state"] = "bare"
		farm.plots[1]["state"] = "cleared"
		farm.plots[2]["state"] = "tilled"
		farm.plots[3]["state"] = "wet"
		farm.plots[4]["state"] = "sprout"
		if farm.has_method("_refresh_plot"):
			for i in range(5):
				farm.call("_refresh_plot", farm.plots[i])
		print("PLOTS_SET five states on first row")

	var cabin := farm.get_node_or_null("Cabin") as Node3D
	var pond := farm.get_node_or_null("Pond") as Node3D
	var decor := farm.get_node_or_null("Decor") as Node3D
	var door := farm.get_node_or_null("Cabin/farm_socket_cabin_door") as Node3D
	var gate := farm.get_node_or_null("farm_socket_gate_town") as Node3D
	var stump: Node3D = null
	if decor != null:
		stump = decor.get_node_or_null("Stump") as Node3D

	var cpos := cabin.global_position if cabin else Vector3(-4, 0, -6)
	var ppos := pond.global_position if pond else Vector3(11.5, 0, 4.5)
	var dpos := door.global_position if door else cpos
	var spos := stump.global_position if stump else Vector3(-4.5, 0, 0.8)
	var gpos := gate.global_position if gate else Vector3(3, 0, 10)
	print("POS cabin=", cpos, " door=", dpos, " pond=", ppos, " stump=", spos, " gate=", gpos)

	_audit_materials(farm)

	# 把玩家走到可见处，方便对照「能走到、能看到」
	if player != null:
		player.global_position = Vector3(dpos.x + 2.2, player.global_position.y, dpos.z + 2.2)

	# 1 全景
	_aim(cam, Vector3(3.2, 0.0, 2.0), 45.0, -50.0, 26.0, 36.0)
	await _shot("01_overview.png")

	# 2 中景走一圈：屋+田+塘
	_aim(cam, Vector3(3.5, 0.4, 0.5), 45.0, -42.0, 16.0, 22.0)
	await _shot("02_walk_cabin_pond_field.png")

	# 3 朝镇口/树走一圈
	if player != null:
		player.global_position = Vector3(3.0, player.global_position.y, 7.5)
	_aim(cam, Vector3(3.0, 0.5, 7.0), 45.0, -36.0, 12.0, 16.0)
	await _shot("03_walk_trees_gate.png")

	# 4 屋前近景（门窗）
	if player != null:
		player.global_position = Vector3(dpos.x + 1.8, player.global_position.y, dpos.z + 1.6)
	_aim(cam, dpos + Vector3(0, 1.1, 0), 28.0, -18.0, 5.5, 9.0)
	await _shot("04_cabin_front_door.png")

	# 5 屋侧近景（米白墙按贴图本身看；顺带看侧面门窗/结构）
	_aim(cam, cpos + Vector3(0, 1.2, 0), 110.0, -16.0, 6.0, 10.0)
	await _shot("05_cabin_side.png")

	# 6 屋后
	_aim(cam, cpos + Vector3(0, 1.2, 0), 200.0, -18.0, 6.0, 10.0)
	await _shot("06_cabin_back.png")

	# 7 烟囱 + 屋顶（已知屋脊在下，拍清楚即可，不阻塞）
	_aim(cam, cpos + Vector3(0.4, 2.2, 0), 50.0, -8.0, 4.5, 8.0)
	await _shot("07_cabin_chimney_roof.png")
	# 再补一个略俯、专门看两面坡/屋脊位置
	_aim(cam, cpos + Vector3(0, 2.4, 0), 70.0, -28.0, 5.0, 9.0)
	await _shot("07b_cabin_roof_ridge.png")

	# 8 另一侧墙
	_aim(cam, cpos + Vector3(0, 1.2, 0), -40.0, -16.0, 6.0, 10.0)
	await _shot("08_cabin_other_side.png")

	# 9 塘岸近景
	if player != null:
		player.global_position = Vector3(ppos.x - 2.0, player.global_position.y, ppos.z)
	_aim(cam, ppos + Vector3(0, 0.4, 0), 68.0, -22.0, 5.5, 9.0)
	await _shot("09_pond_shore.png")

	# 10 水面/荷叶稍俯
	_aim(cam, ppos + Vector3(0, 0.2, 0), 45.0, -40.0, 5.0, 8.0)
	await _shot("10_pond_water.png")

	# 11-16 六棵树：至少拍清冠和干；挑近的几棵特写
	var tree_shots := [
		["TreeA", "11_treeA_close.png", 35.0, -20.0, 5.0],
		["TreeB", "12_treeB_close.png", 130.0, -18.0, 5.0],
		["TreeC", "13_treeC_canopy.png", 50.0, -12.0, 4.5],
		["TreeD", "14_treeD_close.png", 200.0, -18.0, 5.0],
		["TreeE", "15_treeE_canopy.png", 10.0, -10.0, 4.5],
		["TreeF", "16_treeF_close.png", 160.0, -18.0, 5.0],
	]
	for rec in tree_shots:
		var tname: String = rec[0]
		var fname: String = rec[1]
		var tree: Node3D = decor.get_node_or_null(tname) as Node3D if decor else null
		if tree == null:
			_failed.append("missing_" + tname)
			print("FAIL missing ", tname)
			continue
		var tp := tree.global_position
		if player != null:
			player.global_position = Vector3(tp.x + 1.6, player.global_position.y, tp.z + 1.6)
		_aim(cam, tp + Vector3(0, 1.6, 0), float(rec[2]), float(rec[3]), float(rec[4]), 8.0)
		await _shot(fname)

	# 17 树桩近景（年轮）
	if player != null:
		player.global_position = Vector3(spos.x + 1.2, player.global_position.y, spos.z + 1.2)
	_aim(cam, spos + Vector3(0, 0.5, 0), 40.0, -28.0, 3.2, 6.0)
	await _shot("17_stump_close.png")
	_aim(cam, spos + Vector3(0, 0.45, 0), 130.0, -55.0, 2.6, 5.0)
	await _shot("17b_stump_top.png")

	# 18 田格俯视五态
	_aim(cam, Vector3(3.0, 0.0, 1.5), 45.0, -80.0, 7.5, 10.0)
	await _shot("18_plots_topdown.png")
	# 19 田格斜俯
	_aim(cam, Vector3(3.0, 0.0, 1.5), 45.0, -50.0, 8.0, 16.0)
	await _shot("19_plots_oblique.png")

	_write_report()
	if _failed.is_empty():
		print("QA_FARM_TEX_CAPTURE_OK")
		get_tree().quit(0)
	else:
		print("QA_FARM_TEX_CAPTURE_FAIL ", " | ".join(_failed))
		get_tree().quit(1)


func _audit_materials(farm: Node) -> void:
	var lines: PackedStringArray = []
	_walk_mesh(farm, farm, lines)
	for ln in lines:
		print("MAT ", ln)
	var path := _desk.path_join("qa_material_audit.txt")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string("\n".join(lines) + "\n")
		f.close()
		print("WROTE ", path)


func _walk_mesh(farm: Node, n: Node, lines: PackedStringArray) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var mat: Material = mi.material_override
		if mat == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
			mat = mi.get_active_material(0)
		var rec := "%s override=%s " % [str(farm.get_path_to(mi)), str(mi.material_override != null)]
		if mat is StandardMaterial3D:
			var sm := mat as StandardMaterial3D
			var tex_path := ""
			if sm.albedo_texture != null:
				tex_path = str(sm.albedo_texture.resource_path)
			rec += "vcol=%s filter=%s albedo=%s tex=%s" % [
				str(sm.vertex_color_use_as_albedo),
				str(sm.texture_filter),
				str(sm.albedo_color),
				tex_path,
			]
		else:
			rec += "mat=" + str(mat)
		lines.append(rec)
	for c in n.get_children():
		_walk_mesh(farm, c, lines)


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
	for j in range(16):
		await get_tree().process_frame
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		_failed.append("shot_" + fname)
		print("SHOT_FAIL ", fname)
		return
	var path := _desk.path_join(fname)
	img.save_png(path)
	print("SAVED ", path)


func _shot_dir() -> String:
	var p := OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP)
	for seg in SHOT_REL:
		p = p.path_join(seg)
	return p


func _wait(frames: int) -> void:
	for i in range(frames):
		await get_tree().process_frame


func _write_report() -> void:
	var path := _desk.path_join("qa_farm_tex_capture_log.txt")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	if _failed.is_empty():
		f.store_string("CAPTURE=OK\n")
	else:
		f.store_string("CAPTURE=FAIL " + " | ".join(_failed) + "\n")
	for n in _notes:
		f.store_string(n + "\n")
	f.close()
	print("REPORT ", path)
