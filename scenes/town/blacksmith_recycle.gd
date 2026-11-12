extends CanvasLayer
## 城镇铁匠铺 · 战利品回收（最小可用：列表 / 售价 / 出售 / 金币变化）。
## HD-2D 面板风格与出征门槛面板一致：深底、金边、Nearest 图标。

signal sold(result: Dictionary)

@onready var _host: Node = get_parent()

var _gold_label: Label
var _status_label: Label
var _list: VBoxContainer
var _debug_section: Control
var _debug_visible: bool = false
var _confirm_equipped_id: String = ""
var _last_result: Dictionary = {}


func _ready() -> void:
	layer = 10
	_build()
	if not PlayerData.gold_changed.is_connected(_on_gold_changed):
		PlayerData.gold_changed.connect(_on_gold_changed)
	if not PlayerData.inventory_changed.is_connected(_on_inv_changed):
		PlayerData.inventory_changed.connect(_on_inv_changed)
	if not PlayerData.loadout_changed.is_connected(_on_inv_changed):
		PlayerData.loadout_changed.connect(_on_inv_changed)
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var k := event as InputEventKey
	match k.keycode:
		KEY_F1:
			set_debug_visible(not _debug_visible)
			get_viewport().set_input_as_handled()
		KEY_F5:
			if _debug_visible:
				LootSell.debug_grant_extract_loot()
				_set_status("调试：已放入撤离战利品", Color(0.82, 0.86, 0.92))
				get_viewport().set_input_as_handled()
		KEY_F6:
			if _debug_visible:
				LootSell.debug_grant_safe_loot()
				_set_status("调试：已放入失败保险箱带回物", Color(0.82, 0.86, 0.92))
				get_viewport().set_input_as_handled()
		KEY_F7:
			if _debug_visible:
				PlayerData.set_gold(500)
				_set_status("调试：金币恢复 500", Color(0.82, 0.86, 0.92))
				get_viewport().set_input_as_handled()


func refresh() -> void:
	if _gold_label != null:
		_gold_label.text = "当前金币  %d" % PlayerData.gold
	_rebuild_list()


func last_result() -> Dictionary:
	return _last_result


func set_debug_visible(on: bool) -> void:
	_debug_visible = on
	if _debug_section != null:
		_debug_section.visible = on


func debug_visible() -> bool:
	return _debug_visible


## 冒烟用：出售列表里第一件未锁定的背包物（默认 1 件）。
func debug_sell_first_inventory(count: int = 1) -> Dictionary:
	for row in LootSell.list_rows():
		if str(row.get("source", "")) == "inventory" and not bool(row.get("locked", false)):
			return _do_sell(str(row.get("item_id", "")), "inventory", count)
	return {"ok": false, "reason": "没有可出售的背包战利品", "gained": 0, "gold": PlayerData.gold}


func debug_sell_inventory(item_id: String, count: int = 1) -> Dictionary:
	return _do_sell(item_id, "inventory", count)


func _on_gold_changed(_v: int = 0) -> void:
	if _gold_label != null:
		_gold_label.text = "当前金币  %d" % PlayerData.gold


func _on_inv_changed() -> void:
	_rebuild_list()


func _do_sell(item_id: String, source: String, count: int = 1) -> Dictionary:
	var result: Dictionary
	if source == "equipped":
		if LootSell.is_starter_protected(item_id):
			result = {"ok": false, "reason": "出征默认装不可误售", "gained": 0, "gold": PlayerData.gold}
		elif _confirm_equipped_id != item_id:
			_confirm_equipped_id = item_id
			_set_status("再点一次确认出售已装备的「%s」（会卸下）" % LootSell.display_name(item_id), Color(0.95, 0.82, 0.45))
			_rebuild_list()
			return {"ok": false, "reason": "need_confirm", "gained": 0, "gold": PlayerData.gold}
		else:
			_confirm_equipped_id = ""
			result = LootSell.sell_equipped(item_id)
	else:
		_confirm_equipped_id = ""
		result = LootSell.sell_inventory(item_id, count)
	_last_result = result
	if bool(result.get("ok", false)):
		var gained: int = int(result.get("gained", 0))
		var gold_now: int = int(result.get("gold", PlayerData.gold))
		var gold_was: int = gold_now - gained
		_set_status("出售%s ×%d，+%dG · 金币 %d → %d" % [
			str(result.get("name", item_id)),
			int(result.get("count", 1)),
			gained,
			gold_was,
			gold_now,
		], Color(0.55, 0.9, 0.6))
		sold.emit(result)
	else:
		_set_status(str(result.get("reason", "无法出售")), Color(0.95, 0.45, 0.4))
	refresh()
	return result


func _set_status(text: String, color: Color) -> void:
	if _status_label == null:
		return
	_status_label.text = text
	_status_label.modulate = color


func _build() -> void:
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var panel := Panel.new()
	panel.name = "RecyclePanel"
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -360.0
	panel.offset_top = -280.0
	panel.offset_right = 360.0
	panel.offset_bottom = 280.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.08, 0.12, 1.0)
	sb.border_color = Color(0.85, 0.68, 0.28, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 22
	sb.content_margin_top = 18
	sb.content_margin_right = 22
	sb.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", sb)
	root.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 22.0
	vbox.offset_top = 16.0
	vbox.offset_right = -22.0
	vbox.offset_bottom = -16.0
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	vbox.add_child(_make_label("铁匠铺 · 战利品回收", 26, Color(0.98, 0.9, 0.62), true))
	_gold_label = _make_label("当前金币  0", 22, Color(1, 1, 1), true)
	_gold_label.name = "GoldLabel"
	vbox.add_child(_gold_label)
	vbox.add_child(_make_label("只回收秘境带回的战利品。出征默认装（铁锄 / 布衣）已装备时不可出售。", 14, Color(0.78, 0.8, 0.86), false))

	var scroll := ScrollContainer.new()
	scroll.name = "ItemScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 260)
	vbox.add_child(scroll)
	_list = VBoxContainer.new()
	_list.name = "ItemList"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_list)

	_status_label = _make_label("选择一件出售，金币会立刻到账。", 15, Color(0.95, 0.82, 0.45), false)
	_status_label.name = "StatusLabel"
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_status_label)

	_debug_section = VBoxContainer.new()
	_debug_section.name = "DebugSection"
	_debug_section.add_theme_constant_override("separation", 8)
	_debug_section.visible = _debug_visible
	vbox.add_child(_debug_section)
	_debug_section.add_child(_make_label("调试（验收用）· F1 开关", 13, Color(0.62, 0.66, 0.72), false))
	var debug_row := HBoxContainer.new()
	debug_row.alignment = BoxContainer.ALIGNMENT_CENTER
	debug_row.add_theme_constant_override("separation", 8)
	_debug_section.add_child(debug_row)
	debug_row.add_child(_debug_btn("撤离战利品 F5", func() -> void:
		LootSell.debug_grant_extract_loot()
		_set_status("调试：已放入撤离战利品", Color(0.82, 0.86, 0.92))
	))
	debug_row.add_child(_debug_btn("保险箱带回 F6", func() -> void:
		LootSell.debug_grant_safe_loot()
		_set_status("调试：已放入失败保险箱带回物", Color(0.82, 0.86, 0.92))
	))
	debug_row.add_child(_debug_btn("金币 500  F7", func() -> void:
		PlayerData.set_gold(500)
		_set_status("调试：金币恢复 500", Color(0.82, 0.86, 0.92))
	))

	vbox.add_child(_make_label("R 回农场 · 路尽进镇 / 农场按 T 可到此处", 13, Color(0.6, 0.64, 0.7), true))


func _rebuild_list() -> void:
	if _list == null:
		return
	for child in _list.get_children():
		child.queue_free()
	var rows: Array = LootSell.list_rows()
	if rows.is_empty():
		var empty := _make_label("没有可回收的战利品。成功撤离的背包物，或失败仅保留的保险箱物品，都可在此出售。", 15, Color(0.7, 0.74, 0.8), false)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_list.add_child(empty)
		return
	for row in rows:
		_list.add_child(_make_row(row))


func _make_row(row: Dictionary) -> Control:
	var item_id := str(row.get("item_id", ""))
	var source := str(row.get("source", "inventory"))
	var locked: bool = bool(row.get("locked", false))
	var bar := PanelContainer.new()
	var row_sb := StyleBoxFlat.new()
	row_sb.bg_color = Color(0.12, 0.13, 0.18, 0.9)
	row_sb.set_corner_radius_all(4)
	row_sb.content_margin_left = 8
	row_sb.content_margin_right = 8
	row_sb.content_margin_top = 4
	row_sb.content_margin_bottom = 4
	if locked:
		row_sb.border_color = Color(0.45, 0.4, 0.3, 0.7)
		row_sb.set_border_width_all(1)
	bar.add_theme_stylebox_override("panel", row_sb)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(h)

	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(32, 32)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var tex: Texture2D = ExtractUi.tex(ExtractUi.item_icon_path(item_id))
	if tex != null:
		icon.texture = tex
	h.add_child(icon)

	var q: int = int(row.get("quality", 0))
	var meta := VBoxContainer.new()
	meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta.add_theme_constant_override("separation", 0)
	var name_l := _make_label("%s  ·  %s" % [str(row.get("name", item_id)), LootSell.quality_name(q)], 16, LootSell.quality_color(q), false)
	meta.add_child(name_l)
	var note := str(row.get("note", ""))
	var sub_txt := "×%d    单价 %dG" % [int(row.get("count", 1)), int(row.get("price", 0))]
	if source == "equipped":
		sub_txt = "已装备    售价 %dG" % int(row.get("price", 0))
	if note != "":
		sub_txt += "    " + note
	var sub := _make_label(sub_txt, 13, Color(0.75, 0.78, 0.84), false)
	meta.add_child(sub)
	h.add_child(meta)

	if locked:
		var lock_btn := _make_button("不可出售", Color(0.22, 0.22, 0.24))
		lock_btn.disabled = true
		lock_btn.custom_minimum_size = Vector2(108, 32)
		h.add_child(lock_btn)
	else:
		var sell_one := _make_button("出售", Color(0.22, 0.45, 0.28))
		sell_one.custom_minimum_size = Vector2(88, 32)
		if source == "equipped" and _confirm_equipped_id == item_id:
			sell_one.text = "确认出售"
			sell_one.custom_minimum_size = Vector2(108, 32)
		var captured_id := item_id
		var captured_src := source
		sell_one.pressed.connect(func() -> void:
			_do_sell(captured_id, captured_src, 1)
		)
		h.add_child(sell_one)
		if source == "inventory" and int(row.get("count", 1)) > 1:
			var sell_all := _make_button("全部", Color(0.28, 0.36, 0.28))
			sell_all.custom_minimum_size = Vector2(72, 32)
			sell_all.pressed.connect(func() -> void:
				_do_sell(captured_id, captured_src, 0)
			)
			h.add_child(sell_all)
	return bar


func _make_label(text: String, size: int, color: Color, center: bool) -> Label:
	var lab := Label.new()
	lab.text = text
	lab.add_theme_font_size_override("font_size", size)
	lab.add_theme_color_override("font_color", color)
	lab.autowrap_mode = TextServer.AUTOWRAP_OFF
	if center:
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return lab


func _make_button(text: String, bg: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(88, 32)
	btn.add_theme_font_size_override("font_size", 15)
	var n := StyleBoxFlat.new()
	n.bg_color = bg
	n.set_corner_radius_all(6)
	n.content_margin_left = 10
	n.content_margin_right = 10
	var h := n.duplicate() as StyleBoxFlat
	h.bg_color = bg.lightened(0.12)
	var p := n.duplicate() as StyleBoxFlat
	p.bg_color = bg.darkened(0.35)
	var d := StyleBoxFlat.new()
	d.bg_color = Color(0.20, 0.20, 0.22, 0.95)
	d.set_corner_radius_all(6)
	d.content_margin_left = 10
	d.content_margin_right = 10
	d.border_color = Color(0.32, 0.32, 0.36, 0.9)
	d.set_border_width_all(1)
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", p)
	btn.add_theme_stylebox_override("disabled", d)
	btn.add_theme_color_override("font_disabled_color", Color(0.58, 0.58, 0.60))
	btn.add_theme_color_override("font_color", Color(0.95, 0.95, 0.95))
	return btn


func _debug_btn(text: String, cb: Callable) -> Button:
	var btn := _make_button(text, Color(0.2, 0.24, 0.32))
	btn.custom_minimum_size = Vector2(140, 32)
	btn.add_theme_font_size_override("font_size", 13)
	btn.pressed.connect(cb)
	return btn
