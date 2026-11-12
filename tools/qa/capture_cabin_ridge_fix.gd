extends Node
## 屋顶翻正验收：只拍木屋，不改场景。GPU 窗口启动，截图落到种田 farm_cabin_ridge_fix。

const SHOT_REL := ["grokbot工作目录", "种田", "xingyu_runtime_shots", "farm_cabin_ridge_fix"]

var _desk: String = ""
var _failed: PackedStringArray = []


func _ready() -> void:
	if get_parent() != get_tree().root or self == get_tree().current_scene:
		var persist := Node.new()
		persist.name = "QaCabinRidgeFixPersist"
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
	print("RIDGE_FIX_DIR=", _desk)

	var sr := get_tree().root.get_node_or_null("SceneRouter")
	if sr != null:
		sr.call("goto", "farm")
	else:
		var err := get_tree().change_scene_to_file("res://scenes/farm/farm.tscn")
		print("change_scene farm err=", err)
	await _wait(90)

	var farm := get_tree().current_scene as Node3D
	if farm == null or not (str(farm.name).contains("Farm") or str(farm.name) == "FarmOpening"):
		push_error("RIDGE FAIL no farm scene name=" + str(farm.name if farm else "null"))
		get_tree().quit(1)
		return
	print("FARM_SCENE=", farm.name)
	await _wait(20)
	if farm.has_method("set_process"):
		farm.set_process(false)

	var cam := farm.get_node_or_null("Camera3D") as Camera3D
	var player := farm.get_node_or_null("Player") as Node3D
	if cam == null:
		push_error("RIDGE FAIL no camera")
		get_tree().quit(1)
		return

	var cabin := farm.get_node_or_null("Cabin") as Node3D
	var door := farm.get_node_or_null("Cabin/farm_socket_cabin_door") as Node3D
	var bed := farm.get_node_or_null("Cabin/farm_socket_cabin_bed") as Node3D
	var glb := farm.get_node_or_null("Cabin/Mesh/glb") as Node3D
	var cpos := cabin.global_position if cabin else Vector3(-4, 0, -6)
	var dpos := door.global_position if door else cpos
	print("POS cabin=", cpos, " cabin_xform=", cabin.transform if cabin else "null")
	print("POS door=", dpos, " door_local=", door.position if door else "null")
	print("POS bed=", bed.position if bed else "null")
	print("POS glb=", glb.position if glb else "null", " glb_rot=", glb.rotation_degrees if glb else "null")

	_audit_cabin(farm)

	if player != null:
		player.global_position = Vector3(dpos.x + 1.8, player.global_position.y, dpos.z + 1.6)

	# 侧面：两面坡 + 屋脊是否在上
	_aim(cam, cpos + Vector3(0, 1.6, 0), 110.0, -16.0, 6.0, 10.0)
	await _shot("01_cabin_side_ridge.png")

	# 正面：门窗烟囱朝向 + 屋脊
	_aim(cam, dpos + Vector3(0, 1.2, 0), 28.0, -18.0, 5.5, 9.0)
	await _shot("02_cabin_front_door_ridge.png")

	# 常规相机 size≈12（构图包含木屋，便于看翻正后的屋脊）
	_aim(cam, Vector3(-1.0, 0.2, -2.0), 45.0, -50.0, 12.0, 16.0)
	await _shot("03_cabin_walk_size12.png")

	# 略俯特写屋脊，便于判断脊在上
	_aim(cam, cpos + Vector3(0, 2.4, 0), 70.0, -28.0, 5.0, 9.0)
	await _shot("04_cabin_roof_ridge_close.png")

	# 另一侧，确认两面坡对称、门没被带偏
	_aim(cam, cpos + Vector3(0, 1.2, 0), -40.0, -16.0, 6.0, 10.0)
	await _shot("05_cabin_other_side.png")

	_write_report()
	if _failed.is_empty():
		print("RIDGE_FIX_CAPTURE_OK")
		get_tree().quit(0)
	else:
		print("RIDGE_FIX_CAPTURE_FAIL ", " | ".join(_failed))
		get_tree().quit(1)


func _audit_cabin(farm: Node) -> void:
	var lines: PackedStringArray = []
	var cabin := farm.get_node_or_null("Cabin")
	if cabin == null:
		lines.append("Cabin MISSING")
	else:
		_walk_mesh(farm, cabin, lines)
	for ln in lines:
		print("MAT ", ln)
	var path := _desk.path_join("material_audit.txt")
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
	var path := _desk.path_join("capture_log.txt")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	if _failed.is_empty():
		f.store_string("CAPTURE=OK\n")
	else:
		f.store_string("CAPTURE=FAIL " + " | ".join(_failed) + "\n")
	f.close()
	print("REPORT ", path)
