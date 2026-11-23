extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var farm := (load("res://scenes/farm/farm.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(farm)
	current_scene = farm
	await physics_frame
	await physics_frame
	var gate := farm.get_node("RealmGate") as Node3D
	var exclude: Array[RID] = []
	for node in farm.find_children("*", "CollisionObject3D", true, false):
		if not farm.get_node("Ground/Terrain").is_ancestor_of(node):
			exclude.append((node as CollisionObject3D).get_rid())
	var samples: Array = []
	var high := -INF
	for point in [Vector2.ZERO, Vector2(-1.4, 0), Vector2(1.4, 0), Vector2(0, 1.18), Vector2(0, -1.18)]:
		var from := gate.to_global(Vector3(point.x, 12, point.y))
		var to := gate.to_global(Vector3(point.x, -12, point.y))
		var query := PhysicsRayQueryParameters3D.create(from, to)
		query.exclude = exclude
		var hit := farm.get_world_3d().direct_space_state.intersect_ray(query)
		assert(not hit.is_empty(), "Gate must be located on island terrain")
		samples.append({"point": var_to_str(point), "y": hit.position.y, "collider": str(hit.collider.name)})
		if absf(point.y) < 0.1: high = maxf(high, hit.position.y)
	var report := {"position": var_to_str(gate.position), "suggested_base_y": high - 0.025, "terrain": samples}
	var orientations: Array = []
	for angle in [0.0, 45.0, 90.0, 135.0]:
		var heights: Array[float] = []
		for x in [-1.4, 0.0, 1.4]:
			for z in [-0.35, 0.0, 0.35]:
				var offset := Basis(Vector3.UP, deg_to_rad(angle)) * Vector3(x, 0, z)
				var query := PhysicsRayQueryParameters3D.create(gate.position + offset + Vector3.UP * 12, gate.position + offset + Vector3.DOWN * 12)
				query.exclude = exclude
				var hit := farm.get_world_3d().direct_space_state.intersect_ray(query)
				heights.append(hit.position.y)
		orientations.append({"yaw": angle, "min": heights.min(), "max": heights.max(), "range": heights.max() - heights.min()})
	report["orientations"] = orientations
	var approaches: Array = []
	for dx in [0.0, 0.6, 1.0, 1.4]:
		var heights: Array[float] = []
		for x in [-1.4, 0.0, 1.4]:
			for z in [-1.8, -1.2, 0.0, 1.2, 1.8]:
				var world := gate.to_global(Vector3(x, 0, z)) + Vector3(dx, 0, 0)
				var query := PhysicsRayQueryParameters3D.create(world + Vector3.UP * 12, world + Vector3.DOWN * 12)
				query.exclude = exclude
				var hit := farm.get_world_3d().direct_space_state.intersect_ray(query)
				heights.append(hit.position.y)
		approaches.append({"shift_x": dx, "heights": heights, "range": heights.max() - heights.min()})
	report["approaches"] = approaches
	FileAccess.open("res://output/realm_gate_import_20261121/ground.json", FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print("GATE_GROUND ", JSON.stringify(report))
	quit()
