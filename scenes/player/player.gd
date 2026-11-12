extends CharacterBody3D
## 3D 玩家（GDO2026 shift 玩法）— 双视角：
## 上帝模式（默认）：正交俯视相机（farm 场景持有），移动 = 屏幕方向投影，身体朝移动方向；
## 第一人称：Head/FPCamera（透视），鼠标转向（yaw 转身体，pitch 转 head），WASD 面向移动。
## Shift 由 farm.gd 统一处理并调用 set_fp_mode()。

signal view_changed(is_fp: bool)

const SPEED := 4.0
const GRAVITY := 16.0
const MOUSE_SENS := 0.0025
const PITCH_LIMIT_DEG := 85.0
const TURN_SPEED := 12.0

var is_fp := false
var _busy := false ## 兼容旧农活接口（farm.gd 调用 play_farmwork）
var _bob := 0.0

@onready var head: Node3D = $Head
@onready var fp_camera: Camera3D = $Head/FPCamera
@onready var body: MeshInstance3D = $Body


func _ready() -> void:
	fp_camera.current = false


func set_fp_mode(v: bool) -> void:
	is_fp = v
	fp_camera.current = v
	body.visible = not v ## FP 时隐藏自身占位体，避免镜头看到胶囊内壁
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if v else Input.MOUSE_MODE_VISIBLE
	view_changed.emit(v)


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
	velocity.x = dir.x * SPEED
	velocity.z = dir.z * SPEED
	velocity.y -= GRAVITY * delta
	move_and_slide()

	var moving := input.length() > 0.1
	if moving and dir.length_squared() > 0.001 and not is_fp:
		## 仅上帝模式：身体平滑转向移动方向。
		## FP 模式身体 yaw 由鼠标独占控制（head 是身体的子节点，转身体会连相机一起转，
		## 若再朝移动方向转身体会形成每帧 90° 追转 → 原地转圈 bug），A/D 严格平移。
		var target_yaw := atan2(-dir.x, -dir.z) ## -Z 为正面
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * TURN_SPEED, 0.0, 1.0))

	_bob += delta
	body.position.y = 0.8 + (absf(sin(_bob * 11.0)) * 0.05 if moving else 0.0)


## 上帝模式：屏幕方向投影（用当前 current 相机 = 上帝正交相机）；
## FP 模式：沿 head 视线水平方向。
func _move_dir(input: Vector2) -> Vector3:
	if input.length_squared() < 0.001:
		return Vector3.ZERO
	if is_fp:
		var fwd := -head.global_transform.basis.z
		fwd.y = 0.0
		var right := head.global_transform.basis.x
		right.y = 0.0
		if fwd.length_squared() < 0.001 or right.length_squared() < 0.001:
			return Vector3.ZERO
		return (right.normalized() * input.x + fwd.normalized() * -input.y).normalized()
	## 上帝模式：屏幕上/下 = 相机前/后投影
	var cam := get_viewport().get_camera_3d() as Camera3D
	if cam == null:
		return Vector3(input.x, 0, input.y)
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	var right := cam.global_transform.basis.x
	right.y = 0.0
	if fwd.length_squared() < 0.001 or right.length_squared() < 0.001:
		return Vector3(input.x, 0, input.y)
	var dir := right.normalized() * input.x + fwd.normalized() * -input.y
	return dir.normalized() if dir.length() > 0.001 else Vector3.ZERO


## 旧农活接口占位：身体小幅下蹲表示"在干活"（3D 角色动画接入前）
func play_farmwork(kind: String) -> void:
	_busy = true
	var tw := create_tween()
	tw.tween_property(body, "position:y", 0.68, 0.12)
	tw.tween_property(body, "position:y", 0.8, 0.18)
	tw.tween_callback(func(): _busy = false)


func set_hoe_pose(active: bool) -> void:
	if active:
		play_farmwork("hoe")
