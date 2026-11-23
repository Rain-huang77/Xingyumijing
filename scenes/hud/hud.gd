extends CanvasLayer

signal inventory_requested
signal pause_requested
const U := preload("res://scenes/ui/warm_ui.gd")
const SLOT_COUNT := 6
var hotbar: Control
var tool_debug: Label
var toast_label: Label
var day_label: Label
var clock_label: Label
var gold_label: Label
var stamina_bar: ProgressBar
var stamina_value: Label
var _current_tool := 1
var _slots: Array[Button] = []
var _tw: Tween
var _prompt: Label

func _ready() -> void:
	for child in get_children(): child.free()
	var view := U.canvas(self)
	U.panel(view, Rect2(36, 34, 266, 114))
	day_label = U.label(view, "", Rect2(50, 47, 238, 44), 29, false, true)
	clock_label = U.label(view, "", Rect2(50, 89, 238, 40), 31, false, true)
	U.panel(view, Rect2(1470, 34, 248, 82))
	U.icon(view, "coin", Rect2(1488, 48, 54, 54))
	gold_label = U.label(view, "", Rect2(1550, 46, 150, 58), 29, false, true)
	var bag := U.button(view, "", Rect2(1732, 40, 70, 70), func(): inventory_requested.emit())
	bag.tooltip_text = "背包（B）"
	U.icon(bag, "bag", Rect2(8, 8, 54, 54))
	U.button(view, "Ⅱ", Rect2(1818, 40, 70, 70), func(): pause_requested.emit()).tooltip_text = "暂停（Esc）"
	U.panel(view, Rect2(36, 926, 338, 118))
	stamina_value = U.label(view, "", Rect2(58, 943, 294, 40), 26)
	stamina_bar = U.bar(view, Rect2(58, 994, 294, 24))
	hotbar = U.panel(view, Rect2(649, 920, 622, 124))
	for i in SLOT_COUNT:
		var slot := U.button(hotbar, "", Rect2(18 + i * 98, 13, 86, 86), Callable())
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if i < 3: U.icon(slot, ["hoe", "watercan", "seed"][i], Rect2(5, 5, 76, 76))
		U.label(hotbar, str(i + 1), Rect2(18 + i * 98, 97, 86, 22), 18, false, true)
		_slots.append(slot)
	tool_debug = U.label(view, "铁锄", Rect2(849, 871, 222, 42), 25, false, true)
	tool_debug.add_theme_stylebox_override("normal", U.flat(U.PAPER))
	toast_label = U.label(view, "", Rect2(460, 820, 1000, 52), 25, false, true)
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_label.modulate.a = 0
	_prompt = U.label(view, "", Rect2(720, 751, 480, 56), 26, false, true)
	_prompt.add_theme_stylebox_override("normal", U.flat(U.PAPER))
	_prompt.visible = false
	PlayerData.stamina_changed.connect(_update_stats)
	PlayerData.gold_changed.connect(_update_stats)
	EventBus.toast.connect(toast)
	_update_stats()
	set_tool_index(_current_tool)

func _update_stats(_value: Variant = null) -> void:
	gold_label.text = "%d G" % PlayerData.gold
	stamina_bar.max_value = PlayerData.STAMINA_MAX
	stamina_bar.value = PlayerData.stamina
	stamina_value.text = "体力    %d / %d" % [PlayerData.stamina, PlayerData.STAMINA_MAX]

func _process(_delta: float) -> void:
	day_label.text = GameClock.day_text()
	clock_label.text = GameClock.clock_text()
	var farm := get_parent()
	var player := farm.get_node_or_null("Player") as Node3D
	var cabin := farm.get_node_or_null("Cabin")
	_prompt.visible = false
	if player == null or cabin == null: return
	if bool(cabin.call("can_interact_bed", player.global_position)):
		_prompt.text = "F 休息至次日"
		_prompt.visible = true
	elif bool(cabin.call("can_interact_door", player.global_position)):
		_prompt.text = "F 关门" if cabin.get("is_open") else "F 开门"
		_prompt.visible = true
	var inventory := farm.get_node_or_null("InventoryPanel") as CanvasLayer
	if inventory != null and inventory.visible: _prompt.visible = false
	if (inventory == null or not inventory.visible) and farm.has_method("_near_realm_gate") and farm.call("_near_realm_gate"):
		_prompt.text = "F 秘境入口 · 出征准备"
		_prompt.visible = true

func set_tool(value: String) -> void:
	set_tool_index(2 if value in ["喷壶", "水壶"] else (3 if value == "种子" else 1))

func set_tool_index(index: int) -> void:
	_current_tool = clampi(index, 1, SLOT_COUNT)
	for i in _slots.size():
		_slots[i].add_theme_stylebox_override("normal", U.flat(U.PAPER, U.GREEN if i + 1 == _current_tool else U.GOLD))
	tool_debug.text = ["铁锄", "水壶", "种子", "空快捷槽", "空快捷槽", "空快捷槽"][_current_tool - 1]

func toast(value: String) -> void:
	toast_label.text = value
	toast_label.modulate.a = 1.0
	if _tw != null: _tw.kill()
	_tw = create_tween()
	_tw.tween_interval(3)
	_tw.tween_property(toast_label, "modulate:a", 0.0, 0.3)
