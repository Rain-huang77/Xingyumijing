extends Node
## 独立目视 farm_opening_look_polish_v1：远树/树冠、四角草甸、塘边荷叶芦苇乱石、草地花丛，
## 并回归 18 格/五态/屋顶/门朝向/镇口木色门架。
## 场景启动，不在解析期引用 Autoload 标识符。截图落到 farm_look_polish_qa，不覆盖程序目录。

const SHOT_REL := ["grokbot工作目录", "种田", "xingyu_runtime_shots", "farm_look_polish_qa"]

var _desk: String = ""
var _failed: PackedStringArray = []
var _notes: PackedStringArray = []


func _ready() -> void:
	if get_parent() != get_tree().root or self == get_tree().current_scene:
		var persist := Node.new()
		persist.name = "QaFarmLookPolishPersist"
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
	print("POLISH_QA_DIR=", _desk)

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
	if player != null:
		player.visible = false

	var plot_n := 0
	if "plots" in farm:
		plot_n = farm.plots.size()
	print("PLOT_COUNT=", plot_n)
	_notes.append("PLOT_COUNT=%d" % plot_n)
	if plot_n != 18:
		_failed.append("plot_count_%d" % plot_n)
	if "plots" in farm and farm.plots.size() >= 5 and farm.has_method("_refresh_plot"):
		farm.plots[0]["state"] = "bare"
		farm.plots[1]["state"] = "cleared"
		farm.plots[2]["state"] = "tilled"
		farm.plots[3]["state"] = "wet"
		farm.plots[4]["state"] = "sprout"
		for i in range(5):
			farm.call("_refresh_plot", farm.plots[i])
		_notes.append("PLOTS_SET five states bare/cleared/tilled/wet/sprout")
		print("PLOTS_SET five states")

	_audit(farm)

	var cabin := farm.get_node_or_null("Cabin") as Node3D
	var pond := farm.get_node_or_null("Pond") as Node3D
	var door := farm.get_node_or_null("Cabin/farm_socket_cabin_door") as Node3D
	var gate := farm.get_node_or_null("farm_socket_gate_town") as Node3D
	var decor := farm.get_node_or_null("Decor") as Node3D
	var polish := farm.get_node_or_null("LookPolish") as Node3D
	var cpos := cabin.global_position if cabin else Vector3(-4, 0, -6)
	var ppos := pond.global_position if pond else Vector3(11.5, 0, 4.5)
	var dpos := door.global_position if door else cpos
	var gpos := gate.global_position if gate else Vector3(3, 0, 10)
	var crot := cabin.rotation_degrees if cabin else Vector3.ZERO
	var drot := door.rotation_degrees if door else Vector3.ZERO
	var grot := gate.rotation_degrees if gate else Vector3.ZERO
	print("POS cabin=", cpos, " rot=", crot, " door=", dpos, " drot=", drot, " pond=", ppos, " gate=", gpos, " grot=", grot)
	_notes.append("POS cabin=%s rot=%s door=%s drot=%s pond=%s gate=%s grot=%s" % [cpos, crot, dpos, drot, ppos, gpos, grot])

	# LookPolish inventory
	var kinds := {}
	var distant_pos: Array[Vector3] = []
	if polish == null:
		_failed.append("LookPolish_missing")
		print("LOOKPOLISH=MISSING")
	else:
		print("LOOKPOLISH children=", polish.get_child_count())
		_notes.append("LOOKPOLISH children=%d" % polish.get_child_count())
		for ch in polish.get_children():
			var nm := String(ch.name)
			var kind := "other"
			if nm.begins_with("tree_distant"):
				kind = "tree_distant"
				if ch is Node3D:
					distant_pos.append((ch as Node3D).global_position)
			elif nm.begins_with("lilypad"):
				kind = "lilypad"
			elif nm.begins_with("reed"):
				kind = "reed"
			elif nm.begins_with("flower"):
				kind = "flower"
			elif nm.begins_with("tuft"):
				kind = "tuft"
			elif nm.begins_with("shrub"):
				kind = "shrub"
			elif nm.begins_with("rock"):
				kind = "rock"
			kinds[kind] = int(kinds.get(kind, 0)) + 1
		print("LOOKPOLISH kinds=", kinds)
		_notes.append("LOOKPOLISH kinds=%s" % str(kinds))
		if int(kinds.get("tree_distant", 0)) <= 0:
			_failed.append("no_distant_trees")
		if int(kinds.get("lilypad", 0)) <= 0:
			_failed.append("no_lilypad")
		if int(kinds.get("reed", 0)) <= 0:
			_failed.append("no_reed")
		if int(kinds.get("flower", 0)) <= 0:
			_failed.append("no_flower")
		if int(kinds.get("rock", 0)) <= 0:
			_failed.append("no_rock")

	# AABB of ground / backdrop for four corners
	var ground := farm.get_node_or_null("Ground") as Node3D
	var backdrop := farm.get_node_or_null("GroundBackdrop") as Node3D
	var gabb := _aabb_of(ground)
	var babb := _aabb_of(backdrop)
	print("AABB_GROUND=", gabb)
	print("AABB_BACKDROP=", babb)
	_notes.append("AABB_GROUND=%s" % str(gabb))
	_notes.append("AABB_BACKDROP=%s" % str(babb))

	# Prefer the visual meadow extents: union of ground + backdrop if both exist
	var field_abb := gabb
	if babb.size != Vector3.ZERO:
		if field_abb.size == Vector3.ZERO:
			field_abb = babb
		else:
			field_abb = field_abb.merge(babb)
	# If still empty, fall back to a wide assumed field
	if field_abb.size == Vector3.ZERO:
		field_abb = AABB(Vector3(-12, 0, -14), Vector3(28, 1, 28))
	var c_nw := Vector3(field_abb.position.x + 0.8, 0.05, field_abb.position.z + 0.8)
	var c_ne := Vector3(field_abb.position.x + field_abb.size.x - 0.8, 0.05, field_abb.position.z + 0.8)
	var c_sw := Vector3(field_abb.position.x + 0.8, 0.05, field_abb.position.z + field_abb.size.z - 0.8)
	var c_se := Vector3(field_abb.position.x + field_abb.size.x - 0.8, 0.05, field_abb.position.z + field_abb.size.z - 0.8)
	print("CORNERS nw=", c_nw, " ne=", c_ne, " sw=", c_sw, " se=", c_se)
	_notes.append("CORNERS nw=%s ne=%s sw=%s se=%s" % [c_nw, c_ne, c_sw, c_se])

	# Distant tree span
	if distant_pos.size() > 0:
		var xmin := distant_pos[0].x
		var xmax := distant_pos[0].x
		var zmin := distant_pos[0].z
		var zmax := distant_pos[0].z
		for p in distant_pos:
			xmin = minf(xmin, p.x)
			xmax = maxf(xmax, p.x)
			zmin = minf(zmin, p.z)
			zmax = maxf(zmax, p.z)
			print("DISTANT_TREE pos=", p)
		_notes.append("DISTANT_TREES n=%d x=[%.2f,%.2f] z=[%.2f,%.2f]" % [distant_pos.size(), xmin, xmax, zmin, zmax])

	# ========== SHOTS ==========
	# 1 全景（官方机位 size26 + 走一圈 size12）
	_aim(cam, Vector3(3.2, 0.0, 2.0), 45.0, -50.0, 26.0, 36.0)
	await _shot("01_overview.png")
	_aim(cam, Vector3(3.2, 0.0, 2.0), 45.0, -50.0, 12.0, 18.0)
	await _shot("02_walk_size12.png")

	# 更宽俯视：四角与远树同框
	_aim(cam, Vector3(3.2, 0.0, 2.0), 45.0, -70.0, 38.0, 50.0)
	await _shot("03_overview_wide_corners.png")

	# 2 树冠（对齐上一轮 13_tree_canopy 机位：TreeE）
	var tree: Node3D = null
	if decor != null:
		tree = decor.get_node_or_null("TreeE") as Node3D
		if tree == null:
			tree = decor.get_node_or_null("TreeA") as Node3D
	if tree != null:
		var tp := tree.global_position
		print("TREE_CANOPY_TARGET=", tree.name, " ", tp)
		_notes.append("TREE_CANOPY_TARGET=%s %s" % [tree.name, str(tp)])
		_aim(cam, tp + Vector3(0, 1.8, 0), 40.0, -12.0, 4.5, 8.0)
		await _shot("04_tree_canopy.png")
		_aim(cam, tp + Vector3(0, 1.2, 0), 120.0, -18.0, 5.5, 9.0)
		await _shot("05_tree_canopy_b.png")
		_aim(cam, tp + Vector3(0, 2.4, 0), 45.0, -25.0, 8.0, 14.0)
		await _shot("06_tree_canopy_cluster.png")
	else:
		_failed.append("no_near_tree")

	# 3 远树：屋后林带 + 塘侧林带 + 全景林线
	var far_look := Vector3(cpos.x, 2.5, cpos.z - 8.0)
	if distant_pos.size() > 0:
		var acc := Vector3.ZERO
		var back_n := 0
		for p in distant_pos:
			if p.z < cpos.z - 2.0:
				acc += p
				back_n += 1
		if back_n > 0:
			far_look = acc / float(back_n)
			far_look.y = 2.5
	print("FAR_TREE_LOOK=", far_look)
	_aim(cam, far_look, 45.0, -18.0, 16.0, 28.0)
	await _shot("07_distant_trees.png")
	_aim(cam, far_look, 20.0, -12.0, 14.0, 24.0)
	await _shot("08_distant_trees_line.png")
	# 塘后/右侧远树，避免只拍屋后一截
	var far_pond := Vector3(ppos.x + 2.0, 2.2, ppos.z - 6.0)
	_aim(cam, far_pond, 55.0, -16.0, 14.0, 24.0)
	await _shot("09_distant_trees_pond_side.png")

	# 4 四角专拍（近景俯视 + 略仰，专看是否还露 backdrop 底色）
	_aim(cam, c_nw, 45.0, -55.0, 8.0, 14.0)
	await _shot("10_corner_nw.png")
	_aim(cam, c_ne, 45.0, -55.0, 8.0, 14.0)
	await _shot("11_corner_ne.png")
	_aim(cam, c_sw, 45.0, -55.0, 8.0, 14.0)
	await _shot("12_corner_sw.png")
	_aim(cam, c_se, 45.0, -55.0, 8.0, 14.0)
	await _shot("13_corner_se.png")
	# 四角再各拍一张更贴边的低机位
	_aim(cam, c_nw, 225.0, -25.0, 6.0, 10.0)
	await _shot("14_corner_nw_edge.png")
	_aim(cam, c_ne, 135.0, -25.0, 6.0, 10.0)
	await _shot("15_corner_ne_edge.png")
	_aim(cam, c_sw, 315.0, -25.0, 6.0, 10.0)
	await _shot("16_corner_sw_edge.png")
	_aim(cam, c_se, 45.0, -25.0, 6.0, 10.0)
	await _shot("17_corner_se_edge.png")

	# 5 塘边（对齐上一轮 11/12 机位，再加荷叶芦苇乱石近景）
	_aim(cam, ppos + Vector3(0, 0.35, 0), 68.0, -22.0, 5.5, 9.0)
	await _shot("18_pond_shore.png")
	_aim(cam, ppos + Vector3(0, 0.2, 0), 45.0, -40.0, 5.0, 8.0)
	await _shot("19_pond_water.png")
	_aim(cam, ppos + Vector3(-0.6, 0.15, 0.2), 80.0, -30.0, 3.6, 6.5)
	await _shot("20_pond_lilypad_reed.png")
	_aim(cam, ppos + Vector3(-1.2, 0.15, 0.6), 30.0, -28.0, 4.0, 7.0)
	await _shot("21_pond_rocks.png")
	_aim(cam, ppos + Vector3(0.4, 0.2, 1.2), 160.0, -20.0, 4.2, 7.5)
	await _shot("22_pond_reeds_close.png")

	# 6 草地花丛（田边、屋前、路边）
	_aim(cam, Vector3(0.5, 0.05, 4.5), 50.0, -35.0, 4.5, 8.0)
	await _shot("23_grass_field_edge.png")
	_aim(cam, Vector3(cpos.x + 2.5, 0.08, cpos.z + 3.5), 45.0, -28.0, 5.0, 8.5)
	await _shot("24_grass_cabin_front.png")
	_aim(cam, Vector3(6.5, 0.08, 6.0), 40.0, -30.0, 5.5, 9.0)
	await _shot("25_grass_road_flowers.png")
	_aim(cam, Vector3(8.5, 0.1, 1.0), 55.0, -25.0, 4.5, 8.0)
	await _shot("26_grass_tufts_shrubs.png")

	# 7 田格 18 + 五态
	_aim(cam, Vector3(3.0, 0.0, 1.5), 45.0, -80.0, 7.5, 10.0)
	await _shot("27_plots_topdown.png")
	_aim(cam, Vector3(3.0, 0.0, 1.5), 45.0, -50.0, 8.0, 16.0)
	await _shot("28_plots_oblique.png")

	# 8 屋顶脊在上 + 门朝向
	_aim(cam, cpos + Vector3(0, 2.4, 0), 70.0, -28.0, 5.0, 9.0)
	await _shot("29_cabin_ridge.png")
	_aim(cam, cpos + Vector3(0, 1.6, 0), 110.0, -16.0, 6.0, 10.0)
	await _shot("30_cabin_side.png")
	_aim(cam, dpos + Vector3(0, 1.2, 0), 28.0, -18.0, 5.5, 9.0)
	await _shot("31_cabin_front_door.png")

	# 9 镇口木色门架
	_aim(cam, gpos + Vector3(0, 1.2, 0), 45.0, -18.0, 6.0, 10.0)
	await _shot("32_gate_close.png")
	_aim(cam, gpos + Vector3(0, 1.4, 0), 20.0, -10.0, 7.0, 11.0)
	await _shot("33_gate_front.png")

	# mid walk cabin-pond for overall polish comparison
	_aim(cam, Vector3(3.5, 0.3, 0.5), 45.0, -42.0, 16.0, 22.0)
	await _shot("34_walk_cabin_pond_field.png")

	var report := _desk.path_join("qa_look_polish_capture.txt")
	var f := FileAccess.open(report, FileAccess.WRITE)
	if f:
		f.store_string("PLOT_COUNT=%d\n" % plot_n)
		for n in _notes:
			f.store_string(n + "\n")
		if _failed.is_empty():
			f.store_string("CAPTURE=OK\n")
		else:
			f.store_string("CAPTURE_NOTES=" + " | ".join(_failed) + "\n")
		f.close()
	print("QA_FARM_LOOK_POLISH_CAPTURE_OK plots=", plot_n, " failed=", _failed)
	get_tree().quit(0 if plot_n == 18 and _failed.is_empty() else 2)


func _aabb_of(n: Node) -> AABB:
	var acc := AABB()
	var any := false
	if n == null:
		return acc
	var stack: Array[Node] = [n]
	while stack.size() > 0:
		var cur: Node = stack.pop_back()
		if cur is VisualInstance3D:
			var vi := cur as VisualInstance3D
			var a := vi.get_aabb()
			a = vi.global_transform * a
			if not any:
				acc = a
				any = true
			else:
				acc = acc.merge(a)
		for c in cur.get_children():
			stack.append(c)
	if not any:
		return AABB()
	return acc


func _audit(farm: Node) -> void:
	var lines: PackedStringArray = []
	_walk(farm, farm, lines)
	var missing := 0
	var whitebox := 0
	for ln in lines:
		print("MAT ", ln)
		if ln.contains("tex=") and (ln.ends_with("tex=") or ln.contains("tex=null") or ln.contains("tex=<null>")):
			missing += 1
		if ln.contains("tex=") and not ln.contains("farm_tex_") and not ln.contains("tex=" + "\n"):
			# no farm tex mentioned
			if not ln.contains("res://"):
				whitebox += 1
	_notes.append("MAT_COUNT=%d missing_tex=%d no_res_tex=%d" % [lines.size(), missing, whitebox])
	var path := _desk.path_join("qa_material_audit.txt")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string("\n".join(lines) + "\n")
		f.close()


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
			rec += "vcol=%s filter=%s albedo=%s tex=%s" % [str(sm.vertex_color_use_as_albedo), str(sm.texture_filter), str(sm.albedo_color), tex]
			if tex == "":
				_failed.append("missing_tex:%s" % rec)
		else:
			rec += "mat=" + str(mat)
			if mat == null:
				_failed.append("null_mat:%s" % rec)
		lines.append(rec)
	for c in n.get_children():
		_walk(root_n, c, lines)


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
		_failed.append("shot_fail_" + fname)
		return
	img.save_png(_desk.path_join(fname))
	print("SAVED ", fname, " ", img.get_width(), "x", img.get_height())


func _shot_dir() -> String:
	var p := OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP)
	for seg in SHOT_REL:
		p = p.path_join(seg)
	return p


func _wait(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame
