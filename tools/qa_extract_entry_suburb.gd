extends Node
## 独立目视 extract_entry_suburb_v1：地面三区、木箱、石板垫/木钉、仓棚、破栏、乱石、进门小径。
## 场景启动，不在解析期引用 Autoload 标识符。截图落到 extract_entry_suburb_qa，不覆盖程序目录。

const SHOT_REL := ["grokbot工作目录", "种田", "xingyu_runtime_shots", "extract_entry_suburb_qa"]

# 旧灰盒（2026-11-10 entry_map.gd 备份）坐标，本轮只换外观，不应被改跑。
const EXPECT_ZONE_OUTER := Vector3(48.0, 0.05, 48.0)
const EXPECT_ZONE_MID := Vector3(24.0, 0.05, 24.0)
const EXPECT_ZONE_CORE := Vector3(10.0, 0.05, 10.0)
const EXPECT_OUTER_Y := -0.03
const EXPECT_MID_Y := 0.02
const EXPECT_CORE_Y := 0.05
const EXPECT_EXTRACT := Vector3(0.0, 0.0, 18.0)
const EXPECT_CRATE := Vector3(8.0, 0.0, 6.0)
const EXPECT_SPAWN := Vector3(0.0, 0.0, 16.0)
const EXPECT_PAD_SIDE := 3.2
const POS_EPS := 0.08

var _desk: String = ""
var _failed: PackedStringArray = []
var _notes: PackedStringArray = []


func _ready() -> void:
	if get_parent() != get_tree().root or self == get_tree().current_scene:
		var persist := Node.new()
		persist.name = "QaExtractEntrySuburbPersist"
		persist.set_script(get_script())
		get_tree().root.add_child.call_deferred(persist)
		return
	call_deferred("_run")


func _run() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 900))
	_desk = _shot_dir()
	DirAccess.make_dir_recursive_absolute(_desk)
	print("SUBURB_QA_DIR=", _desk)

	# 若有进行中的秘境会话，尽量不要改玩法；直接进图做目视。
	var sr := get_tree().root.get_node_or_null("SceneRouter")
	if sr != null:
		sr.call("goto", "extraction")
	else:
		get_tree().change_scene_to_file("res://scenes/extraction/entry_map.tscn")
	await _wait(90)

	var map := get_tree().current_scene as Node3D
	if map == null or not (str(map.name).contains("Entry") or str(map.name).contains("Extract")):
		# 再等几帧，有的路由会换两次
		await _wait(30)
		map = get_tree().current_scene as Node3D
	if map == null:
		push_error("QA FAIL no entry map")
		get_tree().quit(1)
		return
	print("ENTRY_SCENE=", map.name)
	_notes.append("ENTRY_SCENE=%s" % map.name)
	await _wait(20)

	# 锁相机，避免玩家跟随把机位拉走；不改玩法脚本。
	if " _cam_locked" in map or "_cam_locked" in map:
		map.set("_cam_locked", true)
	map.set_process(false)
	var player := map.get_node_or_null("Player") as Node3D
	if player != null:
		player.visible = true
		_notes.append("SPAWN_PLAYER=%s expect=%s" % [player.global_position, EXPECT_SPAWN])
		if not _near3(player.global_position, EXPECT_SPAWN, 0.35):
			_failed.append("spawn_moved:%s" % player.global_position)
			print("SPAWN_MISMATCH ", player.global_position)

	var cam := _find_cam(map)
	if cam == null:
		push_error("QA FAIL no camera")
		get_tree().quit(1)
		return
	cam.current = true

	_audit_layout(map)
	_audit_materials(map)
	_audit_threats(map)

	var crate := map.get_node_or_null("LootCrate") as Node3D
	var pad := map.get_node_or_null("ExtractPad") as Node3D
	var pin := map.get_node_or_null("EvacPin") as Node3D
	var outer := map.get_node_or_null("ZoneOuter") as Node3D
	var mid := map.get_node_or_null("ZoneMid") as Node3D
	var core := map.get_node_or_null("ZoneCore") as Node3D
	var decor := map.get_node_or_null("SuburbDecor") as Node3D
	var shed: Node3D = null
	var path: Node3D = null
	if decor != null:
		shed = decor.get_node_or_null("Shed") as Node3D
		path = decor.get_node_or_null("EntryPath") as Node3D
	var cpos := crate.global_position if crate else EXPECT_CRATE
	var ppos := pad.global_position if pad else EXPECT_EXTRACT
	var pinpos := pin.global_position if pin else EXPECT_EXTRACT

	# ========== SHOTS ==========
	# 1 全景：看清菱形三区 + 箱 + 垫 + 装饰
	_aim(cam, Vector3(0.0, 0.0, 6.0), 45.0, -50.0, 28.0, 36.0)
	await _shot("01_overview.png")
	_aim(cam, Vector3(0.0, 0.0, 4.0), 45.0, -55.0, 42.0, 52.0)
	await _shot("02_overview_wide.png")
	# 官方走位机位（旧灰盒默认 size20，看出生点附近动线）
	_aim(cam, EXPECT_SPAWN + Vector3(0.0, 0.8, 0.0), 45.0, -50.0, 20.0, 18.0)
	await _shot("03_walk_official.png")

	# 2 三区交界
	_aim(cam, Vector3(8.5, 0.05, 8.5), 45.0, -40.0, 14.0, 18.0)
	await _shot("04_zones_seams_mid_outer.png")
	_aim(cam, Vector3(4.0, 0.08, 4.0), 45.0, -40.0, 10.0, 14.0)
	await _shot("05_zones_seams_core_mid.png")
	# 俯视确认三区形状/嵌套
	_aim(cam, Vector3(0.0, 0.0, 0.0), 45.0, -80.0, 36.0, 40.0)
	await _shot("06_zones_topdown.png")

	# 3 三区地面近景
	_aim(cam, Vector3(18.0, 0.02, 10.0), 50.0, -35.0, 6.0, 10.0)
	await _shot("07_ground_outer_close.png")
	_aim(cam, Vector3(8.0, 0.05, 0.0), 50.0, -35.0, 6.0, 10.0)
	await _shot("08_ground_mid_close.png")
	_aim(cam, Vector3(0.0, 0.08, 0.0), 50.0, -35.0, 5.0, 8.0)
	await _shot("09_ground_core_close.png")

	# 4 木箱
	_aim(cam, cpos + Vector3(0.0, 0.5, 0.0), 40.0, -32.0, 4.5, 7.0)
	await _shot("10_crate_close.png")
	_aim(cam, cpos + Vector3(0.0, 0.45, 0.0), 130.0, -22.0, 4.0, 6.5)
	await _shot("11_crate_close_b.png")
	_aim(cam, cpos + Vector3(0.0, 0.4, 0.0), 45.0, -18.0, 6.0, 9.0)
	await _shot("12_crate_context.png")

	# 5 石板垫 + 木钉
	_aim(cam, ppos + Vector3(0.0, 0.6, 0.0), 45.0, -36.0, 7.0, 10.0)
	await _shot("13_extract_pad_pin.png")
	_aim(cam, ppos + Vector3(0.0, 0.4, 0.0), 20.0, -28.0, 5.5, 8.0)
	await _shot("14_extract_pad_close.png")
	_aim(cam, pinpos + Vector3(0.0, 1.0, 0.0), 55.0, -12.0, 4.5, 7.0)
	await _shot("15_evac_pin_close.png")

	# 6 仓棚
	if shed != null:
		var spos := shed.global_position
		_notes.append("SHOT_SHED=%s" % spos)
		_aim(cam, spos + Vector3(0.0, 1.0, 0.0), 40.0, -22.0, 7.0, 12.0)
		await _shot("16_shed.png")
		_aim(cam, spos + Vector3(0.0, 0.9, 0.0), 130.0, -16.0, 6.5, 11.0)
		await _shot("17_shed_b.png")
	else:
		_failed.append("shed_missing_for_shot")

	# 7 破栏
	var fence0: Node3D = decor.get_node_or_null("Fence_0") as Node3D if decor else null
	var fence2: Node3D = decor.get_node_or_null("Fence_2") as Node3D if decor else null
	var fence5: Node3D = decor.get_node_or_null("Fence_5") as Node3D if decor else null
	if fence0 != null:
		_aim(cam, fence0.global_position + Vector3(0.0, 0.6, 0.0), 45.0, -20.0, 6.0, 10.0)
		await _shot("18_fence_mid_outer.png")
	if fence2 != null:
		_aim(cam, fence2.global_position + Vector3(0.0, 0.6, 0.0), 20.0, -18.0, 7.0, 11.0)
		await _shot("19_fence_near_shed.png")
	if fence5 != null:
		_aim(cam, fence5.global_position + Vector3(0.0, 0.6, 0.0), 200.0, -18.0, 6.0, 10.0)
		await _shot("20_fence_opposite.png")
	if fence0 == null and fence2 == null and fence5 == null:
		_failed.append("fence_missing_for_shot")

	# 8 乱石
	var rock0: Node3D = decor.get_node_or_null("Rock_0") as Node3D if decor else null
	var rock3: Node3D = decor.get_node_or_null("Rock_3") as Node3D if decor else null
	if rock0 != null:
		_aim(cam, rock0.global_position + Vector3(0.0, 0.25, 0.0), 45.0, -25.0, 5.0, 8.0)
		await _shot("21_rocks_mid_edge.png")
	if rock3 != null:
		_aim(cam, rock3.global_position + Vector3(0.0, 0.25, 0.0), 45.0, -25.0, 5.0, 8.0)
		await _shot("22_rocks_near_pad.png")
	# 一帧里尽量多看到几堆石
	_aim(cam, Vector3(-8.0, 0.3, 10.0), 45.0, -35.0, 16.0, 22.0)
	await _shot("23_rocks_scatter.png")

	# 9 进门小径
	if path != null:
		var path_pos := path.global_position
		_notes.append("SHOT_PATH=%s" % path_pos)
		_aim(cam, path_pos + Vector3(0.0, 0.2, -5.0), 45.0, -40.0, 10.0, 16.0)
		await _shot("24_path.png")
		_aim(cam, path_pos + Vector3(0.0, 0.15, -5.5), 20.0, -28.0, 7.0, 12.0)
		await _shot("25_path_close.png")
	else:
		_failed.append("path_missing_for_shot")

	# 10 走一圈（四个 yaw），看动线有没有被仓棚/栏/石/路堵住，箱垫还在不在
	_aim(cam, Vector3(0.0, 0.4, 8.0), 45.0, -42.0, 22.0, 28.0)
	await _shot("26_walk_yaw45.png")
	_aim(cam, Vector3(0.0, 0.4, 8.0), 135.0, -42.0, 22.0, 28.0)
	await _shot("27_walk_yaw135.png")
	_aim(cam, Vector3(0.0, 0.4, 8.0), 225.0, -42.0, 22.0, 28.0)
	await _shot("28_walk_yaw225.png")
	_aim(cam, Vector3(0.0, 0.4, 8.0), 315.0, -42.0, 22.0, 28.0)
	await _shot("29_walk_yaw315.png")

	# 11 剪影敌顺手一眼（非主项）
	_aim(cam, Vector3(0.0, 0.8, 8.0), 45.0, -28.0, 10.0, 14.0)
	await _shot("30_threats_mid.png")
	_aim(cam, Vector3(2.2, 0.8, -1.6), 45.0, -28.0, 8.0, 12.0)
	await _shot("31_threats_core.png")

	var report := _desk.path_join("qa_extract_entry_suburb_capture.txt")
	var f := FileAccess.open(report, FileAccess.WRITE)
	if f:
		for n in _notes:
			f.store_string(n + "\n")
		if _failed.is_empty():
			f.store_string("CAPTURE=OK\n")
		else:
			f.store_string("CAPTURE_NOTES=" + " | ".join(_failed) + "\n")
		f.close()
	print("QA_EXTRACT_ENTRY_SUBURB_CAPTURE_OK failed=", _failed)
	get_tree().quit(0 if _failed.is_empty() else 2)


func _audit_layout(map: Node) -> void:
	_check_zone(map, "ZoneOuter", EXPECT_ZONE_OUTER, EXPECT_OUTER_Y)
	_check_zone(map, "ZoneMid", EXPECT_ZONE_MID, EXPECT_MID_Y)
	_check_zone(map, "ZoneCore", EXPECT_ZONE_CORE, EXPECT_CORE_Y)

	var crate := map.get_node_or_null("LootCrate") as Node3D
	var pad := map.get_node_or_null("ExtractPad") as Node3D
	var pin := map.get_node_or_null("EvacPin") as Node3D
	if crate == null:
		_failed.append("LootCrate_missing")
	else:
		_notes.append("LootCrate pos=%s rot=%s scale=%s expect=%s" % [crate.global_position, crate.rotation_degrees, crate.scale, EXPECT_CRATE])
		var cflat := Vector3(crate.global_position.x, 0.0, crate.global_position.z)
		if not _near3(cflat, EXPECT_CRATE, POS_EPS):
			_failed.append("crate_moved:%s" % crate.global_position)
	if pad == null:
		_failed.append("ExtractPad_missing")
	else:
		_notes.append("ExtractPad pos=%s rot=%s scale=%s expect=%s" % [pad.global_position, pad.rotation_degrees, pad.scale, EXPECT_EXTRACT])
		var pflat := Vector3(pad.global_position.x, 0.0, pad.global_position.z)
		if not _near3(pflat, EXPECT_EXTRACT, POS_EPS):
			_failed.append("pad_moved:%s" % pad.global_position)
		# 旧灰盒垫边长 3.2；美术 mesh 5.0，应按 0.64 缩放回到 3.2
		var sx: float = pad.scale.x
		var live_side: float = 5.0 * sx
		_notes.append("ExtractPad live_side_est=%.3f expect=%.3f scale=%s" % [live_side, EXPECT_PAD_SIDE, pad.scale])
		if absf(live_side - EXPECT_PAD_SIDE) > 0.15:
			_failed.append("pad_size_changed:%.3f" % live_side)
	if pin == null:
		_failed.append("EvacPin_missing")
	else:
		_notes.append("EvacPin pos=%s rot=%s scale=%s" % [pin.global_position, pin.rotation_degrees, pin.scale])
		var pinflat := Vector3(pin.global_position.x, 0.0, pin.global_position.z)
		if not _near3(pinflat, EXPECT_EXTRACT, POS_EPS):
			_failed.append("pin_moved:%s" % pin.global_position)

	var decor := map.get_node_or_null("SuburbDecor") as Node3D
	if decor == null:
		_failed.append("SuburbDecor_missing")
		_notes.append("DECOR=MISSING")
		return
	var kinds := {"shed": 0, "path": 0, "fence": 0, "rock": 0, "other": 0}
	for ch in decor.get_children():
		var nm := String(ch.name)
		var kind := "other"
		if nm.begins_with("Shed"):
			kind = "shed"
		elif nm.begins_with("EntryPath") or nm.begins_with("Path"):
			kind = "path"
		elif nm.begins_with("Fence"):
			kind = "fence"
		elif nm.begins_with("Rock"):
			kind = "rock"
		kinds[kind] = int(kinds.get(kind, 0)) + 1
		if ch is Node3D:
			var n3 := ch as Node3D
			_notes.append("DECOR %s pos=%s rot_y=%.1f scale=%s" % [nm, n3.global_position, n3.rotation_degrees.y, n3.scale])
	_notes.append("DECOR kinds=%s children=%d" % [str(kinds), decor.get_child_count()])
	if int(kinds["shed"]) < 1:
		_failed.append("no_shed")
	if int(kinds["path"]) < 1:
		_failed.append("no_path")
	if int(kinds["fence"]) < 1:
		_failed.append("no_fence")
	if int(kinds["rock"]) < 1:
		_failed.append("no_rock")


func _check_zone(map: Node, nname: String, expect_size: Vector3, expect_y: float) -> void:
	var n := map.get_node_or_null(nname) as Node3D
	if n == null:
		_failed.append("%s_missing" % nname)
		return
	var sz := Vector3.ZERO
	var mi := n as MeshInstance3D
	if mi == null:
		mi = _first_mesh(n)
	if mi != null and mi.mesh is BoxMesh:
		sz = (mi.mesh as BoxMesh).size
	_notes.append("%s pos=%s size=%s expect_y=%.3f expect_size=%s" % [nname, n.global_position, sz, expect_y, expect_size])
	if absf(n.global_position.y - expect_y) > 0.02 or absf(n.global_position.x) > POS_EPS or absf(n.global_position.z) > POS_EPS:
		_failed.append("%s_pos_changed:%s" % [nname, n.global_position])
	if sz != Vector3.ZERO:
		if absf(sz.x - expect_size.x) > 0.05 or absf(sz.z - expect_size.z) > 0.05:
			_failed.append("%s_size_changed:%s" % [nname, sz])


func _audit_materials(map: Node) -> void:
	var lines: PackedStringArray = []
	_walk_mat(map, map, lines)
	var missing := 0
	for ln in lines:
		print("MAT ", ln)
		if ln.contains("tex=") and not ln.contains("res://"):
			missing += 1
			_failed.append("missing_tex:%s" % ln)
	_notes.append("MAT_COUNT=%d missing_or_no_res=%d" % [lines.size(), missing])
	var path := _desk.path_join("qa_material_audit.txt")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string("\n".join(lines) + "\n")
		f.close()


func _walk_mat(root_n: Node, n: Node, lines: PackedStringArray) -> void:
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
			rec += "vcol=%s filter=%s albedo=%s tex=%s uv1s=%s" % [str(sm.vertex_color_use_as_albedo), str(sm.texture_filter), str(sm.albedo_color), tex, str(sm.uv1_scale)]
		else:
			rec += "mat=" + str(mat)
		lines.append(rec)
	for c in n.get_children():
		_walk_mat(root_n, c, lines)


func _audit_threats(map: Node) -> void:
	var threats: Array = []
	if map.get_tree() != null:
		threats = map.get_tree().get_nodes_in_group("raid_threats")
	_notes.append("THREATS_GROUP=%d" % threats.size())
	for t in threats:
		if t is Node3D:
			_notes.append("THREAT %s pos=%s" % [t.name, (t as Node3D).global_position])
	# 非主项：有就记，没有只记 note，不进 failed
	if threats.size() == 0:
		_notes.append("THREATS_NONE_VISIBLE_IN_GROUP")


func _first_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n as MeshInstance3D
	for c in n.get_children():
		var found := _first_mesh(c)
		if found:
			return found
	return null


func _find_cam(map: Node) -> Camera3D:
	var cam := map.get_node_or_null("Camera3D") as Camera3D
	if cam:
		return cam
	var stack: Array[Node] = [map]
	while stack.size() > 0:
		var cur: Node = stack.pop_back()
		if cur is Camera3D:
			return cur as Camera3D
		for c in cur.get_children():
			stack.append(c)
	return null


func _near3(a: Vector3, b: Vector3, eps: float) -> bool:
	return a.distance_to(b) <= eps


func _aim(cam: Camera3D, look: Vector3, yaw_deg: float, pitch_deg: float, size: float, dist: float) -> void:
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = size
	cam.near = 0.05
	cam.far = 120.0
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
