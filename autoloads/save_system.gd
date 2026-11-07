extends Node
## 存档骨架（autoload: SaveSystem）— 睡觉存档；死亡/昏迷不可读档复活。

signal save_requested(slot: int)
signal load_requested(slot: int)
signal save_completed(slot: int, ok: bool)
signal load_completed(slot: int, ok: bool)

const SAVE_DIR := "user://saves"
const DEFAULT_SLOT := 0


func save_game(slot: int = DEFAULT_SLOT) -> bool:
	save_requested.emit(slot)
	push_warning("SaveSystem.save_game stub slot=%d" % slot)
	save_completed.emit(slot, false)
	return false


func load_game(slot: int = DEFAULT_SLOT) -> bool:
	load_requested.emit(slot)
	push_warning("SaveSystem.load_game stub slot=%d" % slot)
	load_completed.emit(slot, false)
	return false


func has_save(slot: int = DEFAULT_SLOT) -> bool:
	return FileAccess.file_exists("%s/slot_%d.json" % [SAVE_DIR, slot])
