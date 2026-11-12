extends SceneTree
## Reproduce: boot title -> click Start -> farm

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	var err := change_scene_to_file("res://scenes/boot/boot.tscn")
	print("QA boot load err=", err)
	for i in range(45):
		await process_frame
	var boot := current_scene
	print("QA boot scene=", boot.name if boot else "null")
	if boot == null:
		quit(1)
		return
	var btn := boot.find_child("StartButton", true, false) as Button
	print("QA StartButton=", btn)
	if btn == null:
		quit(2)
		return
	print("QA emitting pressed")
	btn.pressed.emit()
	for i in range(180):
		await process_frame
		if i % 30 == 0:
			print("QA frame ", i, " scene=", current_scene.name if current_scene else "null")
	print("QA final scene=", current_scene.name if current_scene else "null")
	var desk := OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP).path_join("grokbot工作目录").path_join("种田").path_join("xingyu_runtime_shots")
	DirAccess.make_dir_recursive_absolute(desk)
	var img := root.get_viewport().get_texture().get_image()
	if img:
		img.save_png(desk.path_join("qa_after_start_click.png"))
		print("QA shot saved")
	if current_scene != null and str(current_scene.name).to_lower().contains("farm"):
		print("QA_START_OK")
		quit(0)
	else:
		print("QA_START_FAIL scene=", current_scene)
		quit(3)
