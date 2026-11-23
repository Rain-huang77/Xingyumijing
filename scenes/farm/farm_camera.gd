extends Camera3D
## 上帝视角：地图内部以玩家胸口为中心，视口触及地图边界后停止平移。

@export_node_path("Node3D") var target_path := NodePath("../Player")
@export_node_path("Node3D") var terrain_path := NodePath("../Ground/Terrain")
@export_range(4.0, 40.0, 0.5) var follow_size := 16.0
@export var focus_height := 0.8
@export var use_terrain_bounds := true
## 关闭自动地形边界时，手动填写世界 X/Z 平面的范围。
@export var map_bounds := Rect2(-20.0, -19.0, 44.0, 35.0)
## 为边缘处的角色留出可见空间，也避开底部工具栏。
@export var screen_margin := Vector2(0.12, 0.22)
@export_group("水平环绕")
## 在原来的 -50° 基础上上仰 10°，保留原有机位高度。
@export_range(-80.0, -10.0, 1.0) var view_pitch_degrees := -40.0
@export_range(-180.0, 180.0, 1.0) var initial_yaw_degrees := 45.0
@export_range(4.0, 40.0, 0.1) var orbit_height := 22.981333
## 每像素对应的水平旋转角度；鼠标上下移动不改变俯仰。
@export_range(0.02, 1.0, 0.01) var orbit_sensitivity := 0.2
## 松开右键后角速度按指数衰减；数值越小，滑行越久。
@export_range(0.5, 12.0, 0.1) var orbit_inertia_damping := 4.2
@export_range(60.0, 1200.0, 10.0) var orbit_max_speed_degrees := 720.0
@export_group("主角景深")
@export var depth_of_field_enabled := true
@export_range(0.0, 1.0, 0.01) var dof_blur_amount := 0.06
## 清晰椭圆的水平/垂直半径，以视口高度为单位。
## 1440×900 时约 414×261 像素，对应参考图的大圈。
@export var dof_clear_radius := Vector2(0.46, 0.29)
## 越大边缘过渡越柔和；0.30 表示再用半径的 30% 过渡至完全虚化。
@export_range(0.05, 0.6, 0.01) var dof_edge_softness := 0.30
## 清晰区中心相对主角胸口的偏移，以视口高度为单位。
@export var dof_center_offset := Vector2(0.0, 0.03)

const FOCUS_SHADER := preload("res://scenes/farm/farm_focus.gdshader")

var _target: Node3D
var _bounds: Rect2
var _focus_layer: CanvasLayer
var _focus_rect: ColorRect
var _focus_material: ShaderMaterial
var _orbit_yaw := 0.0
var _orbit_dragging := false
var _orbit_yaw_velocity := 0.0
var _last_motion_usec := 0
var _mouse_mode_before_orbit := Input.MOUSE_MODE_VISIBLE
var _mouse_position_before_orbit := Vector2.ZERO


func _ready() -> void:
	_target = get_node_or_null(target_path) as Node3D
	_bounds = map_bounds.abs()
	if use_terrain_bounds:
		_read_terrain_bounds()
	projection = PROJECTION_ORTHOGONAL
	size = follow_size
	near = Hd2d.CAM_NEAR
	far = Hd2d.CAM_FAR
	_orbit_yaw = deg_to_rad(initial_yaw_degrees)
	get_window().focus_exited.connect(cancel_orbit)
	# 以玩家参考圈限定清晰范围。关闭旧的轴向景深，避免圈内二次模糊。
	if attributes is CameraAttributesPractical:
		attributes = attributes.duplicate()
		attributes.dof_blur_near_enabled = false
		attributes.dof_blur_far_enabled = false
	_create_focus_overlay()
	# 在玩家移动之后更新，保持角色在屏幕中的位置稳定。
	process_priority = 100
	if _target != null and _target.has_signal("view_changed"):
		_target.connect("view_changed", _on_view_changed)
	update_follow()


func _process(_delta: float) -> void:
	if _orbit_dragging and (not _can_orbit() or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED):
		cancel_orbit()
	elif not _orbit_dragging and absf(_orbit_yaw_velocity) > 0.0001:
		_orbit_yaw = wrapf(_orbit_yaw + _orbit_yaw_velocity * _delta, -PI, PI)
		_orbit_yaw_velocity *= exp(-orbit_inertia_damping * _delta)
	# 第一人称时也同步后台机位，切回时不会跳到旧位置。
	update_follow()


func _on_view_changed(first_person: bool) -> void:
	# 第一人称已经接管鼠标时，只清理拖拽，不能释放它的鼠标捕获。
	cancel_orbit(not first_person)
	update_follow()


func _unhandled_input(event: InputEvent) -> void:
	# 从空白游戏区域开始拖拽；界面已处理的右键不会启动相机。
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and _can_orbit():
		_mouse_mode_before_orbit = Input.mouse_mode
		_mouse_position_before_orbit = get_viewport().get_mouse_position()
		_orbit_dragging = true
		_last_motion_usec = Time.get_ticks_usec()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if not _orbit_dragging:
		return
	# 即使松开时鼠标已在 UI 上，也必须结束拖拽。
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and not event.pressed:
		_finish_orbit_drag()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _can_orbit() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var now_usec := Time.get_ticks_usec()
		var motion_dt := clampf(float(now_usec - _last_motion_usec) / 1000000.0, 0.001, 0.1)
		_last_motion_usec = now_usec
		var yaw_delta := -deg_to_rad(event.screen_relative.x * orbit_sensitivity)
		_orbit_yaw = wrapf(_orbit_yaw + yaw_delta, -PI, PI)
		# Vertical mouse movement only changes the drag position. Keep the last
		# horizontal velocity so a quick sideways flick still glides on release.
		if absf(yaw_delta) > 0.000001:
			var measured_velocity := yaw_delta / motion_dt
			_orbit_yaw_velocity = clampf(measured_velocity, -deg_to_rad(orbit_max_speed_degrees), deg_to_rad(orbit_max_speed_degrees))
		update_follow()
		get_viewport().set_input_as_handled()


func _can_orbit() -> bool:
	if get_tree().paused or get_viewport().get_camera_3d() != self:
		return false
	for path in ["../PauseMenu", "../InventoryPanel"]:
		var panel := get_node_or_null(path) as CanvasLayer
		if panel != null and panel.visible:
			return false
	return true


func cancel_orbit(restore_mouse := true) -> void:
	_orbit_yaw_velocity = 0.0
	if not _orbit_dragging:
		return
	_orbit_dragging = false
	if restore_mouse:
		Input.mouse_mode = _mouse_mode_before_orbit
		if _mouse_mode_before_orbit == Input.MOUSE_MODE_VISIBLE and is_inside_tree():
			get_viewport().warp_mouse(_mouse_position_before_orbit)


func _finish_orbit_drag() -> void:
	if not _orbit_dragging:
		return
	_orbit_dragging = false
	Input.mouse_mode = _mouse_mode_before_orbit
	if _mouse_mode_before_orbit == Input.MOUSE_MODE_VISIBLE and is_inside_tree():
		get_viewport().warp_mouse(_mouse_position_before_orbit)


func _exit_tree() -> void:
	cancel_orbit()


func update_follow() -> void:
	if not is_instance_valid(_target):
		return
	var focus := _target.global_position + Vector3.UP * focus_height
	# 只改绕世界 Y 轴的朝向，固定俯仰和相对高度；边缘限制仅作用于 X/Z。
	var pitch := deg_to_rad(clampf(view_pitch_degrees, -80.0, -10.0))
	global_rotation = Vector3(pitch, _orbit_yaw, 0.0)
	global_position = focus + global_basis.z * (orbit_height / -sin(pitch))
	var footprint := _ground_footprint(_target.global_position.y)
	var min_focus := _bounds.position + Vector2(focus.x, focus.z) - footprint.position
	var max_focus := _bounds.end + Vector2(focus.x, focus.z) - footprint.end
	global_position.x += _limit_axis(focus.x, min_focus.x, max_focus.x) - focus.x
	global_position.z += _limit_axis(focus.z, min_focus.y, max_focus.y) - focus.z
	_keep_target_visible(focus, _target.global_position.y)
	_update_depth_of_field(focus)


func _update_depth_of_field(focus: Vector3) -> void:
	if _focus_material == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.x < 1.0 or viewport_size.y < 1.0:
		return
	# 使用最终机位投影，边缘处主角离开屏幕中心时，清晰区仍随人移动。
	var center_pixels := unproject_position(focus) + dof_center_offset * viewport_size.y
	var radius_pixels := dof_clear_radius.max(Vector2(0.05, 0.05)) * viewport_size.y
	_focus_material.set_shader_parameter("focus_center", center_pixels / viewport_size)
	_focus_material.set_shader_parameter("clear_radius", radius_pixels / viewport_size)
	_focus_material.set_shader_parameter("edge_softness", dof_edge_softness)
	_focus_material.set_shader_parameter("blur_amount", dof_blur_amount)
	_focus_layer.visible = depth_of_field_enabled and dof_blur_amount > 0.0 and get_viewport().get_camera_3d() == self
	_focus_rect.size = viewport_size


func _create_focus_overlay() -> void:
	_focus_layer = CanvasLayer.new()
	_focus_layer.name = "PlayerFocus"
	# 世界渲染之后、HUD（1）、背包（15）与暂停菜单（20）之前。
	_focus_layer.layer = 0
	add_child(_focus_layer)
	_focus_rect = ColorRect.new()
	_focus_rect.name = "FocusBlur"
	_focus_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_focus_material = ShaderMaterial.new()
	_focus_material.shader = FOCUS_SHADER
	_focus_rect.material = _focus_material
	_focus_layer.add_child(_focus_rect)


func _keep_target_visible(focus: Vector3, ground_y: float) -> void:
	# 斜视角的矩形视口无法同时贴合地图的四个角。最外侧优先保住角色，
	# 防止宽屏或地图角落把玩家挤出画面。
	var viewport_size := get_viewport().get_visible_rect().size
	var margin := screen_margin.clamp(Vector2.ZERO, Vector2(0.45, 0.45)) * viewport_size
	var screen_position := unproject_position(focus)
	var safe_position := screen_position.clamp(margin, viewport_size - margin)
	if screen_position.is_equal_approx(safe_position):
		return
	var ground := Plane(Vector3.UP, ground_y)
	var actual: Variant = ground.intersects_ray(project_ray_origin(screen_position), project_ray_normal(screen_position))
	var safe: Variant = ground.intersects_ray(project_ray_origin(safe_position), project_ray_normal(safe_position))
	if actual != null and safe != null:
		global_position += actual - safe


func _limit_axis(value: float, minimum: float, maximum: float) -> float:
	# 极端窗口比例或缩放下，视口可能比地图宽，稳定放在该轴中间。
	if minimum > maximum:
		return (minimum + maximum) * 0.5
	return clampf(value, minimum, maximum)


func _ground_footprint(ground_y: float) -> Rect2:
	var viewport_size := get_viewport().get_visible_rect().size
	var ground := Plane(Vector3.UP, ground_y)
	var footprint := Rect2()
	var first := true
	for corner in [Vector2.ZERO, Vector2(viewport_size.x, 0.0), viewport_size, Vector2(0.0, viewport_size.y)]:
		var hit: Variant = ground.intersects_ray(project_ray_origin(corner), project_ray_normal(corner))
		if hit == null:
			continue
		var point := Vector2(hit.x, hit.z)
		if first:
			footprint = Rect2(point, Vector2.ZERO)
			first = false
		else:
			footprint = footprint.expand(point)
	return footprint


func _read_terrain_bounds() -> void:
	var terrain := get_node_or_null(terrain_path) as Node3D
	if terrain == null:
		return
	var meshes := terrain.find_children("*", "MeshInstance3D", true, false)
	if terrain is MeshInstance3D:
		meshes.append(terrain)
	var first := true
	for node in meshes:
		var instance := node as MeshInstance3D
		if instance.mesh == null:
			continue
		var aabb: AABB = instance.global_transform * instance.get_aabb()
		var rect := Rect2(aabb.position.x, aabb.position.z, aabb.size.x, aabb.size.z)
		if first:
			_bounds = rect
			first = false
		else:
			_bounds = _bounds.merge(rect)
