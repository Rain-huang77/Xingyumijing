extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	var err := change_scene_to_file("res://scenes/boot/boot.tscn")
	print("VERIFY boot load err=", err)
	for i in range(60):
		await process_frame
	var boot := current_scene
	var btn := boot.find_child("StartButton", true, false) as Button
	var conns := btn.get_signal_connection_list("pressed")
	print("VERIFY connections=", conns.size())
	for c in conns:
		print("VERIFY conn callable=", c["callable"])
	btn.pressed.emit()
	for i in range(120):
		await process_frame
	var scene := current_scene
	print("VERIFY final=", scene.name if scene else "null")
	var cam := scene.get_node_or_null("Camera3D") as Camera3D
	var player := scene.get_node_or_null("Player") as CharacterBody3D
	print("VERIFY cam current=", cam.current if cam else false, " pos=", cam.global_position if cam else Vector3.ZERO)
	print("VERIFY player pos=", player.global_position if player else Vector3.ZERO)
	var before := player.global_position
	for i in range(45):
		player.velocity = Vector3(4, player.velocity.y, 0)
		await physics_frame
	print("VERIFY moved dx=", player.global_position.x - before.x)
	var desk := OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP).path_join("grokbot工作目录").path_join("种田").path_join("debug_boot_farm")
	DirAccess.make_dir_recursive_absolute(desk)
	var img := root.get_viewport().get_texture().get_image()
	if img:
		img.save_png(desk.path_join("verify_after_start_farm.png"))
		print("VERIFY shot ok")
	print("VERIFY_OK")
	quit(0)