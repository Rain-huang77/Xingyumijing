extends SceneTree
## Verify acceleration, braking and momentum-preserving air steering.

var failures: PackedStringArray = []

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)

func _frames(count: int) -> void:
	for _i in count:
		await physics_frame
		await process_frame

func _run() -> void:
	var clock := root.get_node("GameClock")
	clock.set("paused", true)
	_check(change_scene_to_file("res://scenes/farm/farm.tscn") == OK, "Farm loads")
	await _frames(20)
	var farm := current_scene as Node3D
	var player := farm.get_node("Player") as CharacterBody3D
	player.set_process_unhandled_input(false)
	var tuning := root.get_node("TestTuning")
	tuning.set_value("walk_speed", 4.0)
	tuning.set_value("run_speed", 6.0)
	tuning.set_value("ground_accel", 22.0)
	tuning.set_value("ground_decel", 26.0)
	tuning.set_value("air_turn_rate", 8.0)
	_check(player.is_on_floor(), "Player starts grounded")
	Input.action_press("move_right")
	await _frames(1)
	var first_speed := Vector2(player.velocity.x, player.velocity.z).length()
	await _frames(10)
	var settled_speed := Vector2(player.velocity.x, player.velocity.z).length()
	_check(first_speed < settled_speed and settled_speed > 3.0, "Ground movement accelerates toward the target speed")
	Input.action_release("move_right")
	await _frames(1)
	var braking_speed := Vector2(player.velocity.x, player.velocity.z).length()
	await _frames(12)
	var stopped_speed := Vector2(player.velocity.x, player.velocity.z).length()
	_check(stopped_speed < braking_speed and stopped_speed < 0.2, "Ground movement brakes after input release")
	Input.action_press("move_right")
	await _frames(12)
	var before_jump := Vector3(player.velocity.x, 0.0, player.velocity.z)
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	var airborne_speed := Vector2(player.velocity.x, player.velocity.z).length()
	_check(airborne_speed > 2.5, "Jump keeps the pre-jump horizontal speed")
	Input.action_release("move_right")
	Input.action_press("move_up")
	await _frames(8)
	var turned_speed := Vector2(player.velocity.x, player.velocity.z).length()
	_check(absf(turned_speed - airborne_speed) < 0.35, "Air steering preserves horizontal speed magnitude")
	_check(not player.is_on_floor(), "Air steering test remains airborne")
	Input.action_release("move_up")
	await _frames(90)
	_check(player.is_on_floor(), "Momentum test lands")
	print("PLAYER_MOTION_MODEL_OK first=", first_speed, " settled=", settled_speed, " air=", airborne_speed, " turned=", turned_speed)
	quit(0 if failures.is_empty() else 1)
