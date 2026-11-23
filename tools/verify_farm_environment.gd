extends SceneTree
## Headless: forecast/save/time integration. Add -- --capture for GPU visual QA.

const OUTPUT := "res://.godot/qa/farm_environment"
var failures: PackedStringArray = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _capture(label: String) -> void:
	await _frames(18)
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(OUTPUT.path_join(label + ".png")) == OK, "Capture " + label)
	print("ENVIRONMENT_CAPTURE ", label, " fps=", Engine.get_frames_per_second())


func _run() -> void:
	root.size = Vector2i(1440, 900)
	var clock := root.get_node("GameClock")
	clock.set("paused", true)
	clock.set("minute", 540.0)
	_check(change_scene_to_file("res://scenes/farm/farm.tscn") == OK, "Farm loads")
	await _frames(3)
	var farm := current_scene
	var control := farm.get_node("FarmEnvironment")
	var env: Environment = farm.get_node("WorldEnvironment").environment
	var sun := farm.get_node("Sun") as DirectionalLight3D
	var ocean := farm.get_node("Ocean") as MeshInstance3D
	_check(ocean.mesh is ArrayMesh, "Ocean generates a mesh for geometric waves")
	var ocean_extent := ocean.mesh.get_aabb().size
	_check(is_equal_approx(ocean_extent.x, 4000.0) and is_equal_approx(ocean_extent.z, 4000.0), "Wave mesh preserves the 4 km sea extent")
	_check(env.sky.sky_material is ShaderMaterial, "Custom cloud sky replaces procedural sky")
	_check(not farm.has_node("SkyClouds"), "Legacy low clouds removed")
	_check(env.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR, "Predictable scene lighting")
	control.set("weather_seed", 126847)
	var first_forecasts: Array[int] = []
	var first_sunsets: Array[int] = []
	var types := {}
	var sunsets := {}
	for day in range(2, 29):
		for period in 2:
			var kind: int = control.forecast_for(day, 0, period)
			first_forecasts.append(kind)
			types[kind] = true
		var kind: int = control.sunset_for(day, 0)
		first_sunsets.append(kind)
		sunsets[kind] = true
	_check(types.size() == 4 and sunsets.size() == 3, "Seeded forecasts include all weather and sunset types")
	var save: Dictionary = farm.get_save_data()
	_check(save.has("environment") and save.environment.seed == 126847, "Farm save includes environment seed")
	control.set("weather_seed", 12)
	farm.apply_save_data(save)
	var i := 0
	for day in range(2, 29):
		for period in 2:
			_check(control.forecast_for(day, 0, period) == first_forecasts[i], "Forecast remains stable after save/load")
			i += 1
		_check(control.sunset_for(day, 0) == first_sunsets[day - 2], "Sunset remains stable after save/load")
	_check(not save.has("plots"), "Farm saves no longer contain removed farmland")
	farm.apply_save_data({"plots": ["bare", "tilled", "sprout"]})
	_check(control.get("weather_seed") == 126847, "Old farm saves without environment data remain compatible")
	control.set("use_game_time", false)
	control.set("preview_hour", 12.0)
	control.set("weather", 1)
	control.snap_preview()
	_check(sun.light_energy > 1.0, "Sunny midday is lit")
	_check(env.fog_depth_begin >= 90.0 and not env.glow_enabled, "Overhead farm keeps clear foreground")
	control.set_first_person(true)
	_check(env.fog_depth_begin >= 60.0, "FP clear-weather fog starts beyond the farm")
	var lit_energy := sun.light_energy
	control.set("weather", 4)
	control.snap_preview()
	_check(sun.light_energy < lit_energy * 0.5, "Rain softens direct sunlight")
	_check(control.get_node("Rain").emitting, "Rain preset emits particles")
	_check(env.fog_depth_begin >= 40.0, "Rain leaves nearby farm readable")
	control.set("weather", 1)
	control.set("preview_hour", 22.0)
	control.snap_preview()
	_check(sun.light_energy < 0.01 and control.get_node("Moon").light_energy > 0.1, "Night uses moonlight")
	_check(env.ambient_light_energy >= 0.2, "Night maintains playable visibility")
	# Runtime clock edits use a separate visual hour and transition smoothly.
	control.set("use_game_time", true)
	clock.set("paused", true)
	clock.set("minute", 22.0 * 60.0)
	control.call("_process", 0.01)
	var night_energy := sun.light_energy
	clock.set("minute", 10.5 * 60.0)
	control.call("_process", 0.01)
	var transition_energy := sun.light_energy
	_check(absf(transition_energy - night_energy) < 0.8, "Night-to-day edit does not jump to full daylight")
	control.call("_process", 5.0)
	_check(sun.light_energy > transition_energy, "Daylight catches up after the transition")
	clock.set("minute", 22.0 * 60.0)
	control.call("_process", 0.01)
	var dusk_transition_energy := sun.light_energy
	_check(absf(dusk_transition_energy - sun.light_energy) < 0.01, "Day-to-night transition starts from the current visual state")
	clock.set("paused", false)
	control.set("use_game_time", false)
	control.set("preview_hour", 18.4)
	control.set("sunset", 3)
	control.snap_preview()
	var sky := env.sky.sky_material as ShaderMaterial
	control.set("sun_angular_radius", 0.012)
	control.set("cloud_rim_strength", 0.8)
	control.set("wave_strength", 0.7)
	control.refresh_environment()
	_check(is_equal_approx(float(sky.get_shader_parameter("sun_angular_radius")), 0.012), "Inspector sun size reaches the sky")
	_check(is_equal_approx(float(ocean.get_active_material(0).get_shader_parameter("sun_angular_radius")), 0.012), "Solar reflection uses the displayed sun size")
	_check(is_equal_approx(float(sky.get_shader_parameter("cloud_rim_strength")), 0.8), "Inspector rim strength reaches the sky")
	_check(is_equal_approx(float(ocean.get_active_material(0).get_shader_parameter("wave_strength")), 0.7), "Inspector wave strength reaches the ocean")
	control.set("sun_angular_radius", 0.010)
	control.set("cloud_rim_strength", 1.0)
	control.set("wave_strength", 1.0)
	_check(float(sky.get_shader_parameter("fire_amount")) > 0.9, "Fiery clouds appear at sunset")
	control.set("preview_hour", 12.0)
	control.snap_preview()
	_check(float(sky.get_shader_parameter("fire_amount")) < 0.001, "No fiery clouds at midday")
	control.set("preview_hour", 6.1)
	control.set("sunset", 1)
	control.snap_preview()
	var ocean_material := farm.get_node("Ocean").get_active_material(0) as ShaderMaterial
	var sun_direction: Vector3 = sky.get_shader_parameter("sun_direction")
	_check(float(sky.get_shader_parameter("sunrise_amount")) > 0.99, "Clear dawn uses the seaside sunrise palette")
	_check(sun_direction.y > 0.02 and sun_direction.y < 0.09, "Early sun remains just above the horizon")
	_check(sun_direction.is_equal_approx(ocean_material.get_shader_parameter("sun_direction")), "Sky and water share the actual sun direction")
	_check(float(ocean_material.get_shader_parameter("sun_reflection_strength")) > 0.9, "Clear sunrise reflects on the ocean")
	control.set("preview_hour", 5.9)
	control.snap_preview()
	_check(float(ocean_material.get_shader_parameter("sun_reflection_strength")) > 0.7, "Reflection is already visible when the sun emerges")
	control.set("weather", 4)
	control.snap_preview()
	_check(float(ocean_material.get_shader_parameter("sun_reflection_strength")) < 0.001, "Rain hides the clear-sky sun reflection")
	control.set("weather", 1)
	for hour in [0.0, 4.0, 10.0, 12.0, 22.0, 25.0]:
		control.set("preview_hour", hour)
		control.snap_preview()
		_check(float(sky.get_shader_parameter("sunrise_amount")) < 0.001, "Sunrise is confined to the morning window")
	control.set("use_game_time", true)
	clock.set("minute", 25.0 * 60.0)
	_check(is_equal_approx(float(control.call("_hour")), 1.0), "After-midnight game time maps to night")
	clock.set("minute", 9.0 * 60.0)
	control.set("weather", 1)
	control.snap_preview()
	control.set("weather", 4)
	var before: Vector3 = control.get("_state")
	var wind: Vector2 = control.get("_wind")
	var wave_time: float = control.get("_ocean_time")
	control.call("_process", 1.0)
	_check(control.get("_state") == before and control.get("_wind") == wind, "Clock pause freezes forecast transitions and wind")
	_check(is_equal_approx(float(control.get("_ocean_time")), wave_time), "Clock pause freezes waves")
	clock.set("paused", false)
	control.call("_process", 1.0)
	_check(is_equal_approx(float(ocean_material.get_shader_parameter("ocean_time")), wave_time + 1.0), "Waves advance smoothly when the clock resumes")
	var after: Vector3 = control.get("_state")
	_check(after.z > before.z and after.z < 0.1, "Weather transition progresses gradually")
	clock.set("paused", true)
	var scene_seed: int = control.get("weather_seed")
	var saved_wave_time: float = control.get_save_data().ocean_time
	root.get_node("SaveSystem").capture_session()
	_check(change_scene_to_file("res://scenes/farm/farm.tscn") == OK, "Farm reloads")
	await _frames(3)
	farm = current_scene
	control = farm.get_node("FarmEnvironment")
	env = farm.get_node("WorldEnvironment").environment
	_check(int(control.get("weather_seed")) == scene_seed, "Leaving and reentering the farm retains its forecast seed")
	_check(is_equal_approx(float(control.get("_ocean_time")), saved_wave_time), "Reentering the farm preserves wave phase")
	var legacy_environment: Dictionary = control.get_save_data()
	legacy_environment.erase("ocean_time")
	control.apply_save_data(legacy_environment)
	_check(is_zero_approx(float(control.get("_ocean_time"))), "Old environment saves initialize wave phase")
	control.set("use_game_time", false)
	if "--capture" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute(OUTPUT)
		farm.get_node("HUD").hide()
		var player := farm.get_node("Player") as CharacterBody3D
		player.set_physics_process(false)
		var camera := Camera3D.new()
		farm.add_child(camera)
		camera.fov = 58.0
		camera.far = 1500.0
		camera.cull_mask = 5
		camera.position = Vector3(52, 17, 56)
		camera.look_at(Vector3(0, 7, 0))
		camera.make_current()
		control.set_first_person(true)
		# Near eye level at the eastern coast, facing the real early-morning sun.
		control.set("preview_hour", 6.0)
		control.set("weather", 1)
		control.snap_preview()
		var sunrise_dir: Vector3 = env.sky.sky_material.get_shader_parameter("sun_direction")
		var sea_direction := Vector3(sunrise_dir.x, 0.0, sunrise_dir.z).normalized()
		camera.position = sea_direction * 39.0 + Vector3.UP * -3.05
		camera.look_at(camera.position + sea_direction * 200.0 + Vector3.UP * 11.0)
		camera.fov = 56.0
		await _capture("sunrise_sea")
		control.set("preview_hour", 5.9)
		control.snap_preview()
		await _capture("sunrise_early")
		control.set("preview_hour", 6.0)
		control.snap_preview()
		# Deterministic wave phases: clock and sky remain fixed for comparison.
		control.set("_ocean_time", 1.2)
		control.refresh_environment()
		await _capture("sunrise_waves_later")
		if "--wave-preview" in OS.get_cmdline_user_args():
			var frame_folder := OUTPUT.path_join("wave_frames")
			DirAccess.make_dir_recursive_absolute(frame_folder)
			for frame in 48:
				control.set("_ocean_time", float(frame) / 12.0)
				control.refresh_environment()
				await _frames(2)
				await RenderingServer.frame_post_draw
				_check(root.get_texture().get_image().save_png(frame_folder.path_join("%03d.png" % frame)) == OK, "Wave preview frame")
			print("ENVIRONMENT_WAVE_PREVIEW frames=48 fps=12")
		control.set("_ocean_time", 0.0)
		control.refresh_environment()
		var cloud_direction := sea_direction.rotated(Vector3.UP, deg_to_rad(35.0))
		camera.look_at(camera.position + cloud_direction * 200.0 + Vector3.UP * 35.0)
		await _capture("sunrise_cloud_rim")
		camera.look_at(camera.position - sea_direction * 200.0 + Vector3.UP * 11.0)
		await _capture("sunrise_away")
		camera.look_at(camera.position + sea_direction * 200.0 + Vector3.UP * 11.0)
		control.set("preview_hour", 6.75)
		control.snap_preview()
		await _capture("sunrise_later")
		control.set("preview_hour", 6.1)
		control.set("weather", 4)
		control.snap_preview()
		await _capture("sunrise_rain")
		camera.fov = 58.0
		camera.position = Vector3(52, 17, 56)
		camera.look_at(Vector3(0, 7, 0))
		control.set("preview_hour", 6.1)
		control.set("weather", 1)
		control.snap_preview()
		await _capture("sunrise_island")
		for scenario in [
			["day", 10.5, 1, 1], ["cloudy", 12.0, 2, 1],
			["sunset", 18.3, 2, 2], ["fiery_sunset", 18.5, 2, 3],
			["overcast", 12.0, 3, 1], ["rain", 12.0, 4, 1], ["night", 22.0, 1, 1]
		]:
			control.set("preview_hour", scenario[1])
			control.set("weather", scenario[2])
			control.set("sunset", scenario[3])
			control.snap_preview()
			await _capture(scenario[0])
		# Warm the pipeline before timing the animated sky, rather than shader startup.
		control.set("preview_hour", 10.5)
		control.set("weather", 1)
		control.snap_preview()
		clock.set("paused", false)
		await _frames(60)
		var benchmark_start := Time.get_ticks_usec()
		await _frames(180)
		print("ENVIRONMENT_RENDER_SAMPLE average_fps=", 180000000.0 / float(Time.get_ticks_usec() - benchmark_start))
		clock.set("paused", true)
		control.set("preview_hour", 10.5)
		control.set("weather", 1)
		control.snap_preview()
		control.set_first_person(false)
		farm.get_node("Camera3D").make_current()
		await _capture("overhead")
		farm.call("_toggle_view")
		player.rotation_degrees.y = 35.0
		player.get_node("Head").rotation_degrees.x = 10.0
		await _capture("first_person")
		control.set("weather", 4)
		control.snap_preview()
		await _frames(45)
		await _capture("rain_first_person")
		camera.queue_free()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("FARM_ENVIRONMENT_OK" if failures.is_empty() else "FARM_ENVIRONMENT_FAILED " + str(failures))
	quit(0 if failures.is_empty() else 1)

