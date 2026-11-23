extends SceneTree

var failed: Array[String] = []
var passed: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	(passed if ok else failed).append(message)
	print("PASS " if ok else "FAIL ", message)


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var cottage := (load("res://scenes/farm/modular_cottage.tscn") as PackedScene).instantiate() as Node3D
	world.add_child(cottage)
	if not cottage.has_method("can_interact_bed"):
		push_error("Cottage controller failed to load")
		quit(1)
		return
	await physics_frame
	await physics_frame
	var layout := cottage.get_node("Decorations")
	var bed := layout.call("get_furniture", "starter_bed") as Node3D
	_check(bed != null and bed.get_node_or_null("CollisionBody/MainBody") != null, "Actual bed has mesh and furniture collision")
	_check(layout.get_child_count() == 2, "Only bed and removable rug occupy the starter furniture container")
	var grid: Dictionary = layout.call("get_grid_definition")
	_check(is_equal_approx(float(grid.cell_size), 0.25), "Future placement grid is 0.25 metres")
	_check((grid.player_free_zone as Rect2).size == Vector2(1.25, 1.925), "Left rear room area is reserved for player furniture outside the door sweep")
	var initial: Dictionary = cottage.call("get_save_data")
	var verdict: Dictionary = layout.call("can_place_furniture", "starter_bed", Vector2(1.30, -0.10), 0, "starter_bed")
	_check(verdict.valid, "Starter bed footprint fits bounds and leaves circulation open")
	verdict = layout.call("can_place_furniture", "starter_bed", Vector2(-0.25, 0), 0, "starter_bed")
	_check(not verdict.valid and verdict.reason in ["blocks_circulation", "blocks_door_swing"], "Placement rejects a bed blocking the entrance aisle")
	verdict = layout.call("can_place_furniture", "starter_bed", Vector2(1.8, 0), 0, "starter_bed")
	_check(not verdict.valid and verdict.reason == "outside_room", "Placement rejects furniture through the walls")
	verdict = layout.call("can_place_furniture", "starter_bed", Vector2(1.30, -0.10), 0)
	_check(not verdict.valid and verdict.reason == "occupied", "Placement checks existing solid furniture occupancy")
	_check(cottage.call("can_interact_bed", Vector3(0.4, 0.4, -0.05)), "Player can rest from the accessible bedside")
	_check(not cottage.call("can_interact_bed", Vector3(-0.4, 0.4, 2.0)), "Outside doorway does not trigger sleep")
	var ray := PhysicsRayQueryParameters3D.create(Vector3(1.3, 0.9, 1.25), Vector3(1.3, 0.9, -0.9))
	var hit := world.get_world_3d().direct_space_state.intersect_ray(ray)
	_check(not hit.is_empty(), "Bed collision is present in the physics world")
	_check(layout.call("move_furniture", "starter_bed", Vector2(1.25, 0), 0), "Bed is an independent movable furniture instance")
	await physics_frame
	var moved_socket: Vector3 = layout.call("get_bed_interaction_point")
	_check(moved_socket.x < 0.7 and moved_socket.x > 0.2, "Moved bed chooses its aisle-facing accessible side")
	var moved: Dictionary = cottage.call("get_save_data")
	cottage.call("apply_save_data", initial)
	_check(bed.position.distance_to(Vector3(1.30, 0, -0.10)) < 0.001, "Exact authored starter layout restores from save data")
	cottage.call("apply_save_data", moved)
	_check(bed.position.distance_to(Vector3(1.25, 0, 0)) < 0.001, "Moved furniture position survives save and restore")
	cottage.call("apply_save_data", {"door_open": false})
	_check(not cottage.get("is_open"), "Older cabin saves without furniture data still load")
	var report := {"passed": passed, "failed": failed, "grid_definition": str(grid)}
	var output := FileAccess.open("res://output/cottage_interior_20261120/reports/interior_validation.json", FileAccess.WRITE)
	output.store_string(JSON.stringify(report, "\t"))
	print("COTTAGE_INTERIOR_VALIDATION ", JSON.stringify(report))
	quit(0 if failed.is_empty() else 1)
