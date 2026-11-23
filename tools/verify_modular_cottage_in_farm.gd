extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/farm/farm.tscn") as PackedScene
	if packed == null:
		push_error("Current farm failed to load")
		quit(1)
		return
	var farm := packed.instantiate() as Node3D
	root.add_child(farm)
	current_scene = farm
	await physics_frame
	await physics_frame
	var cabin := farm.get_node("Cabin") as Node3D
	var player := farm.get_node("Player") as CharacterBody3D
	if not cabin.has_method("set_open"):
		push_error("Farm cottage controller is missing")
		quit(1)
		return
	player.set_physics_process(false)
	var exclude: Array[RID] = [player.get_rid()]
	for node in cabin.find_children("*", "CollisionObject3D", true, false):
		exclude.append((node as CollisionObject3D).get_rid())
	var samples: Array[Dictionary] = []
	var highest_terrain := -INF
	for xz in [Vector2.ZERO, Vector2(-1.7, -1.1), Vector2(1.7, -1.1), Vector2(-0.4, 2.8)]:
		var from := cabin.to_global(Vector3(xz.x, 10, xz.y))
		var to := cabin.to_global(Vector3(xz.x, -10, xz.y))
		var query := PhysicsRayQueryParameters3D.create(from, to)
		query.exclude = exclude
		var hit := farm.get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			highest_terrain = maxf(highest_terrain, hit.position.y)
			samples.append({"point": var_to_str(xz), "height": hit.position.y, "collider": str(hit.collider.name)})
	var floor_world := cabin.to_global(Vector3(0, 0.4, 0)).y
	cabin.call("set_open", false, false)
	player.global_position = cabin.to_global(Vector3(-0.4, 0.04, 3.55))
	player.velocity = Vector3.ZERO
	for i in range(120):
		await physics_frame
		player.velocity = Vector3(0, player.velocity.y - 16.0 / 60.0, -1.8)
		player.move_and_slide()
	var closed_player_local := cabin.to_local(player.global_position)
	farm.call("_interact")
	var f_opens_door: bool = cabin.get("is_open") == true
	for i in range(40):
		await physics_frame
	player.global_position = cabin.to_global(Vector3(-0.4, 0.04, 3.55))
	player.velocity = Vector3.ZERO
	for i in range(130):
		await physics_frame
		player.velocity = Vector3(0, player.velocity.y - 16.0 / 60.0, -1.8)
		player.move_and_slide()
	var player_inside: bool = cabin.call("contains_point", player.global_position)
	var report := {"cabin_position": var_to_str(cabin.position), "floor_world_y": floor_world, "highest_ground_y": highest_terrain, "terrain_samples": samples, "floor_above_terrain": floor_world > highest_terrain + 0.03, "closed_door_stops_actual_player": closed_player_local.z > 1.8, "farm_f_opens_door": f_opens_door, "actual_player_enters_room": player_inside, "entered_player_local": var_to_str(cabin.to_local(player.global_position))}
	var output := FileAccess.open("res://output/cottage_blender_20261120/reports/farm_placement_validation.json", FileAccess.WRITE)
	output.store_string(JSON.stringify(report, "\t"))
	print("FARM_COTTAGE_PLACEMENT ", JSON.stringify(report))
	quit(0 if report.floor_above_terrain and report.closed_door_stops_actual_player and f_opens_door and player_inside else 1)
