extends SceneTree
## Exercise the actual player capsule against every farm prop, including scaled trees.

var failures: PackedStringArray = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)


func _frames(count: int = 3) -> void:
	for index in count:
		await physics_frame
	await process_frame


func _ray(farm: Node3D, prop: Node3D, from: Vector3, to: Vector3, bodies: Array[CollisionObject3D]) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(prop.to_global(from), prop.to_global(to))
	var excluded: Array[RID] = []
	for body in bodies:
		if body != prop.get_node("CollisionBody"):
			excluded.append(body.get_rid())
	query.exclude = excluded
	return farm.get_world_3d().direct_space_state.intersect_ray(query)


func _run() -> void:
	root.get_node("GameClock").set("paused", true)
	_check(change_scene_to_file("res://scenes/farm/farm.tscn") == OK, "Farm loads")
	await process_frame
	await _frames(30)
	var farm := current_scene as Node3D
	var player := farm.get_node("Player") as CharacterBody3D
	_check(player.is_on_floor(), "Player spawn stays on the island")
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	var bodies: Array[CollisionObject3D] = []
	for body in farm.find_children("*", "CollisionObject3D", true, false):
		bodies.append(body as CollisionObject3D)
	var trees := get_nodes_in_group("farm_tree")
	var fences := get_nodes_in_group("farm_fence")
	_check(trees.size() == 13, "All 13 trees have reusable collision")
	_check(fences.size() == 30, "All 30 fence segments have reusable collision")
	var sweeps := 0
	for prop in trees + fences:
		var is_tree: bool = prop.is_in_group("farm_tree")
		var target := prop.get_node("CollisionBody") as StaticBody3D
		_check(target.collision_layer == 1 and target.collision_mask == 1, "Player collision layer: " + str(prop.get_path()))
		_check(target.top_level and target.global_basis.is_equal_approx(Basis.IDENTITY), "Physics body has unit world scale")
		_check(target.get_child_count() > 1 if not is_tree else target.get_child_count() == 1, "Fence hulls / exact tree surface preserve gaps")
		var parts: Array = prop.get("collision_parts")
		for index in parts.size():
			var baked := (target.get_child(index) as CollisionShape3D).shape
			_check(baked != parts[index], "Baked hull is private to this instance")
			var source_points: PackedVector3Array = parts[index].get_faces() if is_tree else parts[index].points
			var baked_points: PackedVector3Array = baked.get_faces() if is_tree else baked.points
			_check(baked.backface_collision if is_tree else is_equal_approx(baked.margin, 0.005), "Double sided trunks / small fence collision margin")
			for point in source_points.size():
				_check(baked_points[point].distance_to(prop.global_basis * source_points[point]) < 0.0001, "Hull matches full prop basis")
		var hit := _ray(farm, prop, Vector3(-0.6, 0.15, 0), Vector3(0.6, 0.15, 0), bodies) if is_tree else _ray(farm, prop, Vector3(0, 0.45, -0.5), Vector3(0, 0.45, 0.5), bodies)
		_check(not hit.is_empty() and hit.collider == target, "Solid trunk/rail blocks ray: " + str(prop.get_path()))
		if is_tree:
			_check(_ray(farm, prop, Vector3(-0.8, 1.0, 0), Vector3(0.8, 1.0, 0), bodies).is_empty(), "Foliage does not create an invisible wall")
		# Isolate one body without changing any production collision masks.
		for other in bodies:
			if other != player and other != target:
				player.add_collision_exception_with(other)
		var normal: Vector3 = (prop.global_basis.x if is_tree else prop.global_basis.z).normalized()
		var foot: Vector3 = prop.to_global(Vector3(0, 0.025, 0))
		for side in [-1.0, 1.0]:
			player.global_position = foot + normal * side * 4.0
			player.velocity = Vector3.ZERO
			var collision := player.move_and_collide(-normal * side * 8.0)
			_check(collision != null and collision.get_collider() == target, "Actual player stops from both sides: " + str(prop.get_path()))
			_check((player.global_position - foot).dot(normal) * side > 0.0, "Player does not cross the prop")
			sweeps += 1
		for other in bodies:
			if other != player and other != target:
				player.remove_collision_exception_with(other)
	# Test the manually placed opening in the front fence using the real capsule.
	for other in bodies:
		if other != player and not other.get_parent().is_in_group("farm_fence"):
			player.add_collision_exception_with(other)
	player.global_position = Vector3(5.25, 0.0, -6.8)
	_check(player.move_and_collide(Vector3(0, 0, -2.6)) == null, "Front fence gate stays open for the player")
	for other in bodies:
		if other != player:
			player.remove_collision_exception_with(other)
	# An editor move/rotate/nonuniform scale must update the same physics nodes.
	var tree := trees[0] as Node3D
	var original := tree.transform
	var body_id := tree.get_node("CollisionBody").get_instance_id()
	tree.position += Vector3(1, 0, 0.5)
	tree.scale *= Vector3(1.2, 0.9, 0.7)
	tree.rotate_y(0.35)
	await _frames()
	var body := tree.get_node("CollisionBody") as StaticBody3D
	_check(body.get_instance_id() == body_id, "Transform edits reuse the collision body")
	_check(body.global_position.is_equal_approx(tree.global_position) and body.global_basis.is_equal_approx(Basis.IDENTITY), "Moved/scaled prop collision follows at unit scale")
	_check(not _ray(farm, tree, Vector3(-0.6, 0.15, 0), Vector3(0.6, 0.15, 0), bodies).is_empty(), "Transformed tree still blocks at its trunk")
	tree.transform = original
	await _frames()
	print("PROP_COLLISION_COUNTS trees=", trees.size(), " fences=", fences.size(), " actual_player_sweeps=", sweeps)
	print("FARM_PROP_COLLISIONS_OK" if failures.is_empty() else "FARM_PROP_COLLISIONS_FAILED: " + str(failures.size()))
	quit(0 if failures.is_empty() else 1)
