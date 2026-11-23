extends SceneTree

var failed: Array[String] = []
var passed: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	(passed if ok else failed).append(message)
	print("PASS " if ok else "FAIL ", message)


func _run() -> void:
	var farm := (load("res://scenes/farm/farm.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(farm)
	current_scene = farm
	for i in 8:
		await process_frame
	var cottage := farm.get_node("Cabin") as Node3D
	var player := farm.get_node("Player") as CharacterBody3D
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	var camera := farm.get_node("Camera3D") as Camera3D
	camera.set_process(false)
	var cutaway := cottage.get_node("DollhouseView")
	cutaway.set_process(false)
	var grass := farm.get_node("Grass")
	var inside_roots := 0
	for chunk in grass.get_children():
		if not chunk is MultiMeshInstance3D:
			continue
		var mm := chunk as MultiMeshInstance3D
		for index in mm.multimesh.instance_count:
			var point := cottage.to_local(mm.to_global(mm.multimesh.get_instance_transform(index).origin))
			if Rect2(-2.25, -1.65, 4.5, 4.35).has_point(Vector2(point.x, point.z)):
				inside_roots += 1
	_check(inside_roots == 0, "No grass roots under the room or porch")
	var layout := cottage.get_node("Decorations")
	var bed := layout.call("get_furniture", "starter_bed") as Node3D
	_check(bed.position.x > 1.0, "Starter bed moved to the right wall")
	layout.call("apply_save_data", {"layout_version": 1, "items": [{"instance_id": "starter_bed", "furniture_id": "starter_bed", "x": -1.3, "z": -0.1, "quarter_turns": 0}]})
	_check(bed.position.x > 1.0, "Old starter-bed saves migrate out of the door sweep")
	var verdict: Dictionary = layout.call("can_place_furniture", "starter_bed", Vector2(-1.3, -0.1), 0, "starter_bed")
	_check(not verdict.valid and verdict.reason == "blocks_door_swing", "Furniture placement protects the full door sweep")
	var hinge := cottage.find_child("DoorPivot", true, false) as Node3D
	var door_shape := hinge.get_node("DoorCollision/DoorLeafShape") as CollisionShape3D
	var intersections := 0
	for angle in range(0, 101, 2):
		hinge.rotation.y = deg_to_rad(angle)
		await physics_frame
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = door_shape.shape
		query.transform = door_shape.global_transform
		for hit in farm.get_world_3d().direct_space_state.intersect_shape(query, 64):
			if bed.is_ancestor_of(hit.collider):
				intersections += 1
	_check(intersections == 0, "Door clears the bed throughout all 51 sampled opening angles")
	cottage.call("set_open", true, false)
	player.global_position = cottage.to_global(Vector3(0, 0.42, 0))
	player.set("is_fp", false)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.global_position = cottage.to_global(Vector3(6, 8, 7))
	camera.look_at(player.global_position + Vector3.UP)
	camera.current = true
	cutaway.call("_process", 0.1375)
	var state: Dictionary = cutaway.call("get_view_state")
	_check(state.progress.roof > 0 and state.progress.roof < 1, "Roof transition has a real intermediate fade value")
	_check(state.hidden.front and state.hidden.right and not state.hidden.left and not state.hidden.back, "Front-right camera hides front and right walls only")
	cutaway.call("_process", 0.55)
	state = cutaway.call("get_view_state")
	_check(is_equal_approx(state.progress.roof, 1.0), "Roof finishes fading after the transition")
	camera.global_position = cottage.to_global(Vector3(-6, 8, -7))
	camera.look_at(player.global_position + Vector3.UP)
	cutaway.call("_process", 0.1375)
	state = cutaway.call("get_view_state")
	_check(state.hidden.left and state.hidden.back and not state.hidden.front and not state.hidden.right, "Opposite camera hides the opposite walls")
	_check(state.progress.front > 0 and state.progress.front < 1, "Orbit restores the old wall smoothly while fading the new wall")
	player.set("is_fp", true)
	cutaway.call("_process", 0.55)
	state = cutaway.call("get_view_state")
	_check(not state.active and state.progress.roof == 0 and state.progress.left == 0 and state.progress.back == 0, "First person restores the complete roof and walls")
	player.set("is_fp", false)
	player.global_position = cottage.to_global(Vector3(0, 0.42, 4))
	cutaway.call("_process", 0.55)
	state = cutaway.call("get_view_state")
	_check(not state.active and state.progress.roof == 0, "Leaving the house restores its exterior")
	_check(cottage.get_node("V2StructureCollisions").find_children("*", "CollisionShape3D", true, false).size() == 46, "Visual wall fades keep all structural collision intact")
	var report := {"passed": passed, "failed": failed, "grass_roots_in_house": inside_roots, "door_bed_intersections": intersections}
	FileAccess.open("res://output/cottage_rebuild_v2_20261120/reports/dollhouse_validation.json", FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print("DOLLHOUSE_VALIDATION ", JSON.stringify(report))
	quit(0 if failed.is_empty() else 1)
