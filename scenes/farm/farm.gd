extends Node3D
## 开局农场 — 尺寸终表 v1 + P0 GLB（assets/art/hd2d/farm）
## 布局：18 格 6×3；路朝 +Z 镇口；正交相机 pitch-50 / yaw45 / size12
## 可读性：田格视觉缩缝 + 田台/描边/强选中框；屋塘拉开三角；不改 1格=1m

const TOOL_NAMES := {1: "锄头", 2: "喷壶", 3: "种子"}
## 田格视觉边长相对 CELL 的比例（格心仍按 1m；沟缝只做可读性）
const PLOT_VISUAL_SCALE := 0.88
const FIELD_ORIGIN := Vector3(0.0, 0.0, 0.0) ## 田区西南外包角
const FIELD_SIZE := Vector2(6.0, 3.0) ## X×Z 外包（米）

## 相机模式：fixed = 固定全景机位（不跟随，覆盖全农场）；follow = 跟随玩家
const CAM_MODE := "fixed"
const FARM_CENTER := Vector3(3.2, 0.0, 2.0) ## 全景构图中心（屋/田/塘/镇口四地标重心）
const CAM_SIZE_FIXED := 26.0 ## 对角跨度约 30.4m ÷ sin(50°) ≈ 23.3，留边至 26

## state: bare | cleared | tilled | wet | sprout
var plots: Array[Dictionary] = []
var current_tool := 1
var _target := -1
var _sleeping := false ## 区分"上床睡觉"与"2:00 昏迷"两种跨日

@onready var camera: Camera3D = $Camera3D
@onready var sun: DirectionalLight3D = $Sun
@onready var env: Environment = $WorldEnvironment.environment
@onready var player: CharacterBody3D = $Player
@onready var hud = $HUD
@onready var selector: MeshInstance3D = $PlotSelector
@onready var plots_root: Node3D = $Plots
@onready var ground_root: Node3D = $Ground
@onready var road_root: Node3D = $PathToTown
@onready var cabin: Node3D = $Cabin
@onready var pond: Node3D = $Pond
@onready var decor: Node3D = $Decor
@onready var socket_bed: Marker3D = $Cabin/farm_socket_cabin_bed
@onready var socket_door: Marker3D = $Cabin/farm_socket_cabin_door
@onready var socket_water: Marker3D = $Pond/farm_socket_pond_water
@onready var socket_gate: Node3D = $farm_socket_gate_town
@onready var pause_menu = $PauseMenu
@onready var inventory_panel = $InventoryPanel


func _ready() -> void:
	print("[farm] _ready 开始")
	SceneRouter.current_id = "farm"
	GameState.set_region("farm")
	_trace("region ok")
	_setup_camera()
	_trace("camera ok")
	_setup_selector()
	_trace("selector ok")
	_build_field_pad()
	_trace("field pad ok")
	_mount_p0_props()
	_trace("p0 props ok")
	_apply_prop_albedos()
	_trace("prop albedo ok")
	_mount_opening_scene_v1()
	_trace("opening scene v1 ok")
	_mount_look_polish_v1()
	_trace("look polish v1 ok")
	_build_plots()
	_trace("plots ok")
	if hud.has_method("set_tool_index"):
		hud.set_tool_index(current_tool)
	elif hud.has_method("set_tool"):
		hud.set_tool(TOOL_NAMES[current_tool])
	if LootSell.inventory_has_loot():
		hud.toast("战利品可到铁匠铺回收 · 走到镇门按 F 进镇")
	else:
		hud.toast("农场 · E 用工具 · F 交互 · B 背包 · Shift 切视角")
	_trace("hud ok")
	GameClock.new_day.connect(_on_new_day)
	add_to_group("save_providers")
	pause_menu.resumed.connect(_on_pause_resumed)
	pause_menu.title_requested.connect(_on_pause_title)
	inventory_panel.closed.connect(_on_inventory_closed)
	var sd: Variant = SaveSystem.take_scene_data(name)
	if typeof(sd) == TYPE_DICTIONARY:
		apply_save_data(sd)
	_trace("ready done")
	print("[farm] _ready 完成")


## 诊断探针：设环境变量 XINGYU_TRACE=1 时把 _ready 各阶段写入 user://boot_flow_trace.log
## （排查进场景问题用，正常运行零开销）
func _trace(msg: String) -> void:
	if not OS.has_environment("XINGYU_TRACE"):
		return
	var f := FileAccess.open("user://boot_flow_trace.log", FileAccess.READ_WRITE if FileAccess.file_exists("user://boot_flow_trace.log") else FileAccess.WRITE)
	if f != null:
		f.seek_end()
		f.store_line("%6.2fs  farm: %s" % [Time.get_ticks_msec() / 1000.0, msg])
		f.close()


func _setup_camera() -> void:
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.near = Hd2d.CAM_NEAR
	camera.far = Hd2d.CAM_FAR
	if CAM_MODE == "fixed":
		## 固定全景：一次性架好机位，此后不再移动
		camera.size = CAM_SIZE_FIXED
		var yaw := deg_to_rad(Hd2d.CAM_YAW_DEG)
		var pitch := deg_to_rad(Hd2d.CAM_PITCH_DEG)
		var dist := 30.0
		var offset := Vector3(
			sin(yaw) * cos(pitch) * dist,
			-sin(pitch) * dist,
			cos(yaw) * cos(pitch) * dist
		)
		camera.global_position = FARM_CENTER + offset
		camera.look_at(FARM_CENTER, Vector3.UP)
	else:
		camera.size = Hd2d.CAM_SIZE
		camera.rotation_degrees = Vector3(Hd2d.CAM_PITCH_DEG, Hd2d.CAM_YAW_DEG, 0.0)


func _setup_selector() -> void:
	## 强对比选中框：底板 + 亮边框（不改玩法格心）
	var root_mat := StandardMaterial3D.new()
	root_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	root_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	root_mat.albedo_color = Color(0.35, 1.0, 0.45, 0.28)
	root_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pad := PlaneMesh.new()
	pad.size = Vector2(Hd2d.CELL * 0.98, Hd2d.CELL * 0.98)
	pad.material = root_mat
	selector.mesh = pad
	selector.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	## 清掉旧边框子节点后重建
	for c in selector.get_children():
		selector.remove_child(c)
		c.free()

	var edge_mat := StandardMaterial3D.new()
	edge_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	edge_mat.albedo_color = Color(0.95, 1.0, 0.35, 1.0)
	edge_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var thick := 0.045
	var len_ := Hd2d.CELL * 0.98
	for info in [
		{"n": "N", "size": Vector3(len_, 0.03, thick), "pos": Vector3(0, 0.02, -len_ * 0.5 + thick * 0.5)},
		{"n": "S", "size": Vector3(len_, 0.03, thick), "pos": Vector3(0, 0.02, len_ * 0.5 - thick * 0.5)},
		{"n": "W", "size": Vector3(thick, 0.03, len_), "pos": Vector3(-len_ * 0.5 + thick * 0.5, 0.02, 0)},
		{"n": "E", "size": Vector3(thick, 0.03, len_), "pos": Vector3(len_ * 0.5 - thick * 0.5, 0.02, 0)},
	]:
		var mi := MeshInstance3D.new()
		mi.name = "Edge%s" % info["n"]
		var box := BoxMesh.new()
		box.size = info["size"]
		box.material = edge_mat
		mi.mesh = box
		mi.position = info["pos"]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		selector.add_child(mi)


func _build_field_pad() -> void:
	## 田台：略抬高、深土色，和草地坪拉开对比；外包描边框住干净 6×3
	## 已烘焙进 tscn 时跳过（编辑器微调以场景文件为准）
	if get_node_or_null("FieldPad") != null:
		return

	var pad_root := Node3D.new()
	pad_root.name = "FieldPad"
	pad_root.position = Vector3(FIELD_SIZE.x * 0.5, 0.0, FIELD_SIZE.y * 0.5)
	add_child(pad_root)
	move_child(pad_root, plots_root.get_index())

	var soil_mat := StandardMaterial3D.new()
	soil_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	soil_mat.albedo_color = Color(0.28, 0.18, 0.10)
	soil_mat.roughness = 0.92

	var bed := MeshInstance3D.new()
	bed.name = "Bed"
	var bed_mesh := BoxMesh.new()
	bed_mesh.size = Vector3(FIELD_SIZE.x + 0.24, 0.08, FIELD_SIZE.y + 0.24)
	bed_mesh.material = soil_mat
	bed.mesh = bed_mesh
	bed.position = Vector3(0, 0.02, 0)
	pad_root.add_child(bed)

	var rim_mat := StandardMaterial3D.new()
	rim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rim_mat.albedo_color = Color(0.62, 0.48, 0.28)
	var rim_t := 0.08
	var fx := FIELD_SIZE.x + 0.24
	var fz := FIELD_SIZE.y + 0.24
	for info in [
		{"n": "RimN", "size": Vector3(fx + rim_t, 0.06, rim_t), "pos": Vector3(0, 0.07, -fz * 0.5)},
		{"n": "RimS", "size": Vector3(fx + rim_t, 0.06, rim_t), "pos": Vector3(0, 0.07, fz * 0.5)},
		{"n": "RimW", "size": Vector3(rim_t, 0.06, fz), "pos": Vector3(-fx * 0.5, 0.07, 0)},
		{"n": "RimE", "size": Vector3(rim_t, 0.06, fz), "pos": Vector3(fx * 0.5, 0.07, 0)},
	]:
		var rim := MeshInstance3D.new()
		rim.name = info["n"]
		var bm := BoxMesh.new()
		bm.size = info["size"]
		bm.material = rim_mat
		rim.mesh = bm
		rim.position = info["pos"]
		pad_root.add_child(rim)

	## 垄沟线：沿格线画浅槽，斜俯一眼读出 6×3
	var groove_mat := StandardMaterial3D.new()
	groove_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	groove_mat.albedo_color = Color(0.16, 0.10, 0.06)
	var g := 0.04
	for col in range(7):
		var gx := -FIELD_SIZE.x * 0.5 + float(col)
		var line := MeshInstance3D.new()
		line.name = "GrooveV%d" % col
		var lm := BoxMesh.new()
		lm.size = Vector3(g, 0.025, FIELD_SIZE.y)
		lm.material = groove_mat
		line.mesh = lm
		line.position = Vector3(gx, 0.065, 0)
		pad_root.add_child(line)
	for row in range(4):
		var gz := -FIELD_SIZE.y * 0.5 + float(row)
		var line2 := MeshInstance3D.new()
		line2.name = "GrooveH%d" % row
		var lm2 := BoxMesh.new()
		lm2.size = Vector3(FIELD_SIZE.x, 0.025, g)
		lm2.material = groove_mat
		line2.mesh = lm2
		line2.position = Vector3(0, 0.065, gz)
		pad_root.add_child(line2)


func _process(delta: float) -> void:
	_update_camera(delta)
	_update_sun()
	_update_target()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_menu"):
		get_viewport().set_input_as_handled() ## 防止同一事件传给菜单又立刻关闭
		pause_menu.open()
		return
	if event.is_action_pressed("shift_view"):
		_toggle_view(); return
	if event.is_action_pressed("open_inventory"):
		if not inventory_panel.visible:
			inventory_panel.open()
			if is_fp_view:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if event.is_action_pressed("interact"):
		_interact(); return
	if event.is_action_pressed("use_tool"):
		_use_tool(); return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		var idx := k.keycode - KEY_1 + 1
		if idx >= 1 and idx <= 3:
			current_tool = idx
			if hud.has_method("set_tool_index"):
				hud.set_tool_index(idx)
			elif hud.has_method("set_tool"):
				hud.set_tool(TOOL_NAMES[idx])


## ---------- GDO2026 shift 玩法：上帝视角 / 第一人称切换 ----------

var is_fp_view := false

func _toggle_view() -> void:
	is_fp_view = not is_fp_view
	var pl := get_node_or_null("Player")
	if pl == null or not pl.has_method("set_fp_mode"):
		is_fp_view = false
		return
	pl.set_fp_mode(is_fp_view)
	camera.current = not is_fp_view
	if is_fp_view:
		hud.toast("第一人称 · 鼠标转向 · WASD 移动 · Shift 切回上帝视角")
	else:
		hud.toast("上帝视角 · Shift 切入第一人称")


## ---------- 暂停菜单回调 ----------

func _on_pause_resumed() -> void:
	## 恢复游戏：若此前在第一人称，重新捕获鼠标
	if is_fp_view:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_inventory_closed() -> void:
	## 背包关闭：FP 下重新捕获鼠标
	if is_fp_view:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_pause_title() -> void:
	## 返回标题：复位视角状态，避免下次进农场残留第一人称
	is_fp_view = false
	camera.current = true
	if player != null and player.has_method("set_fp_mode"):
		player.set_fp_mode(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	SceneRouter.goto("boot")


## F 交互：场景物件（床/门/水塘/镇门/未来的地图入口）。田块耕作走 E。
func _interact() -> void:
	if _near(socket_bed, Hd2d.REACH_PROP) or _near(socket_door, Hd2d.REACH_PROP):
		_sleep(); return
	if _near(socket_water, Hd2d.REACH_PROP):
		PlayerData.has_water = true
		hud.toast("打满了一壶水"); return
	if _near(socket_gate, Hd2d.REACH_PROP):
		SceneRouter.goto("town"); return
	hud.toast("附近没有可交互的对象（床 / 水塘 / 镇门）")


## E 使用：当前工具作用于选中的田块
func _use_tool() -> void:
	if _target < 0:
		hud.toast("附近没有可耕作的田块"); return
	match current_tool:
		1: _hoe(plots[_target])
		2: _water(plots[_target])
		3: _seed(plots[_target])


func _near(n: Node3D, dist: float) -> bool:
	if n == null or player == null:
		return false
	var a := Vector2(n.global_position.x, n.global_position.z)
	var p := Vector2(player.global_position.x, player.global_position.z)
	return a.distance_to(p) <= dist


func _hoe(plot: Dictionary) -> void:
	match plot["state"]:
		"bare":
			if not _spend(1.0): return
			plot["state"] = "cleared"; _refresh_plot(plot); hud.toast("清出了地块")
			if player.has_method("play_farmwork"):
				player.play_farmwork("hoe")
		"cleared":
			if not _spend(1.0): return
			plot["state"] = "tilled"; _refresh_plot(plot); hud.toast("翻好了土")
			if player.has_method("play_farmwork"):
				player.play_farmwork("hoe")
		_:
			hud.toast("这里不用锄了")


func _water(plot: Dictionary) -> void:
	if plot["state"] != "tilled":
		hud.toast("先翻土再浇"); return
	if not PlayerData.has_water:
		hud.toast("壶是空的，先去水塘取水"); return
	if not _spend(1.0): return
	PlayerData.has_water = false
	plot["state"] = "wet"; _refresh_plot(plot); hud.toast("浇好了（壶空了）")
	if player.has_method("play_farmwork"):
		player.play_farmwork("water")


func _seed(plot: Dictionary) -> void:
	if plot["state"] != "wet":
		hud.toast("要在湿土上播种"); return
	if PlayerData.count_item("veg_seed") <= 0:
		hud.toast("没有种子了"); return
	if not _spend(1.0): return
	PlayerData.add_item("veg_seed", -1)
	plot["state"] = "sprout"; _refresh_plot(plot); hud.toast("播下种子")
	if player.has_method("play_farmwork"):
		player.play_farmwork("sow")


func _spend(amount: float) -> bool:
	if not PlayerData.use_stamina(amount):
		hud.toast("体力不足"); return false
	return true


func _sleep() -> void:
	hud.toast("回屋睡觉……")
	PlayerData.restore_stamina()
	PlayerData.has_water = false
	_sleeping = true
	GameClock.go_to_next_day()
	_sleeping = false
	var ok := SaveSystem.save_game()
	hud.toast("新的一天 · 体力已恢复" + (" · 已存档" if ok else " · 存档失败！"))


## 凌晨 2:00 昏迷线：不算睡觉但同样跨日 + 落盘，杜绝"读档回退当日"。
## 惩罚结算（扣金币 10% / 野外材料 30%）为后续 TODO。
func _on_new_day(_d: int, _s: int) -> void:
	if _sleeping:
		return
	hud.toast("在野外昏倒了……")
	PlayerData.restore_stamina()
	PlayerData.has_water = false
	SaveSystem.save_game()


# ---------- 存档（save_providers 协议） ----------

func get_save_data() -> Dictionary:
	var states: Array = []
	for p in plots:
		states.append(p["state"])
	return {"plots": states}


func apply_save_data(data: Dictionary) -> void:
	var states: Variant = data.get("plots", [])
	if typeof(states) != TYPE_ARRAY or states.size() != plots.size():
		push_warning("farm: 存档田块数量不匹配，忽略")
		return
	for i in plots.size():
		var st := String(states[i])
		if st in ["bare", "cleared", "tilled", "wet", "sprout"]:
			plots[i]["state"] = st
			_refresh_plot(plots[i])
	hud.toast("读档完成 · %s" % GameClock.day_text())


## ---------- P0 GLB 挂载 ----------

func _mount_p0_props() -> void:
	## P0 GLB 挂载；已烘焙（Ground 下有内容）时跳过，保留编辑器里的手动微调
	if ground_root.get_child_count() > 0:
		return
	_clear_children(ground_root)
	_instance_glb(ground_root, Hd2d.MESH_GROUND)

	_clear_children(road_root)
	## 路 mesh 本地 z=0..8；放在 z=2 使尽头贴近 gate z=10
	_instance_glb(road_root, Hd2d.MESH_ROAD)

	_fill_mesh_slot(cabin, Hd2d.MESH_CABIN)
	_ensure_box_col(cabin, "farm_col_cabin", Vector3(4.2, 3.5, 5.5), Vector3(0, 1.75, 0))

	_fill_mesh_slot(pond, Hd2d.MESH_POND)
	_ensure_box_col(pond, "farm_col_pond", Vector3(3.4, 0.6, 4.2), Vector3(0, 0.2, 0))

	_fill_mesh_slot(socket_gate, Hd2d.MESH_GATE)

	_clear_children(decor)
	## 树避开新屋塘三角：屋约 (-3,-5)、塘约 (10,3.5)、田 (0..6,0..3)
	_place_tree(Hd2d.MESH_TREE_A, Vector3(-6.5, 0, -1.5), "TreeA")
	_place_tree(Hd2d.MESH_TREE_B, Vector3(6.8, 0, 7.0), "TreeB")
	_place_tree(Hd2d.MESH_TREE_C, Vector3(-5.5, 0, 6.5), "TreeC")
	_place_tree(Hd2d.MESH_TREE_A, Vector3(12.5, 0, -1.5), "TreeD")
	_place_tree(Hd2d.MESH_TREE_B, Vector3(-1.0, 0, 9.0), "TreeE")
	_place_tree(Hd2d.MESH_TREE_C, Vector3(11.5, 0, 8.0), "TreeF")
	var stump := Node3D.new()
	stump.name = "Stump"
	stump.position = Vector3(-4.5, 0, 0.8)
	decor.add_child(stump)
	_instance_glb(stump, Hd2d.MESH_STUMP)



func _apply_prop_albedos() -> void:
	## 美术 2026-11-10 屋塘树 albedo v1：新 GLB 已带 UV；材质不乘顶点色；Nearest 关 mip。
	_apply_albedo_under(cabin, Hd2d.TEX_CABIN)
	_apply_albedo_under(pond, Hd2d.TEX_POND)
	if decor == null:
		return
	for tree_name in ["TreeA", "TreeB", "TreeC", "TreeD", "TreeE", "TreeF"]:
		var tree_n := decor.get_node_or_null(tree_name)
		if tree_n != null:
			_apply_albedo_under(tree_n, Hd2d.TEX_TREE)
	var stump_n := decor.get_node_or_null("Stump")
	if stump_n != null:
		_apply_albedo_under(stump_n, Hd2d.TEX_STUMP)


func _apply_albedo_under(root: Node, tex_path: String) -> void:
	if root == null:
		return
	var tex: Texture2D = load(tex_path) as Texture2D
	if tex == null:
		push_warning("farm albedo missing: %s" % tex_path)
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.albedo_color = Color.WHITE
	mat.albedo_texture = tex
	mat.roughness = 0.85
	mat.metallic = 0.0
	mat.vertex_color_use_as_albedo = false
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_override_meshes(root, mat)


func _override_meshes(n: Node, mat: Material) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_override = mat
	for c in n.get_children():
		_override_meshes(c, mat)
func _mount_opening_scene_v1() -> void:
	## 美术 2026-11-10 开局农场完整场景 v1。
	## 坐标策略：不挪木屋 / 18 格 / 水塘 / 镇口门 / 床 / 取水挂点。
	## 新地面 mesh 按作者原点放到 (3,0,1.5)，才能盖住偏西南的木屋；路实例位置不改。
	## 篱笆：田/路段用 JSON 世界坐标（与 18 格、镇门同一原点）；
	## 木屋围栏与西侧土路按 (现场木屋 - JSON 木屋(-1,0,-4.5)) 平移。
	if ground_root != null:
		ground_root.position = Vector3(3.0, 0.0, 1.5)
		_apply_albedo_under(ground_root, Hd2d.TEX_GROUND)
	_apply_albedo_under(road_root, Hd2d.TEX_ROAD)
	_apply_albedo_under(socket_gate, Hd2d.TEX_WOOD)

	var existing_bd := get_node_or_null("GroundBackdrop")
	if existing_bd != null:
		remove_child(existing_bd)
		existing_bd.free()
	var backdrop := Node3D.new()
	backdrop.name = "GroundBackdrop"
	backdrop.position = Vector3(3.0, 0.0, 1.5)
	add_child(backdrop)
	if ground_root != null:
		move_child(backdrop, ground_root.get_index())
	_instance_glb(backdrop, Hd2d.MESH_GROUND_BACKDROP)
	_apply_albedo_under(backdrop, Hd2d.TEX_GROUND_BACKDROP)
	_disable_collision_under(backdrop)

	var cabin_offset := Vector3.ZERO
	if cabin != null:
		cabin_offset = cabin.global_position - Vector3(-1.0, 0.0, -4.5)

	var existing_path := get_node_or_null("PathCabin")
	if existing_path != null:
		remove_child(existing_path)
		existing_path.free()
	var path_cabin := Node3D.new()
	path_cabin.name = "PathCabin"
	path_cabin.position = Vector3(-6.2, 0.0, -8.0) + cabin_offset
	add_child(path_cabin)
	_instance_glb(path_cabin, Hd2d.MESH_PATH_CABIN)
	_apply_albedo_under(path_cabin, Hd2d.TEX_ROAD)
	_disable_collision_under(path_cabin)

	var existing_fences := get_node_or_null("Fences")
	if existing_fences != null:
		remove_child(existing_fences)
		existing_fences.free()
	var fences := Node3D.new()
	fences.name = "Fences"
	add_child(fences)
	var fence_specs: Array = [
		{"name": "fence_cabin_west_0", "pos": Vector3(-3.65, 0, -7.5), "yaw": -90.0, "mesh": "a", "group": "cabin"},
		{"name": "fence_cabin_west_1", "pos": Vector3(-3.65, 0, -6.0), "yaw": -90.0, "mesh": "a", "group": "cabin"},
		{"name": "fence_cabin_west_2", "pos": Vector3(-3.65, 0, -4.5), "yaw": -90.0, "mesh": "a", "group": "cabin"},
		{"name": "fence_cabin_west_3", "pos": Vector3(-3.65, 0, -3.0), "yaw": -90.0, "mesh": "a", "group": "cabin"},
		{"name": "fence_cabin_south_0", "pos": Vector3(-3.65, 0, -7.5), "yaw": 0.0, "mesh": "a", "group": "cabin"},
		{"name": "fence_cabin_south_1", "pos": Vector3(-2.15, 0, -7.5), "yaw": 0.0, "mesh": "a", "group": "cabin"},
		{"name": "fence_cabin_south_2", "pos": Vector3(-0.65, 0, -7.5), "yaw": 0.0, "mesh": "a", "group": "cabin"},
		{"name": "fence_cabin_south_3", "pos": Vector3(0.85, 0, -7.5), "yaw": 0.0, "mesh": "b", "group": "cabin"},
		{"name": "fence_cabin_east_0", "pos": Vector3(1.85, 0, -7.5), "yaw": -90.0, "mesh": "a", "group": "cabin"},
		{"name": "fence_cabin_east_1", "pos": Vector3(1.85, 0, -6.0), "yaw": -90.0, "mesh": "a", "group": "cabin"},
		{"name": "fence_cabin_east_2", "pos": Vector3(1.85, 0, -4.5), "yaw": -90.0, "mesh": "a", "group": "cabin"},
		{"name": "fence_cabin_east_3", "pos": Vector3(1.85, 0, -3.0), "yaw": -90.0, "mesh": "a", "group": "cabin"},
		{"name": "fence_cabin_front_l_0", "pos": Vector3(-3.65, 0, -1.5), "yaw": 0.0, "mesh": "b", "group": "cabin"},
		{"name": "fence_cabin_front_r_0", "pos": Vector3(0.85, 0, -1.5), "yaw": 0.0, "mesh": "b", "group": "cabin"},
		{"name": "fence_road_west_0", "pos": Vector3(1.7, 0, 3.4), "yaw": -90.0, "mesh": "a", "group": "road"},
		{"name": "fence_road_west_1", "pos": Vector3(1.7, 0, 4.9), "yaw": -90.0, "mesh": "a", "group": "road"},
		{"name": "fence_road_west_2", "pos": Vector3(1.7, 0, 6.4), "yaw": -90.0, "mesh": "a", "group": "road"},
		{"name": "fence_road_west_3", "pos": Vector3(1.7, 0, 7.9), "yaw": -90.0, "mesh": "a", "group": "road"},
		{"name": "fence_road_east_0", "pos": Vector3(4.3, 0, 3.4), "yaw": -90.0, "mesh": "a", "group": "road"},
		{"name": "fence_road_east_1", "pos": Vector3(4.3, 0, 4.9), "yaw": -90.0, "mesh": "a", "group": "road"},
		{"name": "fence_road_east_2", "pos": Vector3(4.3, 0, 6.4), "yaw": -90.0, "mesh": "a", "group": "road"},
		{"name": "fence_road_east_3", "pos": Vector3(4.3, 0, 7.9), "yaw": -90.0, "mesh": "a", "group": "road"},
		{"name": "fence_plot_north_w_0", "pos": Vector3(0.2, 0, 3.4), "yaw": 0.0, "mesh": "a", "group": "road"},
		{"name": "fence_plot_north_e_0", "pos": Vector3(4.3, 0, 3.4), "yaw": 0.0, "mesh": "a", "group": "road"},
		{"name": "fence_plot_east_0", "pos": Vector3(6.25, 0, 0.15), "yaw": -90.0, "mesh": "a", "group": "road"},
		{"name": "fence_plot_east_1", "pos": Vector3(6.25, 0, 1.65), "yaw": -90.0, "mesh": "a", "group": "road"},
	]
	for spec in fence_specs:
		var seg := Node3D.new()
		seg.name = String(spec["name"])
		var pos: Vector3 = spec["pos"]
		if String(spec["group"]) == "cabin":
			pos += cabin_offset
		seg.position = pos
		seg.rotation_degrees = Vector3(0.0, float(spec["yaw"]), 0.0)
		fences.add_child(seg)
		var mesh_path := Hd2d.MESH_FENCE_A if String(spec["mesh"]) == "a" else Hd2d.MESH_FENCE_B
		_instance_glb(seg, mesh_path)
		_apply_albedo_under(seg, Hd2d.TEX_WOOD)
		var len := 1.5 if String(spec["mesh"]) == "a" else 1.0
		_ensure_box_col(seg, "farm_col_fence", Vector3(len, 1.0, 0.12), Vector3(len * 0.5, 0.5, 0.0))

	if plots_root != null:
		_apply_props_albedo_under(plots_root)



func _mount_look_polish_v1() -> void:
	## 美术 2026-11-11 观感精修 v1：换更密树冠 / 更大 backdrop / 乱石岸，
	## 并按更新后的 layout JSON 补远树、荷叶、芦苇、花草。
	## 坐标策略：不挪已有木屋 / 18 格 / 水塘 / 门 / 床 / 取水挂点。
	## 荷叶、芦苇、塘边乱石与塘边花草跟塘走；木屋附近花草跟木屋走；
	## 远景树与铺四角花草用 JSON 世界坐标（田/路/门原点）。
	var existing := get_node_or_null("LookPolish")
	if existing != null:
		remove_child(existing)
		existing.free()

	# 换贴后给已有屋塘树 / 地坪 / backdrop 再刷一次材质口径
	_apply_prop_albedos()
	if ground_root != null:
		_apply_albedo_under(ground_root, Hd2d.TEX_GROUND)
	var backdrop := get_node_or_null("GroundBackdrop")
	if backdrop != null:
		_apply_albedo_under(backdrop, Hd2d.TEX_GROUND_BACKDROP)
		_disable_collision_under(backdrop)

	var cabin_offset := Vector3.ZERO
	if cabin != null:
		cabin_offset = cabin.global_position - Vector3(-1.0, 0.0, -4.5)
	var pond_offset := Vector3.ZERO
	if pond != null:
		pond_offset = pond.global_position - Vector3(9.5, 0.0, 1.5)
	print("[farm] look_polish offsets cabin=", cabin_offset, " pond=", pond_offset)

	var raw := FileAccess.get_file_as_string(Hd2d.LAYOUT_OPENING)
	if raw == "":
		push_warning("look polish layout missing: %s" % Hd2d.LAYOUT_OPENING)
		return
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY or not (parsed as Dictionary).has("instances"):
		push_warning("look polish layout parse failed")
		return
	var instances: Array = (parsed as Dictionary)["instances"]

	var root := Node3D.new()
	root.name = "LookPolish"
	add_child(root)

	var counts := {"pond": 0, "cabin": 0, "world": 0, "tree_distant": 0, "lilypad": 0, "reed": 0, "flower": 0, "tuft": 0, "shrub": 0, "rock": 0, "skip": 0}
	var idx := 0
	for item in instances:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var inst: Dictionary = item
		var inst_name := String(inst.get("name", "prop_%d" % idx))
		var pos_v: Variant = inst.get("pos", [0, 0, 0])
		if typeof(pos_v) != TYPE_ARRAY or (pos_v as Array).size() < 3:
			continue
		var pos_a: Array = pos_v
		var json_pos := Vector3(float(pos_a[0]), float(pos_a[1]), float(pos_a[2]))
		var group := _polish_offset_group(inst_name, json_pos)
		if group == "skip":
			counts["skip"] = int(counts["skip"]) + 1
			idx += 1
			continue
		var pos := json_pos
		if group == "cabin":
			pos += cabin_offset
		elif group == "pond":
			pos += pond_offset
		counts[group] = int(counts[group]) + 1
		var mesh_name := String(inst.get("mesh", ""))
		var mesh_path := _polish_mesh_path(mesh_name, inst_name, idx)
		if mesh_path == "":
			push_warning("look polish no mesh for %s" % inst_name)
			idx += 1
			continue
		var yaw := float(inst.get("yaw_deg", 0.0))
		var scl := float(inst.get("scale", 1.0))
		var node := Node3D.new()
		node.name = inst_name
		node.position = pos
		node.rotation_degrees = Vector3(0.0, yaw, 0.0)
		if scl != 1.0:
			node.scale = Vector3(scl, scl, scl)
		root.add_child(node)
		_instance_glb(node, mesh_path)
		_apply_albedo_under(node, _polish_tex_path(inst_name))
		_disable_collision_under(node)
		if inst_name.begins_with("tree_distant"):
			counts["tree_distant"] = int(counts["tree_distant"]) + 1
		elif inst_name.begins_with("lilypad_"):
			counts["lilypad"] = int(counts["lilypad"]) + 1
		elif inst_name.begins_with("reed_"):
			counts["reed"] = int(counts["reed"]) + 1
		elif inst_name.begins_with("flower"):
			counts["flower"] = int(counts["flower"]) + 1
		elif inst_name.begins_with("tuft_"):
			counts["tuft"] = int(counts["tuft"]) + 1
		elif inst_name.begins_with("shrub_"):
			counts["shrub"] = int(counts["shrub"]) + 1
		elif inst_name.begins_with("rock_"):
			counts["rock"] = int(counts["rock"]) + 1
		idx += 1
	print("[farm] look_polish mounted total=", root.get_child_count(), " counts=", counts)


func _polish_offset_group(inst_name: String, json_pos: Vector3) -> String:
	if inst_name.begins_with("lilypad_") or inst_name.begins_with("reed_") or inst_name.begins_with("rock_pond_") or inst_name.begins_with("flower_shore_"):
		return "pond"
	if inst_name.begins_with("rock_cabin_"):
		return "cabin"
	if inst_name.begins_with("tree_distant_"):
		return "world"
	if inst_name == "cabin" or inst_name == "pond" or inst_name == "stump" or inst_name == "ground" or inst_name == "ground_backdrop" or inst_name == "road_to_town":
		return "skip"
	if inst_name.begins_with("path_") or inst_name.begins_with("plot_") or inst_name.begins_with("debris_") or inst_name.begins_with("gate_") or inst_name.begins_with("fence_") or inst_name.begins_with("lantern") or inst_name.begins_with("planter") or inst_name.begins_with("barrel") or inst_name.begins_with("player_"):
		return "skip"
	if inst_name.begins_with("tree_") and not inst_name.begins_with("tree_distant_"):
		return "skip"
	# 木屋围栏范围内（含少量外沿）的花草跟木屋走
	if json_pos.x >= -7.5 and json_pos.x <= 4.5 and json_pos.z >= -10.5 and json_pos.z <= 0.3:
		return "cabin"
	# 紧贴水塘的花草也跟塘走，避免落到现场水面上
	var d := Vector2(json_pos.x - 9.5, json_pos.z - 1.5).length()
	if d <= 4.5:
		return "pond"
	return "world"


func _polish_mesh_path(mesh_name: String, inst_name: String, index: int) -> String:
	if mesh_name != "":
		return Hd2d.MESH + "/" + mesh_name
	if inst_name.begins_with("flower"):
		return Hd2d.MESH_FLOWER_A if (index % 2) == 0 else Hd2d.MESH_FLOWER_B
	if inst_name.begins_with("shrub"):
		return Hd2d.MESH_SHRUB_A if (index % 2) == 0 else Hd2d.MESH_SHRUB_B
	if inst_name.begins_with("tuft_"):
		return Hd2d.MESH_GRASSTUFT_A if (index % 2) == 0 else Hd2d.MESH_GRASSTUFT_B
	if inst_name.begins_with("rock_"):
		return Hd2d.MESH_ROCK_A if (index % 2) == 0 else Hd2d.MESH_ROCK_B
	if inst_name.begins_with("reed_"):
		return Hd2d.MESH_REED_A
	if inst_name.begins_with("lilypad_"):
		return Hd2d.MESH_LILYPAD_A if (index % 2) == 0 else Hd2d.MESH_LILYPAD_B
	return ""


func _polish_tex_path(inst_name: String) -> String:
	if inst_name.begins_with("tree_"):
		return Hd2d.TEX_TREE
	return Hd2d.TEX_PROPS


func _apply_props_albedo_under(root: Node) -> void:
	if root == null:
		return
	if root.name == "Debris" or String(root.name).begins_with("debris"):
		_apply_albedo_under(root, Hd2d.TEX_PROPS)
		return
	for c in root.get_children():
		_apply_props_albedo_under(c)


func _disable_collision_under(n: Node) -> void:
	if n == null:
		return
	if n is CollisionObject3D:
		(n as CollisionObject3D).collision_layer = 0
		(n as CollisionObject3D).collision_mask = 0
		n.process_mode = Node.PROCESS_MODE_DISABLED
	for c in n.get_children():
		_disable_collision_under(c)


func _place_tree(path: String, pos: Vector3, name_: String) -> void:
	var n := Node3D.new()
	n.name = name_
	n.position = pos
	decor.add_child(n)
	_instance_glb(n, path)
	_ensure_box_col(n, "farm_col_" + name_.to_lower(), Vector3(0.8, 3.5, 0.8), Vector3(0, 1.75, 0))


func _build_plots() -> void:
	## 已烘焙（Plots 下有子节点）时：收集场景里现成的田块，位置以节点实际位置为准
	if plots_root.get_child_count() > 0:
		_collect_baked_plots()
		return
	## 终表：西南角格心 (0.5,0,0.5)；index = row*6+col；row0 靠木屋(-Z)
	for c in plots_root.get_children():
		plots_root.remove_child(c)
		c.free()
	plots.clear()
	var i := 0
	for row in range(3):
		for col in range(6):
			var pos := Vector3(0.5 + col * Hd2d.CELL, 0.0, 0.5 + row * Hd2d.CELL)
			var body := Node3D.new()
			body.name = "farm_socket_plot_%02d" % i
			body.position = pos
			body.set_meta("plot_state", "bare" if i < 6 else "cleared") # 烘焙到 tscn
			var marker := Marker3D.new()
			marker.name = "Marker"
			body.add_child(marker)
			var visual := Node3D.new()
			visual.name = "Visual"
			## 略抬到田台之上，避免 z-fight；视觉缩缝露出垄沟
			visual.position = Vector3(0, 0.06, 0)
			visual.scale = Vector3.ONE ## Pad 自身 0.90 格宽，露垄沟
			body.add_child(visual)
			var debris := Node3D.new()
			debris.name = "Debris"
			debris.position = Vector3(0, 0.06, 0)
			body.add_child(debris)
			plots_root.add_child(body)
			var st: String = body.get_meta("plot_state")
			var plot := {
				"node": body,
				"visual": visual,
				"debris": debris,
				"state": st,
				"pos": pos,
				"index": i,
			}
			plots.append(plot)
			_refresh_plot(plot)
			i += 1


## 收集烘焙进 tscn 的田块（编辑器摆放即数据）
func _collect_baked_plots() -> void:
	plots.clear()
	for body in plots_root.get_children():
		var st := "bare"
		if body.has_meta("plot_state"):
			st = String(body.get_meta("plot_state"))
		# 防御：缺容器子节点就补上
		for required in ["Marker", "Visual", "Debris"]:
			if body.get_node_or_null(required) == null:
				var n := Node3D.new()
				n.name = required
				if required != "Marker":
					n.position = Vector3(0, 0.06, 0)
				body.add_child(n)
		var plot := {
			"node": body,
			"visual": body.get_node("Visual"),
			"debris": body.get_node("Debris"),
			"state": st,
			"pos": body.global_position, # 用户在编辑器挪过就以实际为准
			"index": plots.size(),
		}
		plots.append(plot)
		_refresh_plot(plot)


func _refresh_plot(plot: Dictionary) -> void:
	## 可读 6×3 垫块 + 五态贴图。XZ UV / Nearest / 无 mip。
	## sprout 贴图已含苗，只贴平面，不再实例 MESH_PLOT.sprout 的 3D 苗。
	var visual: Node3D = plot["visual"]
	var debris: Node3D = plot["debris"]
	_clear_children(visual)
	_clear_children(debris)
	var state: String = plot["state"]
	var pad := Hd2d.CELL * 0.90
	var mi := MeshInstance3D.new()
	mi.name = "Pad"
	var box := BoxMesh.new()
	box.size = Vector3(pad, 0.045, pad)
	box.material = _make_plot_material(state, pad)
	mi.mesh = box
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.add_child(mi)


func _make_plot_material(state: String, pad: float) -> Material:
	var tex: Texture2D = _plot_texture(state)
	if tex != null:
		var shader: Shader = load("res://shaders/plot_xz.gdshader") as Shader
		var sh_mat := ShaderMaterial.new()
		sh_mat.shader = shader
		sh_mat.set_shader_parameter("albedo_tex", tex)
		sh_mat.set_shader_parameter("plot_size", Vector2(pad, pad))
		sh_mat.set_shader_parameter("albedo_tint", Color.WHITE)
		return sh_mat
	## 缺贴图时的色块回退，同样走三平面 + Nearest
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.albedo_color = _plot_color(state)
	mat.roughness = 0.95
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = false
	mat.uv1_triplanar_sharpness = 16.0
	return mat


func _plot_texture(state: String) -> Texture2D:
	if not Hd2d.TEX_PLOT.has(state):
		return null
	var path: String = str(Hd2d.TEX_PLOT[state])
	return load(path) as Texture2D


func _plot_color(state: String) -> Color:
	match state:
		"bare":
			return Color(0.45, 0.36, 0.26)
		"cleared":
			return Color(0.34, 0.24, 0.14)
		"tilled":
			return Color(0.28, 0.18, 0.10)
		"wet":
			return Color(0.20, 0.14, 0.09)
		"sprout":
			return Color(0.26, 0.34, 0.16)
		_:
			return Color(0.34, 0.24, 0.14)


func _spawn_plot_debris(parent: Node3D, index: int) -> void:
	## 荒格只放 1 件缩小 debris，避免斜俯看成碎块堆
	var path: String = Hd2d.MESH_DEBRIS[index % Hd2d.MESH_DEBRIS.size()]
	var holder := Node3D.new()
	holder.name = "d0"
	var ang := float(index * 37)
	holder.position = Vector3(sin(deg_to_rad(ang)) * 0.10, 0.0, cos(deg_to_rad(ang)) * 0.10)
	holder.rotation_degrees.y = float((index * 17) % 360)
	holder.scale = Vector3(0.55, 0.55, 0.55)
	parent.add_child(holder)
	_instance_glb(holder, path)


func _fill_mesh_slot(parent: Node3D, path: String) -> void:
	var slot := parent.get_node_or_null("Mesh") as Node3D
	if slot == null:
		slot = Node3D.new()
		slot.name = "Mesh"
		parent.add_child(slot)
	else:
		_clear_children(slot)
	_instance_glb(slot, path)


func _instance_glb(parent: Node3D, path: String) -> Node3D:
	if parent == null:
		return null
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		push_warning("GLB missing: %s" % path)
		return null
	var inst := packed.instantiate() as Node3D
	if inst == null:
		push_warning("GLB root not Node3D: %s" % path)
		return null
	inst.name = "glb"
	parent.add_child(inst)
	return inst


func _clear_children(node: Node) -> void:
	if node == null:
		return
	for c in node.get_children():
		node.remove_child(c)
		c.free()


func _ensure_box_col(parent: Node3D, name_: String, size: Vector3, offset: Vector3) -> void:
	if parent.has_node(name_):
		return
	var body := StaticBody3D.new()
	body.name = name_
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = offset
	body.add_child(shape)
	parent.add_child(body)


func _update_target() -> void:
	_target = -1
	if player == null:
		selector.visible = false; return
	var pp := Vector2(player.global_position.x, player.global_position.z)
	var best := Hd2d.REACH_PLOT
	for i in plots.size():
		var d := Vector2(plots[i]["pos"].x, plots[i]["pos"].z).distance_to(pp)
		if d < best:
			best = d; _target = i
	if _target >= 0:
		selector.visible = true
		var p: Vector3 = plots[_target]["pos"]
		selector.global_position = Vector3(p.x, 0.12, p.z)
	else:
		selector.visible = false


func _update_camera(delta: float) -> void:
	if CAM_MODE != "follow":
		return
	if player == null: return
	var yaw := deg_to_rad(Hd2d.CAM_YAW_DEG)
	var pitch := deg_to_rad(Hd2d.CAM_PITCH_DEG)
	var dist := 16.0
	var offset := Vector3(
		sin(yaw) * cos(pitch) * dist,
		-sin(pitch) * dist,
		cos(yaw) * cos(pitch) * dist
	)
	var look := player.global_position + Vector3(0, 0.8, 0)
	var target := look + offset
	camera.global_position = camera.global_position.lerp(target, clampf(delta * 4.0, 0.0, 1.0))
	camera.look_at(look, Vector3.UP)


func _update_sun() -> void:
	var h := GameClock.hour()
	var elev := 45.0
	var energy := 1.35
	var color := Color(1.0, 0.92, 0.78)
	if h < 7.0:
		var t := clampf(h - 6.0, 0.0, 1.0)
		elev = lerpf(12.0, 45.0, t); energy = lerpf(0.7, 1.35, t)
	elif h >= 19.5:
		elev = 20.0; energy = 0.14; color = Color(0.45, 0.55, 0.95)
	elif h >= 16.0:
		var t2 := (h - 16.0) / 3.5
		elev = lerpf(45.0, 10.0, t2); energy = lerpf(1.35, 0.35, t2)
		color = Color(1.0, 0.55, 0.4)
	sun.rotation_degrees = Vector3(-elev, -28.0, 0.0)
	sun.light_energy = energy
	sun.light_color = color
	env.ambient_light_energy = clampf(energy * 0.7, 0.15, 1.0)
