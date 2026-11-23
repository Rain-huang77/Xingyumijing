"""Replace presentation functions while retaining existing game rules and handlers."""
from pathlib import Path
import re
ROOT=Path(__file__).resolve().parents[1]
def replace_function(text,name,body):
    pattern=r'^func '+re.escape(name)+r'\([^\n]*\)[^\n]*:\n.*?(?=^func |\Z)'
    result,n=re.subn(pattern,lambda m:body.strip()+'\n\n\n',text,flags=re.M|re.S)
    assert n==1,(name,n)
    return result

p=ROOT/'scenes/extraction/entry_map.gd';s=p.read_text(encoding='utf-8-sig')
s=s.replace('var settle_return_btn: TextureButton','var settle_return_btn: Button')
s=s.replace('var hp_fill: ColorRect','var hp_fill: ColorRect\nvar _warm_hud: CanvasLayer')
s=replace_function(s,'_build_hud','''func _build_hud() -> void:
	_warm_hud = CanvasLayer.new()
	_warm_hud.set_script(load("res://scenes/ui/warm_raid_hud.gd"))
	add_child(_warm_hud)
	timer_label = _warm_hud.get("timer_label")
	zone_label = _warm_hud.get("zone_label")
	hint_label = _warm_hud.get("hint_label")
	toast_label = _warm_hud.get("toast_label")''')
s=replace_function(s,'_build_settle','''func _build_settle() -> void:
	settle_layer = CanvasLayer.new()
	settle_layer.name = "SettleLayer"
	settle_layer.set_script(load("res://scenes/ui/warm_settlement.gd"))
	add_child(settle_layer)''')
s=replace_function(s,'_on_time','''func _on_time(_remaining: float) -> void:
	if timer_label != null: timer_label.text = RaidSession.format_remaining()''')
s=replace_function(s,'_on_hp','''func _on_hp(_value: float) -> void:
	pass''')
s=replace_function(s,'_show_settle','''func _show_settle(kind: String) -> void:
	_settled = true
	if _warm_hud != null: _warm_hud.hide()
	if player != null: player.process_mode = Node.PROCESS_MODE_DISABLED
	if container_ui != null: container_ui.hide()
	settle_layer.call("show_result", kind)''')
s=s.replace('zone_label.text = "入门图 · %s"','zone_label.text = "入门秘境 · %s"')
s=s.replace('hint_label.text = "F 撤离（常开）· 成功将带回背包+装备+保险箱"','hint_label.text = "F 撤离 · 当前可用"')
s=s.replace('hint_label.text = "F 打开搜刮箱（先遮罩，鉴定后显现）"','hint_label.text = "F 打开搜刮箱"')
s=s.replace('hint_label.text = "WASD 移动 · 左 Shift 跑步 · 空格跳跃 · J 挥击 · F 交互 · 右 Shift 切视角 · ESC 暂停"','hint_label.visible = false')
p.write_text(s,encoding='utf-8')

p=ROOT/'scenes/extraction/container_ui.gd';s=p.read_text(encoding='utf-8-sig')
s=s.replace('signal closed','signal closed\nconst U := preload("res://scenes/ui/warm_ui.gd")\nvar _view: Control\nvar _transfer_bp: Button\nvar _transfer_safe: Button\nvar _close_btn: Button\nvar _bp_title: Label\nvar _safe_title: Label\nvar _clock: Label')
s=replace_function(s,'_build','''func _build() -> void:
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
	add_child(_sfx)''')
s=replace_function(s,'_make_panel_host','''func _make_panel_host(_path: String, px: Vector2) -> Control:
	var host := Control.new()
	host.size = px
	host.custom_minimum_size = px
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	U.panel(host, Rect2(Vector2.ZERO, px), true)
	return host''')
# Only clear the generated grid; preserve the panel's caption and background.
s=replace_function(s,'_clear_overlays','''func _clear_overlays(host: Control) -> void:
	for child in host.get_children():
		if child is GridContainer:
			host.remove_child(child)
			child.free()''')
s=replace_function(s,'_make_slot','''func _make_slot() -> Control:
	var cell := Panel.new()
	cell.size = Vector2(94, 94)
	cell.custom_minimum_size = Vector2(94, 94)
	cell.mouse_filter = Control.MOUSE_FILTER_STOP
	cell.add_theme_stylebox_override("panel", U.flat(Color("352f2a"), Color("786348")))
	return cell''')
s=replace_function(s,'_make_grid','''func _make_grid(cols: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = cols
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	grid.position = Vector2(24, 112)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return grid''')
s=replace_function(s,'_paint_known','''func _paint_known(cell: Control, item: Dictionary) -> void:
	var quality := int(item.get("quality", 0))
	cell.add_theme_stylebox_override("panel", U.flat(Color("352f2a"), RaidSession.quality_color(quality)))
	var id := str(item.get("item_id", ""))
	var image := U.icon(cell, id, Rect2(9, 7, 76, 76))
	if image.texture == null:
		U.label(cell, str(item.get("name", "物品")).left(3), Rect2(5, 20, 84, 45), 22, true, true)
	cell.tooltip_text = "%s · %s品质" % [item.get("name", "物品"), RaidSession.quality_name(quality)]''')
s=replace_function(s,'_add_overlay','''func _add_overlay(cell: Control, path: String) -> TextureRect:
	if path == ExtractUi.SLOT_MASK:
		U.label(cell, "?", Rect2(0, 0, 94, 94), 42, true, true)
	elif path == ExtractUi.SLOT_SELECT:
		var border := Panel.new()
		border.add_theme_stylebox_override("panel", U.flat(Color(0, 0, 0, 0), U.CYAN))
		border.size = Vector2(94, 94)
		border.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(border)
	return null''')
s=replace_function(s,'_place_lens','''func _place_lens() -> void:
	if _identifying < 0 or _identifying >= _cells.size(): return
	_lens.global_position = (_cells[_identifying] as Control).global_position + Vector2(4, 4) * _view.scale
	_lens.size = Vector2(86, 86)
	_lens.visible = true''')
s=s.replace('''	if not visible:
		return
	if _identifying < 0:''','''	if not visible:
		return
	_clock.text = "撤离倒计时  " + RaidSession.format_remaining()
	if _identifying < 0:''',1)
s=s.replace('\tvisible = true\n\t_selected', '\tvisible = true\n\tInput.mouse_mode = Input.MOUSE_MODE_VISIBLE\n\tU.animate_open(_view)\n\t_selected',1)
s=s.replace('\t_rebuild_grid()','\t_bp_title.text = "背包 · %d / 20" % RaidSession.backpack.size()\n\t_safe_title.text = "保险箱 · %d / 4" % RaidSession.safe.size()\n\t_rebuild_grid()',1)
s=s.replace('_flash_msg("鉴定中… %s品质 %d 圈 · 11fps" % [RaidSession.quality_name(q), _ident_spins])','_flash_msg("正在鉴定 · 完成后可转移物品")')
s=s.replace('"未鉴定（点击开始；白1/绿2/蓝3/紫4/金5/红6 圈）"','"未鉴定物品 · 点击开始鉴定"')
s=s.replace('"正在鉴定… 剩余 %.1f 秒（共 %d 圈）" % [_ident_left, _ident_spins]','"正在鉴定\\n剩余 %.1f 秒" % _ident_left')
s=s.replace('func _update_info() -> void:\n','''func _update_info() -> void:
	_transfer_bp.disabled = _identifying >= 0
	_transfer_safe.disabled = _identifying >= 0
	_close_btn.disabled = _identifying >= 0
	_close_btn.text = "鉴定完成后可关闭" if _identifying >= 0 else "Esc 关闭"
''')
p.write_text(s,encoding='utf-8')
print('WARM_UI_RULE_HANDLERS_PRESERVED')
