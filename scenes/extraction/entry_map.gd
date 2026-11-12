extends Node3D
## 入门图灰盒：外围/中环/核心色块、15 分钟倒计时、常开撤离点、搜刮箱、可避可打威胁。
## 不改农场 P0。

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")

const EXTRACT_POS := Vector3(0.0, 0.0, 18.0)
const CRATE_POS := Vector3(8.0, 0.0, 6.0)
const SPAWN_POS := Vector3(0.0, 0.0, 16.0)
const INTERACT_R := 2.2
const THREAT_MID := Vector3(0.0, 0.0, 8.0)
const THREAT_CORE := Vector3(2.2, 0.0, -1.6)
const ThreatDummyScript: Script = preload("res://scenes/extraction/threat_dummy.gd")

var player: CharacterBody3D
var cam: Camera3D
var container_ui: CanvasLayer
var timer_label: Label
var zone_label: Label
var hint_label: Label
var toast_label: Label
var timer_fill_clip: Control
var timer_fill: TextureRect
var timer_fill_solid: ColorRect
var _timer_tex_idle: Texture2D
var _timer_tex_warn: Texture2D
const TIMER_TRACK_W := 496.0
const TIMER_TRACK_H := 18.0
var settle_layer: CanvasLayer
var settle_panel: TextureRect
var settle_title: Label
var settle_body: Label
var settle_return_btn: TextureButton
var _cam_locked: bool = false
var _settled: bool = false
var hp_label: Label
var hp_fill: ColorRect


func _ready() -> void:
	SceneRouter.current_id = "extraction"
	GameState.set_region("extraction")
	_build_world()
	_build_hud()
	_build_settle()
	_spawn_player()
	_spawn_threats()
	container_ui = CanvasLayer.new()
	container_ui.set_script(load("res://scenes/extraction/container_ui.gd"))
	add_child(container_ui)
	if container_ui.has_signal("closed") and not container_ui.is_connected("closed", _on_container_closed):
		container_ui.connect("closed", _on_container_closed)
	if not RaidSession.active:
		if not RaidSession.begin_run():
			RaidSession.force_begin()
	if not RaidSession.raid_ended.is_connected(_on_raid_ended):
		RaidSession.raid_ended.connect(_on_raid_ended)
	if not RaidSession.time_changed.is_connected(_on_time):
		RaidSession.time_changed.connect(_on_time)
	if RaidSession.has_signal("hp_changed") and not RaidSession.hp_changed.is_connected(_on_hp):
		RaidSession.hp_changed.connect(_on_hp)
	_on_hp(RaidSession.hp)
	if not EventBus.toast.is_connected(_toast):
		EventBus.toast.connect(_toast)
	_on_time(RaidSession.remaining)
	_update_camera()
	_toast("入门图 · 中环/核心有威胁，可绕开或挥击 · 倒计时 %s" % RaidSession.format_remaining())


func _process(_delta: float) -> void:
	if not _cam_locked:
		_update_camera()
	if _settled:
		return
	_update_prompt()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var k: InputEventKey = event
	if _settled:
		if k.keycode == KEY_R or k.keycode == KEY_ENTER:
			_return_farm()
		return
	if container_ui != null and container_ui.visible:
		return
	if k.keycode == KEY_E:
		_try_interact()
		get_viewport().set_input_as_handled()
	elif k.keycode == KEY_SPACE or k.keycode == KEY_J:
		_try_swing()
		get_viewport().set_input_as_handled()
	elif k.keycode == KEY_F8:
		RaidSession.set_remaining(10.0)
		_toast("调试：剩余 10 秒")
		get_viewport().set_input_as_handled()
	elif k.keycode == KEY_F9:
		RaidSession.finish("death")
		get_viewport().set_input_as_handled()
	elif k.keycode == KEY_F10:
		RaidSession.finish("timeout")
		get_viewport().set_input_as_handled()
	elif k.keycode == KEY_R:
		_toast("请前往撤离点按 E，或 F9 死亡 / F10 超时结算")


func debug_overview_cam() -> void:
	_cam_locked = true
	_aim_cam(Vector3(0.0, 0.3, 4.0), 45.0, -50.0, 28.0, 32.0)


func debug_look_extract() -> void:
	_cam_locked = true
	_aim_cam(EXTRACT_POS + Vector3(0.0, 0.6, 0.0), 45.0, -36.0, 12.0, 8.0)


func debug_look_crate() -> void:
	_cam_locked = true
	_aim_cam(CRATE_POS + Vector3(0.0, 0.5, 0.0), 40.0, -32.0, 10.0, 7.0)

func debug_look_threat(tag: String) -> void:
	var target: Node3D = null
	var tree := get_tree()
	if tree != null:
		for n in tree.get_nodes_in_group("raid_threats"):
			if n is Node3D and str(n.get("zone_tag")) == tag:
				target = n
				break
	if target == null:
		target = get_node_or_null("Threat_%s" % tag) as Node3D
	if target == null:
		return
	_cam_locked = true
	_aim_cam(target.global_position + Vector3(0.0, 0.8, 0.0), 45.0, -36.0, 8.0, 6.0)


func debug_open_container() -> void:
	_open_container()


func debug_identify(idx: int) -> void:
	if container_ui != null and container_ui.has_method("debug_identify_index"):
		container_ui.call("debug_identify_index", idx)


func debug_reveal_all() -> void:
	if container_ui != null and container_ui.has_method("debug_reveal_all"):
		container_ui.call("debug_reveal_all")


func debug_settle(kind: String) -> void:
	if RaidSession.result == "":
		RaidSession.finish(kind)


func _spawn_player() -> void:
	player = PLAYER_SCENE.instantiate() as CharacterBody3D
	player.position = SPAWN_POS
	add_child(player)
	cam = Camera3D.new()
	cam.name = "Camera3D"
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 20.0
	cam.current = true
	add_child(cam)


func _update_camera() -> void:
	if player == null or cam == null:
		return
	_aim_cam(player.global_position + Vector3(0.0, 0.8, 0.0), 45.0, -50.0, 18.0, 20.0)


func _aim_cam(look: Vector3, yaw_deg: float, pitch_deg: float, dist: float, size: float) -> void:
	if cam == null:
		return
	var pitch: float = deg_to_rad(pitch_deg)
	var yaw: float = deg_to_rad(yaw_deg)
	var offset := Vector3(
		dist * sin(yaw) * cos(pitch),
		dist * -sin(pitch),
		dist * cos(yaw) * cos(pitch)
	)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = size
	cam.near = 0.05
	cam.far = 200.0
	cam.global_position = look + offset
	cam.look_at(look, Vector3.UP)
	cam.current = true


func _build_world() -> void:
	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color(0.10, 0.12, 0.14)
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color(0.55, 0.56, 0.58)
	we.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = we
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.light_energy = 1.15
	sun.shadow_enabled = false
	sun.rotation_degrees = Vector3(-48.0, 35.0, 0.0)
	add_child(sun)

	var floor_body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(56.0, 0.4, 56.0)
	cs.shape = box
	cs.position = Vector3(0.0, -0.2, 0.0)
	floor_body.add_child(cs)
	add_child(floor_body)

	_add_zone_ground(48.0, -0.03, Hd2d.TEX_EXTRACT_GROUND_OUTER, "ZoneOuter")
	_add_zone_ground(24.0, 0.02, Hd2d.TEX_EXTRACT_GROUND_MID, "ZoneMid")
	_add_zone_ground(10.0, 0.05, Hd2d.TEX_EXTRACT_GROUND_CORE, "ZoneCore")
	_add_label3d(Vector3(0.0, 0.7, 22.0), "外围")
	_add_label3d(Vector3(0.0, 0.75, 11.0), "中环")
	_add_label3d(Vector3(0.0, 0.9, 0.0), "核心")

	# 撤离垫：本批切角石板 GLB（5.0 m）统一缩放到现场边长 3.2 m。原点在地面中心，位置不挪。
	var evac := _instance_extract_glb(Hd2d.MESH_EXTRACT_PAD, Hd2d.TEX_EXTRACT_PAD, "ExtractPad")
	evac.position = EXTRACT_POS
	var pad_scale: float = Hd2d.EXTRACT_PAD_LIVE_SIDE_M / Hd2d.EXTRACT_PAD_ART_SIDE_M
	evac.scale = Vector3(pad_scale, pad_scale, pad_scale)

	# 撤离钉：3D mesh，原点在脚底。对完后不再叠旧 Sprite3D UI 钉。
	var pin := _instance_extract_glb(Hd2d.MESH_EXTRACT_PIN, Hd2d.TEX_EXTRACT_PIN, "EvacPin")
	pin.position = EXTRACT_POS
	pin.rotation_degrees = Vector3(0.0, -45.0, 0.0)
	_add_label3d(EXTRACT_POS + Vector3(0.0, 2.35, 0.0), "撤离点（常开）")

	# 搜刮箱：新 GLB 原点在底面中心，世界坐标用 CRATE_POS，不再加 (0, 0.45, 0)。
	var crate := _instance_extract_glb(Hd2d.MESH_EXTRACT_CRATE, Hd2d.TEX_EXTRACT_CRATE, "LootCrate")
	crate.position = CRATE_POS
	crate.rotation_degrees = Vector3(0.0, -22.0, 0.0)
	var crate_body := StaticBody3D.new()
	crate_body.name = "LootCrateBody"
	var crate_cs := CollisionShape3D.new()
	var crate_box := BoxShape3D.new()
	crate_box.size = Vector3(1.00, 0.70, 0.72)
	crate_cs.shape = crate_box
	crate_body.position = CRATE_POS + Vector3(0.0, 0.35, 0.0)
	crate_body.add_child(crate_cs)
	add_child(crate_body)
	_add_label3d(CRATE_POS + Vector3(0.0, 1.45, 0.0), "搜刮箱")

	_add_suburb_decor()


func _add_zone_ground(size_xz: float, y: float, tex_path: String, nname: String) -> void:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(size_xz, 0.05, size_xz)
	var mat := _make_extract_mat(tex_path)
	var tile: float = Hd2d.EXTRACT_GROUND_TILE_M
	# BoxMesh 顶面 UV 为整面 0-1；UV0 在 -size/2 边角时，offset=-size/32 使三区共用世界 UV 原点。
	mat.uv1_scale = Vector3(size_xz / tile, size_xz / tile, size_xz / tile)
	mat.uv1_offset = Vector3(-size_xz / (tile * 2.0), 0.0, -size_xz / (tile * 2.0))
	mesh.material = mat
	mi.mesh = mesh
	mi.position = Vector3(0.0, y, 0.0)
	mi.name = nname
	add_child(mi)


func _make_extract_mat(tex_path: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.albedo_color = Color.WHITE
	mat.roughness = 0.85
	mat.metallic = 0.0
	mat.vertex_color_use_as_albedo = false
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var tex: Texture2D = load(tex_path) as Texture2D
	if tex == null:
		push_warning("extract albedo missing: %s" % tex_path)
	else:
		mat.albedo_texture = tex
	return mat


func _instance_extract_glb(mesh_path: String, tex_path: String, nname: String) -> Node3D:
	var root := Node3D.new()
	root.name = nname
	var packed: PackedScene = load(mesh_path) as PackedScene
	if packed == null:
		push_warning("extract mesh missing: %s" % mesh_path)
		add_child(root)
		return root
	var inst := packed.instantiate() as Node3D
	if inst == null:
		push_warning("extract mesh root not Node3D: %s" % mesh_path)
		add_child(root)
		return root
	inst.name = "glb"
	root.add_child(inst)
	_disable_collision_under(inst)
	_override_meshes(root, _make_extract_mat(tex_path))
	add_child(root)
	return root


func _override_meshes(n: Node, mat: Material) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_override = mat
	for c in n.get_children():
		_override_meshes(c, mat)


func _disable_collision_under(n: Node) -> void:
	if n == null:
		return
	if n is CollisionObject3D:
		(n as CollisionObject3D).collision_layer = 0
		(n as CollisionObject3D).collision_mask = 0
		n.process_mode = Node.PROCESS_MODE_DISABLED
	for c in n.get_children():
		_disable_collision_under(c)


func _add_suburb_decor() -> void:
	## 仓棚 / 破栏 / 乱石 / 进门小径：装饰挂点。不进碰撞、不进导航、不改出生点。
	## 落位按美术预览意图适配现场 48/24/10 区和 EXTRACT/CRATE 坐标；避开箱 2 m、撤离垫和按 E 站位。
	var decor := Node3D.new()
	decor.name = "SuburbDecor"
	add_child(decor)

	# 仓棚一处：中环外侧、远离箱和垫的 +X −Z 角（预览 SHED_POS；README 写 +X+Z 与预览脚本不符，按预览）。
	# 门洞朝本地 +Z，yaw=-55 使门口朝向地图中心，门前留空。
	var shed := _make_decor_inst(Hd2d.MESH_EXTRACT_SHED, Hd2d.TEX_EXTRACT_COVER, "Shed")
	shed.position = Vector3(15.6, 0.0, -11.2)
	shed.rotation_degrees = Vector3(0.0, -55.0, 0.0)
	decor.add_child(shed)

	# 小径：从外围靠近镜头一侧（+Z，官方相机画面下方附近）铺向中环，绕开撤离垫，不切过箱子。
	# 现场外围到 z=24，起点放在外沿；yaw=180 沿本地 +Z 转到世界 −Z。
	var path := _make_decor_inst(Hd2d.MESH_EXTRACT_PATH, Hd2d.TEX_EXTRACT_PATH, "EntryPath")
	path.position = Vector3(4.5, 0.0, 22.5)
	path.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	decor.add_child(path)

	# 破栏：外围/中环边线外侧，沿本地 +X 延伸，断口朝路，不围死，不拦在箱与垫之间。不做镜像假对称。
	var fences: Array = [
		[13.2, 8.4, -90.0],
		[13.2, 6.9, -90.0],
		[10.4, -12.4, 8.0],
		[17.6, -8.2, -90.0],
		[17.6, -6.7, -90.0],
		[-6.4, -6.6, 180.0],
	]
	for i in range(fences.size()):
		var fs: Array = fences[i]
		var fence := _make_decor_inst(Hd2d.MESH_EXTRACT_FENCE, Hd2d.TEX_EXTRACT_COVER, "Fence_%d" % i)
		fence.position = Vector3(float(fs[0]), 0.0, float(fs[1]))
		fence.rotation_degrees = Vector3(0.0, float(fs[2]), 0.0)
		decor.add_child(fence)

	# 乱石：中环/外围交界、核心外沿、路侧。可多实例，轻微旋转缩放，不假对称。箱/垫 2 m 外。
	# 预览里靠近垫的那堆按现场 EXTRACT_POS=(0,18) 略外移，避免压垫。
	var rocks: Array = [
		[11.6, 3.4, 20.0, 1.05],
		[10.2, 9.6, 70.0, 0.9],
		[-14.2, 8.6, 140.0, 1.15],
		[-5.8, 14.5, 40.0, 0.85],
		[4.8, -7.4, 200.0, 1.0],
		[16.2, -13.4, 15.0, 1.1],
		[-11.8, -12.2, 260.0, 0.95],
		[2.2, 8.6, 110.0, 0.8],
	]
	for i in range(rocks.size()):
		var rs: Array = rocks[i]
		var rock := _make_decor_inst(Hd2d.MESH_EXTRACT_ROCKPILE, Hd2d.TEX_EXTRACT_COVER, "Rock_%d" % i)
		rock.position = Vector3(float(rs[0]), 0.0, float(rs[1]))
		rock.rotation_degrees = Vector3(0.0, float(rs[2]), 0.0)
		var sc: float = float(rs[3])
		rock.scale = Vector3(sc, sc, sc)
		decor.add_child(rock)


func _make_decor_inst(mesh_path: String, tex_path: String, nname: String) -> Node3D:
	var root := Node3D.new()
	root.name = nname
	var packed: PackedScene = load(mesh_path) as PackedScene
	if packed == null:
		push_warning("extract decor missing: %s" % mesh_path)
		return root
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return root
	inst.name = "glb"
	root.add_child(inst)
	_disable_collision_under(inst)
	_override_meshes(root, _make_extract_mat(tex_path))
	return root


func _add_label3d(pos: Vector3, text: String) -> void:
	var lb := Label3D.new()
	lb.text = text
	lb.font_size = 42
	lb.outline_size = 8
	lb.modulate = Color(0.98, 0.96, 0.90)
	lb.position = pos
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(lb)


func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.layer = 5
	hud.name = "RaidHUD"
	add_child(hud)

	var top := VBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top.offset_left = -280.0
	top.offset_right = 280.0
	top.offset_top = 16.0
	top.offset_bottom = 130.0
	top.add_theme_constant_override("separation", 4)
	hud.add_child(top)

	var bar_wrap := Control.new()
	bar_wrap.custom_minimum_size = Vector2(512, 32)
	bar_wrap.size = Vector2(512, 32)
	top.add_child(bar_wrap)
	var bg: TextureRect = ExtractUi.nearest_rect(ExtractUi.tex(ExtractUi.TIMER_BG), Vector2(512, 32))
	bar_wrap.add_child(bg)
	timer_fill_clip = Control.new()
	timer_fill_clip.clip_contents = true
	timer_fill_clip.position = Vector2(8, 7)
	timer_fill_clip.size = Vector2(TIMER_TRACK_W, TIMER_TRACK_H)
	bar_wrap.add_child(timer_fill_clip)
	_timer_tex_idle = ExtractUi.tex(ExtractUi.TIMER_FILL)
	_timer_tex_warn = ExtractUi.tex(ExtractUi.TIMER_WARN_FILL)
	# ColorRect 仅作纹理缺失兜底；有美术图时隐藏
	timer_fill_solid = ColorRect.new()
	timer_fill_solid.color = Color(1.0, 0.72, 0.28, 1.0)
	timer_fill_solid.position = Vector2.ZERO
	timer_fill_solid.size = Vector2(TIMER_TRACK_W, TIMER_TRACK_H)
	timer_fill_solid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer_fill_solid.visible = (_timer_tex_idle == null)
	timer_fill_clip.add_child(timer_fill_solid)
	timer_fill = ExtractUi.nearest_rect(_timer_tex_idle, Vector2(TIMER_TRACK_W, TIMER_TRACK_H))
	timer_fill.position = Vector2.ZERO
	timer_fill.modulate = Color(1, 1, 1, 1)
	timer_fill_clip.add_child(timer_fill)

	timer_label = Label.new()
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(timer_label, 22)
	top.add_child(timer_label)

	zone_label = Label.new()
	zone_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(zone_label, 16)
	top.add_child(zone_label)

	hp_label = Label.new()
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(hp_label, 16)
	top.add_child(hp_label)
	var hp_wrap := Control.new()
	hp_wrap.custom_minimum_size = Vector2(240, 10)
	hp_wrap.size = Vector2(240, 10)
	var hp_bg := ColorRect.new()
	hp_bg.color = Color(0.12, 0.08, 0.08, 0.9)
	hp_bg.size = Vector2(240, 10)
	hp_wrap.add_child(hp_bg)
	hp_fill = ColorRect.new()
	hp_fill.color = Color(0.78, 0.22, 0.22, 1.0)
	hp_fill.size = Vector2(240, 10)
	hp_wrap.add_child(hp_fill)
	var hp_center := CenterContainer.new()
	hp_center.add_child(hp_wrap)
	top.add_child(hp_center)

	hint_label = Label.new()
	hint_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint_label.offset_left = -420.0
	hint_label.offset_right = 420.0
	hint_label.offset_top = -64.0
	hint_label.offset_bottom = -28.0
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.text = "WASD 移动 · J/空格 挥击 · E 开箱/撤离 · F8 剩余10秒 · F9 死亡 · F10 超时"
	_style_label(hint_label, 15)
	hud.add_child(hint_label)

	toast_label = Label.new()
	toast_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast_label.offset_left = -400.0
	toast_label.offset_right = 400.0
	toast_label.offset_top = -100.0
	toast_label.offset_bottom = -70.0
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(toast_label, 16)
	hud.add_child(toast_label)


func _build_settle() -> void:
	settle_layer = CanvasLayer.new()
	settle_layer.layer = 20
	settle_layer.visible = false
	settle_layer.name = "SettleLayer"
	add_child(settle_layer)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.03, 0.05, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	settle_layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settle_layer.add_child(center)
	var host := Control.new()
	host.custom_minimum_size = ExtractUi.SETTLE_PANEL_PX
	host.size = ExtractUi.SETTLE_PANEL_PX
	host.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(host)
	settle_panel = ExtractUi.nearest_rect(ExtractUi.tex(ExtractUi.SETTLE_SUCCESS), ExtractUi.SETTLE_PANEL_PX)
	settle_panel.position = Vector2.ZERO
	settle_panel.size = ExtractUi.SETTLE_PANEL_PX
	host.add_child(settle_panel)
	# 标题画在面板上；正文叠在留空区，按钮停靠底部槽
	settle_title = Label.new()
	settle_title.visible = false
	host.add_child(settle_title)
	settle_body = Label.new()
	settle_body.position = Vector2(36, 72)
	settle_body.size = Vector2(440, 170)
	settle_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(settle_body, 15)
	host.add_child(settle_body)
	settle_return_btn = TextureButton.new()
	settle_return_btn.texture_normal = ExtractUi.tex(ExtractUi.SETTLE_BTN_IDLE)
	settle_return_btn.texture_hover = ExtractUi.tex(ExtractUi.SETTLE_BTN_HOVER)
	settle_return_btn.texture_pressed = ExtractUi.tex(ExtractUi.SETTLE_BTN_HOVER)
	settle_return_btn.ignore_texture_size = true
	settle_return_btn.stretch_mode = TextureButton.STRETCH_SCALE
	settle_return_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	settle_return_btn.custom_minimum_size = ExtractUi.SETTLE_BTN_PX
	settle_return_btn.size = ExtractUi.SETTLE_BTN_PX
	settle_return_btn.position = Vector2(
		(ExtractUi.SETTLE_PANEL_PX.x - ExtractUi.SETTLE_BTN_PX.x) * 0.5,
		ExtractUi.SETTLE_PANEL_PX.y - ExtractUi.SETTLE_BTN_PX.y - 24.0
	)
	settle_return_btn.pressed.connect(_return_farm)
	host.add_child(settle_return_btn)


func _style_label(lb: Label, size: int) -> void:
	lb.add_theme_font_size_override("font_size", size)
	lb.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90))
	lb.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.04, 0.92))
	lb.add_theme_constant_override("outline_size", 6)


func _on_time(remaining: float) -> void:
	if timer_label != null:
		timer_label.text = "局内剩余  %s" % RaidSession.format_remaining()
	if timer_fill_clip != null:
		var ratio: float = 0.0
		if RaidSession.RAID_SECONDS > 0.001:
			ratio = clampf(remaining / RaidSession.RAID_SECONDS, 0.0, 1.0)
		timer_fill_clip.size = Vector2(TIMER_TRACK_W * ratio, TIMER_TRACK_H)
		# 优先美术图：常态 idle_fill，低时（≤20%）warn_fill；ColorRect 仅纹理缺失时兜底
		if timer_fill != null:
			if ratio <= 0.2:
				if _timer_tex_warn != null:
					timer_fill.texture = _timer_tex_warn
					timer_fill.modulate = Color(1, 1, 1, 1)
					if timer_fill_solid != null:
						timer_fill_solid.visible = false
				else:
					timer_fill.modulate = Color(1.55, 0.95, 0.85, 1.0)
					if timer_fill_solid != null:
						timer_fill_solid.visible = true
						timer_fill_solid.color = Color(1.0, 0.38, 0.28, 1.0)
			else:
				if _timer_tex_idle != null:
					timer_fill.texture = _timer_tex_idle
					timer_fill.modulate = Color(1, 1, 1, 1)
					if timer_fill_solid != null:
						timer_fill_solid.visible = false
				else:
					timer_fill.modulate = Color(1.45, 1.25, 1.05, 1.0)
					if timer_fill_solid != null:
						timer_fill_solid.visible = true
						timer_fill_solid.color = Color(1.0, 0.72, 0.28, 1.0)


func _update_prompt() -> void:
	if player == null or zone_label == null:
		return
	var p: Vector3 = player.global_position
	zone_label.text = "入门图 · %s" % _zone_name(p)
	if hint_label == null:
		return
	# 开箱 UI 打开时藏底栏，避免和鉴定提示/背包叠
	if container_ui != null and bool(container_ui.get("visible")):
		hint_label.visible = false
		if toast_label != null:
			toast_label.visible = false
		return
	if not _settled:
		hint_label.visible = true
		if toast_label != null:
			toast_label.visible = true
	if _near(EXTRACT_POS):
		hint_label.text = "E 撤离（常开）· 成功将带回背包+装备+保险箱"
	elif _near(CRATE_POS):
		hint_label.text = "E 打开搜刮箱（先遮罩，鉴定后显现）"
	else:
		hint_label.text = "WASD 移动 · J/空格 挥击 · E 开箱/撤离 · F8 剩余10秒 · F9 死亡 · F10 超时"


func _zone_name(p: Vector3) -> String:
	var ax: float = absf(p.x)
	var az: float = absf(p.z)
	if ax <= 5.0 and az <= 5.0:
		return "核心"
	if ax <= 12.0 and az <= 12.0:
		return "中环"
	return "外围"


func _near(pos: Vector3) -> bool:
	if player == null:
		return false
	var d: Vector3 = player.global_position - pos
	d.y = 0.0
	return d.length() <= INTERACT_R


func _try_interact() -> void:
	if _near(EXTRACT_POS):
		RaidSession.finish("extract")
		return
	if _near(CRATE_POS):
		_open_container()
		return
	_toast("靠近搜刮箱或撤离点再按 E")


func _open_container() -> void:
	if container_ui == null:
		return
	if player != null:
		player.process_mode = Node.PROCESS_MODE_DISABLED
	if container_ui.has_method("open_ui"):
		container_ui.call("open_ui")


func _on_container_closed() -> void:
	if player != null:
		player.process_mode = Node.PROCESS_MODE_INHERIT


func _on_raid_ended(kind: String) -> void:
	if container_ui != null and container_ui.has_method("close_ui"):
		if container_ui.get("visible") == true:
			container_ui.visible = false
	if player != null:
		player.process_mode = Node.PROCESS_MODE_DISABLED
	_show_settle(kind)


func _show_settle(kind: String) -> void:
	_settled = true
	settle_layer.visible = true
	if toast_label != null:
		toast_label.text = ""
		toast_label.visible = false
	if hint_label != null:
		hint_label.text = ""
		hint_label.visible = false
	if settle_panel != null:
		settle_panel.texture = ExtractUi.tex(ExtractUi.settle_panel_path(kind))
	var title: String = "结算"
	var rule: String = ""
	match kind:
		"extract":
			title = "成功撤离"
			rule = "背包 + 装备 + 保险箱全部保留。现世时间从入场瞬间继续（局内已暂停时钟）。"
		"death":
			title = "死亡"
			rule = "仅保留保险箱。现世已跨至次日 06:00。"
		"timeout":
			title = "超时"
			rule = "仅保留保险箱。现世不跨日。"
		_:
			title = "结算"
			rule = kind
	if settle_title != null:
		settle_title.text = title
	var kept: Array = []
	var lost: Array = []
	if kind == "extract":
		kept = RaidSession.equipment.duplicate()
		kept.append_array(RaidSession.backpack.duplicate())
		kept.append_array(RaidSession.safe.duplicate())
	else:
		kept = RaidSession.safe.duplicate()
		lost = RaidSession.equipment.duplicate()
		lost.append_array(RaidSession.backpack.duplicate())
	var lines: PackedStringArray = PackedStringArray()
	lines.append(rule)
	lines.append("现世：%s  %s" % [GameClock.day_text(), GameClock.clock_text()])
	lines.append("体力：%d" % int(PlayerData.stamina))
	lines.append("带回：%s" % _item_list(kept))
	if not lost.is_empty():
		lines.append("丢失：%s" % _item_list(lost))
	settle_body.text = "\n".join(lines)


func _item_list(items: Array) -> String:
	if items.is_empty():
		return "（无）"
	var parts: PackedStringArray = PackedStringArray()
	for entry in items:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var item: Dictionary = entry
		parts.append("%s（%s）" % [str(item.get("name", "?")), RaidSession.quality_name(int(item.get("quality", 0)))])
	if parts.is_empty():
		return "（无）"
	return "、".join(parts)


func _return_farm() -> void:
	SceneRouter.goto("farm")


func _toast(text: String) -> void:
	if toast_label == null:
		return
	toast_label.text = text
	toast_label.modulate.a = 1.0

func _spawn_threats() -> void:
	var specs: Array = [
		[THREAT_MID, "中环", 3.0],
		[THREAT_CORE, "核心", 1.6],
	]
	for spec in specs:
		var node := Area3D.new()
		node.set_script(ThreatDummyScript)
		add_child(node)
		if node.has_method("setup"):
			node.call("setup", spec[0], spec[1], spec[2])


func debug_swing() -> void:
	_try_swing()


func _try_swing() -> void:
	if player == null or _settled:
		return
	if container_ui != null and bool(container_ui.get("visible")):
		return
	var ok := false
	if player.has_method("try_swing"):
		ok = bool(player.call("try_swing"))
	else:
		player.play_farmwork("hoe")
		ok = true
	if not ok:
		return
	var hit := 0
	for n in get_tree().get_nodes_in_group("raid_threats"):
		if n != null and n.has_method("try_take_hit") and bool(n.call("try_take_hit", player)):
			hit += 1
	if hit > 0:
		_toast("挥击命中 ×%d" % hit)
	else:
		_toast("挥击")


func _on_hp(value: float) -> void:
	if hp_label != null:
		hp_label.text = "生命  %.0f / %.0f" % [value, RaidSession.HP_MAX]
	if hp_fill != null:
		var ratio: float = 0.0
		if RaidSession.HP_MAX > 0.001:
			ratio = clampf(value / RaidSession.HP_MAX, 0.0, 1.0)
		hp_fill.size = Vector2(240.0 * ratio, 10.0)
		if ratio <= 0.3:
			hp_fill.color = Color(0.92, 0.18, 0.16, 1.0)
		else:
			hp_fill.color = Color(0.78, 0.22, 0.22, 1.0)
