extends CanvasLayer

signal closed
const U := preload("res://scenes/ui/warm_ui.gd")
const ITEM_NAMES := {"veg_seed": "叶菜种子", "vegetable": "叶菜", "iron_hoe": "铁锄", "cloth_shirt": "布衣", "rags": "破布", "rusty_nail": "锈钉", "wild_herb": "野药", "copper_ring": "铜戒", "void_shard": "虚空碎片", "sun_coin": "日轮古币", "blood_gem": "血色宝石"}
var gold_label: Label
var item_list: VBoxContainer
var close_btn: Button
var _view: Control
var _details: Label
var _preview: TextureRect
var _category := "全部"
var _selected := ""
var _tabs: Dictionary = {}
var _previous_player_mode := Node.PROCESS_MODE_INHERIT

func _ready() -> void:
	for child in get_children(): child.free()
	visible = false
	U.dim(self)
	_view = U.canvas(self)
	U.panel(_view, Rect2(246, 110, 1428, 870))
	U.label(_view, "背包", Rect2(300, 144, 1320, 70), 43, false, true)
	U.button(_view, "×", Rect2(1570, 145, 54, 54), close)
	for i in 5:
		var category: String = ["全部", "农具", "种子", "材料", "战利品"][i]
		_tabs[category] = U.button(_view, category, Rect2(310 + i * 174, 252, 156, 52), func(): _category = category; _refresh())
	var scroll := ScrollContainer.new()
	U.rect(scroll, Rect2(310, 345, 870, 505))
	_view.add_child(scroll)
	item_list = VBoxContainer.new()
	item_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_list.add_theme_constant_override("separation", 12)
	scroll.add_child(item_list)
	_preview = U.icon(_view, "seed", Rect2(1320, 365, 160, 160))
	_details = U.label(_view, "", Rect2(1240, 550, 340, 260), 28, false, true)
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gold_label = U.label(_view, "", Rect2(310, 881, 600, 45), 28)
	close_btn = U.button(_view, "Esc 关闭", Rect2(1330, 867, 270, 66), close)
	PlayerData.inventory_changed.connect(_refresh)
	PlayerData.gold_changed.connect(func(_v): _refresh())

func open() -> void:
	_refresh()
	visible = true
	var player := get_parent().get_node_or_null("Player")
	if player != null:
		_previous_player_mode = player.process_mode
		player.process_mode = Node.PROCESS_MODE_DISABLED
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	close_btn.grab_focus()
	U.animate_open(_view)

func close() -> void:
	visible = false
	var player := get_parent().get_node_or_null("Player")
	if player != null: player.process_mode = _previous_player_mode
	closed.emit()

func _item_category(id: String) -> String:
	if id == "veg_seed": return "种子"
	if id == "iron_hoe": return "农具"
	if id in ["vegetable", "rags", "rusty_nail", "wild_herb"]: return "材料"
	return "战利品"

func _refresh() -> void:
	if item_list == null: return
	gold_label.text = "金币  %d G" % PlayerData.gold
	for child in item_list.get_children():
		item_list.remove_child(child)
		child.queue_free()
	var shown: Array[String] = []
	for id: String in PlayerData.inventory:
		if int(PlayerData.inventory[id]) <= 0: continue
		if _category != "全部" and _item_category(id) != _category: continue
		shown.append(id)
	if not shown.has(_selected): _selected = shown[0] if not shown.is_empty() else ""
	for id in shown:
		var row := Button.new()
		row.custom_minimum_size = Vector2(810, 100)
		U.style_button(row)
		row.text = "%s ×%d" % [ITEM_NAMES.get(id, id), PlayerData.inventory[id]]
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if id == _selected: row.add_theme_stylebox_override("normal", U.flat(Color("d8e0c5"), U.GREEN))
		for state in ["normal", "hover", "pressed", "disabled"]:
			var style := row.get_theme_stylebox(state).duplicate() as StyleBox
			style.content_margin_left = 108
			row.add_theme_stylebox_override(state, style)
		item_list.add_child(row)
		var image := U.icon(row, id, Rect2(12, 12, 76, 76))
		if image.texture == null: U.label(row, "◇", Rect2(12, 12, 76, 76), 34, false, true)
		row.pressed.connect(func(): _selected = id; _refresh())
	if shown.is_empty(): U.label(item_list, "此分类暂无物品", Rect2(0, 0, 750, 80), 28)
	_preview.texture = U.texture(_selected)
	_details.text = "选择物品查看详情" if _selected.is_empty() else "%s\n\n%s" % [ITEM_NAMES.get(_selected, _selected), "可播种于耕地" if _selected == "veg_seed" else "持有数量：%d" % PlayerData.inventory[_selected]]
	for category in _tabs: U.style_button(_tabs[category], false, category == _category)

func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("open_inventory") or event.is_action_pressed("pause_menu")):
		get_viewport().set_input_as_handled()
		close()
