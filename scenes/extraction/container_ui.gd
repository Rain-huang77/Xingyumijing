extends CanvasLayer
## 搜刮箱 5×5 + 正式 UI：遮罩 → 放大镜转圈 → 物品短名 + 品质框。

signal closed

var _grid_host: Control
var _bp_host: Control
var _safe_host: Control
var _info: Label
var _hint: Label
var _eq: Label
var _lens: TextureRect
var _selected: int = -1
var _identifying: int = -1
var _ident_need: float = 0.0
var _ident_left: float = 0.0
var _ident_spins: int = 1
var _frame_i: int = 0
var _frame_acc: float = 0.0
var _cells: Array = []
var _mag: Array = []
var _sfx: AudioStreamPlayer


func _ready() -> void:
	layer = 12
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_mags()
	_build()
	if not RaidSession.inventory_changed.is_connected(_on_inv):
		RaidSession.inventory_changed.connect(_on_inv)


func _process(delta: float) -> void:
	if not visible:
		return
	if _identifying < 0:
		return
	_ident_left = maxf(0.0, _ident_left - delta)
	_frame_acc += delta
	var step: float = 1.0 / ExtractUi.FPS
	while _frame_acc >= step:
		_frame_acc -= step
		_frame_i = (_frame_i + 1) % ExtractUi.MAG_FRAMES
		_set_lens_frame()
	if _ident_left <= 0.0:
		_finish_identify()
	else:
		_update_info()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var k: InputEventKey = event
	if k.keycode == KEY_ESCAPE:
		close_ui()
		get_viewport().set_input_as_handled()
	elif k.keycode == KEY_Q:
		_try_to_backpack()
		get_viewport().set_input_as_handled()
	elif k.keycode == KEY_F:
		_try_to_safe()
		get_viewport().set_input_as_handled()


func open_ui() -> void:
	visible = true
	_selected = RaidSession.first_unidentified_index()
	if _selected < 0:
		_selected = RaidSession.first_occupied_index()
	_identifying = -1
	_lens.visible = false
	refresh()


func close_ui() -> void:
	if _identifying >= 0:
		return
	visible = false
	closed.emit()


func is_busy() -> bool:
	return _identifying >= 0


func refresh() -> void:
	_rebuild_grid()
	_rebuild_backpack()
	_rebuild_safe()
	_update_info()
	_update_equip()
	if _identifying >= 0:
		_place_lens()


func debug_identify_index(idx: int) -> void:
	if idx < 0:
		return
	_selected = idx
	_start_identify()


func debug_reveal_all() -> void:
	for i in range(RaidSession.container.size()):
		var slot: Variant = RaidSession.container[i]
		if slot != null and typeof(slot) == TYPE_DICTIONARY:
			var item: Dictionary = slot
			if not bool(item.get("identified", false)):
				RaidSession.reveal_item(item)
	_identifying = -1
	_lens.visible = false
	refresh()


func _load_mags() -> void:
	_mag.clear()
	for i in range(ExtractUi.MAG_FRAMES):
		_mag.append(ExtractUi.tex(ExtractUi.magnifier_path(i)))


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.03, 0.05, 0.74)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var root := CenterContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	col.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	root.add_child(col)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 22)
	h.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	h.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	col.add_child(h)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	left.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(left)
	var lt := Label.new()
	lt.text = "搜刮箱 · 5×5 · 点击未鉴定物"
	_style_title(lt)
	left.add_child(lt)
	_grid_host = _make_panel_host(ExtractUi.PANEL_5X5, ExtractUi.panel_px(5, 5, true))
	left.add_child(_grid_host)
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size = Vector2(352, 48)
	_style_body(_info)
	left.add_child(_info)

	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 8)
	mid.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	mid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(mid)
	var mt := Label.new()
	mt.text = "背包（局内）"
	_style_title(mt)
	mid.add_child(mt)
	_bp_host = _make_panel_host(ExtractUi.PANEL_4X6, ExtractUi.panel_px(4, 6, true))
	mid.add_child(_bp_host)

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	right.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	right.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(right)
	var rt := Label.new()
	rt.text = "保险箱 · 4 格（失败仅留箱内）"
	_style_title(rt)
	right.add_child(rt)
	_safe_host = _make_panel_host(ExtractUi.SAFE_OPEN, ExtractUi.panel_px(2, 2, true))
	right.add_child(_safe_host)
	var et := Label.new()
	et.text = "随身装备（撤离才带回）"
	_style_title(et)
	right.add_child(et)
	_eq = Label.new()
	_eq.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_body(_eq)
	right.add_child(_eq)

	# 提示条放在三栏下方，避免压到背包格；不再双发 toast
	_hint = Label.new()
	_hint.text = "Q 放入背包 · F 放入保险箱 · Esc 关闭（鉴定中不可关）"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.custom_minimum_size = Vector2(760, 32)
	_style_body(_hint)
	col.add_child(_hint)

	_lens = ExtractUi.nearest_rect(null, ExtractUi.slot_px())
	_lens.visible = false
	_lens.z_index = 20
	add_child(_lens)
	_sfx = AudioStreamPlayer.new()
	_sfx.name = "IdentifySfx"
	_sfx.bus = "Master"
	add_child(_sfx)


func _make_panel_host(tex_path: String, px: Vector2) -> Control:
	var host := Control.new()
	host.custom_minimum_size = px
	host.size = px
	host.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	host.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	host.clip_contents = true
	var bg: TextureRect = ExtractUi.nearest_rect(ExtractUi.tex(tex_path), px)
	bg.position = Vector2.ZERO
	bg.size = px
	host.add_child(bg)
	return host


func _clear_overlays(host: Control) -> void:
	for i in range(host.get_child_count() - 1, 0, -1):
		var n: Node = host.get_child(i)
		host.remove_child(n)
		n.free()


func _make_slot() -> Control:
	var c := Control.new()
	c.custom_minimum_size = ExtractUi.slot_px()
	c.size = ExtractUi.slot_px()
	c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	c.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	return c


func _make_grid(cols: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 0)
	g.add_theme_constant_override("v_separation", 0)
	g.position = ExtractUi.grid_origin()
	g.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	g.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return g


func _rebuild_grid() -> void:
	_clear_overlays(_grid_host)
	_cells.clear()
	var grid: GridContainer = _make_grid(RaidSession.CONTAINER_W)
	_grid_host.add_child(grid)
	for i in range(RaidSession.CONTAINER_SIZE):
		var cell: Control = _make_slot()
		_paint_container_cell(cell, i, RaidSession.container_item(i))
		var idx: int = i
		cell.gui_input.connect(func(event: InputEvent) -> void:
			_on_slot_input(event, idx, true)
		)
		grid.add_child(cell)
		_cells.append(cell)


func _rebuild_backpack() -> void:
	_clear_overlays(_bp_host)
	var grid: GridContainer = _make_grid(4)
	_bp_host.add_child(grid)
	for i in range(RaidSession.BACKPACK_SLOTS):
		var cell: Control = _make_slot()
		if i < RaidSession.backpack.size() and typeof(RaidSession.backpack[i]) == TYPE_DICTIONARY:
			_paint_known(cell, RaidSession.backpack[i])
		var idx: int = i
		cell.gui_input.connect(func(event: InputEvent) -> void:
			_on_slot_input(event, idx, false)
		)
		grid.add_child(cell)


func _rebuild_safe() -> void:
	_clear_overlays(_safe_host)
	var grid: GridContainer = _make_grid(2)
	_safe_host.add_child(grid)
	for i in range(RaidSession.SAFE_SLOTS):
		var cell: Control = _make_slot()
		if i < RaidSession.safe.size() and typeof(RaidSession.safe[i]) == TYPE_DICTIONARY:
			_paint_known(cell, RaidSession.safe[i])
		grid.add_child(cell)


func _on_slot_input(event: InputEvent, i: int, is_container: bool) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb: InputEventMouseButton = event
	if not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if is_container:
		_on_cell(i)
	else:
		_on_backpack(i)


func _paint_container_cell(b: Control, i: int, slot: Variant) -> void:
	if slot == null or typeof(slot) != TYPE_DICTIONARY:
		if i == _selected:
			_add_overlay(b, ExtractUi.SLOT_SELECT)
		return
	var item: Dictionary = slot
	var identified: bool = bool(item.get("identified", false))
	if i == _identifying or not identified:
		_add_overlay(b, ExtractUi.SLOT_MASK)
	else:
		_paint_known(b, item)
	if i == _selected:
		_add_overlay(b, ExtractUi.SLOT_SELECT)


func _paint_known(b: Control, item: Dictionary) -> void:
	var q: int = int(item.get("quality", 0))
	var nm: String = str(item.get("name", "?"))
	var iid: String = str(item.get("item_id", ""))
	var icon_tex: Texture2D = ExtractUi.tex(ExtractUi.item_icon_path(iid))
	if icon_tex != null:
		var icon: TextureRect = ExtractUi.nearest_rect(icon_tex, ExtractUi.slot_px())
		icon.position = Vector2.ZERO
		icon.size = ExtractUi.slot_px()
		b.add_child(icon)
	else:
		var name_lb := Label.new()
		name_lb.text = _short(nm)
		name_lb.position = Vector2(2, 8)
		name_lb.size = Vector2(60, 22)
		name_lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lb.add_theme_font_size_override("font_size", 12)
		name_lb.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90))
		name_lb.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.04, 0.95))
		name_lb.add_theme_constant_override("outline_size", 4)
		name_lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(name_lb)
	var bar: TextureRect = ExtractUi.nearest_rect(ExtractUi.tex(ExtractUi.quality_bar_path(q)), Vector2(32, 8))
	bar.position = Vector2(16, 40)
	b.add_child(bar)
	_add_overlay(b, ExtractUi.quality_frame_path(q))


func _add_overlay(b: Control, path: String) -> TextureRect:
	var tr: TextureRect = ExtractUi.nearest_rect(ExtractUi.tex(path), ExtractUi.slot_px())
	tr.position = Vector2.ZERO
	tr.size = ExtractUi.slot_px()
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(tr)
	return tr


func _short(nm: String) -> String:
	if nm.length() <= 2:
		return nm
	return nm.substr(0, 2)


func _on_cell(i: int) -> void:
	if _identifying >= 0:
		return
	_selected = i
	var slot: Variant = RaidSession.container_item(i)
	if slot != null and typeof(slot) == TYPE_DICTIONARY:
		var item: Dictionary = slot
		if not bool(item.get("identified", false)):
			_start_identify()
			return
	refresh()


func _on_backpack(i: int) -> void:
	if _identifying >= 0:
		return
	if RaidSession.try_move_backpack_to_safe(i):
		_flash_msg("已放入保险箱")
	else:
		_flash_msg("保险箱已满或该格为空")
	refresh()


func _start_identify() -> void:
	var slot: Variant = RaidSession.container_item(_selected)
	if slot == null or typeof(slot) != TYPE_DICTIONARY:
		return
	var item: Dictionary = slot
	if bool(item.get("identified", false)):
		return
	var q: int = int(item.get("quality", 0))
	_identifying = _selected
	_ident_need = RaidSession.identify_duration(q)
	_ident_left = _ident_need
	_ident_spins = RaidSession.identify_spins(q)
	_frame_i = 0
	_frame_acc = 0.0
	_set_lens_frame()
	_lens.visible = true
	_play_identify_sfx(q)
	_flash_msg("鉴定中… %s品质 %d 圈 · 11fps" % [RaidSession.quality_name(q), _ident_spins])
	refresh()


func _set_lens_frame() -> void:
	if _mag.is_empty():
		return
	var t: Variant = _mag[_frame_i]
	if t is Texture2D:
		_lens.texture = t


func _place_lens() -> void:
	if _identifying < 0 or _grid_host == null:
		return
	var col: int = _identifying % RaidSession.CONTAINER_W
	var row: int = int(_identifying / RaidSession.CONTAINER_W)
	_lens.global_position = _grid_host.global_position + ExtractUi.slot_origin(col, row)
	_lens.size = ExtractUi.slot_px()
	_lens.visible = true


func _finish_identify() -> void:
	var idx: int = _identifying
	_identifying = -1
	_lens.visible = false
	var slot: Variant = RaidSession.container_item(idx)
	if slot != null and typeof(slot) == TYPE_DICTIONARY:
		var item: Dictionary = slot
		RaidSession.reveal_item(item)
		_flash_msg("鉴定完成 · %s · %s" % [str(item.get("name", "?")), RaidSession.quality_name(int(item.get("quality", 0)))])
	refresh()
	_flash_cell(idx)


func _flash_cell(idx: int) -> void:
	if idx < 0 or idx >= _cells.size():
		return
	var cell: Variant = _cells[idx]
	if not (cell is CanvasItem):
		return
	var ci: CanvasItem = cell
	var tw: Tween = create_tween()
	tw.tween_property(ci, "modulate", Color(1.45, 1.35, 1.05), 0.09)
	tw.tween_property(ci, "modulate", Color.WHITE, 0.20)


func _try_to_backpack() -> void:
	if _identifying >= 0:
		return
	if RaidSession.try_move_container_to_backpack(_selected):
		_flash_msg("已放入背包")
		_selected = RaidSession.first_occupied_index()
	else:
		_flash_msg("需先鉴定，或背包已满 / 空格")
	refresh()


func _try_to_safe() -> void:
	if _identifying >= 0:
		return
	if RaidSession.try_move_container_to_safe(_selected):
		_flash_msg("已放入保险箱")
		_selected = RaidSession.first_occupied_index()
	else:
		_flash_msg("需先鉴定，或保险箱已满 / 空格")
	refresh()


func _update_info() -> void:
	var slot: Variant = RaidSession.container_item(_selected)
	if slot == null or typeof(slot) != TYPE_DICTIONARY:
		_info.text = "选中空格"
		return
	var item: Dictionary = slot
	if not bool(item.get("identified", false)):
		if _identifying == _selected:
			_info.text = "正在鉴定… 剩余 %.1f 秒（共 %d 圈）" % [_ident_left, _ident_spins]
		else:
			_info.text = "未鉴定（点击开始；白1/绿2/蓝3/紫4/金5/红6 圈）"
		return
	var q: int = int(item.get("quality", 0))
	_info.text = "%s · 品质 %s" % [str(item.get("name", "?")), RaidSession.quality_name(q)]


func _update_equip() -> void:
	var parts: PackedStringArray = PackedStringArray()
	for entry in RaidSession.equipment:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var item: Dictionary = entry
		parts.append("%s（%s）" % [str(item.get("name", "?")), RaidSession.quality_name(int(item.get("quality", 0)))])
	if parts.is_empty():
		_eq.text = "（无）"
	else:
		_eq.text = " · ".join(parts)



func _play_identify_sfx(q: int) -> void:
	if _sfx == null:
		return
	var stream: AudioStream = ExtractUi.audio(ExtractUi.identify_sfx_path(q))
	if stream == null:
		return
	_sfx.stream = stream
	_sfx.play()

func _flash_msg(msg: String) -> void:
	_hint.text = msg
	# 开箱 UI 内只改底提示，避免 EventBus toast 叠到背包格上


func _style_title(lb: Label) -> void:
	lb.add_theme_font_size_override("font_size", 18)
	lb.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90))
	lb.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.04, 0.92))
	lb.add_theme_constant_override("outline_size", 6)


func _style_body(lb: Label) -> void:
	lb.add_theme_font_size_override("font_size", 15)
	lb.add_theme_color_override("font_color", Color(0.94, 0.93, 0.88))
	lb.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.04, 0.92))
	lb.add_theme_constant_override("outline_size", 5)


func _on_inv() -> void:
	if visible:
		refresh()