extends Node
## 游戏时间（autoload: GameClock）— 清醒日 6:00~次日 2:00；28 天/季。

signal new_day(day: int, season: int)

const MINUTES_PER_SECOND := 1.5
const DAY_START := 360
const PASS_OUT := 1560
const SEASON_DAYS := 28
const SEASON_NAMES := ["春", "夏", "秋", "冬"]

var day := 1
var season := 0
var minute := float(DAY_START)
var paused := false


func _process(delta: float) -> void:
	if paused:
		return
	var scale := 1.0
	var tuning := get_node_or_null("/root/TestTuning")
	if tuning != null:
		scale = float(tuning.get_value("time_scale", 1.0))
	minute += MINUTES_PER_SECOND * delta * scale
	if minute >= PASS_OUT:
		go_to_next_day()


func set_debug_hour(value: float) -> void:
	minute = clampf(value * 60.0, float(DAY_START), float(PASS_OUT) - 0.01)


func get_debug_state() -> Dictionary:
	var tuning := get_node_or_null("/root/TestTuning")
	return {"day": day, "season": season, "minute": minute, "hour": hour(),
		"clock": clock_text(), "time_scale": tuning.get_value("time_scale", 1.0) if tuning != null else 1.0,
		"paused": paused}


func go_to_next_day() -> void:
	minute = float(DAY_START)
	day += 1
	if day > SEASON_DAYS:
		day = 1
		season = (season + 1) % 4
	new_day.emit(day, season)


func hour() -> float:
	return minute / 60.0


func clock_text() -> String:
	return "%02d:%02d" % [int(minute) / 60, int(minute) % 60]


func day_text() -> String:
	return "%s · 第 %d 日" % [SEASON_NAMES[season], day]


# ---------- 存档（SaveSystem 协议） ----------

func get_save_data() -> Dictionary:
	return {"day": day, "season": season, "minute": minute}


func apply_save_data(d: Dictionary) -> void:
	if d.is_empty():
		return
	day = int(d.get("day", day))
	season = int(d.get("season", season))
	minute = float(d.get("minute", minute))
