extends SceneTree

var failures: Array[String] = []
var checks: Array[String] = []
var world: Node3D
var cottage: Node3D
var player: CharacterBody3D


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if condition:
		checks.append(message)
		print("PASS ", message)
	else:
		failures.append(message)
		push_error("FAIL " + message)


func _run() -> void:
	world = Node3D.new()
	root.add_child(world)
	current_scene = world
	var packed := load("res://scenes/farm/modular_cottage.tscn") as PackedScene
	_check(packed != null, "Reusable cottage scene loads")
	if packed == null:
		quit(1)
		return
	cottage = packed.instantiate() as Node3D
	world.add_child(cottage)
	if not cottage.has_method("set_open"):
		push_error("Cottage controller failed to compile")
		quit(1)
		return
	var floor_body := StaticBody3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(20, 0.3, 20)
	var floor_collision := CollisionShape3D.new()
	floor_collision.shape = floor_shape
	floor_body.add_child(floor_collision)
	floor_body.position.y = -0.15
	world.add_child(floor_body)
	player = CharacterBody3D.new()
	player.name = "Player"
	player.set_meta("is_fp", false)
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.6
	var player_collision := CollisionShape3D.new()
	player_collision.shape = capsule
	player_collision.position.y = 0.8
	player.add_child(player_collision)
	player.position = Vector3(-0.4, 0.04, 3.55)
	player.floor_snap_length = 0.25
	world.add_child(player)
	await physics_frame
	await physics_frame
	_check(cottage.get_node_or_null("Decorations") != null, "Interior has an independent decoration root")
	_check(cottage.find_child("DoorPivot", true, false) != null, "Door has an independent hinge node")
	var ray := PhysicsRayQueryParameters3D.create(Vector3(-0.4, 1.2, 2.6), Vector3(-0.4, 1.2, 0.2))
	ray.exclude = [player.get_rid()]
	var hit := world.get_world_3d().direct_space_state.intersect_ray(ray)
	_check(not hit.is_empty() and str(hit.collider.name) == "DoorCollision", "Closed door blocks the doorway")
	for i in range(120):
		await physics_frame
		player.velocity = Vector3(0, player.velocity.y - 16.0 / 60.0, -1.8)
		player.move_and_slide()
	var closed_position := player.position
	_check(closed_position.z > 1.8, "Player capsule cannot walk through the closed door")
	cottage.call("set_open", true, false)
	await physics_frame
	await physics_frame
	hit = world.get_world_3d().direct_space_state.intersect_ray(ray)
	_check(hit.is_empty(), "Open door leaves a clear entrance ray")
	player.position = Vector3(-0.4, 0.04, 3.55)
	player.velocity = Vector3.ZERO
	for i in range(130):
		await physics_frame
		player.velocity = Vector3(0, player.velocity.y - 16.0 / 60.0, -1.8)
		player.move_and_slide()
	var open_position := player.position
	_check(open_position.z < 1.3 and open_position.y > 0.34, "Player capsule walks up the steps and through the open door")
	_check(cottage.call("contains_point", player.global_position), "Player reaches the actual interior room")
	var saved: Dictionary = cottage.call("get_save_data")
	cottage.call("apply_save_data", {"door_open": false})
	_check(not cottage.get("is_open") and bool(saved.get("door_open")), "Door open state serializes and restores")
	var report := {"passed": checks, "failed": failures, "closed_player_position": var_to_str(closed_position), "open_player_position": var_to_str(open_position)}
	var output := FileAccess.open("res://output/cottage_blender_20261120/reports/godot_physics_validation.json", FileAccess.WRITE)
	if output != null:
		output.store_string(JSON.stringify(report, "\t"))
	print("COTTAGE_PHYSICS_COMPLETE ", JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
