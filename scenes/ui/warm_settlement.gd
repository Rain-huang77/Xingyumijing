extends CanvasLayer

const U := preload("res://scenes/ui/warm_ui.gd")
var _view: Control
var _title: Label
var _content: Control
var _clock: Label
var _return: Button


func _ready() -> void:
	layer = 20
	visible = false
	U.dim(self)
	_view = U.canvas(self)
	U.panel(_view, Rect2(200, 108, 1520, 864))
	_title = U.label(_view, "", Rect2(280, 151, 1360, 80), 48, false, true)
	_content = Control.new()
	U.rect(_content, Rect2(280, 271, 1360, 510))
	_view.add_child(_content)
	_clock = U.label(_view, "", Rect2(280, 797, 1360, 64), 27, false, true)
	_return = U.button(_view, "返回农场", Rect2(720, 872, 480, 66), func(): SceneRouter.goto("farm"), false, true)


func _items(parent: Node, title: String, items: Array, box: Rect2, lost := false) -> void:
	U.label(parent, title, Rect2(box.position, Vector2(box.size.x, 48)), 30)
	var scroll := ScrollContainer.new()
	U.rect(scroll, Rect2(box.position + Vector2(0, 62), box.size - Vector2(0, 62)))
	parent.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	if items.is_empty():
		var empty := U.label(list, "（无）", Rect2(0, 0, box.size.x - 20, 50), 25)
		empty.custom_minimum_size.y = 50
	for item: Dictionary in items:
		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2(box.size.x - 25, 70)
		list.add_child(row)
		var image := U.icon(row, str(item.get("item_id", "")), Rect2(0, 0, 64, 64))
		image.custom_minimum_size = Vector2(64, 64)
		var label := U.label(row, str(item.get("name", "物品")) + (" · 丢失" if lost else ""), Rect2(0, 0, box.size.x - 110, 64), 25)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if lost: label.add_theme_color_override("font_color", Color("a45c53")); image.modulate = Color(0.6, 0.6, 0.6)


func show_result(kind: String) -> void:
	for child in _content.get_children(): child.free()
	_title.text = {"extract": "成功撤离", "death": "探索失败", "timeout": "撤离超时"}.get(kind, "结算")
	if kind == "extract":
		_items(_content, "带回的背包物品", RaidSession.backpack, Rect2(0, 0, 615, 292))
		_items(_content, "保险箱物品", RaidSession.safe, Rect2(745, 0, 615, 292))
		_items(_content, "保留的装备", RaidSession.equipment, Rect2(0, 320, 1360, 183))
		_clock.text = "现世时间从入场时刻继续 · 物品已带回，尚未出售"
	else:
		_items(_content, "已保留：保险箱物品", RaidSession.safe, Rect2(0, 0, 615, 500))
		var lost := RaidSession.backpack.duplicate()
		lost.append_array(RaidSession.equipment)
		_items(_content, "已丢失：背包与装备", lost, Rect2(745, 0, 615, 500), true)
		_clock.text = "现世已到次日 06:00" if kind == "death" else "现世日期与时刻保持入场快照"
	_clock.text += "  ·  " + GameClock.day_text() + " " + GameClock.clock_text()
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_return.grab_focus()
	U.animate_open(_view)
