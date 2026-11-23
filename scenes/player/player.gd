extends CharacterBody3D
## 3D 玩家（GDO2026 shift 玩法）— 双视角：
## 上帝模式（默认）：正交俯视相机（farm 场景持有），移动 = 屏幕方向投影，身体朝移动方向；
## 第一人称：Head/FPCamera（透视），鼠标转向（yaw 转身体，pitch 转 head），WASD 面向移动。
## 右 Shift 由 farm.gd 统一处理并调用 set_fp_mode()；左 Shift 用于奔跑。

signal view_changed(is_fp: bool)

const SPEED := 4.0
const RUN_SPEED := 6.0
const RUN_ANIMATION_RATE := 0.75
const JUMP_SPEED := 5.6
const GRAVITY := 16.0
const DEFAULT_JUMP_HEIGHT := 0.98
const DEFAULT_GROUND_ACCEL := 22.0
const DEFAULT_GROUND_DECEL := 26.0
const DEFAULT_AIR_ACCEL := 7.0
const DEFAULT_AIR_TURN_RATE := 8.0
const COYOTE_TIME := 0.10
const JUMP_BUFFER_TIME := 0.12
const MOUSE_SENS := 0.0025
const PITCH_LIMIT_DEG := 85.0
const TURN_SPEED := 12.0

var is_fp := false
var _busy := false ## 兼容旧农活接口（farm.gd 调用 play_farmwork）

@onready var head: Node3D = $Head
@onready var fp_camera: Camera3D = $Head/FPCamera
@onready var world_model: Node3D = $WorldModel
@onready var fp_view: Node3D = $Head/FPCamera/FPView

var _world_animation: AnimationPlayer
var _fp_animation: AnimationPlayer
var _animation_state := ""
var _jump_active := false
var _landing_time := 0.0
var _coyote_timer := 0.0
var _jump_buffer_timer := 0.0
const JUMP_TAKEOFF_TIME := 1.0
const JUMP_LANDING_TIME := 1.53


func _ready() -> void:
	add_to_group("player")
	floor_snap_length = 0.25
	floor_max_angle = deg_to_rad(45.0)
	safe_margin = 0.03
	floor_stop_on_slope = true
	fp_camera.current = false
	fp_camera.cull_mask = 1 | 2
	## Keep the complete body in the world for lighting/shadows. The first-person
	## camera excludes layer 4, so the body cannot intersect the view.
	_set_visual_layers(world_model, 4)
	_set_visual_layers(fp_view, 2)
	_disable_viewmodel_shadows(fp_view)
	_world_animation = _find_animation_player(world_model)
	_fp_animation = _find_animation_player(fp_view)
	for player in [_world_animation, _fp_animation]:
		for clip in ["Idle", "Walk", "Run"]:
			_set_animation_loop(player, clip)
	_play_character_animation("Idle")
	set_fp_mode(false)


func set_fp_mode(v: bool) -> void:
	is_fp = v
	fp_camera.current = v
	## WorldModel remains visible so it still casts a full-body shadow in FP.
	## Its layer is excluded by FPCamera.cull_mask instead of hiding the node.
	world_model.visible = true
	fp_view.visible = v
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if v else Input.MOUSE_MODE_VISIBLE
	view_changed.emit(v)


func _set_visual_layers(root: Node, mask: int) -> void:
	## Imported scene roots are containers; apply render layers to their meshes.
	if root is VisualInstance3D:
		(root as VisualInstance3D).layers = mask
	for child in root.get_children():
		_set_visual_layers(child, mask)


func _find_animation_player(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root as AnimationPlayer
	for child in root.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null


func _disable_viewmodel_shadows(root: Node) -> void:
	if root is GeometryInstance3D:
		(root as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in root.get_children():
		_disable_viewmodel_shadows(child)


func _set_animation_loop(player: AnimationPlayer, animation_name: String) -> void:
	if player == null:
		return
	for library_name in player.get_animation_library_list():
		var library := player.get_animation_library(library_name)
		if library.has_animation(animation_name):
			library.get_animation(animation_name).loop_mode = Animation.LOOP_LINEAR


func _play_character_animation(animation_name: String) -> void:
	if _animation_state == animation_name:
		return
	if _play_animation(_world_animation, animation_name):
		_animation_state = animation_name
		# Full-body jump raises hands overhead; keep the camera arms in their
		# relaxed pose, instead of carrying that overhead gesture into the view.
		_play_animation(_fp_animation, "Idle" if animation_name == "Jump" else animation_name)
		_world_animation.speed_scale = 1.0
		_fp_animation.speed_scale = 1.0


func _play_animation(player: AnimationPlayer, animation_name: String) -> bool:
	if player == null:
		push_error("Character is missing its AnimationPlayer")
		return false
	for library_name in player.get_animation_library_list():
		var library := player.get_animation_library(library_name)
		if library.has_animation(animation_name):
			var full_name := animation_name if library_name.is_empty() else library_name + "/" + animation_name
			player.play(StringName(full_name), 0.15)
			return true
	push_error("Character animation not found: " + animation_name)
	return false


func _unhandled_input(event: InputEvent) -> void:
	if not is_fp:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotation.y -= event.relative.x * MOUSE_SENS
		head.rotation.x = clampf(
			head.rotation.x - event.relative.y * MOUSE_SENS,
			-deg_to_rad(PITCH_LIMIT_DEG), deg_to_rad(PITCH_LIMIT_DEG)
		)


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var dir := _move_dir(input)
	var running := Input.is_action_pressed("sprint") and input.length() > 0.1
	var tuning := get_node_or_null("/root/TestTuning")
	var walk_speed := float(tuning.get_value("walk_speed", SPEED)) if tuning != null else SPEED
	var run_speed := float(tuning.get_value("run_speed", RUN_SPEED)) if tuning != null else RUN_SPEED
	var gravity := float(tuning.get_value("gravity", GRAVITY)) if tuning != null else GRAVITY
	var jump_height := float(tuning.get_value("jump_height", DEFAULT_JUMP_HEIGHT)) if tuning != null else DEFAULT_JUMP_HEIGHT
	var ground_accel := float(tuning.get_value("ground_accel", DEFAULT_GROUND_ACCEL)) if tuning != null else DEFAULT_GROUND_ACCEL
	var ground_decel := float(tuning.get_value("ground_decel", DEFAULT_GROUND_DECEL)) if tuning != null else DEFAULT_GROUND_DECEL
	var air_accel := float(tuning.get_value("air_accel", DEFAULT_AIR_ACCEL)) if tuning != null else DEFAULT_AIR_ACCEL
	var air_turn_rate := float(tuning.get_value("air_turn_rate", DEFAULT_AIR_TURN_RATE)) if tuning != null else DEFAULT_AIR_TURN_RATE
	var jump_speed := sqrt(2.0 * gravity * jump_height)
	var speed := run_speed if running else walk_speed
	var was_on_floor := is_on_floor()
	if was_on_floor:
		_coyote_timer = COYOTE_TIME
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
	if Input.is_action_just_pressed("jump"):
		_jump_buffer_timer = JUMP_BUFFER_TIME
	else:
		_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)

	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	if was_on_floor:
		if dir.length_squared() > 0.001:
			horizontal = horizontal.move_toward(dir * speed, ground_accel * delta)
		else:
			horizontal = horizontal.move_toward(Vector3.ZERO, ground_decel * delta)
	else:
		horizontal = _apply_air_control(horizontal, dir, speed, air_accel, air_turn_rate, delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	var jumped := _jump_buffer_timer > 0.0 and _coyote_timer > 0.0 and not _busy
	if jumped:
		velocity.y = jump_speed
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0
		_jump_active = true
		_landing_time = 0.0
		_animation_state = ""
		_play_character_animation("Jump")
		_world_animation.seek(JUMP_TAKEOFF_TIME, true)
	elif was_on_floor and velocity.y < 0.0:
		# Keep the capsule attached to gentle slopes while floor snapping works.
		velocity.y = -0.5
	else:
		velocity.y -= gravity * delta
	move_and_slide()

	var moving := horizontal.length_squared() > 0.0225
	if _jump_active and is_on_floor():
		_jump_active = false
		_landing_time = 0.3
		_world_animation.seek(JUMP_LANDING_TIME, true)
		_world_animation.speed_scale = 1.5
	elif _jump_active:
		# Hold the final airborne pose on long falls; landing starts on contact.
		if _world_animation.current_animation_position >= JUMP_LANDING_TIME - 0.05:
			_world_animation.speed_scale = 0.0
		else:
			_world_animation.speed_scale = (JUMP_LANDING_TIME - JUMP_TAKEOFF_TIME) / (2.0 * jump_speed / gravity)
	elif _landing_time > 0.0:
		_landing_time = maxf(0.0, _landing_time - delta)
	else:
		_play_character_animation("Run" if running else ("Walk" if moving else "Idle"))
		# Match the stride rate to actual motion, including walls and slopes.
		var horizontal_speed := Vector2(get_real_velocity().x, get_real_velocity().z).length()
		var reference_speed := 3.0 if running else 2.4
		var playback_speed := clampf(horizontal_speed / reference_speed, 0.5, 2.0) if moving else 1.0
		if running:
			playback_speed *= RUN_ANIMATION_RATE
		_world_animation.speed_scale = playback_speed
		_fp_animation.speed_scale = playback_speed
	if moving and dir.length_squared() > 0.001 and not is_fp:
		## 仅上帝模式：身体平滑转向移动方向。
		## FP 模式身体 yaw 由鼠标独占控制（head 是身体的子节点，转身体会连相机一起转，
		## 若再朝移动方向转身体会形成每帧 90° 追转 → 原地转圈 bug），A/D 严格平移。
		var target_yaw := atan2(-dir.x, -dir.z) ## -Z 为正面
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * TURN_SPEED, 0.0, 1.0))


func _apply_air_control(current: Vector3, desired_dir: Vector3, target_speed: float,
		air_accel: float, turn_rate: float, delta: float) -> Vector3:
	var current_speed := current.length()
	if desired_dir.length_squared() < 0.001:
		return current
	var speed := minf(target_speed, current_speed + air_accel * delta)
	if current_speed < 0.05:
		return desired_dir.normalized() * speed
	# Preserve existing momentum above the target speed while steering in the air.
	var current_dir := current / current_speed
	var steered := current_dir.lerp(desired_dir.normalized(), clampf(turn_rate * delta, 0.0, 1.0)).normalized()
	return steered * maxf(speed, current_speed)


## 上帝模式：屏幕方向投影（用当前 current 相机 = 上帝正交相机）；
## FP 模式：沿 head 视线水平方向。
func _move_dir(input: Vector2) -> Vector3:
	if input.length_squared() < 0.001:
		return Vector3.ZERO
	if is_fp:
		var fwd := -head.global_transform.basis.z
		fwd.y = 0.0
		var fp_right := head.global_transform.basis.x
		fp_right.y = 0.0
		if fwd.length_squared() < 0.001 or fp_right.length_squared() < 0.001:
			return Vector3.ZERO
		return (fp_right.normalized() * input.x + fwd.normalized() * -input.y).normalized()
	## 上帝模式：屏幕上/下 = 相机前/后投影
	var cam := get_viewport().get_camera_3d() as Camera3D
	if cam == null:
		return Vector3(input.x, 0, input.y)
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	var cam_right := cam.global_transform.basis.x
	cam_right.y = 0.0
	if fwd.length_squared() < 0.001 or cam_right.length_squared() < 0.001:
		return Vector3(input.x, 0, input.y)
	var dir := cam_right.normalized() * input.x + fwd.normalized() * -input.y
	return dir.normalized() if dir.length() > 0.001 else Vector3.ZERO


## 当前素材没有农活动作，保留小幅下蹲反馈。
func play_farmwork(_kind: String) -> void:
	_busy = true
	var tw := create_tween()
	tw.tween_property(world_model, "position:y", -0.12, 0.12)
	tw.tween_property(world_model, "position:y", 0.0, 0.18)
	tw.tween_callback(func(): _busy = false)


func set_hoe_pose(active: bool) -> void:
	if active:
		play_farmwork("hoe")
