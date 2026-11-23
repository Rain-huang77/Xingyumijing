extends SceneTree
## No save writes. Add -- --capture for close-up and actual god-view screenshots.

const OUTPUT := "res://.godot/qa/cabin_lantern"
var failures: PackedStringArray = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _capture(label: String) -> void:
	await _frames(12)
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png(OUTPUT.path_join(label + ".png"))
	_check(error == OK, "Save lantern capture " + label)
	print("LANTERN_CAPTURE ", label)


func _run() -> void:
	root.size = Vector2i(1440, 900)
	var clock := root.get_node("GameClock")
	clock.set("paused", true)
	_check(change_scene_to_file("res://scenes/farm/farm.tscn") == OK, "Farm loads with its lantern")
	await _frames(3)
	var farm := current_scene as Node3D
	var control := farm.get_node("FarmEnvironment")
	var cabin := farm.get_node("Cabin") as Node3D
	var lantern := cabin.get_node("DoorLantern")
	var light := lantern.get_node("Light") as OmniLight3D
	var glass := lantern.get_node("GlassGlow") as MeshInstance3D
	var glass_material := glass.material_override as StandardMaterial3D
	var player := farm.get_node("Player") as CharacterBody3D
	player.set_physics_process(false)
	control.set("use_game_time", false)
	control.set("weather", 1)
	for hour in [8.0, 12.0, 18.8]:
		control.set("preview_hour", hour)
		control.snap_preview()
		_check(not light.visible and is_zero_approx(light.light_energy) and not glass.visible, "Daytime lantern is off at " + str(hour))
	control.set("preview_hour", 19.3)
	control.snap_preview()
	var half_energy := light.light_energy
	_check(half_energy > 0.1 and half_energy < float(lantern.get("brightness")) * 0.9, "Lantern fades on through dusk")
	for hour in [20.0, 22.0, 25.0, 2.0]:
		control.set("preview_hour", hour)
		control.snap_preview()
		_check(light.visible and is_equal_approx(light.light_energy, float(lantern.get("brightness"))), "Lantern stays on at night and after midnight")
		_check(glass.visible and glass_material.emission_energy_multiplier > 0.0, "Only the separate glass glows at night")
	control.set("preview_hour", 6.05)
	control.snap_preview()
	_check(light.light_energy > 0.1 and light.light_energy < float(lantern.get("brightness")) * 0.9, "Lantern fades out through dawn")
	control.set("use_game_time", true)
	clock.set("minute", 22.0 * 60.0)
	control.refresh_environment()
	_check(light.visible and is_equal_approx(light.light_energy, float(lantern.get("brightness"))), "Actual game time turns on the lantern")
	clock.set("minute", 12.0 * 60.0)
	control.refresh_environment()
	_check(not light.visible, "Actual daytime turns off the lantern")
	_check(light.omni_range >= 2.5 and light.omni_range <= 3.5, "Small lantern range stays local to the porch")
	_check(light.shadow_enabled and light.omni_attenuation > 1.0, "Lantern uses shadows and local falloff")
	_check(light.light_color.r > light.light_color.b, "Lantern uses warm light")
	_check(glass.mesh.get_aabb().size.length() < 0.5, "Glow geometry covers only the small lantern glass")
	_check(glass.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "Glass glow does not occlude its own illumination")
	var original_material := glass.material_override
	var second_lantern := (load("res://scenes/farm/cabin_lantern.tscn") as PackedScene).instantiate()
	farm.add_child(second_lantern)
	second_lantern.set_night_amount(0.0)
	_check(second_lantern.get_node("GlassGlow").material_override != original_material, "Lantern instances own independent glow materials")
	second_lantern.queue_free()
	if "--capture" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute(OUTPUT)
		control.set("use_game_time", false)
		farm.get_node("HUD").hide()
		var camera := Camera3D.new()
		farm.add_child(camera)
		camera.cull_mask = 5
		camera.fov = 46.0
		camera.global_position = cabin.to_global(Vector3(4.2, 3.6, 6.3))
		camera.look_at(cabin.to_global(Vector3(-0.3, 1.5, 0.6)))
		camera.make_current()
		player.hide()
		control.set("preview_hour", 12.0)
		control.snap_preview()
		await _capture("day")
		control.set("preview_hour", 19.3)
		control.snap_preview()
		await _capture("dusk")
		control.set("preview_hour", 22.0)
		control.snap_preview()
		await _capture("night_on")
		lantern.set_night_amount(0.0)
		# Temporarily suppress refresh so this one image has identical night lighting.
		control.set_process(false)
		await _capture("night_off")
		control.set_process(true)
		control.snap_preview()
		camera.global_position = cabin.to_global(Vector3(-4.5, 3.2, -5.0))
		camera.look_at(cabin.to_global(Vector3(0, 1.5, -0.3)))
		await _capture("rear_night_on")
		control.set_process(false)
		lantern.set_night_amount(0.0)
		await _capture("rear_night_off")
		control.set_process(true)
		control.snap_preview()
		player.show()
		player.global_position = cabin.to_global(Vector3(0.2, 0.35, 2.8))
		var god_camera := farm.get_node("Camera3D") as Camera3D
		god_camera.make_current()
		god_camera.call("update_follow")
		await _capture("overhead_night")
		farm.call("_toggle_view")
		player.rotation = Vector3.ZERO
		player.get_node("Head").rotation = Vector3.ZERO
		await _capture("first_person_night")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("CABIN_LANTERN_OK" if failures.is_empty() else "CABIN_LANTERN_FAILED " + str(failures))
	quit(0 if failures.is_empty() else 1)
