extends SceneTree
## Run with --headless --path <project> --script res://tools/verify_farm_camera.gd.

var _failures: PackedStringArray = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures.append(message)
		push_error(message)


func _capture(label: String) -> void:
	if not "--capture" in OS.get_cmdline_user_args():
		return
	for frame in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var output_dir := "res://.godot/qa/farm_camera"
	DirAccess.make_dir_recursive_absolute(output_dir)
	root.get_texture().get_image().save_png(output_dir.path_join(label + ".png"))


func _check_focus(camera: Camera3D, player: Node3D) -> void:
	var material := camera.get("_focus_material") as ShaderMaterial
	_check(material != null, "God-view camera owns an oval focus material")
	if material == null:
		return
	var focus := player.global_position + Vector3.UP * float(camera.get("focus_height"))
	var viewport_size := root.get_visible_rect().size
	var offset: Vector2 = camera.get("dof_center_offset")
	var center: Vector2 = material.get_shader_parameter("focus_center")
	var radius: Vector2 = material.get_shader_parameter("clear_radius")
	var expected := camera.unproject_position(focus) + offset * viewport_size.y
	_check((center * viewport_size).distance_to(expected) < 0.01, "Clear ellipse follows the player, including off-center map edges")
	var configured_radius: Vector2 = camera.get("dof_clear_radius")
	_check((radius * viewport_size).is_equal_approx(configured_radius * viewport_size.y), "Clear ellipse keeps its shape across viewport aspect ratios")
	for height in [0.0, 1.8]:
		var body_uv := camera.unproject_position(player.global_position + Vector3.UP * height) / viewport_size
		_check(((body_uv - center) / radius).length() < 1.0, "Player's full body stays within the sharp ellipse")
	var layer := camera.get_node("PlayerFocus") as CanvasLayer
	_check(layer.visible == (root.get_camera_3d() == camera), "Only the active god-view camera draws its focus effect")
	_check(layer.layer < (current_scene.get_node("HUD") as CanvasLayer).layer, "Focus blur draws below the HUD")
	_check((layer.get_node("FocusBlur") as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE, "Focus blur leaves mouse input available")


func _run() -> void:
	root.get_node("GameClock").set("paused", true)
	change_scene_to_file("res://scenes/farm/farm.tscn")
	await process_frame
	await process_frame
	var farm := current_scene as Node3D
	var camera := farm.get_node("Camera3D") as Camera3D
	var player := farm.get_node("Player") as CharacterBody3D
	player.set_physics_process(false)
	var start_position := player.global_position
	var fixed_basis := camera.global_basis
	camera.call("update_follow")
	_check_focus(camera, player)
	var shared_material: ShaderMaterial = camera.get("_focus_material")
	var another_camera := Camera3D.new()
	another_camera.set_script(camera.get_script())
	another_camera.name = "FocusIsolationCamera"
	farm.add_child(another_camera)
	_check(another_camera.get("_focus_material") != shared_material, "Each god-view camera owns an independent focus material")
	another_camera.set("dof_blur_amount", 0.7)
	another_camera.call("update_follow")
	_check(not is_equal_approx(float(shared_material.get_shader_parameter("blur_amount")), 0.7), "Another camera cannot change this camera's blur")
	_check(not (another_camera.get_node("PlayerFocus") as CanvasLayer).visible, "Inactive cameras cannot blur the active camera")
	another_camera.queue_free()
	camera.set("depth_of_field_enabled", false)
	camera.call("update_follow")
	_check(not (camera.get_node("PlayerFocus") as CanvasLayer).visible, "Inspector switch disables the focus overlay")
	camera.set("depth_of_field_enabled", true)
	camera.call("update_follow")
	var bounds: Rect2 = camera.get("_bounds")
	var expected_bounds := Rect2()
	var first_mesh := true
	for node in farm.get_node("Ground/Terrain").find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var aabb := mesh.global_transform * mesh.get_aabb()
		var rect := Rect2(aabb.position.x, aabb.position.z, aabb.size.x, aabb.size.z)
		expected_bounds = rect if first_mesh else expected_bounds.merge(rect)
		first_mesh = false
	_check(bounds.is_equal_approx(expected_bounds), "Terrain bounds must match the actual island and exclude the sea")
	for resolution in [Vector2i(1152, 648), Vector2i(1024, 768), Vector2i(1680, 720)]:
		root.size = resolution
		await process_frame
		var center := root.get_visible_rect().size * 0.5
		for position in [Vector3(2, 0, -1), Vector3(-6, 0, -6), Vector3(10, 1, 4), Vector3(2, 2.5, -1)]:
			player.global_position = position
			await process_frame
			await process_frame
			var on_screen := camera.unproject_position(position + Vector3.UP * 0.8)
			_check(on_screen.distance_to(center) < 0.01, "Interior must stay centered at %s / %s" % [resolution, position])
			_check_focus(camera, player)
			if resolution == Vector2i(1152, 648) and position == Vector3(2, 0, -1):
				await _capture("center")
		# The stop distance grows with the orthographic view. Test the normal
		# boundary here; the outermost edges below exercise visibility protection.
		var edge_inset := camera.size * 0.45
		for position in [Vector3(bounds.position.x + edge_inset, 0, -1), Vector3(bounds.end.x - edge_inset, 0, -1), Vector3(2, 0, bounds.position.y + edge_inset), Vector3(2, 0, bounds.end.y - edge_inset)]:
			player.global_position = position
			camera.call("update_follow")
			var on_screen := camera.unproject_position(position + Vector3.UP * 0.8)
			_check(on_screen.distance_to(center) > 1.0, "Player must leave the center at the map edge")
			_check(root.get_visible_rect().has_point(on_screen), "Player must stay visible at the map edge: %s / %s" % [resolution, position])
			_check(camera.global_basis.is_equal_approx(fixed_basis), "Camera must keep its angle at the map edge")
			_check_focus(camera, player)
			var ground := Plane(Vector3.UP, position.y)
			var viewport_size := root.get_visible_rect().size
			for corner in [Vector2.ZERO, Vector2(viewport_size.x, 0), viewport_size, Vector2(0, viewport_size.y)]:
				var hit: Variant = ground.intersects_ray(camera.project_ray_origin(corner), camera.project_ray_normal(corner))
				_check(hit != null and bounds.grow(0.005).has_point(Vector2(hit.x, hit.z)), "Visible ground must remain within terrain at %s / %s" % [resolution, position])
			if resolution == Vector2i(1152, 648) and position.x > bounds.get_center().x:
				await _capture("east_edge")
		var west := bounds.position.x + 0.5
		var east := bounds.end.x - 0.5
		var north := bounds.position.y + 0.5
		var south := bounds.end.y - 0.5
		for position in [Vector3(west, 0, -1), Vector3(east, 0, -1), Vector3(2, 0, north), Vector3(2, 0, south), Vector3(west, 0, north), Vector3(east, 0, north), Vector3(west, 0, south), Vector3(east, 0, south)]:
			player.global_position = position
			camera.call("update_follow")
			var on_screen := camera.unproject_position(position + Vector3.UP * 0.8)
			var viewport_size := root.get_visible_rect().size
			var margin: Vector2 = camera.get("screen_margin") * viewport_size
			_check(Rect2(margin, viewport_size - 2.0 * margin).grow(0.01).has_point(on_screen), "Player must stay inside screen margins at %s / %s" % [resolution, position])
			_check(on_screen.distance_to(center) > 1.0, "Outer edge must allow the player to leave the center")
			_check(camera.global_basis.is_equal_approx(fixed_basis), "Camera must keep its angle at map corners")
			_check_focus(camera, player)
		print("CAMERA_EDGE_CHECKS_OK ", resolution)
	# Exercise the actual movement and per-frame camera update, not just teleports.
	player.global_position = Vector3(2, 0, -1)
	player.set_physics_process(true)
	Input.action_press("move_right")
	for frame in range(30):
		await process_frame
		# process_frame is emitted before Node._process; check after camera updates.
		await create_timer(0.0).timeout
		var projected := camera.unproject_position(player.global_position + Vector3.UP * 0.8)
		_check(projected.distance_to(root.get_visible_rect().size * 0.5) < 0.01, "Moving player must remain centered each frame")
		_check_focus(camera, player)
	Input.action_release("move_right")
	_check(player.global_position.distance_to(Vector3(2, 0, -1)) > 0.1, "Movement check must actually move the player")
	player.set_physics_process(false)
	player.global_position = Vector3(2, 0, -1)
	camera.call("update_follow")
	farm.call("_toggle_view")
	_check(root.get_camera_3d() == player.get_node("Head/FPCamera"), "First-person camera must become current")
	var fp_attributes := (player.get_node("Head/FPCamera") as Camera3D).attributes
	_check(fp_attributes == null, "First-person camera does not inherit god-view depth of field")
	camera.call("update_follow")
	_check(not (camera.get_node("PlayerFocus") as CanvasLayer).visible, "First-person view hides the oval focus overlay")
	player.global_position = Vector3(7, 0.4, -5)
	await process_frame
	farm.call("_toggle_view")
	_check(root.get_camera_3d() == camera, "God-view camera must become current again")
	var returned := camera.unproject_position(player.global_position + Vector3.UP * 0.8)
	_check(returned.distance_to(root.get_visible_rect().size * 0.5) < 0.01, "Returning from FP must use the new player position immediately")
	_check_focus(camera, player)
	player.global_position = start_position
	if "--capture" in OS.get_cmdline_user_args():
		root.size = Vector2i(1440, 900)
		farm.get_node("HUD").hide()
		var control := farm.get_node("FarmEnvironment")
		control.set("use_game_time", false)
		control.set("preview_hour", 10.5)
		control.set("weather", 1)
		control.snap_preview()
		player.call("_play_character_animation", "Idle")
		for animation in player.find_children("*", "AnimationPlayer", true, false):
			animation.advance(0.2)
			animation.pause()
		camera.set("depth_of_field_enabled", false)
		camera.call("update_follow")
		await _capture("overhead_dof_off")
		camera.set("depth_of_field_enabled", true)
		camera.call("update_follow")
		await _capture("overhead_dof_on")
		# Include scenery at several depths to judge the focus falloff.
		player.global_position = Vector3(-0.5, start_position.y, -1.0)
		camera.set("depth_of_field_enabled", false)
		camera.call("update_follow")
		await _capture("cabin_dof_off")
		camera.set("depth_of_field_enabled", true)
		camera.call("update_follow")
		await _capture("cabin_dof_on")
		var layer := camera.get_node("PlayerFocus") as CanvasLayer
		_check(layer.visible, "GPU capture uses the oval focus overlay")
		farm.get_node("HUD").show()
		await _capture("hud_dof_on")
		camera.set("depth_of_field_enabled", false)
		camera.call("update_follow")
		await _capture("hud_dof_off")
		farm.get_node("HUD").hide()
		camera.set("depth_of_field_enabled", true)
		camera.call("update_follow")
		var qa_camera := Camera3D.new()
		farm.add_child(qa_camera)
		qa_camera.make_current()
		camera.call("update_follow")
		_check(not layer.visible, "Temporary QA cameras do not inherit oval blur")
		camera.make_current()
		camera.call("update_follow")
		qa_camera.queue_free()
	if _failures.is_empty():
		print("FARM_CAMERA_OK: centering, bounds, aspect ratios, player focus, DOF isolation, FP round trip")
	quit(0 if _failures.is_empty() else 1)
