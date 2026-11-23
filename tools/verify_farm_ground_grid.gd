extends SceneTree
## Verify world alignment, terrain filtering, prop blocking, till patches and saving.

var failures: PackedStringArray = []
var captures := false


func _initialize() -> void:
	captures = "--capture" in OS.get_cmdline_user_args()
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)


func _frames(count := 2) -> void:
	for index in count:
		await physics_frame
	await process_frame


func _capture(path: String) -> void:
	if not captures:
		return
	for index in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(path) == OK, "Screenshot " + path)


func _run() -> void:
	root.size = Vector2i(1440, 900)
	root.get_node("GameClock").set("paused", true)
	_check(change_scene_to_file("res://scenes/farm/farm.tscn") == OK, "Farm scene loads")
	await process_frame
	await _frames(40)
	var farm := current_scene as Node3D
	var grid := farm.get_node("GroundGrid") as Node3D
	var summary: Dictionary = grid.call("get_grid_summary")
	_check(is_equal_approx(float(summary.size), 1.0), "World grid spacing is exactly one meter")
	_check(int(summary.baked_counts.get("grass", 0)) == 701, "Island grass mask count is stable")
	_check(int(summary.blocked_by_props) > 0, "Existing structures block their grass cells")
	_check(int(summary.tillable) > 300 and int(summary.tillable) < 701, "Usable central farm space remains")
	print("GROUND_GRID_SUMMARY ", JSON.stringify(summary))

	var negative := grid.call("world_to_cell", Vector3(-0.01, 4.0, -1.0)) as Vector2i
	_check(negative == Vector2i(-1, -1), "Negative world coordinates use floor-aligned cells")
	var edge := grid.call("world_to_cell", Vector3(1.0, 0.0, 2.0)) as Vector2i
	_check(edge == Vector2i(1, 2), "Integer boundaries start a new cell with no offset")

	var all_cells: Dictionary = grid.get("_cells")
	var valid: Array[Vector2i] = []
	var ineligible_reasons := {}
	for cell in all_cells:
		var info: Dictionary = grid.call("get_cell_info", cell)
		if grid.call("is_cell_tillable", cell):
			valid.append(cell)
			_check(info.heights.size() == 81, "Tillable cell stores a conforming surface: " + str(cell))
			var center: Vector3 = grid.call("get_cell_center", cell)
			_check(center.distance_to(Vector3(cell.x + 0.5, center.y, cell.y + 0.5)) < 0.0001, "Cell center is half-meter aligned")
		else:
			ineligible_reasons[info.reason] = int(ineligible_reasons.get(info.reason, 0)) + 1
	_check(ineligible_reasons.has("rock") and ineligible_reasons.has("slope") and ineligible_reasons.has("surface") and ineligible_reasons.has("edge"), "Rock, slope, path and coast classifications are represented")
	_check(valid.size() == int(summary.tillable), "Tillable lookup matches summarized count")
	print("GROUND_GRID_FILTERS ", JSON.stringify(ineligible_reasons))

	var tile := valid[0]
	var world_center: Vector3 = grid.call("get_cell_center", tile)
	_check(grid.call("can_till_at", world_center), "World-position query resolves an eligible cell")
	_check(grid.call("till_at", world_center), "Valid one-meter cell can become soil")
	_check(not grid.call("till_cell", tile), "Already tilled cells cannot be duplicated")
	var save_data: Dictionary = grid.call("get_save_data")
	_check(save_data.get("tilled", []).size() == 1, "Tilled cell is included in save data")
	var chunk_nodes := grid.get_children().filter(func(child): return str(child.name).begins_with("SoilChunk_"))
	_check(chunk_nodes.size() == 1, "Tilled patch is batched into one nearby chunk")
	if not chunk_nodes.is_empty():
		var patch := chunk_nodes[0] as MeshInstance3D
		var arrays := patch.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		_check(vertices.size() == 25, "One soil tile uses a conforming 5x5 grid")
		var min_x := INF
		var max_x := -INF
		var min_z := INF
		var max_z := -INF
		for point in vertices:
			min_x = minf(min_x, point.x)
			max_x = maxf(max_x, point.x)
			min_z = minf(min_z, point.z)
			max_z = maxf(max_z, point.z)
		_check(is_equal_approx(min_x, tile.x) and is_equal_approx(max_x, tile.x + 1), "Soil patch is exactly one meter wide on X")
		_check(is_equal_approx(min_z, tile.y) and is_equal_approx(max_z, tile.y + 1), "Soil patch is exactly one meter wide on Z")
	_check(grid.call("untill_cell", tile), "A tile can be reset before reload")
	grid.call("apply_save_data", save_data)
	_check(grid.call("get_cell_info", tile).get("tilled", false), "Grid restores tilled cells from save data")
	_check(not grid.call("till_at", Vector3(-500, 0, -500)), "Outside-island coordinates cannot be tilled")
	for tree in farm.get_tree().get_nodes_in_group("farm_tree"):
		var cell: Vector2i = grid.call("world_to_cell", (tree as Node3D).global_position)
		if grid.call("get_cell_info", cell).get("reason") == "grass":
			_check(not grid.call("is_cell_tillable", cell), "Tree base is excluded: " + str(tree.get_path()))
	var farm_save: Dictionary = farm.call("get_save_data")
	_check(farm_save.has("environment") and farm_save.has("ground_grid"), "Farm combines weather and tillage in its scene save provider")
	var nearest := valid[0]
	var nearest_distance := INF
	var player := farm.get_node("Player") as Node3D
	for cell in valid:
		var center: Vector3 = grid.call("get_cell_center", cell)
		var distance := Vector2(center.x - player.global_position.x, center.z - player.global_position.z).length()
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = cell
	if captures:
		grid.call("till_cell", nearest)
		farm.get_node("Camera3D").set("depth_of_field_enabled", false)
		farm.get_node("HUD").hide()
		await _capture("res://.godot/qa/farm_ground_grid/tilled_patch.png")
	print("GROUND_GRID_NEAR_PLAYER ", nearest, " distance=", nearest_distance)
	print("FARM_GROUND_GRID_OK" if failures.is_empty() else "FARM_GROUND_GRID_FAILED: " + str(failures.size()))
	quit(0 if failures.is_empty() else 1)
