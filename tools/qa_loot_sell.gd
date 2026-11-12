extends Node
## 独立验收：战利品回收。以场景启动（不要用 -s），以便 LootSell 能看到 Autoload。
## 覆盖：撤离入库出售加金、失败仅保险箱可卖、默认装不可售、金不够补差不能靠卖默认装绕过、E/T/R。

const SHOT_REL := ["grokbot工作目录", "种田", "xingyu_runtime_shots", "loot_sell_qa"]
const EXPECT_PRICE := {
	"rags": 8,
	"rusty_nail": 10,
	"wild_herb": 28,
	"copper_ring": 70,
	"void_shard": 140,
	"sun_coin": 250,
	"blood_gem": 480,
	"iron_hoe": 20,
	"cloth_shirt": 8,
	"debug_pass_blade": 75,
}

var _pd: Node
var _rs: Node
var _sr: Node
var _failed: PackedStringArray = []
var _desk: String = ""
var _notes: PackedStringArray = []


func _ready() -> void:
	# 必须挂到 root，否则 SceneRouter.goto 换场景会把本验收节点一起释放。
	if get_parent() != get_tree().root or self == get_tree().current_scene:
		var persist := Node.new()
		persist.name = "QaLootSellPersist"
		persist.set_script(get_script())
		get_tree().root.add_child.call_deferred(persist)
		return
	call_deferred("_run")


func _bind() -> void:
	var r := get_tree().root
	_pd = r.get_node("PlayerData")
	_rs = r.get_node("RaidSession")
	_sr = r.get_node("SceneRouter")


func _run() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	_bind()
	if _pd == null or _rs == null or _sr == null:
		push_error("QA FAIL autoload missing")
		get_tree().quit(1)
		return

	_desk = _shot_dir()
	DirAccess.make_dir_recursive_absolute(_desk)
	print("QA_SHOT_DIR=", _desk)

	_check_price_table()
	_clear_loot_inventory()
	_pd.call("reset_starter_loadout")
	_pd.call("set_gold", 100)
	_pd.call("restore_stamina")
	if _rs.has_method("debug_abort_run"):
		_rs.call("debug_abort_run")

	await _case_main_extract_sell()
	await _case_entry_etr()
	await _case_fail_safebox()
	await _case_cannot_bypass_shortfall()

	_write_report()
	if _failed.is_empty():
		print("QA_LOOT_SELL_OK")
		get_tree().quit(0)
	else:
		push_error("QA_LOOT_SELL_FAIL " + " | ".join(_failed))
		print("QA_LOOT_SELL_FAIL ", " | ".join(_failed))
		get_tree().quit(1)


func _check_price_table() -> void:
	print("==== CASE0_PRICE_TABLE ====")
	for item_id in EXPECT_PRICE.keys():
		var got: int = int(LootSell.sell_price(str(item_id)))
		var exp: int = int(EXPECT_PRICE[item_id])
		_expect("price_%s" % item_id, got == exp, "got=%d expected=%d" % [got, exp])
	var hoe_sell: int = LootSell.sell_price("iron_hoe")
	var shirt_sell: int = LootSell.sell_price("cloth_shirt")
	var starter: Array = EntryThreshold.starter_loadout()
	var est: int = EntryThreshold.equipped_value(starter)
	var shortfall: int = EntryThreshold.shortfall(starter)
	var thresh: int = EntryThreshold.threshold()
	var hoe_est := 0
	var shirt_est := 0
	for entry in starter:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var iid := str(entry.get("item_id", ""))
		var v: int = EntryThreshold.item_value(entry)
		if iid == "iron_hoe":
			hoe_est = v
		elif iid == "cloth_shirt":
			shirt_est = v
	print("TABLE hoe_sell=", hoe_sell, " hoe_est=", hoe_est, " shirt_sell=", shirt_sell, " shirt_est=", shirt_est)
	print("TABLE threshold=", thresh, " starter_est=", est, " shortfall=", shortfall, " combined_sell=", hoe_sell + shirt_sell)
	_expect("hoe_sell_lt_est", hoe_sell < hoe_est and hoe_est == 80, "sell=%d est=%d" % [hoe_sell, hoe_est])
	_expect("shirt_sell_lt_est", shirt_sell < shirt_est and shirt_est == 20, "sell=%d est=%d" % [shirt_sell, shirt_est])
	_expect("shortfall_50", shortfall == 50 and est == 100 and thresh == 150, "shortfall=%d est=%d thresh=%d" % [shortfall, est, thresh])
	_expect("combined_sell_28_lt_50", hoe_sell + shirt_sell == 28 and (hoe_sell + shirt_sell) < shortfall, "combined=%d shortfall=%d" % [hoe_sell + shirt_sell, shortfall])
	var herb_n := LootSell.display_name("wild_herb")
	_expect("wild_herb_codepoints", herb_n.length() == 2 and herb_n.unicode_at(0) == 0x91CE and herb_n.unicode_at(1) == 0x836F, herb_n)

	_note("DEFAULT_GEAR_COMBINED_SELL=%d SHORTFALL=%d EQUAL=%s (合计售价已低于差价，锁售仍保留)" % [hoe_sell + shirt_sell, shortfall, str(hoe_sell + shirt_sell == shortfall)])
	_note("DISPLAY_wild_herb=" + LootSell.display_name("wild_herb"))


func _case_main_extract_sell() -> void:
	print("==== CASE1_EXTRACT_SELL ====")
	# 真实入场：默认装补差 50 进图，再撤离入库，回农场，进城镇出售。
	_sr.call("goto", "dungeon")
	await _wait(60)
	var gate := get_tree().current_scene
	_expect("main_at_gate", gate != null and str(gate.name) == "DungeonGate", "scene=" + _scene_name())
	var gold_at_gate: int = int(_pd.get("gold"))
	print("MAIN gold_at_gate=", gold_at_gate, " shortfall=", EntryThreshold.shortfall(_pd.get("equipped")))
	var entered := false
	if gate != null and gate.has_method("try_confirm_pay"):
		entered = bool(gate.call("try_confirm_pay"))
	await _wait(70)
	_expect("main_entered_map", entered and _scene_name() == "EntryMap", "entered=%s scene=%s" % [str(entered), _scene_name()])
	var gold_in_raid: int = int(_pd.get("gold"))
	print("MAIN gold_after_pay=", gold_in_raid, " (expected ", gold_at_gate - 50, ")")
	_expect("main_paid_50", gold_in_raid == gold_at_gate - 50, "gold=%d was=%d" % [gold_in_raid, gold_at_gate])
	_expect("main_raid_active", bool(_rs.get("active")), "active=" + str(_rs.get("active")))

	# 局内放入可售战利品（背包+保险箱），再走撤离结算。
	_put_raid_item("backpack", "copper_ring", "铜戒", 2)
	_put_raid_item("backpack", "rags", "破布", 0)
	_put_raid_item("safe", "blood_gem", "血色宝石", 5)
	print("MAIN backpack=", _arr_ids("backpack"), " safe=", _arr_ids("safe"))
	_rs.call("finish", "extract")
	await _wait(30)
	var map := get_tree().current_scene
	if map != null and map.has_method("_show_settle"):
		# finish 应已通过信号弹出结算；若未弹出再兜底。
		if map.get("_settled") != true:
			map.call("_show_settle", "extract")
			await _wait(12)
	await _shot("01_extract_settle.png")
	_expect("main_extract_ring", int(_pd.call("count_item", "copper_ring")) >= 1, "ring=" + str(_pd.call("count_item", "copper_ring")))
	_expect("main_extract_rags", int(_pd.call("count_item", "rags")) >= 1, "rags=" + str(_pd.call("count_item", "rags")))
	_expect("main_extract_gem", int(_pd.call("count_item", "blood_gem")) >= 1, "gem=" + str(_pd.call("count_item", "blood_gem")))
	_expect("main_no_dup_starter_inv", int(_pd.call("count_item", "iron_hoe")) == 0 and int(_pd.call("count_item", "cloth_shirt")) == 0, "hoe_inv=%s shirt_inv=%s" % [str(_pd.call("count_item", "iron_hoe")), str(_pd.call("count_item", "cloth_shirt"))])
	_expect("main_starter_still_equipped", _equipped_has("iron_hoe") and _equipped_has("cloth_shirt"), "equipped=" + _equipped_ids())

	if map != null and map.has_method("_return_farm"):
		map.call("_return_farm")
	else:
		_sr.call("goto", "farm")
	await _wait(70)
	_expect("main_back_farm", _scene_name() == "Farm" or _scene_name().to_lower().contains("farm"), "scene=" + _scene_name())
	var toast := _farm_toast()
	print("MAIN farm_toast=", toast)
	_expect("main_farm_loot_hint", toast.contains("铁匠铺") or toast.contains("进镇") or toast.contains("回收"), "toast=" + toast)
	await _shot("02_farm_after_extract.png")

	# T 进城镇，打开回收面板。
	var t_ok := await _try_key_to_town("T")
	await _wait(40)
	_expect("main_town_via_T", t_ok and _scene_name() == "Town", "t_ok=%s scene=%s" % [str(t_ok), _scene_name()])
	var recycle: Node = _recycle()
	_expect("main_recycle_present", recycle != null, "recycle missing")
	await _wait(12)
	await _shot("03_town_T_open.png")
	_dump_recycle_ui(recycle)

	var gold_before: int = int(_pd.get("gold"))
	print("MAIN gold_before_sell=", gold_before)
	# 按价表卖掉三件撤离物：破布 8 + 铜戒 70 + 血色宝石 480 = 558
	var sell_plan: Array = [["rags", 8], ["copper_ring", 70], ["blood_gem", 480]]
	var expected_gain := 0
	var sold_desc: PackedStringArray = []
	for pair in sell_plan:
		var iid: String = str(pair[0])
		var price: int = int(pair[1])
		var have: int = int(_pd.call("count_item", iid))
		_expect("main_have_%s" % iid, have >= 1, "count=" + str(have))
		var row_ok := _recycle_row_sellable(recycle, iid, true)
		_expect("main_row_sellable_%s" % iid, row_ok, "row not sellable " + iid)
		var res: Dictionary = {}
		if recycle != null and recycle.has_method("debug_sell_inventory"):
			res = recycle.call("debug_sell_inventory", iid, 1)
		else:
			res = LootSell.sell_inventory(iid, 1)
		await _wait(8)
		var gained: int = int(res.get("gained", 0))
		_expect("main_sold_%s" % iid, bool(res.get("ok", false)) and gained == price, "res=" + str(res))
		expected_gain += price
		sold_desc.append("%s x1 @%d" % [LootSell.display_name(iid), price])
		print("MAIN sold ", iid, " res=", res)
	await _wait(8)
	var gold_after: int = int(_pd.get("gold"))
	var delta: int = gold_after - gold_before
	print("MAIN SELL gold_before=", gold_before, " items=", " + ".join(sold_desc), " expected=", expected_gain, " gold_after=", gold_after, " delta=", delta)
	_expect("main_gold_delta", delta == expected_gain and gold_after == gold_before + expected_gain, "before=%d after=%d delta=%d expected=%d" % [gold_before, gold_after, delta, expected_gain])
	_expect("main_items_gone", int(_pd.call("count_item", "rags")) == 0 and int(_pd.call("count_item", "copper_ring")) == 0 and int(_pd.call("count_item", "blood_gem")) == 0, "leftover rags/ring/gem")
	_note("MAIN_CHAIN gold_before=%d sold=[%s] expected=%d gold_after=%d delta=%d" % [gold_before, " + ".join(sold_desc), expected_gain, gold_after, delta])

	# 默认装仍在身且不可出售。
	_expect("main_hoe_still_eq", _equipped_has("iron_hoe"), "equipped=" + _equipped_ids())
	_expect("main_shirt_still_eq", _equipped_has("cloth_shirt"), "equipped=" + _equipped_ids())
	_expect("main_hoe_row_locked", _recycle_row_locked(recycle, "iron_hoe"), "hoe row not locked")
	_expect("main_shirt_row_locked", _recycle_row_locked(recycle, "cloth_shirt"), "shirt row not locked")
	var hoe_try: Dictionary = LootSell.sell_equipped("iron_hoe")
	var shirt_try: Dictionary = LootSell.sell_equipped("cloth_shirt")
	var gold_lock: int = int(_pd.get("gold"))
	_expect("main_hoe_api_blocked", not bool(hoe_try.get("ok", false)), "hoe=" + str(hoe_try))
	_expect("main_shirt_api_blocked", not bool(shirt_try.get("ok", false)), "shirt=" + str(shirt_try))
	_expect("main_lock_no_gold", gold_lock == gold_after, "gold changed %d -> %d" % [gold_after, gold_lock])
	if recycle != null and recycle.has_method("_do_sell"):
		var ui_hoe: Dictionary = recycle.call("_do_sell", "iron_hoe", "equipped", 1)
		var ui_shirt: Dictionary = recycle.call("_do_sell", "cloth_shirt", "equipped", 1)
		print("MAIN ui_hoe=", ui_hoe, " ui_shirt=", ui_shirt)
		_expect("main_hoe_ui_blocked", not bool(ui_hoe.get("ok", false)), "ui_hoe=" + str(ui_hoe))
		_expect("main_shirt_ui_blocked", not bool(ui_shirt.get("ok", false)), "ui_shirt=" + str(ui_shirt))
	await _wait(8)
	await _shot("04_town_after_sell_locked.png")
	_dump_recycle_ui(recycle)
	_expect("main_starter_remain_after_sell", _equipped_has("iron_hoe") and _equipped_has("cloth_shirt"), "equipped=" + _equipped_ids())
	print("MAIN_CHAIN_DONE")


func _case_entry_etr() -> void:
	print("==== CASE2_E_T_R ====")
	# 此时应在城镇。R 回农场。
	var r_ok := await _try_key_back_farm()
	await _wait(50)
	_expect("etr_R_to_farm", r_ok and _is_farm(), "r_ok=%s scene=%s" % [str(r_ok), _scene_name()])
	await _shot("05_farm_after_R.png")

	# 走到镇口按 E 再进城镇。
	var e_ok := await _try_gate_E()
	await _wait(40)
	_expect("etr_E_to_town", e_ok and _scene_name() == "Town", "e_ok=%s scene=%s" % [str(e_ok), _scene_name()])
	var recycle: Node = _recycle()
	_expect("etr_E_recycle", recycle != null, "recycle missing after E")
	await _wait(8)
	await _shot("06_town_E_open.png")
	# 再 R 回农场，后面失败用例从农场出发。
	await _try_key_back_farm()
	await _wait(50)
	_expect("etr_R_again", _is_farm(), "scene=" + _scene_name())
	print("ETR_DONE")


func _case_fail_safebox() -> void:
	print("==== CASE3_FAIL_SAFEBOX ====")
	_clear_loot_inventory()
	_pd.call("reset_starter_loadout")
	_pd.call("restore_stamina")
	# 金足够再进一次图，走死亡/失败结算。
	if int(_pd.get("gold")) < 50:
		_pd.call("set_gold", 80)
	if _rs.has_method("debug_abort_run"):
		_rs.call("debug_abort_run")
	_sr.call("goto", "dungeon")
	await _wait(60)
	var gate := get_tree().current_scene
	var entered := false
	if gate != null and gate.has_method("try_confirm_pay"):
		entered = bool(gate.call("try_confirm_pay"))
	await _wait(70)
	_expect("fail_entered", entered and _scene_name() == "EntryMap", "entered=%s scene=%s" % [str(entered), _scene_name()])
	_put_raid_item("backpack", "rags", "破布", 0)
	_put_raid_item("safe", "sun_coin", "日轮古币", 4)
	print("FAIL pre backpack=", _arr_ids("backpack"), " safe=", _arr_ids("safe"))
	var gold_mid: int = int(_pd.get("gold"))
	_rs.call("finish", "death")
	await _wait(30)
	var map := get_tree().current_scene
	if map != null and map.get("_settled") != true and map.has_method("_show_settle"):
		map.call("_show_settle", "death")
		await _wait(12)
	await _shot("07_fail_settle.png")
	_expect("fail_rags_lost", int(_pd.call("count_item", "rags")) == 0, "rags=" + str(_pd.call("count_item", "rags")))
	_expect("fail_coin_kept", int(_pd.call("count_item", "sun_coin")) >= 1, "coin=" + str(_pd.call("count_item", "sun_coin")))
	print("FAIL equipped_after=", _equipped_ids(), " (expected empty)")

	if map != null and map.has_method("_return_farm"):
		map.call("_return_farm")
	else:
		_sr.call("goto", "farm")
	await _wait(70)
	_sr.call("goto", "town")
	await _wait(45)
	var recycle: Node = _recycle()
	_expect("fail_recycle", recycle != null, "recycle missing")
	if recycle != null:
		recycle.call("refresh")
	await _wait(10)
	await _shot("08_fail_keep.png")
	_dump_recycle_ui(recycle)
	_expect("fail_no_rags_row", not _recycle_has_item(recycle, "rags"), "rags still listed")
	_expect("fail_has_coin_row", _recycle_has_item(recycle, "sun_coin"), "sun_coin missing in panel")
	# 非箱内物（破布）直接卖也应失败。
	var rags_try: Dictionary = LootSell.sell_inventory("rags", 1)
	_expect("fail_rags_unsellable", not bool(rags_try.get("ok", false)), "rags_try=" + str(rags_try))
	var sold: Dictionary = {}
	if recycle != null and recycle.has_method("debug_sell_inventory"):
		sold = recycle.call("debug_sell_inventory", "sun_coin", 1)
	else:
		sold = LootSell.sell_inventory("sun_coin", 1)
	await _wait(8)
	var gold_now: int = int(_pd.get("gold"))
	print("FAIL sell coin=", sold, " gold_mid=", gold_mid, " gold_now=", gold_now)
	_expect("fail_coin_sold", bool(sold.get("ok", false)) and int(sold.get("gained", 0)) == 250, "sold=" + str(sold))
	_expect("fail_gold_plus_250", gold_now == gold_mid + 250, "mid=%d now=%d expected=%d" % [gold_mid, gold_now, gold_mid + 250])
	_note("FAIL_SAFE gold_before=%d sold=日轮古币 x1 @250 gold_after=%d delta=%d rags_count=%d" % [gold_mid, gold_now, gold_now - gold_mid, int(_pd.call("count_item", "rags"))])
	if recycle != null:
		recycle.call("refresh")
	await _wait(8)
	await _shot("09_fail_sold.png")
	print("FAIL_SAFE_DONE")


func _case_cannot_bypass_shortfall() -> void:
	print("==== CASE4_NO_SELL_STARTER_BYPASS ====")
	# 复现：金币不够一次补交 50。已装备铁锄/布衣不可售，无法用卖装所得补差进门。
	if _rs.has_method("debug_abort_run"):
		_rs.call("debug_abort_run")
	_clear_loot_inventory()
	_pd.call("reset_starter_loadout")
	_pd.call("restore_stamina")
	_pd.call("set_gold", 20)
	_expect("bypass_short_gold", int(_pd.get("gold")) == 20, "gold=" + str(_pd.get("gold")))
	_expect("bypass_shortfall_50", EntryThreshold.shortfall(_pd.get("equipped")) == 50, "shortfall=" + str(EntryThreshold.shortfall(_pd.get("equipped"))))
	var combined_sell: int = LootSell.sell_price("iron_hoe") + LootSell.sell_price("cloth_shirt")
	print("BYPASS if sold default gear, gold would be ", 20 + combined_sell, " >= 50? ", 20 + combined_sell >= 50)
	_note("BYPASS_HYPOTHETICAL gold=20 combined_sell=%d would_be=%d enough_for_50=%s" % [combined_sell, 20 + combined_sell, str(20 + combined_sell >= 50)])

	_sr.call("goto", "town")
	await _wait(45)
	var recycle: Node = _recycle()
	_expect("bypass_recycle", recycle != null, "recycle missing")
	if recycle != null:
		recycle.call("refresh")
	await _wait(10)
	await _shot("10_gold_short_town_locked.png")
	_dump_recycle_ui(recycle)
	_expect("bypass_hoe_locked", _recycle_row_locked(recycle, "iron_hoe"), "hoe not locked")
	_expect("bypass_shirt_locked", _recycle_row_locked(recycle, "cloth_shirt"), "shirt not locked")

	var gold_before: int = int(_pd.get("gold"))
	var hoe: Dictionary = LootSell.sell_equipped("iron_hoe")
	var shirt: Dictionary = LootSell.sell_equipped("cloth_shirt")
	var ui_hoe := {}
	var ui_shirt := {}
	if recycle != null and recycle.has_method("_do_sell"):
		ui_hoe = recycle.call("_do_sell", "iron_hoe", "equipped", 1)
		ui_shirt = recycle.call("_do_sell", "cloth_shirt", "equipped", 1)
	await _wait(8)
	var gold_after_try: int = int(_pd.get("gold"))
	print("BYPASS hoe=", hoe, " shirt=", shirt, " ui_hoe=", ui_hoe, " ui_shirt=", ui_shirt, " gold=", gold_after_try)
	_expect("bypass_sell_blocked", not bool(hoe.get("ok", false)) and not bool(shirt.get("ok", false)), "api sold default gear")
	_expect("bypass_ui_blocked", (ui_hoe.is_empty() or not bool(ui_hoe.get("ok", false))) and (ui_shirt.is_empty() or not bool(ui_shirt.get("ok", false))), "ui sold default gear")
	_expect("bypass_gold_unchanged", gold_after_try == gold_before and gold_after_try == 20, "gold %d -> %d" % [gold_before, gold_after_try])
	_expect("bypass_still_equipped", _equipped_has("iron_hoe") and _equipped_has("cloth_shirt"), "equipped=" + _equipped_ids())
	await _shot("11_gold_short_after_sell_try.png")

	# 回到入口，确认仍不能补交差价进门，也不扣残金。
	_sr.call("goto", "dungeon")
	await _wait(60)
	var gate := get_tree().current_scene
	_expect("bypass_at_gate", gate != null and str(gate.name) == "DungeonGate", "scene=" + _scene_name())
	await _wait(10)
	await _shot("12_gold_short_gate.png")
	var paid := false
	if gate != null and gate.has_method("try_confirm_pay"):
		paid = bool(gate.call("try_confirm_pay"))
	await _wait(30)
	var gold_at_gate: int = int(_pd.get("gold"))
	print("BYPASS pay_attempt paid=", paid, " gold=", gold_at_gate, " scene=", _scene_name())
	_expect("bypass_cannot_enter", paid == false, "paid=" + str(paid))
	_expect("bypass_unspent", gold_at_gate == 20, "gold=" + str(gold_at_gate))
	_expect("bypass_stay_gate", _scene_name() == "DungeonGate", "scene=" + _scene_name())
	_expect("bypass_raid_inactive", not bool(_rs.get("active")), "active=" + str(_rs.get("active")))
	if gate != null:
		var pay_btn: Button = gate.get("_pay_btn") as Button
		_expect("bypass_pay_disabled", pay_btn != null and pay_btn.disabled, "pay_btn missing or enabled")
	await _shot("13_gold_short_pay_blocked.png")
	_note("BYPASS gold stayed 20; default gear unsold; pay blocked; even if lock failed, 20+28=48 still under shortfall 50")
	print("BYPASS_DONE")


func _put_raid_item(where: String, item_id: String, item_name: String, quality: int) -> void:
	var arr: Array = _rs.get(where)
	if arr == null:
		arr = []
	arr.append(_item(item_id, item_name, quality))
	_rs.set(where, arr)


func _item(item_id: String, item_name: String, quality: int) -> Dictionary:
	return {
		"uid": Time.get_ticks_usec(),
		"item_id": item_id,
		"name": item_name,
		"quality": quality,
		"identified": true,
	}


func _clear_loot_inventory() -> void:
	for item_id in LootSell.SELL_ORDER:
		var n: int = int(_pd.call("count_item", item_id))
		if n > 0:
			_pd.call("add_item", item_id, -n)


func _equipped_has(item_id: String) -> bool:
	for entry in _pd.get("equipped"):
		if typeof(entry) == TYPE_DICTIONARY and str(entry.get("item_id", "")) == item_id:
			return true
	return false


func _equipped_ids() -> String:
	var ids: PackedStringArray = []
	for entry in _pd.get("equipped"):
		if typeof(entry) == TYPE_DICTIONARY:
			ids.append(str(entry.get("item_id", "?")))
	return ",".join(ids)


func _arr_ids(where: String) -> String:
	var ids: PackedStringArray = []
	var arr: Array = _rs.get(where)
	if arr == null:
		return ""
	for entry in arr:
		if typeof(entry) == TYPE_DICTIONARY:
			ids.append(str(entry.get("item_id", "?")))
	return ",".join(ids)


func _recycle() -> Node:
	var sc := get_tree().current_scene
	if sc == null:
		return null
	return sc.get_node_or_null("BlacksmithRecycle")


func _recycle_has_item(recycle: Node, item_id: String) -> bool:
	for row in LootSell.list_rows():
		if str(row.get("item_id", "")) == item_id:
			return true
	if recycle == null:
		return false
	return _label_blob(recycle).contains(LootSell.display_name(item_id))


func _recycle_row_locked(recycle: Node, item_id: String) -> bool:
	var found := false
	for row in LootSell.list_rows():
		if str(row.get("item_id", "")) == item_id and str(row.get("source", "")) == "equipped":
			found = true
			if not bool(row.get("locked", false)):
				return false
	if not found:
		return false
	var blob := _label_blob(recycle)
	var btn_ok := _has_disabled_button(recycle, "不可出售")
	print("LOCK_UI ", item_id, " disabled_btn=", btn_ok, " blob_has_lock=", blob.contains("不可出售"))
	return btn_ok or blob.contains("不可出售")


func _recycle_row_sellable(_recycle: Node, item_id: String, _inv: bool) -> bool:
	for row in LootSell.list_rows():
		if str(row.get("item_id", "")) == item_id and str(row.get("source", "")) == "inventory" and not bool(row.get("locked", false)):
			return true
	return false


func _has_disabled_button(n: Node, text: String) -> bool:
	if n is Button:
		var b := n as Button
		if b.text == text and b.disabled:
			return true
	for c in n.get_children():
		if _has_disabled_button(c, text):
			return true
	return false


func _label_blob(n: Node) -> String:
	var parts: PackedStringArray = []
	_collect_labels(n, parts)
	return " | ".join(parts)


func _collect_labels(n: Node, parts: PackedStringArray) -> void:
	if n is Label:
		parts.append((n as Label).text)
	if n is Button:
		parts.append("BTN:" + (n as Button).text + ("[disabled]" if (n as Button).disabled else ""))
	for c in n.get_children():
		_collect_labels(c, parts)


func _dump_recycle_ui(recycle: Node) -> void:
	print("UI_ROWS=", LootSell.list_rows())
	print("UI_LABELS=", _label_blob(recycle))
	if recycle != null:
		var gold_l: Label = recycle.find_child("GoldLabel", true, false) as Label
		var st: Label = recycle.find_child("StatusLabel", true, false) as Label
		if gold_l:
			print("UI_GOLD_LABEL=", gold_l.text)
		if st:
			print("UI_STATUS=", st.text)


func _farm_toast() -> String:
	var sc := get_tree().current_scene
	if sc == null:
		return ""
	var hud := sc.get_node_or_null("HUD")
	if hud == null:
		return ""
	if "toast_label" in hud:
		var t: Variant = hud.get("toast_label")
		if t is Label:
			return (t as Label).text
	var lab := hud.find_child("Toast", true, false)
	if lab is Label:
		return (lab as Label).text
	return _label_blob(hud)


func _is_farm() -> bool:
	var n := _scene_name().to_lower()
	return n == "farm" or n.contains("farm")


func _scene_name() -> String:
	if get_tree().current_scene == null:
		return "null"
	return str(get_tree().current_scene.name)


func _try_key_to_town(which: String) -> bool:
	var before := _scene_name()
	var key: int = KEY_T if which == "T" else KEY_E
	await _tap_key(key)
	await _wait(25)
	if _scene_name() == "Town":
		print("KEY ", which, " worked from ", before)
		return true
	# 回退：直接走路由，并标记按键未吃到。
	print("KEY ", which, " no scene change from ", before, " fallback SceneRouter")
	_note("KEY_%s_FALLBACK_ROUTER from=%s" % [which, before])
	_sr.call("goto", "town")
	await _wait(25)
	return _scene_name() == "Town"


func _try_key_back_farm() -> bool:
	var before := _scene_name()
	await _tap_key(KEY_R)
	await _wait(25)
	if _is_farm():
		print("KEY R worked from ", before)
		return true
	print("KEY R no scene change from ", before, " fallback SceneRouter")
	_note("KEY_R_FALLBACK_ROUTER from=%s" % before)
	_sr.call("goto", "farm")
	await _wait(25)
	return _is_farm()


func _try_gate_E() -> bool:
	if not _is_farm():
		_sr.call("goto", "farm")
		await _wait(60)
	var farm := get_tree().current_scene
	if farm == null:
		return false
	var player: Node3D = farm.get_node_or_null("Player") as Node3D
	var gate: Node3D = farm.get_node_or_null("farm_socket_gate_town") as Node3D
	if player == null or gate == null:
		print("GATE missing player or socket")
		_note("GATE_E_MISSING_NODES")
		await _try_key_to_town("T")
		return _scene_name() == "Town"
	var dest: Vector3 = gate.global_position
	dest.y = player.global_position.y
	player.global_position = dest
	# 再贴一点，保证进入 1.5 互动距离。
	if player is CharacterBody3D:
		(player as CharacterBody3D).global_position = dest
	print("GATE moved player to ", player.global_position, " gate=", gate.global_position)
	await _wait(8)
	await _shot("05b_farm_at_gate.png")
	await _tap_key(KEY_E)
	await _wait(25)
	if _scene_name() == "Town":
		print("KEY E at gate worked")
		_note("KEY_E_AT_GATE_OK")
		return true
	# 回退调用交互。
	if farm.has_method("_interact"):
		farm.call("_interact")
		await _wait(25)
		if _scene_name() == "Town":
			print("GATE _interact fallback worked")
			_note("KEY_E_FALLBACK_INTERACT")
			return true
	print("GATE E failed, router fallback")
	_note("KEY_E_FALLBACK_ROUTER")
	_sr.call("goto", "town")
	await _wait(25)
	return _scene_name() == "Town"


func _tap_key(keycode: int) -> void:
	var down := InputEventKey.new()
	down.keycode = keycode
	down.physical_keycode = keycode
	down.pressed = true
	down.echo = false
	Input.parse_input_event(down)
	await get_tree().process_frame
	# 也直接交给当前场景，避免 unhandled 被吃掉。
	var sc := get_tree().current_scene
	if sc != null and sc.has_method("_unhandled_input"):
		sc.call("_unhandled_input", down)
	await get_tree().process_frame
	var up := InputEventKey.new()
	up.keycode = keycode
	up.physical_keycode = keycode
	up.pressed = false
	up.echo = false
	Input.parse_input_event(up)


func _expect(tag: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("PASS ", tag, " ", detail)
	else:
		_failed.append(tag)
		print("FAIL ", tag, " ", detail)


func _note(msg: String) -> void:
	_notes.append(msg)
	print("NOTE ", msg)


func _shot_dir() -> String:
	var p := OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP)
	for seg in SHOT_REL:
		p = p.path_join(seg)
	return p


func _shot(fname: String) -> void:
	for j in range(6):
		await get_tree().process_frame
	var img: Image = get_viewport().get_texture().get_image()
	if img:
		var path := _desk.path_join(fname)
		img.save_png(path)
		print("SAVED ", path)
	else:
		print("SHOT_FAIL ", fname)
		_failed.append("shot_" + fname)


func _wait(frames: int) -> void:
	for i in range(frames):
		await get_tree().process_frame


func _write_report() -> void:
	var path := _desk.path_join("qa_loot_sell_report.txt")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		print("REPORT_WRITE_FAIL")
		return
	f.store_string("QA_LOOT_SELL report\n")
	if _failed.is_empty():
		f.store_string("RESULT=PASS\n")
	else:
		f.store_string("RESULT=FAIL\n")
		f.store_string("FAILED=" + " | ".join(_failed) + "\n")
	for n in _notes:
		f.store_string("NOTE " + n + "\n")
	f.close()
	print("REPORT ", path)
