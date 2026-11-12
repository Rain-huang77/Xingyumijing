extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	change_scene_to_file("res://scenes/boot/boot.tscn")
	for i in range(45):
		await process_frame
	var btn := current_scene.find_child("StartButton", true, false) as Button
	btn.pressed.emit()
	for i in range(90):
		await process_frame
	var player := current_scene.get_node("Player") as CharacterBody3D
	var before := player.global_position
	# hold move_right via Input action parse
	Input.action_press("move_right")
	for i in range(60):
		await physics_frame
	Input.action_release("move_right")
	for i in range(10):
		await physics_frame
	var after := player.global_position
	print("MOVE before=", before, " after=", after, " dx=", after.x - before.x, " dz=", after.z - before.z)
	var desk := OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP).path_join("grokbot工作目录").path_join("种田").path_join("debug_boot_farm")
	var img := root.get_viewport().get_texture().get_image()
	if img:
		img.save_png(desk.path_join("verify_wasd_move.png"))
	if absf(after.x - before.x) + absf(after.z - before.z) > 0.5:
		print("WASD_OK")
		quit(0)
	else:
		print("WASD_FAIL")
		quit(12)