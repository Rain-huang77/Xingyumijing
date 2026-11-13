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
@onready var socket_bed: Marker3D = $Cabin/farm_socket_cabin_bed
@onready var socket_door: Marker3D = $Cabin/farm_socket_cabin_door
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
	_build_tiled_ground()
	_trace("tiled ground ok")
	_mount_p0_props()
	_trace("p0 props ok")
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


func _build_tiled_ground() -> void:
	## 地面已换为 Blender 低模起伏地形（farm_terrain GLB，-col 自带 trimesh 碰撞），
	## 农田/木屋/道路区域保持 y=0 平坦，瓦片方案停用保留以便回滚。
	return
	## 瓦片地面：草地铺全场（1m 网格错缝），土地铺田区 6×3（格心与田块对齐）。
	## 用共享网格的 MeshInstance3D（不用 MultiMesh——pack 无法序列化实例 buffer，
	## 工作台也不可见）；节点经 bake 烘焙进 tscn，运行时经节点名护栏跳过。
	## 旧版 MultiMesh 空壳（无子节点、数据不可序列化）自动删除重建。
	var legacy := ground_root.get_node_or_null("GrassTiles")
	if legacy != null and legacy.get_child_count() == 0:
		legacy.free()
	if ground_root.has_node("GrassTiles"):
		return

	var grass_pack: Dictionary = _extract_tile_mesh(Hd2d.TILE_GRASS_GLB, [Hd2d.TEX_TILE_GRASS_ALBEDO, Hd2d.TEX_TILE_GRASS_MR, Hd2d.TEX_TILE_GRASS_NORMAL, 0.94])
	var dirt_pack: Dictionary = _extract_tile_mesh(Hd2d.TILE_DIRT_GLB, [Hd2d.TEX_TILE_DIRT_ALBEDO, Hd2d.TEX_TILE_DIRT_MR, Hd2d.TEX_TILE_DIRT_NORMAL, 1.0])
	if grass_pack.is_empty() or dirt_pack.is_empty():
		push_warning("farm: 瓦片 GLB 缺失（assets/art/tiles/），跳过瓦片地面")
		return
	var grass_mesh: Mesh = grass_pack["mesh"]
	var grass_basis: Basis = grass_pack["basis"]
	var dirt_mesh: Mesh = dirt_pack["mesh"]
	var dirt_basis: Basis = dirt_pack["basis"]

	## —— 草地瓦：X[-20,22] Z[-16,18] 覆盖全部装饰坐标，1m 间距，奇数行错半格 ——
	var grass_node := Node3D.new()
	grass_node.name = "GrassTiles"
	ground_root.add_child(grass_node)
	for z in range(-16, 19):
		for x in range(-20, 24):
			var px := float(x) + (0.5 if absi(z) % 2 == 1 else 0.0)
			var mi := MeshInstance3D.new()
			mi.name = "g_%d_%d" % [x + 20, z + 16]
			mi.mesh = grass_mesh
			mi.transform = Transform3D(grass_basis.scaled(Vector3.ONE * Hd2d.TILE_SCALE), Vector3(px, 0.0, float(z)))
			grass_node.add_child(mi)

	## —— 土地瓦：田区 6×3，格心 (0.5+col, 0.5+row)，与田块网格严格对齐 ——
	var dirt_node := Node3D.new()
	dirt_node.name = "DirtTiles"
	ground_root.add_child(dirt_node)
	for row in range(3):
		for col in range(6):
			var mi := MeshInstance3D.new()
			mi.name = "d_%d_%d" % [col, row]
			mi.mesh = dirt_mesh
			mi.transform = Transform3D(dirt_basis.scaled(Vector3.ONE * Hd2d.TILE_SCALE), Vector3(0.5 + col, 0.0, 0.5 + row))
			dirt_node.add_child(mi)


func _extract_tile_mesh(path: String, pbr: Array) -> Dictionary:
	## 从瓦片 GLB 提取网格 + 节点基（Blender Z-up 修正旋转写在节点上，丢了瓦片会立起来）；
	## 材质 duplicate 后应用用户 PBR 配置（albedo / metallic-roughness 双通道 / normal）。
	## pbr = [albedo_tex_path, mr_tex_path, normal_tex_path, albedo_tint]
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		return {}
	var inst := packed.instantiate() as Node3D
	var found: Mesh = null
	var basis := Basis.IDENTITY
	var stack: Array = [inst]
	while not stack.is_empty() and found == null:
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			basis = mi.transform.basis
			for si in mi.mesh.get_surface_count():
				var mat := mi.mesh.surface_get_material(si)
				if mat is StandardMaterial3D:
					var m2: StandardMaterial3D = (mat as StandardMaterial3D).duplicate()
					m2.cull_mode = BaseMaterial3D.CULL_DISABLED
					m2.albedo_color = Color(pbr[3], pbr[3], pbr[3])
					m2.albedo_texture = load(pbr[0])
					m2.metallic = 1.0
					m2.metallic_texture = load(pbr[1])
					m2.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
					m2.roughness_texture = load(pbr[1])
					m2.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
					m2.normal_enabled = true
					m2.normal_texture = load(pbr[2])
					mi.mesh.surface_set_material(si, m2)
			found = mi.mesh
		else:
			for ch in cur.get_children():
				stack.append(ch)
	inst.free()
	if found == null:
		return {}
	return {"mesh": found, "basis": basis}


func _process(delta: float) -> void:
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


## F 交互：场景物件（床/门/镇门/未来的地图入口）。田块耕作走 E。
func _interact() -> void:
	if _near(socket_bed, Hd2d.REACH_PROP) or _near(socket_door, Hd2d.REACH_PROP):
		_sleep(); return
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
			plot["state"] = "cleared"; hud.toast("清出了地块")
			if player.has_method("play_farmwork"):
				player.play_farmwork("hoe")
		"cleared":
			if not _spend(1.0): return
			plot["state"] = "tilled"; hud.toast("翻好了土")
			if player.has_method("play_farmwork"):
				player.play_farmwork("hoe")
		_:
			hud.toast("这里不用锄了")


func _water(plot: Dictionary) -> void:
	if plot["state"] != "tilled":
		hud.toast("先翻土再浇"); return
	## 取水玩法随水塘移除挂起重做，浇水暂不要求取水
	if not _spend(1.0): return
	plot["state"] = "wet"; hud.toast("浇好了")
	if player.has_method("play_farmwork"):
		player.play_farmwork("water")


func _seed(plot: Dictionary) -> void:
	if plot["state"] != "wet":
		hud.toast("要在湿土上播种"); return
	if PlayerData.count_item("veg_seed") <= 0:
		hud.toast("没有种子了"); return
	if not _spend(1.0): return
	PlayerData.add_item("veg_seed", -1)
	plot["state"] = "sprout"; hud.toast("播下种子")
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
	hud.toast("读档完成 · %s" % GameClock.day_text())


## ---------- P0 GLB 挂载 ----------

func _mount_p0_props() -> void:
	## P0 GLB 挂载；已烘焙（Ground 下有内容）时跳过，保留编辑器里的手动微调
	if ground_root.get_child_count() > 0:
		return
	_clear_children(road_root)
	## 路 mesh 本地 z=0..8；放在 z=2 使尽头贴近 gate z=10
	_instance_glb(road_root, Hd2d.MESH_ROAD)

	_fill_mesh_slot(cabin, Hd2d.MESH_CABIN)
	_ensure_box_col(cabin, "farm_col_cabin", Vector3(4.2, 3.5, 5.5), Vector3(0, 1.75, 0))

	_fill_mesh_slot(socket_gate, Hd2d.MESH_GATE)
	## 旧装饰（树×6 / 树桩）已随瓦片地面换代移除，后续由新素材重新布置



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
			plots_root.add_child(body)
			var st: String = body.get_meta("plot_state")
			var plot := {
				"node": body,
				"state": st,
				"pos": pos,
				"index": i,
			}
			plots.append(plot)
			i += 1


## 收集烘焙进 tscn 的田块（编辑器摆放即数据）
func _collect_baked_plots() -> void:
	plots.clear()
	for body in plots_root.get_children():
		var st := "bare"
		if body.has_meta("plot_state"):
			st = String(body.get_meta("plot_state"))
		# 防御：缺 Marker 就补上
		if body.get_node_or_null("Marker") == null:
			var n := Marker3D.new()
			n.name = "Marker"
			body.add_child(n)
		var plot := {
			"node": body,
			"state": st,
			"pos": body.global_position, # 用户在编辑器挪过就以实际为准
			"index": plots.size(),
		}
		plots.append(plot)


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
		## y=0.16：泥地瓦顶面 0.139（厚 0.118×TILE_SCALE）之上，避免框面埋进瓦里
		selector.global_position = Vector3(p.x, 0.16, p.z)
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
