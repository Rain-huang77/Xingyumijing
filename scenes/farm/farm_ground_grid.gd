extends Node3D
## World-aligned one-meter cells for future hoe/crop interactions.

signal cell_tilled(cell: Vector2i)

const DATA_PATH := "res://assets/art/hd2d/farm/mesh/farm_mesh_island_f757/farm_ground_grid.json"
const SOIL_ALBEDO := "res://assets/art/hd2d/farm/tex/farm_soil_diff_2k.jpg"
const SOIL_NORMAL := "res://assets/art/hd2d/farm/tex/farm_soil_nor_gl_2k.jpg"
const PATCH_CHUNK_SIZE := 8
const PATCH_SUBDIVISIONS := 4
const PATCH_LIFT := 0.012

var _cells: Dictionary = {}
var _tilled: Dictionary = {}
var _blocked_cells: Dictionary = {}
var _patch_chunks: Dictionary = {}
var _soil_material: StandardMaterial3D
var _grid_data: Dictionary = {}


func _ready() -> void:
	_load_grid_data()
	# The cabin controller creates its real collision pieces in _ready().
	# Collect after all scene children have initialized so the grid uses that shape.
	_collect_existing_obstacles.call_deferred()
	_create_soil_material()


func _load_grid_data() -> void:
	var file := FileAccess.open(DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("Farm ground grid data missing: " + DATA_PATH)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary or int(parsed.get("version", 0)) != 1:
		push_error("Farm ground grid data is invalid")
		return
	_grid_data = parsed
	for entry in _grid_data.get("cells", []):
		var cell: Dictionary = entry
		_cells[Vector2i(int(cell.x), int(cell.z))] = cell


func _collect_existing_obstacles() -> void:
	var gate := get_node_or_null("../RealmGate") as Node3D
	if gate != null:
		for node in gate.find_children("*", "CollisionShape3D", true, false):
			_block_aabb((node as CollisionShape3D).shape, node.global_transform, 0.08)
	var cabin := get_node_or_null("../Cabin/StructureCollisions") as Node3D
	if cabin != null:
		for node in cabin.find_children("*", "CollisionShape3D", true, false):
			_block_aabb((node as CollisionShape3D).shape, node.global_transform, 0.1)
	for tree in get_tree().get_nodes_in_group("farm_tree"):
		_block_tree_base(tree as Node3D)
	for fence in get_tree().get_nodes_in_group("farm_fence"):
		var body := (fence as Node3D).get_node_or_null("CollisionBody") as StaticBody3D
		if body == null:
			continue
		for node in body.get_children():
			var collision := node as CollisionShape3D
			if collision != null:
				_block_aabb(collision.shape, collision.global_transform, 0.03)


func refresh_occupied_cells() -> void:
	_blocked_cells.clear()
	_collect_existing_obstacles()


func _block_tree_base(tree: Node3D) -> void:
	var source: Array = tree.get("collision_parts")
	if source.is_empty() or not source[0] is ConcavePolygonShape3D:
		return
	var points: PackedVector3Array = source[0].get_faces()
	var min_x := INF
	var max_x := -INF
	var min_z := INF
	var max_z := -INF
	var found := false
	for point in points:
		if point.y > 0.12:
			continue
		var world_point: Vector3 = tree.global_basis * point + tree.global_position
		min_x = minf(min_x, world_point.x)
		max_x = maxf(max_x, world_point.x)
		min_z = minf(min_z, world_point.z)
		max_z = maxf(max_z, world_point.z)
		found = true
	if found:
		_block_rect(Rect2(Vector2(min_x, min_z), Vector2(max_x - min_x, max_z - min_z)), 0.08)


func _block_aabb(shape: Shape3D, transform: Transform3D, clearance: float) -> void:
	if shape == null:
		return
	var debug_mesh := shape.get_debug_mesh()
	if debug_mesh == null:
		return
	var bounds: AABB = transform * debug_mesh.get_aabb()
	_block_rect(Rect2(Vector2(bounds.position.x, bounds.position.z), Vector2(bounds.size.x, bounds.size.z)), clearance)


func _block_rect(rect: Rect2, clearance: float) -> void:
	var min_x := floori(rect.position.x - clearance)
	var max_x := floori(rect.end.x + clearance)
	var min_z := floori(rect.position.y - clearance)
	var max_z := floori(rect.end.y + clearance)
	for z in range(min_z, max_z + 1):
		for x in range(min_x, max_x + 1):
			var cell := Vector2i(x, z)
			if _cells.has(cell) and String(_cells[cell].reason) == "grass":
				_blocked_cells[cell] = true


func _create_soil_material() -> void:
	_soil_material = StandardMaterial3D.new()
	_soil_material.albedo_texture = load(SOIL_ALBEDO) as Texture2D
	_soil_material.normal_enabled = true
	_soil_material.normal_texture = load(SOIL_NORMAL) as Texture2D
	_soil_material.normal_scale = 0.65
	_soil_material.roughness = 0.96
	_soil_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_soil_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


func world_to_cell(world_position: Vector3) -> Vector2i:
	return Vector2i(floori(world_position.x), floori(world_position.z))


func get_cell_center(cell: Vector2i) -> Vector3:
	var y := _cell_height(cell, 0.5, 0.5)
	return Vector3(cell.x + 0.5, y, cell.y + 0.5)


func is_cell_tillable(cell: Vector2i) -> bool:
	return _cells.has(cell) and String(_cells[cell].reason) == "grass" and not _blocked_cells.has(cell)


func can_till_at(world_position: Vector3) -> bool:
	return is_cell_tillable(world_to_cell(world_position))


func get_cell_info(cell: Vector2i) -> Dictionary:
	if not _cells.has(cell):
		return {"reason": "outside"}
	var result: Dictionary = _cells[cell].duplicate()
	if _blocked_cells.has(cell) and String(result.reason) == "grass":
		result["reason"] = "occupied"
	result["tilled"] = _tilled.has(cell)
	return result


func till_at(world_position: Vector3) -> bool:
	return till_cell(world_to_cell(world_position))


func till_cell(cell: Vector2i) -> bool:
	if not is_cell_tillable(cell) or _tilled.has(cell):
		return false
	_tilled[cell] = true
	_rebuild_patch_chunk(_chunk_for(cell))
	cell_tilled.emit(cell)
	return true


func untill_cell(cell: Vector2i) -> bool:
	if not _tilled.erase(cell):
		return false
	_rebuild_patch_chunk(_chunk_for(cell))
	return true


func get_save_data() -> Dictionary:
	var saved: Array[String] = []
	for cell in _tilled:
		saved.append(_cell_key(cell))
	saved.sort()
	return {"tilled": saved}


func apply_save_data(data: Dictionary) -> void:
	_tilled.clear()
	var changed_chunks: Dictionary = {}
	for value in data.get("tilled", []):
		var parts := String(value).split(",")
		if parts.size() != 2:
			continue
		var cell := Vector2i(int(parts[0]), int(parts[1]))
		if is_cell_tillable(cell):
			_tilled[cell] = true
			changed_chunks[_chunk_for(cell)] = true
	for chunk in changed_chunks:
		_rebuild_patch_chunk(chunk)


func get_tillable_count() -> int:
	var total := 0
	for cell in _cells:
		if is_cell_tillable(cell):
			total += 1
	return total


func get_grid_summary() -> Dictionary:
	var reasons: Dictionary = _grid_data.get("counts", {}).duplicate()
	return {"size": float(_grid_data.get("cell_size", 1.0)), "bounds": _grid_data.get("bounds", []),
		"baked_counts": reasons, "blocked_by_props": _blocked_cells.size(),
		"tillable": get_tillable_count(), "tilled": _tilled.size()}


func _cell_height(cell: Vector2i, u: float, v: float) -> float:
	if not _cells.has(cell):
		return 0.0
	var heights: Array = _cells[cell].heights
	if heights.size() != int(_grid_data.samples_per_side) * int(_grid_data.samples_per_side):
		return float(_cells[cell].get("height", 0.0))
	var sides := int(_grid_data.samples_per_side)
	var px := clampf(u, 0.0, 1.0) * (sides - 1)
	var pz := clampf(v, 0.0, 1.0) * (sides - 1)
	var x0 := mini(floori(px), sides - 2)
	var z0 := mini(floori(pz), sides - 2)
	var tx := px - x0
	var tz := pz - z0
	var h00 := float(heights[z0 * sides + x0])
	var h10 := float(heights[z0 * sides + x0 + 1])
	var h01 := float(heights[(z0 + 1) * sides + x0])
	var h11 := float(heights[(z0 + 1) * sides + x0 + 1])
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)


func _cell_key(cell: Vector2i) -> String:
	return "%d,%d" % [cell.x, cell.y]


func _chunk_for(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(float(cell.x) / PATCH_CHUNK_SIZE), floori(float(cell.y) / PATCH_CHUNK_SIZE))


func _rebuild_patch_chunk(chunk: Vector2i) -> void:
	var key := _cell_key(chunk)
	var instance := _patch_chunks.get(key) as MeshInstance3D
	if instance == null:
		instance = MeshInstance3D.new()
		instance.name = "SoilChunk_%d_%d" % [chunk.x, chunk.y]
		instance.material_override = _soil_material
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)
		_patch_chunks[key] = instance
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var steps := PATCH_SUBDIVISIONS + 1
	for cell in _tilled:
		if _chunk_for(cell) != chunk:
			continue
		var base := vertices.size()
		for z in steps:
			for x in steps:
				var u := float(x) / PATCH_SUBDIVISIONS
				var v := float(z) / PATCH_SUBDIVISIONS
				vertices.append(Vector3(cell.x + u, _cell_height(cell, u, v) + PATCH_LIFT, cell.y + v))
				var u0 := maxf(u - 0.01, 0.0)
				var u1 := minf(u + 0.01, 1.0)
				var v0 := maxf(v - 0.01, 0.0)
				var v1 := minf(v + 0.01, 1.0)
				var slope_x := (_cell_height(cell, u1, v) - _cell_height(cell, u0, v)) / maxf(u1 - u0, 0.001)
				var slope_z := (_cell_height(cell, u, v1) - _cell_height(cell, u, v0)) / maxf(v1 - v0, 0.001)
				normals.append(Vector3(-slope_x, 1.0, -slope_z).normalized())
				uvs.append(Vector2(u, v))
		for z in PATCH_SUBDIVISIONS:
			for x in PATCH_SUBDIVISIONS:
				var a := base + z * steps + x
				indices.append_array(PackedInt32Array([a, a + steps, a + 1, a + 1, a + steps, a + steps + 1]))
	var mesh := ArrayMesh.new()
	if not vertices.is_empty():
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	instance.mesh = mesh if not vertices.is_empty() else null
