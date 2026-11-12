extends Node
## 存档系统（autoload: SaveSystem）
##
## 规则（策划案 2.2 / v3.4）：睡觉存档；昏迷 / 死亡同样落盘，杜绝"读档回退当日"。
## 结构：JSON（user://saves/slot_N.json）：
##   { version, saved_at, clock: {...}, player: {...}, scenes: { 提供者键: {...} } }
##
## 场景数据协议（save_providers 组）：
##   场景 _ready 时 add_to_group("save_providers")，实现两个方法——
##   get_save_data() -> Dictionary  收集（存档时被调用）
##   apply_save_data(data)          恢复（读档后由场景自己在 _ready 末尾取数据应用）
##   键 = 提供者节点名（如 "Farm"）。读档流程：load_game() 先恢复 GameClock/PlayerData，
##   场景数据暂存于本单例；目标场景 _ready 时用 take_scene_data(节点名) 取走并应用。

signal save_requested(slot: int)
signal load_requested(slot: int)
signal save_completed(slot: int, ok: bool)
signal load_completed(slot: int, ok: bool)

const SAVE_DIR := "user://saves"
const DEFAULT_SLOT := 0
const SAVE_VERSION := 1

var _pending_scenes: Dictionary = {}


func save_game(slot: int = DEFAULT_SLOT) -> bool:
	save_requested.emit(slot)
	var data := {
		"version": SAVE_VERSION,
		"saved_at": Time.get_datetime_string_from_system(),
		"clock": GameClock.get_save_data(),
		"player": PlayerData.get_save_data(),
		"scenes": {},
	}
	for provider in get_tree().get_nodes_in_group("save_providers"):
		if provider.has_method("get_save_data"):
			data["scenes"][String(provider.name)] = provider.get_save_data()
	var ok := _write_slot(slot, data)
	save_completed.emit(slot, ok)
	return ok


## 会话内场景状态快照：离开场景前由 SceneRouter 调用，重进场景时 take_scene_data 取回。
## 仅内存缓存，不写盘——持久化仍只发生在睡觉 / 2:00 昏迷（策划案 2.2 语义不变）。
## 键 = 提供者节点名（如 "FarmOpening"）；同名重复快照覆盖为最新。
func capture_session() -> void:
	for provider in get_tree().get_nodes_in_group("save_providers"):
		if provider.has_method("get_save_data"):
			_pending_scenes[String(provider.name)] = provider.get_save_data()


func load_game(slot: int = DEFAULT_SLOT) -> bool:
	load_requested.emit(slot)
	var data := _read_slot(slot)
	if data.is_empty():
		push_warning("SaveSystem: 无可读存档 slot=%d" % slot)
		load_completed.emit(slot, false)
		return false
	if int(data.get("version", 0)) != SAVE_VERSION:
		push_warning("SaveSystem: 存档版本不匹配（v%s，需 v%d）" % [str(data.get("version")), SAVE_VERSION])
		load_completed.emit(slot, false)
		return false
	GameClock.apply_save_data(data.get("clock", {}))
	PlayerData.apply_save_data(data.get("player", {}))
	_pending_scenes = data.get("scenes", {})
	load_completed.emit(slot, true)
	print("[SaveSystem] 已读档 slot=%d %s" % [slot, GameClock.day_text()])
	return true


## 场景在 _ready 末尾调用，取走属于自己的存档数据；没有则返回 null。
func take_scene_data(key: String) -> Variant:
	if _pending_scenes.has(key):
		var d: Variant = _pending_scenes[key]
		_pending_scenes.erase(key)
		return d
	return null


func has_save(slot: int = DEFAULT_SLOT) -> bool:
	return FileAccess.file_exists(_slot_path(slot))


func delete_save(slot: int = DEFAULT_SLOT) -> void:
	if has_save(slot):
		DirAccess.remove_absolute(_slot_path(slot))


# ---------- 文件读写 ----------

func _slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [SAVE_DIR, slot]


func _write_slot(slot: int, data: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var f := FileAccess.open(_slot_path(slot), FileAccess.WRITE)
	if f == null:
		push_error("SaveSystem: 无法写入 %s（err=%d）" % [_slot_path(slot), FileAccess.get_open_error()])
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	print("[SaveSystem] 已保存 slot=%d %s" % [slot, GameClock.day_text()])
	return true


func _read_slot(slot: int) -> Dictionary:
	if not has_save(slot):
		return {}
	var f := FileAccess.open(_slot_path(slot), FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("SaveSystem: 存档损坏 slot=%d" % slot)
		return {}
	return parsed
