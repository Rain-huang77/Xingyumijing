extends Node3D
## 星陨矿谷首版灰盒：外围/中环/核心三环、15 分钟倒计时、常开撤离点、
## 搜刮箱、可避可打威胁。先用固定布局验证首个秘境的搜打撤节奏。
## 不改农场 P0。

const REALM_ID := "starfall_mine_valley"
const REALM_NAME := "星陨矿谷"
const REALM_LAYER := 1
const REALM_SEED := 1001

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")

const EXTRACT_POS := Vector3(0.0, 0.0, 18.0)
const CRATE_POS := Vector3(8.0, 0.0, 6.0)
const SPAWN_POS := Vector3(0.0, 0.0, 16.0)
## 第一秘境核心地标：星晶裂隙北侧的星门，当前只做可读的灰盒目标。
const STAR_GATE_POS := Vector3(0.0, 0.0, -7.0)
const STAR_CRACK_POS := Vector3(0.0, 0.08, -1.8)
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
var settle_return_btn: Button
var _cam_locked: bool = false
var _settled: bool = false
var hp_label: Label
var hp_fill: ColorRect
var _warm_hud: CanvasLayer
var _warm_pause: CanvasLayer


func _ready() -> void:
	SceneRouter.current_id = "extraction"
	GameState.set_region("extraction")
	set_meta("realm_id", REALM_ID)
	set_meta("realm_name", _realm_display_name())
	set_meta("layer", REALM_LAYER)
	set_meta("seed", REALM_SEED)
	_build_world()
	_build_hud()
	_build_settle()
	_warm_pause = preload("res://scenes/ui/pause_menu.tscn").instantiate()
	add_child(_warm_pause)
	_warm_pause.get("title_btn").disabled = true
	_warm_pause.get("title_btn").tooltip_text = "探索中请先撤离或结束本次探索"
	_warm_pause.connect("resumed", func():
		if player != null and player.get("is_fp"): Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	)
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
	_toast("%s · 中环/核心有威胁，可绕开或挥击 · 倒计时 %s" % [_realm_display_name(), RaidSession.format_remaining()])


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
		if k.keycode == KEY_F or k.keycode == KEY_ENTER:
			_return_farm()
		return
	if container_ui != null and container_ui.visible:
		return
	if k.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_warm_pause.call("open")
		return
	if k.keycode == KEY_F:
		_try_interact()
		get_viewport().set_input_as_handled()
	elif k.keycode == KEY_J:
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


func debug_overview_cam() -> void:
	_cam_locked = true
	_aim_cam(Vector3(0.0, 0.3, 4.0), 45.0, -50.0, 28.0, 32.0)


func debug_look_extract() -> void:
	_cam_locked = true
	_aim_cam(EXTRACT_POS + Vector3(0.0, 0.6, 0.0), 45.0, -36.0, 12.0, 8.0)


func debug_look_crate() -> void:
	_cam_locked = true
	_aim_cam(CRATE_POS + Vector3(0.0, 0.5, 0.0), 40.0, -32.0, 10.0, 7.0)


func debug_look_star_gate() -> void:
	_cam_locked = true
	_aim_cam(STAR_GATE_POS + Vector3(0.0, 1.3, 0.0), 45.0, -28.0, 9.0, 8.0)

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
	we.background_color = Color(0.035, 0.055, 0.09)
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color(0.27, 0.36, 0.48)
	we.ambient_light_energy = 0.72
	we.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.glow_enabled = true
	we.glow_intensity = 0.45
	we.glow_bloom = 0.08
	we.fog_enabled = true
	we.fog_light_color = Color(0.12, 0.22, 0.29)
	we.fog_density = 0.008
	we.fog_sky_affect = 0.35
	env.environment = we
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(0.55, 0.72, 0.88)
	sun.light_energy = 0.72
	sun.shadow_enabled = true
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
	_add_starfall_core()
	_add_starfall_landmarks()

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


func _add_starfall_core() -> void:
	## 星陨矿谷的首个视觉锚点：低矮裂隙、星晶簇和核心星门占位。
	var core := Node3D.new()
	core.name = "StarfallCore"
	add_child(core)
	var crystal_mat := StandardMaterial3D.new()
	crystal_mat.albedo_color = Color("#287a87")
	crystal_mat.roughness = 0.32
	crystal_mat.emission_enabled = true
	crystal_mat.emission = Color("#2ebfd0")
	crystal_mat.emission_energy_multiplier = 2.2
	crystal_mat.metallic = 0.0
	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color("#9d6f35")
	gold_mat.roughness = 0.48
	gold_mat.emission_enabled = true
	gold_mat.emission = Color("#ffbd53")
	gold_mat.emission_energy_multiplier = 1.5

	for data in [
		[Vector3(-2.3, 0.72, -0.5), Vector3(0.5, 1.45, 0.55), -18.0],
		[Vector3(-1.0, 0.8, 0.1), Vector3(0.45, 1.6, 0.45), 12.0],
		[Vector3(1.4, 0.65, 0.4), Vector3(0.52, 1.3, 0.52), -24.0],
		[Vector3(2.6, 0.85, -0.3), Vector3(0.4, 1.7, 0.42), 20.0],
	]:
		var crystal := _add_box(core, "StarCrystal", data[0], data[1], crystal_mat)
		crystal.rotation_degrees.z = float(data[2])

	var fissure := _add_box(core, "StarFissure", Vector3(0.0, 0.07, -1.8), Vector3(7.0, 0.06, 0.42), crystal_mat)
	fissure.rotation_degrees.y = -8.0
	var gate := _add_cylinder(core, "StarGate", Vector3(0.0, 2.1, -4.8), 2.2, 0.18, gold_mat)
	gate.rotation_degrees.x = 90.0
	_add_label3d(Vector3(0.0, 3.1, -4.8), "星门 · 核心北侧")


func _add_box(parent: Node3D, nname: String, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var node := MeshInstance3D.new()
	node.name = nname
	node.position = pos
	node.mesh = mesh
	parent.add_child(node)
	return node


func _add_cylinder(parent: Node3D, nname: String, pos: Vector3, radius: float, height: float, mat: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 24
	mesh.material = mat
	var node := MeshInstance3D.new()
	node.name = nname
	node.position = pos
	node.mesh = mesh
	parent.add_child(node)
	return node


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


func _add_starfall_landmarks() -> void:
	## 以基础几何体表达星陨矿谷的记忆点，正式模型后续只需替换这个挂点节点。
	var root := Node3D.new()
	root.name = "StarfallLandmarks"
	add_child(root)

	var crack_mat := _make_emissive_mat(Color("#164653"), Color("#29c8d5"), 2.4, 0.42)
	var crystal_mat := _make_emissive_mat(Color("#183a55"), Color("#49d7e7"), 3.0, 0.28)
	var gate_mat := _make_emissive_mat(Color("#3b245e"), Color("#d7a94f"), 2.0, 0.5)

	# 中央裂隙：三条窄的发光岩脊，沿核心向北指向星门。
	for data in [
		[Vector3(-1.2, 0.16, -3.2), Vector3(0.28, 0.18, 5.4), -7.0],
		[Vector3(0.0, 0.20, -3.5), Vector3(0.34, 0.22, 6.2), 2.0],
		[Vector3(1.25, 0.14, -3.0), Vector3(0.24, 0.16, 4.8), 10.0],
	]:
		var shard := _add_box(root, "StarCrystalRift", data[0], data[1], crack_mat)
		shard.rotation_degrees.y = float(data[2])

	# 裂隙周边的低矮星晶簇，保持路线可读，不生成碰撞。
	for data in [
		[Vector3(-3.1, 0.6, -2.1), Vector3(0.55, 1.15, 0.55), -14.0],
		[Vector3(2.8, 0.7, -3.4), Vector3(0.6, 1.35, 0.6), 18.0],
		[Vector3(-2.6, 0.45, -5.2), Vector3(0.42, 0.85, 0.42), -25.0],
	]:
		var crystal := _add_box(root, "StarCrystal", data[0], data[1], crystal_mat)
		crystal.rotation_degrees = Vector3(0.0, float(data[2]), -8.0)

	# 星门灰盒：两个立柱和顶部横梁，北侧留出可接近空间。
	for data in [
		[Vector3(-2.5, 1.7, -7.0), Vector3(0.55, 3.4, 0.55)],
		[Vector3(2.5, 1.7, -7.0), Vector3(0.55, 3.4, 0.55)],
		[Vector3(0.0, 3.25, -7.0), Vector3(5.55, 0.5, 0.55)],
	]:
		_add_box(root, "StarGateFrame", data[0], data[1], gate_mat)
	var ring := _add_torus(root, "StarGateRing", STAR_GATE_POS + Vector3(0.0, 1.75, 0.0), 1.8, 0.12, gate_mat)
	ring.rotation_degrees.x = 90.0
	_add_label3d(STAR_GATE_POS + Vector3(0.0, 4.2, 0.0), "星门 · 第一层")
	var gate_light := OmniLight3D.new()
	gate_light.name = "StarGateLight"
	gate_light.position = STAR_GATE_POS + Vector3(0.0, 1.8, 0.0)
	gate_light.light_color = Color("#5bd2df")
	gate_light.light_energy = 1.6
	gate_light.omni_range = 7.0
	root.add_child(gate_light)


func _make_emissive_mat(albedo: Color, emission: Color, energy: float, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = roughness
	mat.metallic = 0.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.emission_enabled = true
	mat.emission = emission
	mat.emission_energy_multiplier = energy
	return mat


func _add_torus(parent: Node3D, name: String, pos: Vector3, radius: float, tube_radius: float, mat: Material) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = maxf(0.05, radius - tube_radius)
	mesh.outer_radius = radius + tube_radius
	mesh.rings = 32
	mesh.ring_segments = 10
	mesh.material = mat
	var node := MeshInstance3D.new()
	node.name = name
	node.position = pos
	node.mesh = mesh
	parent.add_child(node)
	return node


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
	_warm_hud = CanvasLayer.new()
	_warm_hud.set_script(load("res://scenes/ui/warm_raid_hud.gd"))
	add_child(_warm_hud)
	timer_label = _warm_hud.get("timer_label")
	zone_label = _warm_hud.get("zone_label")
	hint_label = _warm_hud.get("hint_label")
	toast_label = _warm_hud.get("toast_label")


func _build_settle() -> void:
	settle_layer = CanvasLayer.new()
	settle_layer.name = "SettleLayer"
	settle_layer.set_script(load("res://scenes/ui/warm_settlement.gd"))
	add_child(settle_layer)


func _style_label(lb: Label, size: int) -> void:
	lb.add_theme_font_size_override("font_size", size)
	lb.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90))
	lb.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.04, 0.92))
	lb.add_theme_constant_override("outline_size", 6)


func _on_time(_remaining: float) -> void:
	if timer_label != null: timer_label.text = RaidSession.format_remaining()


func _update_prompt() -> void:
	if player == null or zone_label == null:
		return
	var p: Vector3 = player.global_position
	zone_label.text = "%s · 第 %d 层 · %s" % [_realm_display_name(), REALM_LAYER, _zone_name(p)]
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
		hint_label.text = "F 撤离 · 当前可用"
	elif _near(CRATE_POS):
		hint_label.text = "F 打开搜刮箱"
	elif _near(STAR_GATE_POS):
		hint_label.text = "F 检查星门 · 当前为第一层灰盒"
	else:
		hint_label.visible = false


func _zone_name(p: Vector3) -> String:
	var ax: float = absf(p.x)
	var az: float = absf(p.z)
	if ax <= 5.0 and az <= 5.0:
		return "核心"
	if ax <= 12.0 and az <= 12.0:
		return "中环"
	return "外围"


func _realm_display_name() -> String:
	return REALM_NAME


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
	if _near(STAR_GATE_POS):
		_toast("星门已定位 · 第一层推进功能将在下一阶段接入")
		return
	_toast("靠近搜刮箱或撤离点再按 F")


func _open_container() -> void:
	if _warm_hud != null: _warm_hud.hide()
	if container_ui == null:
		return
	if player != null:
		player.process_mode = Node.PROCESS_MODE_DISABLED
	if container_ui.has_method("open_ui"):
		container_ui.call("open_ui")


func _on_container_closed() -> void:
	if _warm_hud != null and not _settled: _warm_hud.show()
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
	if _warm_hud != null: _warm_hud.hide()
	if player != null: player.process_mode = Node.PROCESS_MODE_DISABLED
	if container_ui != null: container_ui.hide()
	settle_layer.call("show_result", kind)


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


func _on_hp(_value: float) -> void:
	pass
