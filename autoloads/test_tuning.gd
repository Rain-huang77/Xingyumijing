extends Node
## Runtime-only test tuning values. The panel edits these while the game runs;
## no gameplay save data is touched.

signal changed

const BUILTIN_DEFAULTS := {
	"time_scale": 1.0,
	"time_hour": 6.0,
	"walk_speed": 4.0,
	"run_speed": 6.0,
	"jump_height": 0.98,
	"gravity": 16.0,
	"ground_accel": 22.0,
	"ground_decel": 26.0,
	"air_accel": 7.0,
	"air_turn_rate": 8.0,
}
const CONFIG_PATH := "res://config/test_tuning_defaults.json"
const PROJECT_LIVE_PATH := "res://.godot/qa/test_tuning_live.json"

var defaults: Dictionary = BUILTIN_DEFAULTS.duplicate()
var values: Dictionary = BUILTIN_DEFAULTS.duplicate()
var enabled := true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_defaults()

func get_value(key: String, fallback: float = 0.0) -> float:
	return float(values.get(key, fallback))

func set_value(key: String, value: float) -> void:
	if not values.has(key):
		return
	values[key] = value
	changed.emit()

func reset() -> void:
	values = defaults.duplicate()
	changed.emit()

func snapshot() -> Dictionary:
	return values.duplicate()

func set_time_scale(value: float) -> void:
	set_value("time_scale", clampf(value, 0.05, 8.0))

func save_confirmed_defaults() -> bool:
	var file := FileAccess.open(CONFIG_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(values, "\t"))
	file.close()
	defaults = values.duplicate()
	return true

func live_path() -> String:
	return ProjectSettings.globalize_path(PROJECT_LIVE_PATH)

func _load_defaults() -> void:
	if not FileAccess.file_exists(CONFIG_PATH):
		return
	var file := FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		for key in BUILTIN_DEFAULTS:
			if parsed.has(key):
				defaults[key] = float(parsed[key])
		values = defaults.duplicate()

func _process(_delta: float) -> void:
	# This node stays alive while menus are open so the tuning overlay remains interactive.
	pass
