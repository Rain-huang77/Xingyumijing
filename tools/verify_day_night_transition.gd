extends SceneTree

var failures: PackedStringArray = []

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)

func _run() -> void:
	var clock := root.get_node("GameClock")
	clock.set("paused", true)
	_check(change_scene_to_file("res://scenes/farm/farm.tscn") == OK, "Farm loads")
	await process_frame
	await process_frame
	var farm := current_scene as Node3D
	var control := farm.get_node("FarmEnvironment")
	var sun := farm.get_node("Sun") as DirectionalLight3D
	var env := farm.get_node("WorldEnvironment").environment as Environment
	clock.set("minute", 22.0 * 60.0)
	control.call("_process", 0.2)
	await process_frame
	var night_visual := float(control.get("_visual_hour"))
	var night_energy := sun.light_energy
	clock.set("minute", 10.5 * 60.0)
	control.call("_process", 0.2)
	await process_frame
	var transition_visual := float(control.get("_visual_hour"))
	var transition_energy := sun.light_energy
	_check(absf(transition_visual - night_visual) > 0.01 and absf(transition_visual - 10.5) > 0.1, "Night-to-day visual time moves gradually")
	_check(absf(transition_energy - night_energy) < 0.8, "Night-to-day lighting does not jump")
	control.call("_process", 5.0)
	await process_frame
	_check(absf(float(control.get("_visual_hour")) - 10.5) < 0.1, "Daylight catches up to the target time")
	_check(sun.light_energy > transition_energy, "Daylight becomes brighter after the transition")
	var day_energy := sun.light_energy
	clock.set("minute", 22.0 * 60.0)
	control.call("_process", 0.2)
	await process_frame
	_check(absf(sun.light_energy - day_energy) < 0.8, "Day-to-night lighting does not jump")
	_check(env.ambient_light_energy > 0.0, "Night transition keeps ambient light valid")
	print("DAY_NIGHT_TRANSITION_OK night=", night_visual, " intermediate=", transition_visual, " target=", control.get("_target_hour"))
	quit(0 if failures.is_empty() else 1)
