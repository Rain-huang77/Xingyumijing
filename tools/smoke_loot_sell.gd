extends Node
## 战利品回收冒烟：成功撤离带物出售加金；失败仅保险箱物可卖；默认装不可误售。
## 以场景启动（不要用 -s），以便编译期能看到 autoload。

const OUT_REL := "res://docs/build/qa/loot_sell/"


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))

	_clear_loot_inventory()
	PlayerData.reset_starter_loadout()
	PlayerData.set_gold(500)
	PlayerData.restore_stamina()

	# --- 1) 成功撤离：背包+保险箱入库，装备不重复进背包 ---
	RaidSession.force_begin()
	RaidSession.backpack.append(_item("copper_ring", "铜戒", 2))
	RaidSession.backpack.append(_item("rags", "破布", 0))
	RaidSession.safe.append(_item("blood_gem", "血色宝石", 5))
	RaidSession.finish("extract")
	if PlayerData.count_item("copper_ring") < 1 or PlayerData.count_item("blood_gem") < 1:
		push_error("extract did not grant backpack/safe loot")
		get_tree().quit(2)
		return
	if PlayerData.count_item("iron_hoe") > 0 or PlayerData.count_item("cloth_shirt") > 0:
		push_error("extract duplicated starter gear into inventory")
		get_tree().quit(3)
		return
	if PlayerData.equipped.size() < 2:
		push_error("extract dropped equipped loadout")
		get_tree().quit(4)
		return
	print("EXTRACT_GRANT_OK gold=", PlayerData.gold, " ring=", PlayerData.count_item("copper_ring"), " gem=", PlayerData.count_item("blood_gem"))

	var packed: PackedScene = load("res://scenes/town/town.tscn") as PackedScene
	if packed == null:
		push_error("town.tscn missing")
		get_tree().quit(1)
		return
	var town: Node = packed.instantiate()
	get_tree().root.add_child(town)
	for i in range(40):
		await get_tree().process_frame

	var recycle: Node = town.get_node_or_null("BlacksmithRecycle")
	if recycle == null:
		push_error("BlacksmithRecycle missing")
		get_tree().quit(5)
		return

	var abs_out := ProjectSettings.globalize_path(OUT_REL)
	DirAccess.make_dir_recursive_absolute(abs_out)
	var desk := OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP).path_join("grokbot工作目录").path_join("种田").path_join("xingyu_runtime_shots").path_join("loot_sell")
	DirAccess.make_dir_recursive_absolute(desk)
	print("LOOT_SELL_DESK=", desk)

	await _shot(abs_out, desk, "loot_sell_open.png")
	var gold_before: int = PlayerData.gold
	if gold_before != 500:
		push_error("expected starting gold 500, got %d" % gold_before)
		get_tree().quit(6)
		return
	var sold: Dictionary = recycle.call("debug_sell_first_inventory", 1)
	for i in range(8):
		await get_tree().process_frame
	if not bool(sold.get("ok", false)):
		push_error("sell failed: %s" % str(sold.get("reason", "?")))
		get_tree().quit(7)
		return
	var gained: int = int(sold.get("gained", 0))
	if PlayerData.gold != gold_before + gained or gained <= 0:
		push_error("gold did not increase correctly %d + %d != %d" % [gold_before, gained, PlayerData.gold])
		get_tree().quit(8)
		return
	print("SELL_OK item=", sold.get("name"), " +", gained, " gold=", PlayerData.gold)
	await _shot(abs_out, desk, "loot_sell_after.png")

	var hoe: Dictionary = LootSell.sell_equipped("iron_hoe")
	if bool(hoe.get("ok", false)):
		push_error("starter iron_hoe should be locked")
		get_tree().quit(9)
		return
	print("STARTER_LOCK_OK reason=", hoe.get("reason"))

	# --- 2) 失败结算：仅保险箱，背包物丢失，箱内物可卖 ---
	_clear_loot_inventory()
	var gold_mid: int = PlayerData.gold
	RaidSession.force_begin()
	RaidSession.backpack.append(_item("rags", "破布", 0))
	RaidSession.safe.append(_item("sun_coin", "日轮古币", 4))
	RaidSession.finish("timeout")
	if PlayerData.count_item("rags") != 0:
		push_error("timeout kept backpack loot")
		get_tree().quit(10)
		return
	if PlayerData.count_item("sun_coin") < 1:
		push_error("timeout did not keep safe loot")
		get_tree().quit(11)
		return
	print("TIMEOUT_KEEP_SAFE_OK equipped=", PlayerData.equipped.size())
	recycle.call("refresh")
	for i in range(8):
		await get_tree().process_frame
	await _shot(abs_out, desk, "loot_sell_fail_keep.png")
	var sold2: Dictionary = recycle.call("debug_sell_inventory", "sun_coin", 1)
	for i in range(8):
		await get_tree().process_frame
	if not bool(sold2.get("ok", false)) or PlayerData.gold != gold_mid + 250:
		push_error("safe loot sell failed gold=%d expected=%d" % [PlayerData.gold, gold_mid + 250])
		get_tree().quit(12)
		return
	recycle.call("refresh")
	for i in range(6):
		await get_tree().process_frame
	await _shot(abs_out, desk, "loot_sell_fail_sold.png")
	PlayerData.reset_starter_loadout()
	print("SAFE_SELL_OK gold=", PlayerData.gold)

	# --- 3) wild_herb must render on the recycle panel; starter sell 20+8=28; lock remains ---
	_clear_loot_inventory()
	PlayerData.reset_starter_loadout()
	PlayerData.add_item("wild_herb", 1)
	recycle.call("refresh")
	for i in range(10):
		await get_tree().process_frame
	var herb_name := LootSell.display_name("wild_herb")
	var cp0 := 0
	var cp1 := 0
	if herb_name.length() > 0:
		cp0 = herb_name.unicode_at(0)
	if herb_name.length() > 1:
		cp1 = herb_name.unicode_at(1)
	print("WILD_HERB_NAME=", herb_name, " cp0=", "%04X" % cp0, " cp1=", "%04X" % cp1)
	if herb_name.length() != 2 or cp0 != 0x91CE or cp1 != 0x836F:
		push_error("wild_herb display name codepoints wrong")
		get_tree().quit(13)
		return
	var hoe_p: int = LootSell.sell_price("iron_hoe")
	var shirt_p: int = LootSell.sell_price("cloth_shirt")
	print("STARTER_SELL hoe=", hoe_p, " shirt=", shirt_p, " sum=", hoe_p + shirt_p)
	if hoe_p != 20 or shirt_p != 8 or (hoe_p + shirt_p) != 28:
		push_error("starter sell prices wrong hoe=%d shirt=%d" % [hoe_p, shirt_p])
		get_tree().quit(14)
		return
	var hoe_lock: Dictionary = LootSell.sell_equipped("iron_hoe")
	var shirt_lock: Dictionary = LootSell.sell_equipped("cloth_shirt")
	if bool(hoe_lock.get("ok", false)) or bool(shirt_lock.get("ok", false)):
		push_error("starter lock failed after price change")
		get_tree().quit(15)
		return
	print("STARTER_LOCK_STILL_OK hoe=", hoe_lock.get("reason"), " shirt=", shirt_lock.get("reason"))
	var blob := _label_blob(recycle)
	print("WILD_HERB_UI_BLOB=", blob)
	if not blob.contains(herb_name):
		push_error("recycle panel labels do not contain wild_herb display name")
		get_tree().quit(16)
		return
	await _shot(abs_out, desk, "loot_sell_wild_herb.png")
	print("WILD_HERB_PANEL_OK")
	print("LOOT_SELL_SMOKE_OK")
	get_tree().quit(0)


func _clear_loot_inventory() -> void:
	for item_id in LootSell.SELL_ORDER:
		var n: int = PlayerData.count_item(item_id)
		if n > 0:
			PlayerData.add_item(item_id, -n)


func _item(item_id: String, item_name: String, quality: int) -> Dictionary:
	return {
		"uid": Time.get_ticks_usec(),
		"item_id": item_id,
		"name": item_name,
		"quality": quality,
		"identified": true,
	}


func _shot(abs_out: String, desk: String, fname: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		push_error("no image for " + fname)
		return
	img.save_png(abs_out.path_join(fname))
	img.save_png(desk.path_join(fname))
	print("SAVED ", fname)

func _label_blob(n: Node) -> String:
	var parts: PackedStringArray = []
	_collect_labels(n, parts)
	return " | ".join(parts)


func _collect_labels(n: Node, parts: PackedStringArray) -> void:
	if n is Label:
		parts.append((n as Label).text)
	if n is Button:
		parts.append((n as Button).text)
	for c in n.get_children():
		_collect_labels(c, parts)
