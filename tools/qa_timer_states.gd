extends SceneTree
## Capture timer bar at normal (~45%) and warn (≤20%)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	var packed: PackedScene = load("res://scenes/extraction/entry_map.tscn") as PackedScene
	var map: Node3D = packed.instantiate() as Node3D
	root.add_child(map)
	for i in range(60):
		await process_frame
	var rs: Node = root.get_node_or_null("RaidSession")
	if rs == null:
		push_error("no RaidSession")
		quit(1)
		return
	var desk := OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP).path_join("grokbot工作目录").path_join("种田").path_join("xingyu_runtime_shots").path_join("extraction_ui_polish")
	DirAccess.make_dir_recursive_absolute(desk)

	rs.call("set_remaining", 900.0 * 0.45)
	for i in range(25):
		await process_frame
	await _shot(desk, "timer_idle_fill_45.png")

	rs.call("set_remaining", 900.0 * 0.15)
	for i in range(25):
		await process_frame
	await _shot(desk, "timer_warn_fill_15.png")

	print("TIMER_STATES_OK")
	quit(0)

func _shot(desk: String, fname: String) -> void:
	for j in range(3):
		await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	if img:
		img.save_png(desk.path_join(fname))
		print("SAVED ", fname)
