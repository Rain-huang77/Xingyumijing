extends Node
## 抽查：默认装售价 20+8=28 < 差价 50；锁售仍在；野药面板显示名。
## 以场景启动，挂到 root，避免换场景被释放。

const SHOT_REL := ["grokbot工作目录", "种田", "xingyu_runtime_shots", "loot_sell_qa"]

var _pd: Node
var _sr: Node
var _failed: PackedStringArray = []
var _notes: PackedStringArray = []
var _desk: String = ""


func _ready() -> void:
	if get_parent() != get_tree().root or self == get_tree().current_scene:
		var persist := Node.new()
		persist.name = "QaLootSellSpotPersist"
		persist.set_script(get_script())
		get_tree().root.add_child.call_deferred(persist)
		return
	call_deferred("_run")


func _run() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	var r := get_tree().root
	_pd = r.get_node("PlayerData")
	_sr = r.get_node("SceneRouter")
	if _pd == null or _sr == null:
		push_error("SPOT FAIL autoload missing")
		get_tree().quit(1)
		return
	_desk = _shot_dir()
	DirAccess.make_dir_recursive_absolute(_desk)
	print("SPOT_SHOT_DIR=", _desk)

	# --- 价表与差价数学 ---
	var hoe: int = LootSell.sell_price("iron_hoe")
	var shirt: int = LootSell.sell_price("cloth_shirt")
	var herb: int = LootSell.sell_price("wild_herb")
	var shortfall: int = EntryThreshold.shortfall(EntryThreshold.starter_loadout())
	var thresh: int = EntryThreshold.threshold()
	var est: int = EntryThreshold.equipped_value(EntryThreshold.starter_loadout())
	print("SPOT prices hoe=", hoe, " shirt=", shirt, " combined=", hoe + shirt, " herb=", herb)
	print("SPOT entry thresh=", thresh, " est=", est, " shortfall=", shortfall)
	_expect("hoe_price_20", hoe == 20, "hoe=" + str(hoe))
	_expect("shirt_price_8", shirt == 8, "shirt=" + str(shirt))
	_expect("combined_28", hoe + shirt == 28, "combined=" + str(hoe + shirt))
	_expect("combined_lt_shortfall", hoe + shirt < shortfall and shortfall == 50, "combined=%d shortfall=%d" % [hoe + shirt, shortfall])
	_expect("herb_price_28", herb == 28, "herb=" + str(herb))
	_expect("hypo_gold20_still_short", 20 + hoe + shirt == 48 and 48 < 50, "hypo=" + str(20 + hoe + shirt))
	_note("TABLE hoe=%d shirt=%d combined=%d shortfall=%d hypo_20_plus_sell=%d" % [hoe, shirt, hoe + shirt, shortfall, 20 + hoe + shirt])

	# 源码/显示名码点（控制台可能乱码，报告写码点）
	var herb_name: String = LootSell.display_name("wild_herb")
	var cps: PackedStringArray = []
	for i in range(herb_name.length()):
		cps.append("U+%04X" % herb_name.unicode_at(i))
	print("SPOT herb_name_codepoints=", " ".join(cps), " len=", herb_name.length())
	_expect("herb_name_codepoints", herb_name.length() == 2 and herb_name.unicode_at(0) == 0x91CE and herb_name.unicode_at(1) == 0x836F, "cps=" + " ".join(cps))

	# --- 实机面板 ---
	_clear_loot()
	_pd.call("reset_starter_loadout")
	_pd.call("set_gold", 20)
	_pd.call("restore_stamina")
	_pd.call("add_item", "wild_herb", 1)
	_sr.call("goto", "town")
	await _wait(50)
	var recycle: Node = null
	if get_tree().current_scene != null:
		recycle = get_tree().current_scene.get_node_or_null("BlacksmithRecycle")
	_expect("recycle_present", recycle != null, "scene=" + _scene_name())
	if recycle != null and recycle.has_method("refresh"):
		recycle.call("refresh")
	await _wait(12)
	await _shot("20_spot_wild_herb.png")
	var blob := _label_blob(recycle)
	print("SPOT UI_LABELS=", blob)
	_dump_file("spot_ui_labels.txt", blob)
	_expect("panel_has_ye", blob.contains("野药"), "missing 野药 in labels")
	_expect("panel_no_garbled", not blob.contains("Ұҩ") and not blob.contains("Ұ") and not blob.contains("ҩ"), "garbled in labels")
	_expect("panel_hoe_20", blob.contains("20G") and blob.contains("铁锄"), "hoe price not 20G")
	_expect("panel_shirt_8", blob.contains("8G") and blob.contains("布衣"), "shirt price not 8G")
	_expect("panel_herb_28", blob.contains("28G") or blob.contains("单价 28G"), "herb price not 28G")
	_expect("panel_gold_20", blob.contains("当前金币  20") or blob.contains("当前金币 20"), "gold label=" + blob)
	_expect("hoe_locked", _row_locked("iron_hoe") and _has_disabled_button(recycle, "不可出售"), "hoe not locked")
	_expect("shirt_locked", _row_locked("cloth_shirt") and _has_disabled_button(recycle, "不可出售"), "shirt not locked")

	# 锁售：点了也卖不掉，金币仍 20
	var hoe_try: Dictionary = LootSell.sell_equipped("iron_hoe")
	var shirt_try: Dictionary = LootSell.sell_equipped("cloth_shirt")
	var ui_hoe := {}
	var ui_shirt := {}
	if recycle != null and recycle.has_method("_do_sell"):
		ui_hoe = recycle.call("_do_sell", "iron_hoe", "equipped", 1)
		ui_shirt = recycle.call("_do_sell", "cloth_shirt", "equipped", 1)
	await _wait(8)
	var gold_now: int = int(_pd.get("gold"))
	print("SPOT sell_try hoe=", hoe_try, " shirt=", shirt_try, " gold=", gold_now)
	_expect("sell_blocked", not bool(hoe_try.get("ok", false)) and not bool(shirt_try.get("ok", false)), "api sold")
	_expect("ui_blocked", not bool(ui_hoe.get("ok", false)) and not bool(ui_shirt.get("ok", false)), "ui sold")
	_expect("gold_stays_20", gold_now == 20, "gold=" + str(gold_now))
	_expect("still_equipped", _equipped_has("iron_hoe") and _equipped_has("cloth_shirt"), "eq lost")
	_expect("herb_still_there", int(_pd.call("count_item", "wild_herb")) >= 1, "herb gone")
	await _shot("21_spot_after_lock_try.png")

	_write_report()
	if _failed.is_empty():
		print("QA_LOOT_SELL_SPOT_OK")
		get_tree().quit(0)
	else:
		push_error("QA_LOOT_SELL_SPOT_FAIL " + " | ".join(_failed))
		print("QA_LOOT_SELL_SPOT_FAIL ", " | ".join(_failed))
		get_tree().quit(1)


func _clear_loot() -> void:
	for item_id in LootSell.SELL_ORDER:
		var n: int = int(_pd.call("count_item", item_id))
		if n > 0:
			_pd.call("add_item", item_id, -n)


func _row_locked(item_id: String) -> bool:
	for row in LootSell.list_rows():
		if str(row.get("item_id", "")) == item_id and str(row.get("source", "")) == "equipped":
			return bool(row.get("locked", false)) and int(row.get("price", 0)) == LootSell.sell_price(item_id)
	return false


func _equipped_has(item_id: String) -> bool:
	for entry in _pd.get("equipped"):
		if typeof(entry) == TYPE_DICTIONARY and str(entry.get("item_id", "")) == item_id:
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


func _scene_name() -> String:
	if get_tree().current_scene == null:
		return "null"
	return str(get_tree().current_scene.name)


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
		_failed.append("shot_" + fname)
		print("SHOT_FAIL ", fname)


func _wait(frames: int) -> void:
	for i in range(frames):
		await get_tree().process_frame


func _dump_file(fname: String, text: String) -> void:
	var path := _desk.path_join(fname)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(text)
		f.close()
		print("WROTE ", path)


func _write_report() -> void:
	var path := _desk.path_join("qa_loot_sell_spot_report.txt")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	if _failed.is_empty():
		f.store_string("RESULT=PASS\n")
	else:
		f.store_string("RESULT=FAIL\nFAILED=" + " | ".join(_failed) + "\n")
	for n in _notes:
		f.store_string("NOTE " + n + "\n")
	f.close()
	print("REPORT ", path)
