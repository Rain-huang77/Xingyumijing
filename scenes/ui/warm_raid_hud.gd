extends CanvasLayer

const U := preload("res://scenes/ui/warm_ui.gd")
var timer_label: Label
var zone_label: Label
var hint_label: Label
var toast_label: Label
var _life: Label
var _energy: Label
var _life_bar: ProgressBar
var _energy_bar: ProgressBar
var _time_bar: ProgressBar
var _counts: Label


func _ready() -> void:
	layer = 10
	var view := U.canvas(self)
	U.panel(view, Rect2(733, 26, 454, 166), true)
	U.label(view, "撤离倒计时", Rect2(753, 42, 414, 38), 25, true, true)
	timer_label = U.label(view, "", Rect2(753, 78, 414, 61), 46, true, true)
	_time_bar = U.bar(view, Rect2(772, 142, 376, 9), U.CYAN)
	U.label(view, "现世时间暂停", Rect2(753, 155, 414, 28), 20, true, true)
	U.panel(view, Rect2(1484, 34, 400, 76), true)
	zone_label = U.label(view, "", Rect2(1505, 48, 358, 48), 27, true, true)
	U.panel(view, Rect2(36, 871, 344, 174), true)
	_life = U.label(view, "", Rect2(60, 888, 296, 36), 25, true)
	_life_bar = U.bar(view, Rect2(60, 932, 296, 18), Color("bc766d"))
	_energy = U.label(view, "", Rect2(60, 967, 296, 36), 25, true)
	_energy_bar = U.bar(view, Rect2(60, 1010, 296, 18))
	U.panel(view, Rect2(1504, 910, 380, 135), true)
	U.icon(view, "bag", Rect2(1525, 935, 66, 66))
	_counts = U.label(view, "", Rect2(1608, 927, 250, 99), 24, true)
	U.panel(view, Rect2(675, 958, 570, 86), true)
	for i in 6:
		U.panel(view, Rect2(695 + i * 89, 972, 74, 57), true)
		U.label(view, str(i + 1), Rect2(695 + i * 89, 1007, 74, 22), 16, true, true)
	U.label(view, "J 挥击", Rect2(695, 972, 74, 35), 18, true, true)
	hint_label = U.label(view, "", Rect2(590, 861, 740, 58), 27, true, true)
	hint_label.add_theme_stylebox_override("normal", U.flat(U.BLUE))
	toast_label = U.label(view, "", Rect2(540, 794, 840, 50), 24, true, true)
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _process(_delta: float) -> void:
	timer_label.text = RaidSession.format_remaining()
	_time_bar.value = RaidSession.remaining / RaidSession.RAID_SECONDS * 100
	_life.text = "生命  %d / %d" % [RaidSession.hp, RaidSession.HP_MAX]
	_energy.text = "体力  %d / %d" % [PlayerData.stamina, PlayerData.STAMINA_MAX]
	_life_bar.value = RaidSession.hp / RaidSession.HP_MAX * 100
	_energy_bar.value = PlayerData.stamina / PlayerData.STAMINA_MAX * 100
	_counts.text = "背包 %d / 20\n保险箱 %d / 4\n失败保留" % [RaidSession.backpack.size(), RaidSession.safe.size()]
	timer_label.add_theme_color_override("font_color", Color("d87368") if RaidSession.remaining < 60 else (Color("e6ab52") if RaidSession.remaining < 180 else U.PAPER))
