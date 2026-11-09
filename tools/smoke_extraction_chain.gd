extends SceneTree
## 一次性：boot→farm→dungeon→extraction 关键路径冒烟（2026-11-09）

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	var err := change_scene_to_file("res://scenes/boot/boot.tscn")
	print("SMOKE boot err=", err)
	for i in range(40):
		await process_frame
	var router := root.get_node_or_null("SceneRouter")
	if router == null:
		push_error("SMOKE FAIL no SceneRouter")
		quit(1)
		return
	router.goto("farm")
	for i in range(90):
		await process_frame
	print("SMOKE farm scene=", current_scene.name if current_scene else "null")
	router.goto("dungeon")
	for i in range(60):
		await process_frame
	print("SMOKE dungeon scene=", current_scene.name if current_scene else "null")
	# 模拟入口 E：直接进 extraction（与 dungeon_gate 一致）
	router.goto("extraction")
	for i in range(90):
		await process_frame
	print("SMOKE extraction scene=", current_scene.name if current_scene else "null")
	var map := current_scene
	if map == null:
		push_error("SMOKE FAIL no extraction scene")
		quit(1)
		return
	if map.has_method("debug_open_container"):
		map.call("debug_open_container")
		for i in range(20):
			await process_frame
		print("SMOKE opened container")
	if map.has_method("debug_settle"):
		map.call("debug_settle", "extract")
		for i in range(20):
			await process_frame
		print("SMOKE settled")
	# 截一张链路末帧
	var desk := OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP).path_join("grokbot工作目录").path_join("种田").path_join("xingyu_runtime_shots").path_join("extraction_greybox")
	DirAccess.make_dir_recursive_absolute(desk)
	var img: Image = root.get_viewport().get_texture().get_image()
	if img:
		img.save_png(desk.path_join("extraction_smoke_chain_1109.png"))
		print("SMOKE shot ok")
	print("SMOKE_CHAIN_OK")
	quit(0)