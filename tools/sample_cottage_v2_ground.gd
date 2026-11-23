extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var farm := (load("res://scenes/farm/farm.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(farm)
	current_scene = farm
	await physics_frame
	await physics_frame
	var cabin := farm.get_node("Cabin") as Node3D
	var player := farm.get_node("Player") as CharacterBody3D
	player.set_physics_process(false)
	var exclude: Array[RID] = [player.get_rid()]
	for node in cabin.find_children("*", "CollisionObject3D", true, false):
		exclude.append((node as CollisionObject3D).get_rid())
	var start := cabin.to_global(Vector3(-0.4, 10, 3.35))
	var end := cabin.to_global(Vector3(-0.4, -10, 3.35))
	var query := PhysicsRayQueryParameters3D.create(start, end)
	query.exclude = exclude
	var hit := farm.get_world_3d().direct_space_state.intersect_ray(query)
	assert(not hit.is_empty())
	var report := {"prior_position": var_to_str(cabin.position), "entry_ground_y": hit.position.y,
		"suggested_model_y": hit.position.y - 0.035, "terrain_collider": str(hit.collider.name)}
	var out := FileAccess.open("res://output/cottage_rebuild_v2_20261120/reports/ground_alignment.json", FileAccess.WRITE)
	out.store_string(JSON.stringify(report, "\t"))
	print("COTTAGE_V2_GROUND ", JSON.stringify(report))
	quit(0)
