extends Node
## 搜打撤灰盒：一局会话（背包 / 保险箱 / 容器 / 局内倒计时 / 结算）。
## 不改农场 P0。现世 GameClock 在局内暂停；死亡跨日至次日 06:00，超时不跨日。

signal time_changed(remaining: float)
signal raid_ended(result: String)
signal inventory_changed
signal hp_changed(hp: float)

const RAID_SECONDS := 900.0
const STAMINA_COST := 10.0
const HP_MAX := 100.0
const SAFE_SLOTS := 4
const BACKPACK_SLOTS := 20
const CONTAINER_SIZE := 25
const CONTAINER_W := 5
const CONTAINER_H := 5
const IDENTIFY_FPS := 11.0
const MAGNIFIER_FRAMES := 8

const QUALITY_CN: PackedStringArray = ["白", "绿", "蓝", "紫", "金", "红"]

var active: bool = false
var remaining: float = RAID_SECONDS
var result: String = ""
var backpack: Array = []
var safe: Array = []
var equipment: Array = []
var container: Array = []
var world_minute_snapshot: float = 0.0
var _next_uid: int = 0
var hp: float = HP_MAX


func _process(delta: float) -> void:
	if not active or result != "":
		return
	remaining = maxf(0.0, remaining - delta)
	time_changed.emit(remaining)
	if remaining <= 0.0:
		finish("timeout")


func begin_run() -> bool:
	if active:
		return true
	if not PlayerData.use_stamina(STAMINA_COST):
		return false
	_reset_run()
	active = true
	GameClock.paused = true
	GameState.begin_dungeon_run()
	inventory_changed.emit()
	time_changed.emit(remaining)
	print("[RaidSession] begin_run stamina=%s remaining=%.0f" % [PlayerData.stamina, remaining])
	return true


func force_begin() -> void:
	if active:
		return
	_reset_run()
	active = true
	GameClock.paused = true
	GameState.begin_dungeon_run()
	inventory_changed.emit()
	time_changed.emit(remaining)
	print("[RaidSession] force_begin (no stamina cost)")


func finish(kind: String) -> void:
	if result != "":
		return
	if kind != "extract" and kind != "death" and kind != "timeout":
		kind = "timeout"
	result = kind
	active = false
	GameClock.paused = false
	var kept: Array = []
	if kind == "extract":
		# 装备只留在已装备栏，不复制进背包，避免默认装被当成战利品卖掉。
		kept = backpack.duplicate()
		kept.append_array(safe.duplicate())
	else:
		kept = safe.duplicate()
		if kind == "death":
			GameClock.go_to_next_day()
	_grant_kept(kept)
	if kind == "extract":
		PlayerData.set_equipped(equipment.duplicate(true))
	else:
		# 死亡 / 超时：装备丢失，仅保险箱物品进入背包（既有 F9/F10）。
		PlayerData.set_equipped([])
	GameState.end_dungeon_run()
	inventory_changed.emit()
	raid_ended.emit(kind)
	print("[RaidSession] finish kind=%s kept=%d day=%s clock=%.1f" % [kind, kept.size(), GameClock.day_text(), GameClock.minute])


func set_remaining(seconds: float) -> void:
	if not active or result != "":
		return
	remaining = maxf(0.0, seconds)
	time_changed.emit(remaining)
	if remaining <= 0.0:
		finish("timeout")


func format_remaining() -> String:
	var sec: int = maxi(0, int(ceil(remaining)))
	var m: int = sec / 60
	var s: int = sec % 60
	return "%02d:%02d" % [m, s]


func quality_name(q: int) -> String:
	var i: int = clampi(q, 0, QUALITY_CN.size() - 1)
	return QUALITY_CN[i]


func quality_color(q: int) -> Color:
	match clampi(q, 0, 5):
		0:
			return Color(0.86, 0.86, 0.86)
		1:
			return Color(0.32, 0.78, 0.38)
		2:
			return Color(0.32, 0.55, 0.95)
		3:
			return Color(0.74, 0.38, 0.92)
		4:
			return Color(0.95, 0.78, 0.22)
		_:
			return Color(0.92, 0.20, 0.22)


func identify_duration(quality: int) -> float:
	# 白1/绿2/蓝3/紫4/金5/红6 圈；11fps × 8 帧/圈
	return float(identify_spins(quality)) * (float(MAGNIFIER_FRAMES) / IDENTIFY_FPS)


func identify_spins(quality: int) -> int:
	return clampi(quality, 0, 5) + 1


func reveal_item(item: Dictionary) -> void:
	item["identified"] = true
	inventory_changed.emit()
	print("[RaidSession] reveal 品质=%s 物品=%s" % [quality_name(int(item.get("quality", 0))), str(item.get("name", "?"))])


func try_move_container_to_backpack(slot_i: int) -> bool:
	if slot_i < 0 or slot_i >= container.size():
		return false
	var slot: Variant = container[slot_i]
	if slot == null or typeof(slot) != TYPE_DICTIONARY:
		return false
	var item: Dictionary = slot
	if not bool(item.get("identified", false)):
		return false
	if backpack.size() >= BACKPACK_SLOTS:
		return false
	container[slot_i] = null
	backpack.append(item)
	inventory_changed.emit()
	return true


func try_move_container_to_safe(slot_i: int) -> bool:
	if slot_i < 0 or slot_i >= container.size():
		return false
	var slot: Variant = container[slot_i]
	if slot == null or typeof(slot) != TYPE_DICTIONARY:
		return false
	var item: Dictionary = slot
	if not bool(item.get("identified", false)):
		return false
	if safe.size() >= SAFE_SLOTS:
		return false
	container[slot_i] = null
	safe.append(item)
	inventory_changed.emit()
	return true


func try_move_backpack_to_safe(bp_i: int) -> bool:
	if bp_i < 0 or bp_i >= backpack.size():
		return false
	if safe.size() >= SAFE_SLOTS:
		return false
	var item: Variant = backpack[bp_i]
	if typeof(item) != TYPE_DICTIONARY:
		return false
	backpack.remove_at(bp_i)
	safe.append(item)
	inventory_changed.emit()
	return true


func container_item(slot_i: int) -> Variant:
	if slot_i < 0 or slot_i >= container.size():
		return null
	return container[slot_i]


func first_unidentified_index() -> int:
	for i in range(container.size()):
		var slot: Variant = container[i]
		if slot != null and typeof(slot) == TYPE_DICTIONARY:
			var item: Dictionary = slot
			if not bool(item.get("identified", false)):
				return i
	return -1


func first_occupied_index() -> int:
	for i in range(container.size()):
		if container[i] != null:
			return i
	return -1


func apply_hit(amount: float) -> void:
	if not active or result != "":
		return
	hp = maxf(0.0, hp - amount)
	hp_changed.emit(hp)
	print("[RaidSession] hit dmg=%.0f hp=%.0f" % [amount, hp])
	if hp <= 0.0:
		finish("death")


func debug_abort_run() -> void:
	active = false
	result = ""
	remaining = RAID_SECONDS
	hp = HP_MAX
	backpack = []
	safe = []
	container = []
	GameClock.paused = false
	if GameState.in_dungeon_run:
		GameState.end_dungeon_run()
	inventory_changed.emit()
	hp_changed.emit(hp)
	print("[RaidSession] debug_abort_run")


func _copy_loadout() -> Array:
	var out: Array = []
	for entry in PlayerData.equipped:
		if typeof(entry) == TYPE_DICTIONARY:
			out.append((entry as Dictionary).duplicate(true))
	return out


func _reset_run() -> void:
	remaining = RAID_SECONDS
	result = ""
	backpack = []
	safe = []
	equipment = _copy_loadout()
	hp = HP_MAX
	hp_changed.emit(hp)
	_roll_container()
	world_minute_snapshot = GameClock.minute


func _starter_equipment() -> Array:
	var out: Array = []
	out.append(_make_item("iron_hoe", "铁锄", 1, true))
	out.append(_make_item("cloth_shirt", "布衣", 0, true))
	return out


func _roll_container() -> void:
	container = []
	container.resize(CONTAINER_SIZE)
	var defs: Array = [
		["rags", "破布", 0],
		["rusty_nail", "锈钉", 0],
		["wild_herb", "野药", 1],
		["copper_ring", "铜戒", 2],
		["void_shard", "虚空碎片", 3],
		["sun_coin", "日轮古币", 4],
		["blood_gem", "血色宝石", 5],
	]
	var slots: Array = [2, 6, 8, 12, 16, 18, 22]
	var n: int = mini(defs.size(), slots.size())
	for i in range(n):
		var d: Array = defs[i]
		var item: Dictionary = _make_item(str(d[0]), str(d[1]), int(d[2]), false)
		container[int(slots[i])] = item


func _make_item(item_id: String, item_name: String, quality: int, identified: bool) -> Dictionary:
	_next_uid += 1
	return {
		"uid": _next_uid,
		"item_id": item_id,
		"name": item_name,
		"quality": quality,
		"identified": identified,
	}


func _grant_kept(kept: Array) -> void:
	for entry in kept:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var item: Dictionary = entry
		var iid: String = str(item.get("item_id", "loot"))
		PlayerData.add_item(iid, 1)
		print("[RaidSession] kept %s q=%s" % [str(item.get("name", iid)), quality_name(int(item.get("quality", 0)))])
