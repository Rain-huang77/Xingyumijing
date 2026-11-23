extends SceneTree

const OUT := "res://output/cottage_interior_20261120/renders/"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 960))
	var clock := root.get_node_or_null("GameClock")
	if clock != null:
		clock.set("minute", 12.0 * 60.0)
	var farm := (load("res://scenes/farm/farm.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(farm)
	current_scene = farm
	for i in range(40):
		await process_frame
	var cottage := farm.get_node("Cabin") as Node3D
	var player := farm.get_node("Player") as Node3D
	player.set_physics_process(false)
	player.global_position = cottage.to_global(Vector3(-0.4, 0.42, 0))
	player.hide()
	var farm_camera := farm.get_node("Camera3D") as Camera3D
	farm_camera.set_process(false)
	farm_camera.set_physics_process(false)
	var camera := Camera3D.new()
	farm.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 4.4
	camera.global_position = cottage.to_global(Vector3(0, 8, 0))
	camera.look_at(cottage.to_global(Vector3(0, 0.4, 0)), Vector3.FORWARD)
	camera.current = true
	await _shot("04_游戏内_装修俯视.png")
	player.set("is_fp", true)
	player.set_process_unhandled_input(false)
	farm.get_node("FarmEnvironment").call("set_first_person", true)
	player.hide()
	camera.current = true
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 83
	camera.global_position = cottage.to_global(Vector3(0.9, 1.85, 1.1))
	camera.look_at(cottage.to_global(Vector3(-1.20, 1.08, -0.10)))
	await _shot("05_游戏内_床与室内.png")
	print("INTERIOR_GAME_CAPTURE_COMPLETE")
	quit(0)


func _shot(filename: String) -> void:
	for i in range(18):
		await process_frame
	await RenderingServer.frame_post_draw
	var current_camera := root.get_camera_3d()
	print("CAPTURE_CAMERA ", current_camera.get_path(), " ", current_camera.global_transform)
	var error := root.get_texture().get_image().save_png(OUT + filename)
	print("INTERIOR_GAME_SHOT ", filename, " ", error)
