@tool
extends CharacterBody3D
## HD-2D 玩家：碰撞胶囊 r=0.3 / h=1.6；billboard 高 1.6 m（尺寸终表 §5）
## 四向走帧 walk_{up,down,left,right}；农活 hoe/water/sow 工具动作。
## @tool：编辑器里也构建精灵面片，方便在工作台审查/微调位置（物理只在运行时跑）。

const SPEED := 4.0
const GRAVITY := 16.0
const WALK_FPS := 8.0
const WORK_FPS := 10.0

var _bob := 0.0
var _walk_t := 0.0
var _facing := Vector2(0, 1) ## 默认朝下（镜头）
var _mat: StandardMaterial3D
var _frames: Dictionary = {}
var _work: Dictionary = {}
var _tex_idle: Texture2D
var _busy := false
var _work_frames: Array = []
var _work_t := 0.0

@onready var sprite: MeshInstance3D = $Sprite


func _ready() -> void:
	_load_textures()
	_setup_sprite()


func _load_textures() -> void:
	_tex_idle = load(Hd2d.PATH_PLAYER_IDLE) as Texture2D
	_frames["left"] = _load_seq(Hd2d.PATH_WALK_LEFT, 5)
	_frames["right"] = _load_seq(Hd2d.PATH_WALK_RIGHT, 5)
	_frames["up"] = _load_seq(Hd2d.PATH_WALK_UP, 6)
	_frames["down"] = _load_seq(Hd2d.PATH_WALK_DOWN, 6)
	_work["hoe"] = _load_seq(Hd2d.PATH_FARMWORK_HOE, 4)
	_work["water"] = _load_seq(Hd2d.PATH_FARMWORK_WATER, 4)
	_work["sow"] = _load_seq(Hd2d.PATH_FARMWORK_SOW, 4)


func _load_seq(tmpl: String, n: int) -> Array:
	var out: Array = []
	for i in range(1, n + 1):
		var tex: Texture2D = load(tmpl % i) as Texture2D
		if tex:
			out.append(tex)
	return out


func _setup_sprite() -> void:
	var quad := QuadMesh.new()
	var sz := Hd2d.char_billboard_size(48.0, 64.0)
	quad.size = sz
	quad.center_offset = Vector3(0, sz.y * 0.5, 0)
	_mat = StandardMaterial3D.new()
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_mat.alpha_scissor_threshold = 0.5
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	if _tex_idle:
		_mat.albedo_texture = _tex_idle
	quad.material = _mat
	sprite.mesh = quad
	sprite.position = Vector3.ZERO
	sprite.scale = Vector3.ONE
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## 兼容旧调用
func set_hoe_pose(active: bool) -> void:
	if active:
		play_farmwork("hoe")
	else:
		_busy = false


func play_farmwork(kind: String) -> void:
	var frames: Array = _work.get(kind, [])
	if frames.is_empty():
		return
	_busy = true
	_work_frames = frames
	_work_t = 0.0
	_mat.albedo_texture = frames[0]
	var dur := float(frames.size()) / WORK_FPS
	get_tree().create_timer(dur).timeout.connect(func():
		_busy = false
		_work_frames = []
		_apply_idle()
	)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return # 编辑器里只做静态预览
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if _busy:
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y -= GRAVITY * delta
		move_and_slide()
		_tick_work(delta)
		return

	## 相机相对移动：W 恒为"屏幕上方"（世界坐标里可能是斜向，但视觉直觉正确）
	var dir := _screen_dir_to_ground(input)
	velocity.x = dir.x * SPEED
	velocity.z = dir.z * SPEED
	velocity.y -= GRAVITY * delta
	move_and_slide()

	var moving := input.length() > 0.1
	if moving:
		## 主轴决定朝向（input 即屏幕方向，与相机对齐）
		if absf(input.x) >= absf(input.y):
			_facing = Vector2(signf(input.x), 0.0)
		else:
			_facing = Vector2(0.0, signf(input.y))

	_bob += delta
	sprite.position.y = absf(sin(_bob * 11.0)) * 0.05 if moving else 0.0
	sprite.scale = Vector3.ONE

	if moving:
		_walk_t += delta * WALK_FPS
		_apply_walk_frame()
	else:
		_walk_t = 0.0
		_apply_idle()


## 屏幕方向 → 地面世界方向：把相机右向量和前向量投影到 XZ 平面再组合。
## 斜俯视（yaw45°）下 W 会得到世界对角方向——屏幕上却是笔直向上。
func _screen_dir_to_ground(input: Vector2) -> Vector3:
	if input.length_squared() < 0.001:
		return Vector3.ZERO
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


func _tick_work(delta: float) -> void:
	if _work_frames.is_empty():
		return
	_work_t += delta * WORK_FPS
	var idx := mini(int(floor(_work_t)), _work_frames.size() - 1)
	_mat.albedo_texture = _work_frames[idx]


func _dir_key() -> String:
	if absf(_facing.x) >= absf(_facing.y):
		return "left" if _facing.x < 0.0 else "right"
	return "up" if _facing.y < 0.0 else "down"


func _apply_walk_frame() -> void:
	var key := _dir_key()
	var frames: Array = _frames.get(key, [])
	if frames.is_empty():
		_apply_idle()
		return
	var idx := int(floor(_walk_t)) % frames.size()
	_mat.albedo_texture = frames[idx]


func _apply_idle() -> void:
	## 静止时用该朝向第 1 帧；缺则 idle
	var key := _dir_key()
	var frames: Array = _frames.get(key, [])
	if not frames.is_empty():
		_mat.albedo_texture = frames[0]
	elif _tex_idle:
		_mat.albedo_texture = _tex_idle

func is_busy() -> bool:
	return _busy


func facing_world() -> Vector3:
	var dir := _screen_dir_to_ground(_facing)
	if dir.length_squared() < 0.001:
		return Vector3(0, 0, 1)
	return dir


func try_swing() -> bool:
	if _busy:
		return false
	play_farmwork("hoe")
	return true
