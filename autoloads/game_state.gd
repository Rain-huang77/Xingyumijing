extends Node
## 全局轻量状态（autoload: GameState）

signal region_changed(region_id: String)
signal dungeon_run_changed(active: bool)

var current_region := "boot"
var in_dungeon_run := false
var dungeon_season_snapshot := -1


func set_region(region_id: String) -> void:
	if current_region == region_id:
		return
	current_region = region_id
	region_changed.emit(region_id)


func begin_dungeon_run() -> void:
	in_dungeon_run = true
	dungeon_season_snapshot = GameClock.season
	dungeon_run_changed.emit(true)


func end_dungeon_run() -> void:
	in_dungeon_run = false
	dungeon_season_snapshot = -1
	dungeon_run_changed.emit(false)
