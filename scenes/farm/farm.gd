extends Node3D
## 岛屿农场：保留移动、视角、木屋交互与环境存档。

var _sleeping := false ## 区分"上床睡觉"与"2:00 昏迷"两种跨日

@onready var camera: Camera3D = $Camera3D
@onready var farm_environment = $FarmEnvironment
@onready var player: CharacterBody3D = $Player
@onready var hud = $HUD
@onready var socket_bed: Marker3D = $Cabin/farm_socket_cabin_bed
@onready var socket_door: Marker3D = $Cabin/farm_socket_cabin_door
@onready var pause_menu = $PauseMenu
@onready var inventory_panel = $InventoryPanel
@onready var ground_grid = $GroundGrid

const REALM_GATE_POS := Vector3(-8.6, 0.09, -12.0)
const REALM_GATE_REACH := 2.6
var realm_gate: Node3D


func _ready() -> void:
	print("[farm] _ready 开始")
	SceneRouter.current_id = "farm"
	GameState.set_region("farm")
	player.view_changed.connect(_update_view_environment)
	_update_view_environment(player.is_fp)
	hud.inventory_requested.connect(_open_inventory)
	hud.pause_requested.connect(_open_pause)
	_build_realm_gate()
	hud.toast("靠近星门按 F 进入秘境 · 右键旋转视角 · B 背包 · Esc 暂停")
	var tuning_panel := load("res://scenes/farm/test_tuning_panel.gd").new() as CanvasLayer
	add_child(tuning_panel)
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


func _unhandled_input(event: InputEvent) -> void:
	if inventory_panel.visible or pause_menu.visible:
		return
	if event.is_action_pressed("pause_menu"):
		get_viewport().set_input_as_handled() ## 防止同一事件传给菜单又立刻关闭
		_open_pause()
		return
	if event.is_action_pressed("shift_view"):
		_toggle_view(); return
	if event.is_action_pressed("open_inventory"):
		get_viewport().set_input_as_handled()
		_open_inventory()
		return
	if event.is_action_pressed("interact"):
		_interact(); return


func _open_inventory() -> void:
	if inventory_panel.visible or pause_menu.visible: return
	camera.cancel_orbit()
	inventory_panel.open()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _open_pause() -> void:
	if inventory_panel.visible or pause_menu.visible: return
	camera.cancel_orbit()
	pause_menu.open()


## ---------- GDO2026 shift 玩法：上帝视角 / 第一人称切换 ----------

var is_fp_view := false

func _update_view_environment(first_person: bool) -> void:
	farm_environment.set_first_person(first_person)

func _toggle_view() -> void:
	camera.cancel_orbit()
	is_fp_view = not is_fp_view
	var pl := get_node_or_null("Player")
	if pl == null or not pl.has_method("set_fp_mode"):
		is_fp_view = false
		return
	pl.set_fp_mode(is_fp_view)
	camera.current = not is_fp_view
	if is_fp_view:
		hud.toast("第一人称 · 鼠标转向 · WASD 移动 · 左 Shift 跑步 · 空格跳跃 · 右 Shift 切视角")
	else:
		hud.toast("上帝视角 · 按住右键旋转，松开后平滑减速 · 右 Shift 切入第一人称")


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


## 门口F开关门；真正走入房间后，床位F保留休息功能。
func _interact() -> void:
	if _near_realm_gate():
		hud.toast("正在前往秘境入口……")
		SceneRouter.goto("dungeon")
		return
	var cottage := get_node_or_null("Cabin")
	if cottage != null and cottage.has_method("contains_point"):
		var in_room: bool = cottage.call("contains_point", player.global_position)
		if in_room and cottage.call("can_interact_bed", player.global_position):
			_sleep()
			return
		if cottage.call("can_interact_door", player.global_position):
			cottage.call("toggle_door")
			hud.toast("木门已打开 · 可走入房间" if cottage.get("is_open") else "木门已关闭")
			return
		hud.toast("门口按 F 开关门 · 进屋后靠近床位按 F 休息")
		return
	if _near(socket_bed, Hd2d.REACH_PROP) or _near(socket_door, Hd2d.REACH_PROP):
		_sleep()
		return
	hud.toast("靠近木屋门口按 F 交互")


func _near_realm_gate() -> bool:
	if player == null:
		return false
	var d := player.global_position - (realm_gate.global_position if is_instance_valid(realm_gate) else REALM_GATE_POS)
	d.y = 0.0
	return d.length() <= REALM_GATE_REACH


func _build_realm_gate() -> void:
	# The authored scene owns both the refined mesh and its new fitted collision.
	realm_gate = get_node_or_null("RealmGate") as Node3D
	if realm_gate == null:
		realm_gate = preload("res://scenes/farm/realm_gate.tscn").instantiate() as Node3D
		realm_gate.position = REALM_GATE_POS
		realm_gate.rotation.y = -PI / 2
		add_child(realm_gate)
	if ground_grid != null:
		ground_grid.call_deferred("refresh_occupied_cells")


func _near(n: Node3D, dist: float) -> bool:
	if n == null or player == null:
		return false
	var a := Vector2(n.global_position.x, n.global_position.z)
	var p := Vector2(player.global_position.x, player.global_position.z)
	return a.distance_to(p) <= dist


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
	return {
		"environment": farm_environment.get_save_data(),
		"ground_grid": ground_grid.get_save_data(),
		"cabin": $Cabin.get_save_data(),
	}


func apply_save_data(data: Dictionary) -> void:
	# 兼容旧存档：旧田块状态直接忽略，不再生成田地。
	var environment_data: Variant = data.get("environment", {})
	if environment_data is Dictionary:
		farm_environment.apply_save_data(environment_data)
	var grid_data: Variant = data.get("ground_grid", {})
	if grid_data is Dictionary:
		ground_grid.apply_save_data(grid_data)
	var cabin_data: Variant = data.get("cabin", {})
	if cabin_data is Dictionary:
		$Cabin.apply_save_data(cabin_data)
	hud.toast("读档完成 · %s" % GameClock.day_text())
