extends SceneTree
## Check the installed farm, including real-player sweeps against both sides of each wall.

var failures: Array[String] = []
var passed: Array[String] = []
var farm: Node3D
var cottage: Node3D
var player: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if ok:
		passed.append(message)
		print("PASS ", message)
	else:
		failures.append(message)
		push_error(message)


func _ray(from_local: Vector3, to_local: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(cottage.to_global(from_local), cottage.to_global(to_local))
	query.exclude = [player.get_rid()]
	for body in cottage.get_node("Decorations").find_children("*", "CollisionObject3D", true, false):
		query.exclude.append((body as CollisionObject3D).get_rid())
	return farm.get_world_3d().direct_space_state.intersect_ray(query)


func _run() -> void:
	farm = (load("res://scenes/farm/farm.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(farm)
	current_scene = farm
	cottage = farm.get_node("Cabin") as Node3D
	player = farm.get_node("Player") as CharacterBody3D
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	await physics_frame
	await physics_frame
	_check(cottage.get_node_or_null("farm_col_cabin") == null, "Legacy cabin collision node has been deleted")
	_check(not FileAccess.get_file_as_string("res://scenes/farm/farm.tscn").contains("farm_cabin_collision.res"), "Farm no longer references the old collider resource")
	var visual := cottage.get_node("Mesh/glb")
	_check(visual.scene_file_path.ends_with("cottage_exterior_v2.glb"), "Farm uses the rebuilt V2 model")
	_check(cottage.find_children("V2StructureCollisions", "Node3D", true, false).size() == 1, "Exactly one new structural collision scene is installed")
	var structure := cottage.get_node("V2StructureCollisions")
	_check(structure.scene_file_path.ends_with("cottage_v2_structure_collision.tscn"), "New collision is a saved scene visible in the editor")
	_check(structure.find_children("*", "CollisionShape3D", true, false).size() == 46, "All mesh-fitted walls, foundation, floors, roof and stair shapes are present")
	_check(cottage.find_children("DoorCollision", "AnimatableBody3D", true, false).size() == 1, "Door has one hinge-following collision body")
	var door := cottage.find_child("DoorCollision", true, false) as AnimatableBody3D
	_check(door.get_parent().name == "DoorPivot", "Door collision is attached to the visual hinge")
	for body in farm.find_children("*", "CollisionObject3D", true, false):
		# Isolate structural sweeps from furniture and terrain. Door/bed clearance
		# and furnished-room walking are exercised by their dedicated checks.
		if body != player and (not cottage.is_ancestor_of(body) or cottage.get_node("Decorations").is_ancestor_of(body)):
			player.add_collision_exception_with(body as CollisionObject3D)
	cottage.call("set_open", true, false)
	await physics_frame
	var walls := [
		["left", Vector3(-3, 0.45, 0), Vector3(-1, 0.45, 0)],
		["right", Vector3(3, 0.45, 0), Vector3(1, 0.45, 0)],
		["back", Vector3(0, 0.45, -2.6), Vector3(0, 0.45, -0.6)],
		["front", Vector3(1.3, 0.45, 2.5), Vector3(1.3, 0.45, 0.5)],
	]
	for wall in walls:
		for reverse in [false, true]:
			var start: Vector3 = wall[2] if reverse else wall[1]
			var end: Vector3 = wall[1] if reverse else wall[2]
			player.global_position = cottage.to_global(start)
			player.velocity = Vector3.ZERO
			var hit := player.move_and_collide(cottage.global_basis * (end - start))
			_check(hit != null and structure.is_ancestor_of(hit.get_collider()), "Actual player blocked by %s wall from %s" % [wall[0], "inside" if reverse else "outside"])
	player.global_position = cottage.to_global(Vector3(8, 1, 8))
	for point in [Vector2(0, 0), Vector2(1.4, -1), Vector2(-1.4, 0.8)]:
		var hit := _ray(Vector3(point.x, 1, point.y), Vector3(point.x, 0, point.y))
		_check(not hit.is_empty() and absf(cottage.to_local(hit.position).y - 0.4) < 0.025, "Interior floor supports the player at %s" % point)
	for x in [-1.0, 1.0]:
		var hit := _ray(Vector3(x, 5, 0), Vector3(x, 2.95, 0))
		_check(not hit.is_empty() and hit.collider.name == "RoofSlopes", "Roof slope has a separate simple collision at x=%s" % x)
	var entry_from := Vector3(-0.4, 1.2, 2.4)
	var entry_to := Vector3(-0.4, 1.2, 0.2)
	_check(_ray(entry_from, entry_to).is_empty(), "Open door leaves the entire entrance clear")
	cottage.call("set_open", false, false)
	await physics_frame
	await physics_frame
	var closed_hit := _ray(entry_from, entry_to)
	_check(not closed_hit.is_empty() and closed_hit.collider == door, "Closed door collision returns to the visible door")
	var report := {"passed": passed, "failed": failures}
	FileAccess.open("res://output/cottage_rebuild_v2_20261120/reports/collision_install_validation.json", FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print("V2_COLLISION_INSTALL_VALIDATION ", JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
