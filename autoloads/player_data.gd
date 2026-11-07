extends Node
## 玩家数据（autoload: PlayerData）— 体力/金币/背包骨架。

signal stamina_changed(value: float)
signal gold_changed(value: int)
signal inventory_changed

const STAMINA_MAX := 100.0

var stamina := STAMINA_MAX
var gold := 500
var inventory: Dictionary = {"veg_seed": 15}
var has_water := false ## 水塘取水占位：浇水前需取水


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
