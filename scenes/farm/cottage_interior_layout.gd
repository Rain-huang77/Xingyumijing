extends Node3D
## Interior furnishing hooks. No build-mode UI yet; floor, aisle and occupancy are explicit.

signal furniture_changed

const LAYOUT := preload("res://assets/art/buildings/modular_cottage/interior/interior_layout.tres")
const CATALOG := {
	"starter_bed": {"scene": preload("res://scenes/farm/furniture_starter_bed.tscn"), "size": Vector2(1.1, 2.1), "blocking": true},
	"starter_rug": {"scene": preload("res://scenes/farm/furniture_starter_rug.tscn"), "size": Vector2(0.6, 1.3), "blocking": false},
}
const DEFAULTS := {
	"starter_bed": Vector2(1.30, -0.10),
	"starter_rug": Vector2(-0.25, -0.05),
}


func _ready() -> void:
	initialize_defaults()


func initialize_defaults() -> void:
	for id: String in DEFAULTS:
		if get_furniture(id) != null:
			continue
		var item := (CATALOG[id].scene as PackedScene).instantiate() as Node3D
		item.set_meta("instance_id", id)
		var center: Vector2 = DEFAULTS[id]
		item.position = Vector3(center.x, 0, center.y)
		add_child(item)


func get_grid_definition() -> Dictionary:
	return {
		"version": LAYOUT.get_meta("layout_version"),
		"cell_size": LAYOUT.get_meta("grid_step"),
		"floor_bounds": LAYOUT.get_meta("floor_bounds"),
		"circulation": LAYOUT.get_meta("circulation"),
		"entry_clearance": LAYOUT.get_meta("entry_clearance"),
		"door_swing_clearance": LAYOUT.get_meta("door_swing_clearance"),
		"player_free_zone": LAYOUT.get_meta("player_free_zone"),
		"coordinate_space": "Decorations local XZ; Y=0 at the finished floor",
	}


func snap_to_grid(center: Vector2) -> Vector2:
	var step: float = LAYOUT.get_meta("grid_step")
	return center.snapped(Vector2(step, step))


func _footprint(id: String, center: Vector2, turns: int) -> Rect2:
	var size: Vector2 = CATALOG[id].size
	if posmod(turns, 2) == 1:
		size = Vector2(size.y, size.x)
	return Rect2(center - size * 0.5, size)


func get_furniture(instance_id: String) -> Node3D:
	for child in get_children():
		if str(child.get_meta("instance_id", "")) == instance_id:
			return child as Node3D
	return null


func can_place_furniture(id: String, center: Vector2, quarter_turns: int, ignore_instance := "") -> Dictionary:
	if not CATALOG.has(id):
		return {"valid": false, "reason": "unknown_furniture"}
	var footprint := _footprint(id, center, quarter_turns)
	var bounds: Rect2 = LAYOUT.get_meta("floor_bounds")
	if not bounds.encloses(footprint):
		return {"valid": false, "reason": "outside_room"}
	if CATALOG[id].blocking:
		var aisle: Rect2 = LAYOUT.get_meta("circulation")
		var entry: Rect2 = LAYOUT.get_meta("entry_clearance")
		var door_swing: Rect2 = LAYOUT.get_meta("door_swing_clearance")
		if door_swing.intersects(footprint):
			return {"valid": false, "reason": "blocks_door_swing"}
		if aisle.intersects(footprint) or entry.intersects(footprint):
			return {"valid": false, "reason": "blocks_circulation"}
		for child in get_children():
			var item := child as Node3D
			if item == null or str(item.get_meta("instance_id", "")) == ignore_instance:
				continue
			var other_id := str(item.get_meta("furniture_id", ""))
			if not CATALOG.has(other_id) or not CATALOG[other_id].blocking:
				continue
			var turns := roundi(item.rotation.y / (PI * 0.5))
			var other := _footprint(other_id, Vector2(item.position.x, item.position.z), turns)
			if footprint.intersects(other):
				return {"valid": false, "reason": "occupied"}
	return {"valid": true, "reason": "", "footprint": footprint}


func move_furniture(instance_id: String, center: Vector2, quarter_turns: int) -> bool:
	var item := get_furniture(instance_id)
	if item == null:
		return false
	var snapped := snap_to_grid(center)
	var verdict := can_place_furniture(str(item.get_meta("furniture_id")), snapped, quarter_turns, instance_id)
	if not verdict.valid:
		return false
	item.position = Vector3(snapped.x, 0, snapped.y)
	item.rotation.y = posmod(quarter_turns, 4) * PI * 0.5
	furniture_changed.emit()
	return true


func get_bed_interaction_point() -> Vector3:
	var item := get_furniture("starter_bed")
	if item == null:
		return global_position
	# Use the aisle-facing side after furniture moves, not a marker stranded in a wall.
	var bounds: Rect2 = LAYOUT.get_meta("floor_bounds")
	var aisle: Rect2 = LAYOUT.get_meta("circulation")
	var best := item.get_node("SleepPoint").global_position as Vector3
	var best_distance := INF
	for point in [Vector3(0.90, 0, 0.05), Vector3(-0.90, 0, 0.05), Vector3(0, 0, 1.40)]:
		var world_point := item.to_global(point)
		var local_point := to_local(world_point)
		var floor_point := Vector2(local_point.x, local_point.z)
		if not bounds.grow(-0.30).has_point(floor_point):
			continue
		var distance := floor_point.distance_squared_to(aisle.get_center())
		if distance < best_distance:
			best_distance = distance
			best = world_point
	return best


func get_save_data() -> Dictionary:
	var items: Array[Dictionary] = []
	for child in get_children():
		var item := child as Node3D
		if item == null or not item.has_meta("instance_id"):
			continue
		items.append({"instance_id": str(item.get_meta("instance_id")), "furniture_id": str(item.get_meta("furniture_id")),
			"x": item.position.x, "z": item.position.z, "quarter_turns": posmod(roundi(item.rotation.y / (PI * 0.5)), 4)})
	return {"layout_version": 2, "items": items}


func apply_save_data(data: Dictionary) -> void:
	# Defaults are authored off-grid to fit the starter room; preserve saved exact transforms.
	var items: Variant = data.get("items", [])
	if not items is Array:
		return
	for entry: Variant in items:
		if not entry is Dictionary:
			continue
		var id := str(entry.get("instance_id", ""))
		var item := get_furniture(id)
		if item == null or str(entry.get("furniture_id", "")) != str(item.get_meta("furniture_id")):
			continue
		var x := float(entry.get("x", item.position.x))
		var z := float(entry.get("z", item.position.z))
		if not is_finite(x) or not is_finite(z):
			continue
		var center := Vector2(x, z)
		var turns := int(entry.get("quarter_turns", 0))
		if int(data.get("layout_version", 1)) < 2 and id == "starter_bed" and center.distance_to(Vector2(-1.30, -0.10)) < 0.01 and turns == 0:
			center = DEFAULTS["starter_bed"]
			x = center.x
			z = center.y
		if can_place_furniture(str(item.get_meta("furniture_id")), center, turns, id).valid:
			item.position = Vector3(x, 0, z)
			item.rotation.y = posmod(turns, 4) * PI * 0.5
	furniture_changed.emit()
