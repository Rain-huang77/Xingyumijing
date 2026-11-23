extends SceneTree
## Verify the replacement cabin without invoking sleep or writing a save.
## Add -- --capture with a renderer to save in-game inspection images.

const MODEL := "res://assets/art/hd2d/farm/mesh/farm_mesh_cabin_tripo.glb"
const COLLISION := "res://assets/art/hd2d/farm/mesh/farm_cabin_collision.res"
const OUTPUT_DIR := "res://.godot/qa/farm_cabin"

var _failures: PackedStringArray = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures.append(message)
		push_error(message)


func _nodes(node: Node, type_name: String) -> Array[Node]:
	var matches: Array[Node] = []
	if node.is_class(type_name):
		matches.append(node)
	for child in node.get_children():
		matches.append_array(_nodes(child, type_name))
	return matches


func _physics_frames(count: int) -> void:
	for frame in range(count):
		await physics_frame
	await process_frame


func _capture(label: String) -> void:
	if not "--capture" in OS.get_cmdline_user_args():
		return
	for frame in range(6):
		await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(OUTPUT_DIR)
	var error := root.get_texture().get_image().save_png(OUTPUT_DIR.path_join(label + ".png"))
	_check(error == OK, "Could not save cabin screenshot " + label)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	root.get_node("GameClock").set("paused", true)
	root.get_node("GameClock").set("minute", 540.0)
	_check(ResourceLoader.exists(MODEL) and ResourceLoader.exists(COLLISION), "Cabin model and collision must be imported first")
	if not _failures.is_empty():
		quit(1)
		return
	var error := change_scene_to_file("res://scenes/farm/farm.tscn")
	_check(error == OK, "Farm must load with the replacement cabin")
	await process_frame
	await process_frame
	var farm := current_scene as Node3D
	var cabin := farm.get_node("Cabin") as Node3D
	var model := cabin.get_node("Mesh/glb") as Node3D
	var player := farm.get_node("Player") as CharacterBody3D
	var door := cabin.get_node("farm_socket_cabin_door") as Marker3D
	player.set_process_unhandled_input(false)
	_check(model.scene_file_path == MODEL, "Farm must instantiate the new cabin model")
	var island_layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/art/hd2d/farm/mesh/farm_mesh_island_f757/farm_island_layout.json"))
	_check(is_equal_approx(cabin.position.y, float(island_layout.cabin_y)) and cabin.position.x > 5.0 and cabin.position.z < -10.0, "Cabin must sit at the current island layout location")
	var meshes := _nodes(model, "MeshInstance3D")
	_check(not meshes.is_empty(), "Cabin must contain visible geometry")
	var bounds := AABB()
	var first := true
	for node in meshes:
		var mesh := node as MeshInstance3D
		var relative := cabin.global_transform.affine_inverse() * mesh.global_transform
		var mesh_bounds: AABB = relative * mesh.get_aabb()
		bounds = mesh_bounds if first else bounds.merge(mesh_bounds)
		first = false
		for surface in range(mesh.mesh.get_surface_count()):
			var material := mesh.get_active_material(surface) as BaseMaterial3D
			_check(material != null and material.albedo_texture != null, "Cabin must retain its color texture")
			_check(material != null and material.normal_enabled and material.normal_texture != null, "Cabin must retain its normal map")
	_check(bounds.size.x > 4.0 and bounds.size.x < 5.5 and bounds.size.y > 3.5 and bounds.size.y < 5.0, "Cabin scale must suit the player and existing footprint")
	_check(absf(bounds.position.y) < 0.02, "Cabin foundation must sit at ground level")
	var cabin_body := cabin.get_node_or_null("farm_col_cabin") as StaticBody3D
	var shape_node := cabin.get_node_or_null("farm_col_cabin/CollisionShape3D") as CollisionShape3D
	_check(cabin_body != null and shape_node != null, "Cabin must have the new external static collision body")
	if shape_node != null:
		var concave := shape_node.shape as ConcavePolygonShape3D
		_check(concave != null and not shape_node.disabled, "Cabin collision must use the new static mesh")
		if concave != null:
			_check(concave.resource_path == COLLISION and concave.get_faces().size() > 300, "Cabin must use the generated collision resource")
			var collision_bounds := AABB()
			var collision_first := true
			var relative := cabin.global_transform.affine_inverse() * shape_node.global_transform
			for point in concave.get_faces():
				var local_point := relative * point
				collision_bounds = AABB(local_point, Vector3.ZERO) if collision_first else collision_bounds.expand(local_point)
				collision_first = false
			_check(collision_bounds.position.distance_to(bounds.position) < 0.03 and collision_bounds.size.distance_to(bounds.size) < 0.03, "Static collision must align with the new cabin geometry")
	print("CABIN_BOUNDS ", bounds, " door=", door.position)
	if not _failures.is_empty():
		quit(1)
		return
	# Begin outside the porch and let gravity ground the player before moving.
	player.global_position = cabin.to_global(Vector3(0, 0.4, 3.5))
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	player.get_node("Head").rotation = Vector3.ZERO
	await _physics_frames(40)
	_check(player.is_on_floor(), "Door approach must start with the player on the ground")
	var approach_start := player.global_position
	farm.call("_toggle_view")
	Input.action_press("move_up")
	var touched_cabin := false
	var previous_position := player.global_position
	var late_motion := 0.0
	for frame in range(150):
		await _physics_frames(1)
		for index in range(player.get_slide_collision_count()):
			var collider := player.get_slide_collision(index).get_collider()
			if collider == bodies[0]:
				touched_cabin = true
		if frame >= 120:
			var step := player.global_position - previous_position
			late_motion += Vector2(step.x, step.z).length()
		previous_position = player.global_position
	Input.action_release("move_up")
	await _physics_frames(8)
	var stopped := cabin.to_local(player.global_position)
	_check(touched_cabin, "Walking toward the front door must contact the new cabin collision")
	_check(player.global_position.distance_to(approach_start) > 0.2, "Approach test must move the actual player")
	_check(late_motion < 0.15, "Cabin must stop forward motion instead of allowing penetration")
	_check(absf(stopped.x) < 0.3 and stopped.z > 0.8 and stopped.z < 3.1, "Player must stop at the visible porch/front, not pass through the house")
	_check(farm.call("_near", door, 1.5), "Door must remain reachable from the collision-limited approach position")
	print("CABIN_APPROACH start=", cabin.to_local(approach_start), " stopped=", stopped, " late_motion=", late_motion, " door_reachable=", farm.call("_near", door, 1.5))
	await _capture("first_person_door")
	farm.call("_toggle_view")
	await _capture("farm_overhead")
	if "--capture" in OS.get_cmdline_user_args():
		var closeup := Camera3D.new()
		farm.add_child(closeup)
		closeup.cull_mask = 5
		closeup.fov = 50.0
		closeup.global_position = cabin.to_global(Vector3(6.5, 4.5, 8.0))
		closeup.look_at(cabin.to_global(Vector3(0, 1.9, 0)))
		closeup.make_current()
		await _capture("cabin_closeup")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("FARM_CABIN_OK" if _failures.is_empty() else "FARM_CABIN_FAILED: " + str(_failures.size()))
	quit(0 if _failures.is_empty() else 1)
