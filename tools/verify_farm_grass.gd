extends SceneTree
## Verify grass batches and tillage, and capture both gameplay views.

const OUT := "res://.godot/qa/farm_grass_varied"
var failures: PackedStringArray = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)


func _frames(count: int) -> void:
	for index in count:
		await physics_frame
	await process_frame


func _capture(label: String) -> void:
	if not "--capture" in OS.get_cmdline_user_args():
		return
	for index in 30:
		await process_frame
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(OUT.path_join(label + ".png")) == OK, "Capture " + label)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	root.size = Vector2i(1440, 900)
	root.get_node("GameClock").set("paused", true)
	_check(change_scene_to_file("res://scenes/farm/farm.tscn") == OK, "Farm loads with procedural grass")
	await process_frame
	await _frames(40)
	var farm := current_scene as Node3D
	var grass := farm.get_node("Grass") as Node3D
	var grid := farm.get_node("GroundGrid") as Node3D
	var player := farm.get_node("Player") as CharacterBody3D
	player.set_physics_process(false)
	var summary: Dictionary = grass.call("get_grass_summary")
	_check(int(summary.tufts) > 1500 and int(summary.tufts) < 5000, "Mixed meadow leaves open space between patches")
	_check(int(summary.batches) <= 128, "Three shapes share terrain chunk batches")
	_check(summary.variant_counts.size() == 3, "Three distinct grass shapes are present")
	_check(summary.variant_counts[0] > summary.variant_counts[1] and summary.variant_counts[1] > summary.variant_counts[2] and summary.variant_counts[2] > 50, "Short grass dominates with medium clumps and occasional tall accents")
	_check(summary.heights_by_variant[0] < 0.2 and summary.heights_by_variant[1] > 0.23 and summary.heights_by_variant[1] < 0.4 and summary.heights_by_variant[2] > 0.45, "Short, medium and tall silhouettes have visibly distinct heights")
	_check(grass.find_children("*", "CollisionObject3D", true, false).is_empty(), "Decorative grass adds no physics bodies")
	var chunks: Dictionary = grass.get("_chunks")
	var checked_roots := 0
	var chosen_cell := Vector2i(9999,9999)
	var cell_styles: Dictionary = {}
	for key in chunks:
		var chunk: Dictionary = chunks[key]
		var node := chunk.node as MultiMeshInstance3D
		_check(node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "Grass chunks cast terrain shadows")
		_check(node.material_override != null, "Grass chunks have a shadow-capable material")
		_check(node.multimesh.mesh == grass.get("_tuft_meshes")[chunk.style], "Each chunk shares the mesh of its grass shape")
		for index in node.multimesh.instance_count:
			var local: Vector3 = chunk.transforms[index].origin
			if DisplayServer.get_name() != "headless":
				_check(node.multimesh.get_instance_transform(index).origin.is_equal_approx(local), "Rendered root matches placement data")
			var world := node.to_global(local)
			_check(not grass.call("_is_excluded", world), "Grass root avoids structures and tilled soil")
			var query := PhysicsRayQueryParameters3D.create(world + Vector3.UP * 0.5, world - Vector3.UP * 0.5)
			query.exclude = [player.get_rid()]
			var hit := farm.get_world_3d().direct_space_state.intersect_ray(query)
			_check(not hit.is_empty(), "Grass has ground beneath its root")
			if not hit.is_empty():
				_check(absf(hit.position.y - world.y) < 0.045, "Root conforms to ground")
			var cell: Vector2i = chunk.cells[index]
			cell_styles[cell] = int(cell_styles.get(cell, 0)) | (1 << int(chunk.style))
			checked_roots += 1
	for cell in cell_styles:
		if int(cell_styles[cell]) == 7 and grid.call("is_cell_tillable", cell):
			chosen_cell = cell
			break
	_check(chosen_cell.x != 9999, "At least one tillable square contains all three grass shapes")
	_check(chosen_cell.x != 9999, "There is grass on tillable land")
	if chosen_cell.x != 9999:
		_check(grid.call("till_cell", chosen_cell), "Hoe API can till a grass cell")
		var hidden := 0
		for key in chunks:
			var chunk: Dictionary = chunks[key]
			for index in chunk.cells.size():
				if chunk.cells[index] == chosen_cell:
					_check(chunk.transforms[index].origin.y < -900.0, "Tilling removes every tuft in that square")
					hidden += 1
		_check(hidden > 0, "Tillage affects visible decorative tufts")
		# Rebuilding after saved tillage has been restored must keep that square clear.
		grass.call("_build")
		var restored_chunks: Dictionary = grass.get("_chunks")
		for chunk in restored_chunks.values():
			_check(not chosen_cell in chunk.cells, "Rebuilt grass respects restored tilled cells")
		_check(int(grass.call("get_grass_summary").tufts) == int(summary.tufts) - hidden, "Only the tilled square loses grass after rebuild")
		grid.call("untill_cell", chosen_cell)
		grass.call("_build")
		_check(int(grass.call("get_grass_summary").tufts) == int(summary.tufts), "Resetting the square restores its decorative grass")
	_check(player.is_on_floor(), "Player still stands on the island")
	var environment := farm.get_node("FarmEnvironment")
	environment.set("use_game_time", false)
	environment.set("preview_hour", 10.5)
	environment.set("weather", 1)
	environment.call("snap_preview")
	farm.get_node("HUD").hide()
	await _capture("overhead")
	grass.hide()
	await _capture("overhead_without_grass")
	grass.show()
	var camera := Camera3D.new()
	farm.add_child(camera)
	camera.cull_mask = 5
	camera.far = 1500
	camera.fov = 55.0
	camera.global_position = Vector3(12, 3.8, 10)
	camera.look_at(Vector3(3, 0.15, -3))
	camera.make_current()
	await _capture("grass_close")
	camera.global_position = Vector3(44, 48, 48)
	camera.look_at(Vector3(0, -0.5, 0))
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 57.0
	await _capture("island_overview")
	camera.queue_free()
	farm.call("_toggle_view")
	player.rotation_degrees.y = 12.0
	player.get_node("Head").rotation_degrees.x = -12.0
	await _capture("first_person")
	var report := {"summary":summary, "roots_verified":checked_roots, "failures":failures}
	var file := FileAccess.open(OUT.path_join("report.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("FARM_GRASS_SUMMARY ", JSON.stringify(summary), " roots_checked=", checked_roots)
	print("FARM_GRASS_OK" if failures.is_empty() else "FARM_GRASS_FAILED count=" + str(failures.size()))
	quit(0 if failures.is_empty() else 1)
