extends SceneTree
## 入门图镇外郊区第一批目视：三区地面、搜刮箱、撤离垫+钉、仓棚、破栏、乱石、进门小径。
## GPU 窗口截图，落到 种田/xingyu_runtime_shots/extract_entry_suburb_v1/

const SHOT_REL := ["grokbot工作目录", "种田", "xingyu_runtime_shots", "extract_entry_suburb_v1"]

var _desk: String = ""
var _failed: PackedStringArray = []
var _notes: PackedStringArray = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 900))
	_desk = _shot_dir()
	DirAccess.make_dir_recursive_absolute(_desk)
	print("EXTRACT_QA_DIR=", _desk)

	var packed: PackedScene = load("res://scenes/extraction/entry_map.tscn") as PackedScene
	if packed == null:
		push_error("QA FAIL entry_map.tscn missing")
		_write_log()
		quit(1)
		return
	var scene := packed.instantiate() as Node3D
	if scene == null:
		push_error("QA FAIL entry_map instantiate")
		_write_log()
		quit(1)
		return
	root.add_child(scene)
	await _wait(90)
	if not scene.has_method("debug_overview_cam"):
		push_error("QA FAIL no entry_map methods")
		print("CURRENT=", str(scene))
		_write_log()
		quit(1)
		return
	print("ENTRY_SCENE=", scene.name)
	await _wait(16)
	scene.set_process(false)

	var player := scene.get_node_or_null("Player") as Node3D
	if player == null:
		player = scene.get("player") as Node3D
	if player != null:
		player.visible = false
	var hud := scene.get_node_or_null("RaidHUD") as Node
	if hud != null:
		hud.set("visible", false)

	_audit(scene)

	var cam := scene.get_node_or_null("Camera3D") as Camera3D
	if cam == null:
		cam = scene.get("cam") as Camera3D
	if cam == null:
		push_error("QA FAIL no camera")
		_write_log()
		quit(1)
		return

	# 1 官方总览
	if scene.has_method("debug_overview_cam"):
		scene.call("debug_overview_cam")
	await _shot("01_overview.png")

	# 更宽一档，把仓棚/外沿破栏和小径起点收进画面
	_aim(cam, Vector3(0.0, 0.3, 4.0), 45.0, -50.0, 40.0, 40.0)
	await _shot("02_overview_wide.png")

	# 三区地面与交界
	_aim(cam, Vector3(0.0, 0.05, 12.0), 45.0, -55.0, 16.0, 18.0)
	await _shot("03_zones_seams_mid_outer.png")
	_aim(cam, Vector3(0.0, 0.05, 0.0), 45.0, -55.0, 14.0, 16.0)
	await _shot("04_zones_seams_core_mid.png")
	_aim(cam, Vector3(16.0, 0.05, 0.0), 45.0, -40.0, 10.0, 12.0)
	await _shot("05_ground_outer_close.png")
	_aim(cam, Vector3(8.0, 0.05, 0.0), 45.0, -40.0, 8.0, 10.0)
	await _shot("06_ground_mid_close.png")
	_aim(cam, Vector3(0.0, 0.05, 0.0), 45.0, -40.0, 7.0, 9.0)
	await _shot("07_ground_core_close.png")

	# 箱 / 垫+钉
	if scene.has_method("debug_look_crate"):
		scene.call("debug_look_crate")
	await _shot("08_crate_close.png")
	_aim(cam, scene.CRATE_POS + Vector3(0.0, 0.4, 0.0), 120.0, -28.0, 6.0, 7.0)
	await _shot("09_crate_close_b.png")
	if scene.has_method("debug_look_extract"):
		scene.call("debug_look_extract")
	await _shot("10_extract_pad_pin.png")
	_aim(cam, scene.EXTRACT_POS + Vector3(0.0, 0.8, 0.0), 135.0, -30.0, 8.0, 9.0)
	await _shot("11_extract_pad_pin_b.png")

	# 仓棚、破栏、乱石、小径
	_aim(cam, Vector3(15.6, 0.8, -11.2), 45.0, -28.0, 9.0, 11.0)
	await _shot("12_shed.png")
	_aim(cam, Vector3(13.2, 0.5, 7.6), 45.0, -28.0, 8.0, 10.0)
	await _shot("13_fence_mid_outer.png")
	_aim(cam, Vector3(-6.4, 0.5, -6.6), 45.0, -28.0, 8.0, 10.0)
	await _shot("14_fence_opposite.png")
	_aim(cam, Vector3(11.6, 0.3, 3.4), 45.0, -30.0, 7.0, 8.0)
	await _shot("15_rocks_mid_edge.png")
	_aim(cam, Vector3(-5.8, 0.3, 14.5), 45.0, -30.0, 8.0, 9.0)
	await _shot("16_rocks_near_pad.png")
	_aim(cam, Vector3(4.5, 0.2, 17.0), 45.0, -35.0, 12.0, 14.0)
	await _shot("17_path.png")

	# 走一圈
	_aim(cam, Vector3(0.0, 0.4, 4.0), 45.0, -50.0, 22.0, 26.0)
	await _shot("18_walk_official.png")
	_aim(cam, Vector3(0.0, 0.4, 4.0), 135.0, -50.0, 22.0, 26.0)
	await _shot("19_walk_yaw135.png")
	_aim(cam, Vector3(0.0, 0.4, 4.0), 225.0, -50.0, 22.0, 26.0)
	await _shot("20_walk_yaw225.png")
	_aim(cam, Vector3(0.0, 0.4, 4.0), 315.0, -50.0, 22.0, 26.0)
	await _shot("21_walk_yaw315.png")

	_write_log()
	print("EXTRACT_QA_DONE failed=", _failed.size())
	quit(0 if _failed.is_empty() else 2)


func _audit(scene: Node3D) -> void:
	var z_o := scene.get_node_or_null("ZoneOuter") as MeshInstance3D
	var z_m := scene.get_node_or_null("ZoneMid") as MeshInstance3D
	var z_c := scene.get_node_or_null("ZoneCore") as MeshInstance3D
	_check_zone(z_o, "ZoneOuter", 48.0, -0.03)
	_check_zone(z_m, "ZoneMid", 24.0, 0.02)
	_check_zone(z_c, "ZoneCore", 10.0, 0.05)

	var crate := scene.get_node_or_null("LootCrate") as Node3D
	var pad := scene.get_node_or_null("ExtractPad") as Node3D
	var pin := scene.get_node_or_null("EvacPin") as Node3D
	_note_pos("LootCrate", crate)
	_note_pos("ExtractPad", pad)
	_note_pos("EvacPin", pin)
	if crate == null:
		_failed.append("crate_missing")
	elif crate.global_position.distance_to(scene.CRATE_POS) > 0.05:
		_failed.append("crate_pos_moved:%s" % str(crate.global_position))
	if pad == null:
		_failed.append("pad_missing")
	elif Vector3(pad.global_position.x, 0.0, pad.global_position.z).distance_to(Vector3(scene.EXTRACT_POS.x, 0.0, scene.EXTRACT_POS.z)) > 0.05:
		_failed.append("pad_pos_moved:%s" % str(pad.global_position))
	if pin is Sprite3D:
		_failed.append("evac_pin_still_sprite3d")
	var player := scene.get("player") as Node3D
	if player != null:
		_notes.append("SPAWN_PLAYER=%s expect=%s" % [player.position, scene.SPAWN_POS])

	var decor := scene.get_node_or_null("SuburbDecor") as Node3D
	if decor == null:
		_failed.append("SuburbDecor_missing")
	else:
		var kinds := {}
		for ch in decor.get_children():
			var nm := String(ch.name)
			var kind := "other"
			if nm.begins_with("Shed"):
				kind = "shed"
			elif nm.begins_with("Fence"):
				kind = "fence"
			elif nm.begins_with("Rock"):
				kind = "rock"
			elif nm.begins_with("EntryPath"):
				kind = "path"
			kinds[kind] = int(kinds.get(kind, 0)) + 1
			if ch is Node3D:
				_notes.append("DECOR %s pos=%s rot_y=%.1f scale=%s" % [nm, (ch as Node3D).position, (ch as Node3D).rotation_degrees.y, (ch as Node3D).scale])
		_notes.append("DECOR kinds=%s" % str(kinds))
		if int(kinds.get("shed", 0)) != 1:
			_failed.append("shed_count_%s" % str(kinds.get("shed", 0)))
		if int(kinds.get("fence", 0)) < 1:
			_failed.append("no_fence")
		if int(kinds.get("rock", 0)) < 1:
			_failed.append("no_rock")
		if int(kinds.get("path", 0)) != 1:
			_failed.append("path_count_%s" % str(kinds.get("path", 0)))

	var lines: PackedStringArray = PackedStringArray()
	for root_name in ["ZoneOuter", "ZoneMid", "ZoneCore", "LootCrate", "ExtractPad", "EvacPin", "SuburbDecor"]:
		var n := scene.get_node_or_null(root_name)
		if n != null:
			_walk_mats(n, n, lines)
	_notes.append_array(lines)
	for rec in lines:
		if rec.contains("vcol=true"):
			_failed.append("vertex_color_on:%s" % rec)
		if rec.contains("filter=") and not rec.contains("filter=0") and not rec.contains("filter=Nearest") and not rec.contains("filter=5"):
			# TEXTURE_FILTER_NEAREST == 0 in Godot 4
			if rec.contains("filter=1") or rec.contains("filter=2") or rec.contains("filter=3") or rec.contains("filter=4"):
				_failed.append("filter_not_nearest:%s" % rec)
		if rec.contains("SHADING_MODE_UNSHADED") or rec.contains("unshaded"):
			_failed.append("unshaded:%s" % rec)


func _check_zone(mi: MeshInstance3D, nname: String, size_xz: float, y: float) -> void:
	if mi == null:
		_failed.append("%s_missing" % nname)
		return
	var pos := mi.position
	_notes.append("%s pos=%s expect_y=%.2f" % [nname, pos, y])
	if absf(pos.x) > 0.001 or absf(pos.z) > 0.001:
		_failed.append("%s_moved_xz:%s" % [nname, str(pos)])
	if absf(pos.y - y) > 0.001:
		_failed.append("%s_y:%s" % [nname, str(pos.y)])
	if mi.mesh is BoxMesh:
		var b := mi.mesh as BoxMesh
		_notes.append("%s size=%s" % [nname, b.size])
		if absf(b.size.x - size_xz) > 0.001 or absf(b.size.z - size_xz) > 0.001:
			_failed.append("%s_size:%s" % [nname, str(b.size)])
		var mat := b.material
		if mat is StandardMaterial3D:
			var sm := mat as StandardMaterial3D
			_notes.append("%s uv1_scale=%s uv1_offset=%s" % [nname, sm.uv1_scale, sm.uv1_offset])
			if sm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
				_failed.append("%s_unshaded" % nname)
			if sm.vertex_color_use_as_albedo:
				_failed.append("%s_vcol" % nname)
			if sm.texture_filter != BaseMaterial3D.TEXTURE_FILTER_NEAREST:
				_failed.append("%s_filter_%s" % [nname, str(sm.texture_filter)])
			if sm.albedo_texture == null:
				_failed.append("%s_no_tex" % nname)
			# 不要把中环/核心乘回正橙/正红
			if sm.albedo_color.r > 0.9 and sm.albedo_color.g < 0.4:
				_failed.append("%s_tinted_red" % nname)
			if sm.albedo_color.r > 0.8 and sm.albedo_color.g > 0.4 and sm.albedo_color.g < 0.7 and sm.albedo_color.b < 0.4:
				_failed.append("%s_tinted_orange" % nname)


func _note_pos(nname: String, n: Node3D) -> void:
	if n == null:
		_notes.append("%s MISSING" % nname)
		return
	_notes.append("%s pos=%s rot=%s scale=%s" % [nname, n.position, n.rotation_degrees, n.scale])


func _walk_mats(root_n: Node, n: Node, lines: PackedStringArray) -> void:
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
			rec += "vcol=%s filter=%s shade=%s albedo=%s tex=%s uv1s=%s uv1o=%s" % [
				str(sm.vertex_color_use_as_albedo),
				str(sm.texture_filter),
				str(sm.shading_mode),
				str(sm.albedo_color),
				tex,
				str(sm.uv1_scale),
				str(sm.uv1_offset),
			]
			if tex == "":
				_failed.append("missing_tex:%s" % rec)
		else:
			rec += "mat=" + str(mat)
			if mat == null:
				_failed.append("null_mat:%s" % rec)
		lines.append(rec)
	for c in n.get_children():
		_walk_mats(root_n, c, lines)


func _aim(cam: Camera3D, look: Vector3, yaw_deg: float, pitch_deg: float, size: float, dist: float) -> void:
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = size
	cam.near = 0.05
	cam.far = 200.0
	var yaw := deg_to_rad(yaw_deg)
	var pitch := deg_to_rad(pitch_deg)
	var offset := Vector3(
		sin(yaw) * cos(pitch) * dist,
		-sin(pitch) * dist,
		cos(yaw) * cos(pitch) * dist
	)
	cam.global_position = look + offset
	cam.look_at(look, Vector3.UP)
	cam.current = true


func _shot(fname: String) -> void:
	for j in range(16):
		await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("SHOT_FAIL " + fname)
		_failed.append("shot_fail_" + fname)
		return
	var path := _desk.path_join(fname)
	img.save_png(path)
	print("SAVED ", fname, " ", img.get_width(), "x", img.get_height())


func _shot_dir() -> String:
	var p := OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP)
	for seg in SHOT_REL:
		p = p.path_join(seg)
	return p


func _write_log() -> void:
	var path := _desk.path_join("qa_extract_entry_suburb_v1.txt")
	var lines: PackedStringArray = PackedStringArray()
	lines.append("EXTRACT_ENTRY_SUBURB_V1 QA")
	lines.append("DIR=%s" % _desk)
	lines.append("FAILED=%d" % _failed.size())
	for f in _failed:
		lines.append("FAIL " + f)
	lines.append("--- notes ---")
	for n in _notes:
		lines.append(n)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(lines) + "\n")
		f.close()
		print("WROTE_LOG ", path)


func _wait(n: int) -> void:
	for i in range(n):
		await process_frame
