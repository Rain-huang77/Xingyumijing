extends SceneTree
## 搜打撤灰盒分镜：总览 / 撤离钉 / 开箱遮罩 / 鉴定转圈 / 揭示品质 / 成功结算
## Godot -s res://tools/capture_extraction_greybox.gd   （WorkingDirectory = 工程根）

const OUT_REL := "res://docs/build/qa/extraction_greybox/"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	var packed: PackedScene = load("res://scenes/extraction/entry_map.tscn") as PackedScene
	if packed == null:
		push_error("entry_map.tscn missing")
		quit(1)
		return
	var map: Node3D = packed.instantiate() as Node3D
	root.add_child(map)
	for i in range(90):
		await process_frame
	var abs_out := ProjectSettings.globalize_path(OUT_REL)
	DirAccess.make_dir_recursive_absolute(abs_out)
	var desk := OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP).path_join("grokbot工作目录").path_join("种田").path_join("xingyu_runtime_shots").path_join("extraction_greybox")
	DirAccess.make_dir_recursive_absolute(desk)
	print("CAPTURE_DESK=", desk)

	if map.has_method("debug_overview_cam"):
		map.call("debug_overview_cam")
	await _shot(abs_out, desk, "extraction_overview.png")

	if map.has_method("debug_look_extract"):
		map.call("debug_look_extract")
	await _shot(abs_out, desk, "extraction_evac_pin.png")

	if map.has_method("debug_look_crate"):
		map.call("debug_look_crate")
	await _shot(abs_out, desk, "extraction_crate.png")

	if map.has_method("debug_open_container"):
		map.call("debug_open_container")
	for i in range(20):
		await process_frame
	await _shot(abs_out, desk, "extraction_container_masked.png")

	var idx: int = -1
	var rs := root.get_node_or_null("RaidSession")
	if rs != null and rs.has_method("first_unidentified_index"):
		idx = int(rs.call("first_unidentified_index"))
	if map.has_method("debug_identify"):
		map.call("debug_identify", idx)
	for i in range(12):
		await process_frame
	await _shot(abs_out, desk, "extraction_identify_spin.png")

	if map.has_method("debug_reveal_all"):
		map.call("debug_reveal_all")
	for i in range(16):
		await process_frame
	await _shot(abs_out, desk, "extraction_container_revealed.png")

	if map.has_method("debug_settle"):
		map.call("debug_settle", "extract")
	for i in range(20):
		await process_frame
	await _shot(abs_out, desk, "extraction_settle_success.png")

	print("CAPTURE_EXTRACTION_OK")
	quit(0)


func _shot(abs_out: String, desk: String, fname: String) -> void:
	await process_frame
	await process_frame
	await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("no image for " + fname)
		return
	var a: String = abs_out.path_join(fname)
	var b: String = desk.path_join(fname)
	img.save_png(a)
	img.save_png(b)
	print("SAVED ", fname)