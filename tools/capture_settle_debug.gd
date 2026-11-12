extends SceneTree
## QA: death + timeout settle shots

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	var packed: PackedScene = load("res://scenes/extraction/entry_map.tscn") as PackedScene
	if packed == null:
		push_error("entry_map missing")
		quit(1)
		return
	var desk := OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP).path_join("grokbot工作目录").path_join("种田").path_join("xingyu_runtime_shots").path_join("extraction_greybox")
	DirAccess.make_dir_recursive_absolute(desk)
	var abs_out := ProjectSettings.globalize_path("res://docs/build/qa/extraction_greybox/")
	DirAccess.make_dir_recursive_absolute(abs_out)

	var map: Node3D = packed.instantiate() as Node3D
	root.add_child(map)
	for i in range(60):
		await process_frame
	if map.has_method("debug_settle"):
		map.call("debug_settle", "death")
	for i in range(25):
		await process_frame
	await _shot(abs_out, desk, "extraction_settle_death.png")
	map.queue_free()
	for i in range(10):
		await process_frame

	map = packed.instantiate() as Node3D
	root.add_child(map)
	for i in range(60):
		await process_frame
	if map.has_method("debug_settle"):
		map.call("debug_settle", "timeout")
	for i in range(25):
		await process_frame
	await _shot(abs_out, desk, "extraction_settle_timeout.png")
	print("CAPTURE_SETTLE_DEBUG_OK")
	quit(0)

func _shot(abs_out: String, desk: String, fname: String) -> void:
	for j in range(3):
		await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("no image " + fname)
		return
	img.save_png(abs_out.path_join(fname))
	img.save_png(desk.path_join(fname))
	print("SAVED ", fname)
