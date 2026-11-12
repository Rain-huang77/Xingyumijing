extends SceneTree
## 入场装备价值门槛三路冒烟：取消不进 / 金币不足 / 空装 / 补交通过 / 达标直进。
## 注意：-s 脚本编译期看不到 autoload 名，一律用 root.get_node。

const SHOT_REL := ["grokbot工作目录", "种田", "xingyu_runtime_shots", "entry_threshold"]

var _pd: Node
var _rs: Node
var _sr: Node


func _initialize() -> void:
	call_deferred("_run")


func _bind() -> void:
	_pd = root.get_node("PlayerData")
	_rs = root.get_node("RaidSession")
	_sr = root.get_node("SceneRouter")


func _run() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	_bind()
	var failed: PackedStringArray = []

	_check_math(failed)

	_pd.call("reset_starter_loadout")
	_pd.call("set_gold", 500)
	_pd.set("stamina", _pd.get("STAMINA_MAX"))

	var err := change_scene_to_file("res://scenes/dungeon/dungeon_gate.tscn")
	print("SMOKE gate err=", err)
	await _wait(50)
	var gate := current_scene
	if gate == null or gate.name != "DungeonGate":
		push_error("SMOKE FAIL no DungeonGate")
		quit(1)
		return

	var desk := _shot_dir()
	DirAccess.make_dir_recursive_absolute(desk)

	# 1) 默认装 100/150，差 50，出征面板可见
	_expect(failed, "default_value", EntryThreshold.equipped_value(_pd.get("equipped")) == 100)
	_expect(failed, "default_shortfall", EntryThreshold.shortfall(_pd.get("equipped")) == 50)
	_expect(failed, "default_gold", int(_pd.get("gold")) == 500)
	_expect(failed, "debug_btns_hidden_default", not bool(gate.call("debug_controls_visible")))
	await _shot(desk, "default_shortfall_100_of_150.png")
	print("CASE1_DEFAULT_UI")

	if gate.has_method("set_debug_controls_visible"):
		gate.call("set_debug_controls_visible", true)
		await _wait(8)
		_expect(failed, "debug_btns_f1_shown", bool(gate.call("debug_controls_visible")))
		await _shot(desk, "debug_btns_f1.png")
		gate.call("set_debug_controls_visible", false)
		await _wait(4)
		_expect(failed, "debug_btns_hidden_again", not bool(gate.call("debug_controls_visible")))

	# 2) 取消不进
	if gate.has_method("cancel_pay"):
		gate.call("cancel_pay")
	await _wait(20)
	_expect(failed, "cancel_scene", current_scene != null and current_scene.name == "DungeonGate")
	_expect(failed, "cancel_gold", int(_pd.get("gold")) == 500)
	_expect(failed, "cancel_inactive", not bool(_rs.get("active")))
	await _shot(desk, "cancel_stay.png")
	print("CASE2_CANCEL")

	# 3) 空装
	_pd.call("clear_loadout")
	await _wait(15)
	_expect(failed, "empty_value", EntryThreshold.equipped_value(_pd.get("equipped")) == 0)
	_expect(failed, "empty_shortfall", EntryThreshold.shortfall(_pd.get("equipped")) == 150)
	var toast_empty: Label = gate.get_node_or_null("HUD/Toast") as Label
	_expect(failed, "empty_clears_cancel_toast", toast_empty == null or str(toast_empty.text).find("已取消") < 0)
	await _shot(desk, "empty_loadout.png")
	print("CASE3_EMPTY")

	# 4) 金币不足：默认装 + 40G，点补交不进、不扣残金
	_pd.call("reset_starter_loadout")
	_pd.call("set_gold", 40)
	await _wait(15)
	var paid_short: bool = false
	if gate.has_method("try_confirm_pay"):
		paid_short = bool(gate.call("try_confirm_pay"))
	await _wait(20)
	_expect(failed, "gold_short_blocked", paid_short == false)
	_expect(failed, "gold_short_unspent", int(_pd.get("gold")) == 40)
	_expect(failed, "gold_short_scene", current_scene != null and current_scene.name == "DungeonGate")
	_expect(failed, "gold_short_inactive", not bool(_rs.get("active")))
	var pay_btn: Button = gate.get("_pay_btn") as Button
	_expect(failed, "gold_short_pay_disabled", pay_btn != null and pay_btn.disabled)
	await _shot(desk, "gold_short_40.png")
	print("CASE4_GOLD_SHORT")

	# 5) 补交通过
	_pd.call("set_gold", 500)
	_pd.set("stamina", _pd.get("STAMINA_MAX"))
	await _wait(10)
	var paid_ok: bool = false
	if gate.has_method("try_confirm_pay"):
		paid_ok = bool(gate.call("try_confirm_pay"))
	await _wait(60)
	_expect(failed, "pay_ok", paid_ok)
	_expect(failed, "pay_gold", int(_pd.get("gold")) == 450)
	_expect(failed, "pay_scene", current_scene != null and current_scene.name == "EntryMap")
	_expect(failed, "pay_active", bool(_rs.get("active")))
	await _shot(desk, "paid_entered.png")
	print("CASE5_PAY_ENTER")

	# 清局后再测达标直进
	if _rs.has_method("debug_abort_run"):
		_rs.call("debug_abort_run")
	if _sr:
		_sr.call("goto", "dungeon")
	await _wait(50)
	gate = current_scene
	_pd.call("set_debug_pass_loadout")
	_pd.call("set_gold", 450)
	_pd.set("stamina", _pd.get("STAMINA_MAX"))
	await _wait(15)
	_expect(failed, "pass_shortfall", EntryThreshold.shortfall(_pd.get("equipped")) == 0)
	_expect(failed, "pass_value", EntryThreshold.equipped_value(_pd.get("equipped")) >= 150)
	await _shot(desk, "pass_direct_ready.png")
	var entered: bool = false
	if gate != null and gate.has_method("try_confirm_pay"):
		entered = bool(gate.call("try_confirm_pay"))
	await _wait(60)
	_expect(failed, "pass_enter", entered)
	_expect(failed, "pass_gold_unchanged", int(_pd.get("gold")) == 450)
	_expect(failed, "pass_scene", current_scene != null and current_scene.name == "EntryMap")
	await _shot(desk, "pass_direct_entered.png")
	print("CASE6_PASS_DIRECT")

	if _rs.has_method("debug_abort_run"):
		_rs.call("debug_abort_run")

	if failed.is_empty():
		print("ENTRY_THRESHOLD_SMOKE_OK")
		quit(0)
	else:
		push_error("ENTRY_THRESHOLD_SMOKE_FAIL " + " | ".join(failed))
		print("ENTRY_THRESHOLD_SMOKE_FAIL ", " | ".join(failed))
		quit(1)


func _check_math(failed: PackedStringArray) -> void:
	var starter: Array = EntryThreshold.starter_loadout()
	_expect(failed, "math_starter_value", EntryThreshold.equipped_value(starter) == 100)
	_expect(failed, "math_starter_shortfall", EntryThreshold.shortfall(starter) == 50)
	_expect(failed, "math_threshold", EntryThreshold.threshold() == 150)
	_expect(failed, "math_empty", EntryThreshold.equipped_value([]) == 0)
	_expect(failed, "math_empty_shortfall", EntryThreshold.shortfall([]) == 150)
	var loot := {"item_id": "rags", "name": "破布", "quality": 0, "kind": "loot"}
	_expect(failed, "math_loot_ignored", EntryThreshold.item_value(loot) == 0)
	_expect(failed, "math_pass", EntryThreshold.shortfall(EntryThreshold.debug_pass_loadout()) == 0)
	print("CASE0_MATH_OK")


func _expect(failed: PackedStringArray, tag: String, ok: bool) -> void:
	if ok:
		print("PASS ", tag)
	else:
		failed.append(tag)
		print("FAIL ", tag)


func _shot_dir() -> String:
	var p := OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP)
	for seg in SHOT_REL:
		p = p.path_join(seg)
	return p


func _shot(desk: String, fname: String) -> void:
	for j in range(4):
		await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	if img:
		img.save_png(desk.path_join(fname))
		print("SAVED ", fname)


func _wait(frames: int) -> void:
	for i in range(frames):
		await process_frame
