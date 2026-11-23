extends SceneTree

const OUT := "res://output/cottage_blender_20261120/renders/"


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
	for i in range(50):
		await process_frame
	var player := farm.get_node("Player") as Node3D
	player.set_physics_process(false)
	player.position = Vector3(30, 0, 30)
	player.hide()
	var cottage := farm.get_node("Cabin") as Node3D
	var cam := farm.get_node("Camera3D") as Camera3D
	cam.set_process(false)
	cam.set_physics_process(false)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 7.2
	cam.global_position = cottage.global_position + Vector3(-6.8, 6.5, 8.5)
	cam.look_at(cottage.global_position + Vector3(0, 2.0, 0.2))
	cam.current = true
	await _shot("04_游戏内_闭门.png")
	cottage.call("set_open", true, false)
	await _shot("05_游戏内_开门.png")
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 75
	cam.global_position = cottage.to_global(Vector3(0.5, 1.85, -0.6))
	cam.look_at(cottage.to_global(Vector3(-0.4, 1.35, 2.5)))
	await _shot("06_游戏内_室内.png")
	cam.global_position = cottage.to_global(Vector3(0.05, 1.95, 0.35))
	cam.look_at(cottage.to_global(Vector3(0.75, 3.85, -0.77)))
	await _shot("09_游戏内_屋顶穿模修正.png")
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 0.9
	cam.global_position = cottage.to_global(Vector3(-2.05, 1.13, 3.25))
	cam.look_at(cottage.to_global(Vector3(-1.43, 0.92, 2.1)))
	await _shot("10_游戏内_花茎修正.png")
	print("COTTAGE_GAME_SCREENSHOTS_COMPLETE")
	quit(0)


func _shot(filename: String) -> void:
	for i in range(16):
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var error := image.save_png(OUT + filename)
	print("SCREENSHOT ", filename, " ", error)
