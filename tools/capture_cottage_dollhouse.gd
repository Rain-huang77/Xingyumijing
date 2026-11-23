extends SceneTree

const OUT := "res://output/cottage_rebuild_v2_20261120/renders/dollhouse/"
var farm: Node3D
var cottage: Node3D
var player: Node3D
var camera: Camera3D
var cutaway: Node


func _initialize() -> void:
	_run.call_deferred()


func _shot(name: String) -> void:
	for frame in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png(OUT + name + ".png")
	print("DOLLHOUSE_SHOT ", name, " ", result)


func _view(offset: Vector3) -> void:
	camera.global_position = cottage.to_global(offset)
	camera.look_at(cottage.to_global(Vector3(0, 1.15, 0)))
	camera.current = true


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	DisplayServer.window_set_size(Vector2i(1280, 960))
	root.get_node("GameClock").set("minute", 660.0)
	root.get_node("GameClock").set("paused", true)
	farm = (load("res://scenes/farm/farm.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(farm)
	current_scene = farm
	for frame in 25:
		await process_frame
	cottage = farm.get_node("Cabin") as Node3D
	player = farm.get_node("Player") as Node3D
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	player.global_position = cottage.to_global(Vector3(0, 0.42, 0.20))
	player.rotation.y = PI * 0.25
	cottage.call("set_open", true, false)
	var old_camera := farm.get_node("Camera3D")
	old_camera.set_process(false)
	old_camera.set("depth_of_field_enabled", false)
	camera = Camera3D.new()
	farm.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 6.0
	camera.cull_mask = 5
	cutaway = cottage.get_node("DollhouseView")
	cutaway.set_process(false)
	_view(Vector3(6, 7, 8))
	cutaway.call("_process", 0.0)
	await _shot("01_before_fade")
	cutaway.call("_process", 0.275)
	await _shot("02_mid_fade")
	cutaway.call("_process", 0.275)
	await _shot("03_front_right")
	_view(Vector3(-6, 7, 8))
	cutaway.call("_process", 0.55)
	await _shot("04_front_left")
	# Isolate the building for the rear inspection; neighbouring foliage otherwise
	# fills the test camera and prevents visual verification of the far-side walls.
	for tree in get_nodes_in_group("farm_tree"):
		(tree as Node3D).hide()
	_view(Vector3(-6, 7, -8))
	cutaway.call("_process", 0.55)
	await _shot("05_back_left")
	_view(Vector3(6, 7, -8))
	cutaway.call("_process", 0.55)
	await _shot("06_back_right")
	player.set("is_fp", true)
	cutaway.call("_process", 0.55)
	player.hide()
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 85
	camera.global_position = cottage.to_global(Vector3(-0.4, 1.95, 1.15))
	camera.look_at(cottage.to_global(Vector3(1.05, 1.0, -0.05)))
	await _shot("07_first_person_bed")
	player.show()
	player.set("is_fp", false)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_view(Vector3(6, 7, 8))
	for frame in 25:
		cutaway.call("_process", 0.55 / 24.0 if frame > 0 else 0.0)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUT + "fade_%02d.png" % frame)
	print("DOLLHOUSE_CAPTURE_COMPLETE")
	quit()
