extends CanvasLayer
## 搜刮箱 5×5 + 正式 UI：遮罩 → 放大镜转圈 → 物品短名 + 品质框。

signal closed
const U := preload("res://scenes/ui/warm_ui.gd")
var _view: Control
var _transfer_bp: Button
var _transfer_safe: Button
var _close_btn: Button
var _bp_title: Label
var _safe_title: Label
var _clock: Label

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
	_clock.text = "撤离倒计时  " + RaidSession.format_remaining()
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
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	U.animate_open(_view)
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
	_bp_title.text = "背包 · %d / 20" % RaidSession.backpack.size()
	_safe_title.text = "保险箱 · %d / 4" % RaidSession.safe.size()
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
	U.dim(self)
	_view = U.canvas(self)
	U.panel(_view, Rect2(690, 24, 540, 94), true)
	_clock = U.label(_view, "", Rect2(710, 43, 500, 56), 31, true, true)
	_grid_host = _make_panel_host("", Vector2(542, 714))
	_grid_host.position = Vector2(86, 163)
	_view.add_child(_grid_host)
	U.label(_grid_host, "搜刮箱", Rect2(24, 22, 494, 54), 34, true, true)
	_bp_host = _make_panel_host("", Vector2(448, 714))
	_bp_host.position = Vector2(649, 163)
	_view.add_child(_bp_host)
	_bp_title = U.label(_bp_host, "背包", Rect2(24, 22, 400, 54), 31, true, true)
	_safe_host = _make_panel_host("", Vector2(714, 714))
	_safe_host.position = Vector2(1118, 163)
	_view.add_child(_safe_host)
	_safe_title = U.label(_safe_host, "保险箱", Rect2(24, 22, 666, 54), 31, true, true)
	U.label(_view, "失败保留", Rect2(1156, 465, 350, 44), 25, true)
	U.label(_view, "随身装备", Rect2(1480, 263, 310, 44), 26, true)
	_eq = U.label(_view, "", Rect2(1480, 320, 310, 150), 24, true)
	_eq.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info = U.label(_view, "", Rect2(1156, 545, 620, 165), 28, true)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	U.label(_view, "搜刮期间计时继续", Rect2(1156, 782, 620, 48), 25, true)
	_hint = U.label(_view, "", Rect2(160, 969, 1600, 56), 25, true, true)
	_transfer_bp = U.button(_view, "Q 放入背包", Rect2(360, 897, 360, 62), _try_to_backpack, true)
	_transfer_safe = U.button(_view, "F 放入保险箱", Rect2(760, 897, 400, 62), _try_to_safe, true)
	_close_btn = U.button(_view, "Esc 关闭", Rect2(1200, 897, 360, 62), close_ui, true)
	_lens = ExtractUi.nearest_rect(null, Vector2(86, 86))
	_lens.visible = false
	_lens.z_index = 20
	_view.add_child(_lens)
	_sfx = AudioStreamPlayer.new()
	add_child(_sfx)


func _make_panel_host(_path: String, px: Vector2) -> Control:
	var host := Control.new()
	host.size = px
	host.custom_minimum_size = px
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	U.panel(host, Rect2(Vector2.ZERO, px), true)
	return host


func _clear_overlays(host: Control) -> void:
	for child in host.get_children():
		if child is GridContainer:
			host.remove_child(child)
			child.free()


func _make_slot() -> Control:
	var cell := Panel.new()
	cell.size = Vector2(94, 94)
	cell.custom_minimum_size = Vector2(94, 94)
	cell.mouse_filter = Control.MOUSE_FILTER_STOP
	cell.add_theme_stylebox_override("panel", U.flat(Color("352f2a"), Color("786348")))
	return cell


func _make_grid(cols: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = cols
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	grid.position = Vector2(24, 112)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return grid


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


func _paint_known(cell: Control, item: Dictionary) -> void:
	var quality := int(item.get("quality", 0))
	cell.add_theme_stylebox_override("panel", U.flat(Color("352f2a"), RaidSession.quality_color(quality)))
	var id := str(item.get("item_id", ""))
	var image := U.icon(cell, id, Rect2(9, 7, 76, 76))
	if image.texture == null:
		U.label(cell, str(item.get("name", "物品")).left(3), Rect2(5, 20, 84, 45), 22, true, true)
	cell.tooltip_text = "%s · %s品质" % [item.get("name", "物品"), RaidSession.quality_name(quality)]


func _add_overlay(cell: Control, path: String) -> TextureRect:
	if path == ExtractUi.SLOT_MASK:
		U.label(cell, "?", Rect2(0, 0, 94, 94), 42, true, true)
	elif path == ExtractUi.SLOT_SELECT:
		var border := Panel.new()
		border.add_theme_stylebox_override("panel", U.flat(Color(0, 0, 0, 0), U.CYAN))
		border.size = Vector2(94, 94)
		border.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(border)
	return null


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
	_flash_msg("正在鉴定 · 完成后可转移物品")
	refresh()


func _set_lens_frame() -> void:
	if _mag.is_empty():
		return
	var t: Variant = _mag[_frame_i]
	if t is Texture2D:
		_lens.texture = t


func _place_lens() -> void:
	if _identifying < 0 or _identifying >= _cells.size(): return
	_lens.global_position = (_cells[_identifying] as Control).global_position + Vector2(4, 4) * _view.scale
	_lens.size = Vector2(86, 86)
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
	_transfer_bp.disabled = _identifying >= 0
	_transfer_safe.disabled = _identifying >= 0
	_close_btn.disabled = _identifying >= 0
	_close_btn.text = "鉴定完成后可关闭" if _identifying >= 0 else "Esc 关闭"
	var slot: Variant = RaidSession.container_item(_selected)
	if slot == null or typeof(slot) != TYPE_DICTIONARY:
		_info.text = "选中空格"
		return
	var item: Dictionary = slot
	if not bool(item.get("identified", false)):
		if _identifying == _selected:
			_info.text = "正在鉴定\n剩余 %.1f 秒" % _ident_left
		else:
			_info.text = "未鉴定物品 · 点击开始鉴定"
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