extends SceneTree
## Regression for horizontal Right-drag orbit, inertia and camera/menu mouse ownership.
## Run with a native display (no --headless):
## godot --path <project> --script res://tools/verify_farm_orbit.gd
## Headless cannot own a captured pointer, so it cannot verify drag ownership.

var _failures: PackedStringArray = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures.append(message)
		push_error(message)


func _Right(camera: Camera3D, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = pressed
	event.position = root.get_visible_rect().size * 0.5
	# Deliver to the same callbacks used by the native input pipeline. The press
	# is unhandled-only; release is handled before GUI so it also works over UI.
	camera.call("_unhandled_input" if pressed else "_input", event)


func _motion(camera: Camera3D, pixels: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.relative = pixels
	event.screen_relative = pixels
	event.button_mask = MOUSE_BUTTON_MASK_RIGHT
	camera.call("_input", event)


func _key(farm: Node, action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	farm.call("_unhandled_input", event)


func _yaw(camera: Camera3D) -> float:
	return float(camera.get("_orbit_yaw"))


func _check_focus(camera: Camera3D, player: Node3D) -> void:
	var material := camera.get("_focus_material") as ShaderMaterial
	var focus := player.global_position + Vector3.UP * float(camera.get("focus_height"))
	var viewport_size := root.get_visible_rect().size
	var offset: Vector2 = camera.get("dof_center_offset")
	var shader_center: Vector2 = material.get_shader_parameter("focus_center")
	var expected := camera.unproject_position(focus) + offset * viewport_size.y
	_check((shader_center * viewport_size).distance_to(expected) < 0.02, "Focus ellipse tracks the player after orbit and at map boundaries")


func _check_orbit_pose(camera: Camera3D, player: Node3D, centered: bool) -> void:
	var focus := player.global_position + Vector3.UP * float(camera.get("focus_height"))
	var offset := camera.global_position - focus
	var height := float(camera.get("orbit_height"))
	var pitch := deg_to_rad(float(camera.get("view_pitch_degrees")))
	_check(absf(offset.y - height) < 0.0001, "Orbit preserves camera height above the player")
	_check(absf(camera.global_rotation.x - pitch) < 0.00001, "Orbit preserves the configured pitch")
	_check(absf(camera.global_rotation.z) < 0.00001, "Orbit never introduces roll")
	var projected := camera.unproject_position(focus)
	var viewport_size := root.get_visible_rect().size
	if centered:
		var radius := height / -tan(pitch)
		_check(absf(Vector2(offset.x, offset.z).length() - radius) < 0.001, "Interior orbit keeps a fixed horizontal radius")
		_check(projected.distance_to(viewport_size * 0.5) < 0.02, "Interior orbit stays centered on the player")
	else:
		var margins: Vector2 = camera.get("screen_margin") * viewport_size
		_check(Rect2(margins, viewport_size - margins * 2.0).grow(0.03).has_point(projected), "Rotating at the island boundary keeps the player in the safe screen area")
	_check_focus(camera, player)


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("FARM_ORBIT_REQUIRES_DISPLAY: run without --headless to test mouse capture and release")
		quit(2)
		return
	root.size = Vector2i(1440, 900)
	root.get_node("GameClock").set("paused", true)
	_check(change_scene_to_file("res://scenes/farm/farm.tscn") == OK, "Farm loads for orbit verification")
	await process_frame
	await process_frame
	var farm := current_scene as Node3D
	var camera := farm.get_node("Camera3D") as Camera3D
	var player := farm.get_node("Player") as CharacterBody3D
	var inventory := farm.get_node("InventoryPanel") as CanvasLayer
	var pause_menu := farm.get_node("PauseMenu") as CanvasLayer
	player.set_physics_process(false)
	player.global_position = Vector3(0, 0, 0)
	camera.call("update_follow")
	_check(is_equal_approx(float(camera.get("view_pitch_degrees")), -40.0), "God camera is tilted up by 10 degrees from the old -50 degree view")
	_check(absf(float(camera.get("orbit_height")) - 30.0 * sin(deg_to_rad(50.0))) < 0.0001, "The new pitch retains the previous camera height")
	_check_orbit_pose(camera, player, true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var initial_yaw := _yaw(camera)
	_motion(camera, Vector2(100, 80))
	_check(is_equal_approx(_yaw(camera), initial_yaw), "Mouse motion without Right drag does not orbit")
	_Right(camera, true)
	_check(bool(camera.get("_orbit_dragging")) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "Right press begins orbit and captures the pointer")
	_motion(camera, Vector2(160, 0))
	_check(absf(angle_difference(initial_yaw, _yaw(camera))) > 0.1, "Horizontal drag rotates the camera")
	var after_horizontal := _yaw(camera)
	_motion(camera, Vector2(0, 200))
	_check(is_equal_approx(_yaw(camera), after_horizontal), "Vertical mouse motion does not change yaw")
	_check_orbit_pose(camera, player, true)
	_Right(camera, false)
	var release_yaw := _yaw(camera)
	var release_speed := absf(float(camera.get("_orbit_yaw_velocity")))
	_check(not bool(camera.get("_orbit_dragging")) and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Right release ends drag and restores the pointer")
	_check(release_speed > 0.01, "Fast drag leaves angular velocity after release")
	await process_frame
	var inertia_yaw := _yaw(camera)
	var damped_speed := absf(float(camera.get("_orbit_yaw_velocity")))
	_check(not is_equal_approx(inertia_yaw, release_yaw), "Camera continues rotating briefly after release")
	_check(damped_speed < release_speed, "Released Right-drag velocity is damped")
	camera.call("cancel_orbit")
	_motion(camera, Vector2(300, 0))
	_check(is_equal_approx(_yaw(camera), inertia_yaw), "Motion after release does not rotate")
	var bounds: Rect2 = camera.get("_bounds")
	for degrees in [0.0, 90.0, 180.0, 270.0]:
		# Reach each heading through an actual drag rather than setting rotation.
		player.global_position = Vector3(0, 0, 0)
		_Right(camera, true)
		var delta := angle_difference(_yaw(camera), deg_to_rad(degrees))
		_motion(camera, Vector2(-rad_to_deg(delta) / float(camera.get("orbit_sensitivity")), 113))
		_Right(camera, false)
		_check_orbit_pose(camera, player, true)
		var forward := -camera.global_basis.z
		forward.y = 0
		var expected_forward := forward.normalized()
		var move_forward: Vector3 = player.call("_move_dir", Vector2.UP)
		var move_right: Vector3 = player.call("_move_dir", Vector2.RIGHT)
		_check(move_forward.distance_to(expected_forward) < 0.0001, "W movement follows the rotated camera")
		_check(move_right.distance_to(camera.global_basis.x.normalized()) < 0.0001, "D movement follows the rotated camera")
		for position in [Vector3(bounds.position.x + 0.5, 0, bounds.position.y + 0.5), Vector3(bounds.end.x - 0.5, 0, bounds.position.y + 0.5), Vector3(bounds.position.x + 0.5, 0, bounds.end.y - 0.5), Vector3(bounds.end.x - 0.5, 0, bounds.end.y - 0.5)]:
			player.global_position = position
			camera.call("update_follow")
			_check_orbit_pose(camera, player, false)
	player.global_position = Vector3(0, 0, 0)
	camera.call("update_follow")
	_Right(camera, true)
	_key(farm, &"open_inventory")
	_check(inventory.visible and not bool(camera.get("_orbit_dragging")), "Opening inventory cancels orbit")
	_check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Inventory receives a visible pointer")
	_Right(camera, true)
	_check(not bool(camera.get("_orbit_dragging")), "Inventory blocks new camera drags")
	inventory.call("close")
	_Right(camera, true)
	_key(farm, &"pause_menu")
	_check(paused and pause_menu.visible and not bool(camera.get("_orbit_dragging")), "Escape cancels orbit before pausing the scene tree")
	_check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Pause menu releases the pointer")
	_Right(camera, true)
	_check(not bool(camera.get("_orbit_dragging")), "Paused game blocks new orbit drags")
	pause_menu.call("_on_resume")
	_Right(camera, true)
	var retained_yaw := _yaw(camera)
	_key(farm, &"shift_view")
	_check(root.get_camera_3d() == player.get_node("Head/FPCamera"), "Shift activates first person")
	_check(not bool(camera.get("_orbit_dragging")) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "Switching to FP cancels orbit without releasing FP capture")
	_Right(camera, true)
	_motion(camera, Vector2(120, 30))
	_Right(camera, false)
	_check(is_equal_approx(_yaw(camera), retained_yaw) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "Right mouse cannot interfere with the FP camera or its pointer")
	var overlay := camera.get_node("PlayerFocus") as CanvasLayer
	camera.call("update_follow")
	_check(not overlay.visible, "Orbit camera focus is absent in first person")
	_key(farm, &"shift_view")
	_check(root.get_camera_3d() == camera and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Returning to god view restores a visible pointer")
	_check(is_equal_approx(_yaw(camera), retained_yaw), "God view retains the player's last chosen yaw")
	_check_orbit_pose(camera, player, true)
	_Right(camera, true)
	root.focus_exited.emit()
	_check(not bool(camera.get("_orbit_dragging")) and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Losing window focus cancels orbit and releases capture")
	_Right(camera, true)
	_check(bool(camera.get("_orbit_dragging")), "Exit cleanup starts with an active drag")
	farm.queue_free()
	await process_frame
	await process_frame
	_check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Leaving the scene during a drag releases capture")
	print("FARM_ORBIT_OK: fixed height and pitch, drag input, all headings, boundaries, movement, focus, menu/FP/focus-loss/exit cleanup" if _failures.is_empty() else "FARM_ORBIT_FAILED: " + str(_failures.size()))
	quit(0 if _failures.is_empty() else 1)
