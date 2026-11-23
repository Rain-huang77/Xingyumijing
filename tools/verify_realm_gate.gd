extends SceneTree

const OUT := "res://output/realm_gate_import_20261121/"
var passed: Array[String] = []
var failed: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	(passed if ok else failed).append(message)
	print("PASS " if ok else "FAIL ", message)


func _run() -> void:
	var farm := (load("res://scenes/farm/farm.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(farm)
	current_scene = farm
	var gate := farm.get_node("RealmGate") as Node3D
	var player := farm.get_node("Player") as CharacterBody3D
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	for i in 6: await physics_frame
	check(gate.scene_file_path == "res://scenes/farm/realm_gate.tscn", "Farm uses the new authored gate scene")
	check(gate.get_node("Model").scene_file_path.ends_with("realm_gate.glb"), "Repaired stone-gate GLB is the active model")
	check(gate.find_child("RealmRing", true, false) == null, "Old procedural portal disk has been removed")
	check(gate.find_children("*", "MeshInstance3D", true, false).size() == 1, "Only the imported stone-gate mesh remains")
	check(gate.find_children("*", "CollisionShape3D", true, false).size() == 3, "New mesh collision and two low approach ramps are present")
	var surface := gate.get_node("StoneCollision/FittedStoneSurface").shape as ConcavePolygonShape3D
	check(surface != null and surface.get_faces().size() / 3 == 14761, "Stone collision was baked from the repaired geometry")
	var mesh := gate.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var mat := mesh.get_active_material(0) as BaseMaterial3D
	check(mat != null and mat.albedo_texture != null and mat.normal_texture != null, "Original colour and normal textures load in game")
	var query := PhysicsRayQueryParameters3D.create(gate.to_global(Vector3(0, 1.25, 1.5)), gate.to_global(Vector3(0, 1.25, -1.5)))
	query.exclude = [player.get_rid()]
	check(farm.get_world_3d().direct_space_state.intersect_ray(query).is_empty(), "Door opening is not blocked by a whole-model hull")
	for x in [-1.05, 1.05]:
		for direction in [-1.0, 1.0]:
			player.global_position = gate.to_global(Vector3(x, 0.48, direction * 1.8))
			var hit := player.move_and_collide(gate.global_basis * Vector3(0, 0, -direction * 3.6))
			check(hit != null and gate.is_ancestor_of(hit.get_collider()), "Actual player stops at stone pillar x=%s side=%s" % [x, direction])
	var walking: Array = []
	for direction in [1.0, -1.0]:
		player.global_position = gate.to_global(Vector3(0, 0.65, direction * 1.6))
		player.velocity = Vector3.ZERO
		for i in 145:
			await physics_frame
			var motion := gate.global_basis * Vector3(0, 0, -direction * 1.7)
			player.velocity = Vector3(motion.x, player.velocity.y - 16.0 / 60.0, motion.z)
			player.move_and_slide()
		var result := gate.to_local(player.global_position)
		walking.append(var_to_str(result))
		if result.z * direction >= -0.75:
			for i in player.get_slide_collision_count():
				var hit := player.get_slide_collision(i)
				print("WALK_BLOCKED ", hit.get_collider().get_path(), " local=", gate.to_local(hit.get_position()), " normal=", hit.get_normal())
		check(result.z * direction < -0.75, "Actual player walks through the arch from side %s" % direction)
	player.global_position = gate.to_global(Vector3(0, 0.50, 1.55))
	check(farm.call("_near_realm_gate"), "Interaction uses the installed gate location")
	player.global_position = gate.to_global(Vector3(0, 0.50, 7))
	check(not farm.call("_near_realm_gate"), "Distant player cannot trigger the entrance")
	var grass := farm.get_node("Grass")
	var roots := 0
	for child in grass.get_children():
		if not child is MultiMeshInstance3D: continue
		var chunk := child as MultiMeshInstance3D
		for i in chunk.multimesh.instance_count:
			var point := gate.to_local(chunk.to_global(chunk.multimesh.get_instance_transform(i).origin))
			if Rect2(-1.94, -1.0, 3.88, 2.0).has_point(Vector2(point.x, point.z)): roots += 1
	check(roots == 0, "Grass is cleared under the gate and threshold")
	if "--capture" in OS.get_cmdline_user_args():
		DisplayServer.window_set_size(Vector2i(1280, 960))
		root.get_node("GameClock").set("minute", 660.0)
		farm.get_node("FarmEnvironment").call("set_first_person", false)
		var cam := farm.get_node("Camera3D") as Camera3D
		cam.set_process(false)
		cam.set_physics_process(false)
		cam.set("depth_of_field_enabled", false)
		cam.current = true
		cam.size = 6.7
		cam.global_position = gate.to_global(Vector3(-5.7, 4.3, 7.5))
		cam.look_at(gate.to_global(Vector3(0, 1.65, 0)))
		player.global_position = gate.to_global(Vector3(-0.6, 0.4, 1.7))
		farm.hud.toast_label.hide()
		for i in 20: await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(OUT + "游戏内_石门替换.png") == OK, "Saved actual game preview")
	player.global_position = gate.to_global(Vector3(0, 0.4, 1.5))
	farm.call("_interact")
	for i in 8: await process_frame
	check(current_scene.name == "DungeonGate", "F interaction opens the existing departure screen")
	var report := {"passed": passed, "failed": failed, "walk_results": walking, "grass_roots": roots, "gate_transform": var_to_str(gate.transform) if is_instance_valid(gate) else "scene transitioned"}
	FileAccess.open(OUT + "validation.json", FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print("REALM_GATE_VALIDATED ", passed.size(), " passed ", failed.size(), " failed")
	quit(0 if failed.is_empty() else 1)
