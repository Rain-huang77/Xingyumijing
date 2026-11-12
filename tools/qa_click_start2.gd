extends SceneTree
## Dig into StartButton signal wiring

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	var err := change_scene_to_file("res://scenes/boot/boot.tscn")
	print("load err=", err)
	for i in range(45):
		await process_frame
	var boot := current_scene
	var btn := boot.find_child("StartButton", true, false) as Button
	print("btn=", btn)
	print("connections=", btn.get_signal_connection_list("pressed"))
	# try connect if missing
	if btn.get_signal_connection_list("pressed").is_empty():
		print("NO CONNECTIONS — reconnecting")
		btn.pressed.connect(boot._on_start_pressed)
	print("connections2=", btn.get_signal_connection_list("pressed"))
	btn.pressed.emit()
	for i in range(20):
		await process_frame
	print("after emit scene=", current_scene.name if current_scene else "null")
	# direct call
	if current_scene == boot and boot.has_method("_on_start_pressed"):
		print("direct call _on_start_pressed")
		boot.call("_on_start_pressed")
	for i in range(120):
		await process_frame
		if i % 40 == 0:
			print("frame ", i, " ", current_scene.name if current_scene else "null")
	print("FINAL=", current_scene.name if current_scene else "null")
	var desk := OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP).path_join("grokbot工作目录").path_join("种田").path_join("xingyu_runtime_shots")
	DirAccess.make_dir_recursive_absolute(desk)
	var img := root.get_viewport().get_texture().get_image()
	if img:
		img.save_png(desk.path_join("qa_after_start_direct.png"))
	print("DONE")
	quit(0)
