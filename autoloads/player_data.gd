extends Node
## 玩家数据（autoload: PlayerData）— 体力/金币/背包骨架。

signal stamina_changed(value: float)
signal gold_changed(value: int)
signal inventory_changed
signal loadout_changed

const STAMINA_MAX := 100.0

var stamina := STAMINA_MAX
var gold := 500
var inventory: Dictionary = {"veg_seed": 15}
var has_water := false ## 水塘取水占位：浇水前需取水
var equipped: Array = [] ## 已装备的武器/防具（入场门槛只计此项）


func _ready() -> void:
	if equipped.is_empty():
		reset_starter_loadout()


func use_stamina(amount: float) -> bool:
	if stamina < amount:
		return false
	stamina = maxf(0.0, stamina - amount)
	stamina_changed.emit(stamina)
	return true


func restore_stamina() -> void:
	stamina = STAMINA_MAX
	stamina_changed.emit(stamina)


func count_item(id: String) -> int:
	return int(inventory.get(id, 0))


func add_item(id: String, n: int) -> void:
	var total := count_item(id) + n
	if total > 0:
		inventory[id] = total
	else:
		inventory.erase(id)
	inventory_changed.emit()


func add_gold(n: int) -> void:
	gold = maxi(0, gold + n)
	gold_changed.emit(gold)


func set_gold(n: int) -> void:
	gold = maxi(0, n)
	gold_changed.emit(gold)


func try_spend_gold(n: int) -> bool:
	if n <= 0:
		return true
	if gold < n:
		return false
	gold -= n
	gold_changed.emit(gold)
	return true


func set_equipped(items: Array) -> void:
	equipped = []
	for entry in items:
		if typeof(entry) == TYPE_DICTIONARY:
			equipped.append((entry as Dictionary).duplicate(true))
	loadout_changed.emit()


func reset_starter_loadout() -> void:
	set_equipped(EntryThreshold.starter_loadout())


func clear_loadout() -> void:
	set_equipped([])


func set_debug_pass_loadout() -> void:
	set_equipped(EntryThreshold.debug_pass_loadout())


# ---------- 存档（SaveSystem 协议） ----------

func get_save_data() -> Dictionary:
	return {
		"stamina": stamina,
		"gold": gold,
		"inventory": inventory.duplicate(),
		"has_water": has_water,
		"equipped": equipped.duplicate(true),
	}


func apply_save_data(d: Dictionary) -> void:
	if d.is_empty():
		return
	stamina = float(d.get("stamina", stamina))
	gold = int(d.get("gold", gold))
	var inv: Variant = d.get("inventory", {})
	if typeof(inv) == TYPE_DICTIONARY:
		inventory = {}
		for k in inv:
			inventory[String(k)] = int(inv[k]) # JSON 数字会是 float，统一转 int
	has_water = bool(d.get("has_water", false))
	if d.has("equipped"):
		var raw: Variant = d.get("equipped", [])
		var loaded: Array = []
		if typeof(raw) == TYPE_ARRAY:
			for entry in raw:
				if typeof(entry) == TYPE_DICTIONARY:
					loaded.append((entry as Dictionary).duplicate(true))
		equipped = loaded
	stamina_changed.emit(stamina)
	gold_changed.emit(gold)
	inventory_changed.emit()
	loadout_changed.emit()
