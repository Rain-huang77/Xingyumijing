extends Node3D
## 秘境入口：出征面板显示当前装备价值 / 本图门槛；未达标可一次补交差价金币。
## 不改农场 P0，不改灰盒鉴定 / 保险箱 / 撤离 / F9 F10。

const CANCEL_TOAST := "已取消，仍在入口"

@onready var toast_label: Label = $HUD/Toast

var _value_label: Label
var _loadout_label: Label
var _hint_label: Label
var _status_label: Label
var _pay_btn: Button
var _cancel_btn: Button
var _debug_section: Control
var _debug_visible: bool = false


func _ready() -> void:
	SceneRouter.current_id = "dungeon"
	GameState.set_region("dungeon")
	var title := get_node_or_null("Title") as Label3D
	if title != null:
		title.text = "入门秘境 · 出征"
	_build_panel()
	if not PlayerData.gold_changed.is_connected(_on_stats_changed):
		PlayerData.gold_changed.connect(_on_stats_changed)
	if not PlayerData.stamina_changed.is_connected(_on_stats_changed):
		PlayerData.stamina_changed.connect(_on_stats_changed)
	if not PlayerData.loadout_changed.is_connected(_on_loadout_changed):
		PlayerData.loadout_changed.connect(_on_loadout_changed)
	_refresh()
	_toast("出征入口 · 先看装备价值 / 本图门槛")
	_log_state("ready")


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var k := event as InputEventKey
	match k.keycode:
		KEY_F1:
			set_debug_controls_visible(not _debug_visible)
			get_viewport().set_input_as_handled()
		KEY_F:
			_on_enter_pressed()
		KEY_ESCAPE:
			_on_cancel_pressed()
		KEY_F2:
			PlayerData.clear_loadout()
			_toast("调试：已卸下全部装备")
		KEY_F3:
			PlayerData.reset_starter_loadout()
			_toast("调试：已恢复默认装（铁锄+布衣）")
		KEY_F4:
			PlayerData.set_debug_pass_loadout()
			_toast("调试：已装备测试重装（价值 150）")
		KEY_F6:
			PlayerData.set_gold(40)
			_toast("调试：金币设为 40（不够补差）")
		KEY_F7:
			PlayerData.set_gold(500)
			_toast("调试：金币恢复 500")


func _on_stats_changed(_value: Variant = null) -> void:
	_refresh()


func _on_loadout_changed() -> void:
	_clear_cancel_toast()
	_refresh()


func debug_controls_visible() -> bool:
	return _debug_section != null and _debug_section.visible


func set_debug_controls_visible(on: bool) -> void:
	_debug_visible = on
	if _debug_section != null:
		_debug_section.visible = on


func _on_enter_pressed() -> void:
	var need := EntryThreshold.shortfall(PlayerData.equipped)
	if need <= 0:
		_try_enter(false)
	else:
		_try_enter(true)


func _on_cancel_pressed() -> void:
	## Esc 取消并返回农场（原 R 回农场已删，取消即离场，避免面板成为死胡同）
	_log_state("cancel")
	print("[EntryThreshold] cancel return farm gold=%d" % PlayerData.gold)
	SceneRouter.goto("farm")


func _on_pay_pressed() -> void:
	_try_enter(true)


func try_confirm_pay() -> bool:
	return _try_enter(true)


func cancel_pay() -> void:
	_on_cancel_pressed()


func _try_enter(pay: bool) -> bool:
	if RaidSession.active:
		SceneRouter.goto("extraction")
		return true
	var need := EntryThreshold.shortfall(PlayerData.equipped)
	if need > 0 and not pay:
		_toast("未达门槛，差 %d。可一次补交差价，不能替代配装成长。" % need)
		_log_state("blocked_unpaid")
		return false
	if need > 0 and PlayerData.gold < need:
		_toast("金币不足，差 %d，持有 %d。不能进门，未扣残金。" % [need, PlayerData.gold])
		_log_state("blocked_gold")
		print("[EntryThreshold] blocked gold=%d need=%d" % [PlayerData.gold, need])
		return false
	if PlayerData.stamina < RaidSession.STAMINA_COST:
		_toast("体力不足（需要 %d）" % int(RaidSession.STAMINA_COST))
		EventBus.emit_toast("体力不足，无法进入秘境")
		_log_state("blocked_stamina")
		return false
	if need > 0:
		if not PlayerData.try_spend_gold(need):
			_toast("金币不足，差 %d，持有 %d。不能进门，未扣残金。" % [need, PlayerData.gold])
			_log_state("blocked_gold")
			return false
		print("[EntryThreshold] paid=%d gold=%d → extraction" % [need, PlayerData.gold])
	else:
		print("[EntryThreshold] pass value=%d threshold=%d → extraction" % [
			EntryThreshold.equipped_value(PlayerData.equipped),
			EntryThreshold.threshold(),
		])
	if not RaidSession.begin_run():
		if need > 0:
			PlayerData.add_gold(need)
			print("[EntryThreshold] refund=%d (begin_run failed)" % need)
		_toast("体力不足（需要 %d）" % int(RaidSession.STAMINA_COST))
		EventBus.emit_toast("体力不足，无法进入秘境")
		return false
	_log_state("entered")
	SceneRouter.goto("extraction")
	return true


func _refresh() -> void:
	var value := EntryThreshold.equipped_value(PlayerData.equipped)
	var limit := EntryThreshold.threshold()
	var need := EntryThreshold.shortfall(PlayerData.equipped)
	var sub := get_node_or_null("Subtitle") as Label3D
	if sub != null:
		if need > 0:
			sub.text = "装备价值 %d / 门槛 %d · 差 %d · F 补交或进入 · Esc 回农场" % [value, limit, need]
		else:
			sub.text = "装备价值 %d / 门槛 %d · 已达标 · F 进入（-10 体力）· Esc 回农场" % [value, limit]
	if _value_label != null:
		_value_label.text = "当前装备价值  %d  /  本图门槛  %d" % [value, limit]
	if _loadout_label != null:
		_loadout_label.text = "已装备：%s" % EntryThreshold.loadout_text(PlayerData.equipped)
	if _hint_label != null:
		if need > 0:
			_hint_label.text = "差价 %d。补交差价只用于本次过门，不能替代配装成长。\n进图将消耗 %d 体力。持有金币 %d。" % [
				need, int(RaidSession.STAMINA_COST), PlayerData.gold,
			]
		else:
			_hint_label.text = "已达标，无需补差。进图将消耗 %d 体力。持有金币 %d。" % [
				int(RaidSession.STAMINA_COST), PlayerData.gold,
			]
	if _pay_btn != null:
		if need <= 0:
			_pay_btn.text = "进入（-10 体力）"
			_pay_btn.disabled = false
		else:
			_pay_btn.text = "补交差价 %dG 并进入" % need
			_pay_btn.disabled = PlayerData.gold < need
	if _status_label != null:
		if need <= 0:
			_status_label.text = "已达标，可直接进门。"
			_status_label.modulate = Color(0.55, 0.9, 0.6)
		elif PlayerData.gold < need:
			_status_label.text = "金币不足：差 %d，持有 %d。补交不可用，不会扣残金。" % [need, PlayerData.gold]
			_status_label.modulate = Color(0.95, 0.45, 0.4)
		else:
			_status_label.text = "未达门槛。可一次补交差价 %dG，或取消留下。" % need
			_status_label.modulate = Color(0.95, 0.82, 0.45)


func _log_state(tag: String) -> void:
	print("[EntryThreshold] %s value=%d threshold=%d shortfall=%d gold=%d stamina=%.0f loadout=%s" % [
		tag,
		EntryThreshold.equipped_value(PlayerData.equipped),
		EntryThreshold.threshold(),
		EntryThreshold.shortfall(PlayerData.equipped),
		PlayerData.gold,
		PlayerData.stamina,
		EntryThreshold.loadout_text(PlayerData.equipped),
	])


func _clear_cancel_toast() -> void:
	if toast_label != null and str(toast_label.text) == CANCEL_TOAST:
		toast_label.text = ""
		toast_label.modulate.a = 1.0


func _toast(text: String) -> void:
	if toast_label == null:
		return
	toast_label.text = text
	toast_label.modulate.a = 1.0


func _build_panel() -> void:
	var hud := get_node_or_null("HUD") as CanvasLayer
	if hud == null:
		hud = CanvasLayer.new()
		hud.name = "HUD"
		add_child(hud)
	var panel := Panel.new()
	panel.name = "EntryPanel"
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -320.0
	panel.offset_top = -250.0
	panel.offset_right = 320.0
	panel.offset_bottom = 250.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.08, 0.12, 0.94)
	sb.border_color = Color(0.85, 0.68, 0.28, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 22
	sb.content_margin_top = 18
	sb.content_margin_right = 22
	sb.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", sb)
	hud.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.anchor_right = 1.0
	vbox.anchor_bottom = 1.0
	vbox.offset_left = 22.0
	vbox.offset_top = 16.0
	vbox.offset_right = -22.0
	vbox.offset_bottom = -16.0
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	vbox.add_child(_make_label("出征 · 入门秘境", 26, Color(0.98, 0.9, 0.62), true))
	_value_label = _make_label("当前装备价值  0  /  本图门槛  150", 22, Color(1, 1, 1), true)
	vbox.add_child(_value_label)
	_loadout_label = _make_label("已装备：", 16, Color(0.82, 0.86, 0.92), false)
	vbox.add_child(_loadout_label)
	_hint_label = _make_label("", 15, Color(0.78, 0.8, 0.86), false)
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_hint_label)
	_status_label = _make_label("", 15, Color(0.95, 0.82, 0.45), false)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_status_label)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	vbox.add_child(row)
	_pay_btn = _make_button("补交差价并进入", Color(0.22, 0.45, 0.28))
	_pay_btn.pressed.connect(_on_pay_pressed)
	row.add_child(_pay_btn)
	_cancel_btn = _make_button("取消留下", Color(0.28, 0.28, 0.34))
	_cancel_btn.pressed.connect(_on_cancel_pressed)
	row.add_child(_cancel_btn)

	_debug_section = VBoxContainer.new()
	_debug_section.name = "DebugSection"
	_debug_section.add_theme_constant_override("separation", 8)
	_debug_section.visible = _debug_visible
	vbox.add_child(_debug_section)
	_debug_section.add_child(_make_label("调试（验收用，不进正式规则）· F1 开关", 13, Color(0.62, 0.66, 0.72), false))
	var debug_row := HBoxContainer.new()
	debug_row.alignment = BoxContainer.ALIGNMENT_CENTER
	debug_row.add_theme_constant_override("separation", 8)
	_debug_section.add_child(debug_row)
	debug_row.add_child(_debug_btn("卸下装备 F2", func() -> void:
		PlayerData.clear_loadout()
		_toast("调试：已卸下全部装备")
	))
	debug_row.add_child(_debug_btn("默认装 F3", func() -> void:
		PlayerData.reset_starter_loadout()
		_toast("调试：已恢复默认装（铁锄+布衣）")
	))
	debug_row.add_child(_debug_btn("达标装 F4", func() -> void:
		PlayerData.set_debug_pass_loadout()
		_toast("调试：已装备测试重装（价值 150）")
	))
	var debug_row2 := HBoxContainer.new()
	debug_row2.alignment = BoxContainer.ALIGNMENT_CENTER
	debug_row2.add_theme_constant_override("separation", 8)
	_debug_section.add_child(debug_row2)
	debug_row2.add_child(_debug_btn("金币 40  F6", func() -> void:
		PlayerData.set_gold(40)
		_toast("调试：金币设为 40（不够补差）")
	))
	debug_row2.add_child(_debug_btn("金币 500  F7", func() -> void:
		PlayerData.set_gold(500)
		_toast("调试：金币恢复 500")
	))
	vbox.add_child(_make_label("F 补交或进入 · Esc 取消回农场", 13, Color(0.6, 0.64, 0.7), true))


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
	btn.custom_minimum_size = Vector2(220, 40)
	btn.add_theme_font_size_override("font_size", 16)
	var n := StyleBoxFlat.new()
	n.bg_color = bg
	n.set_corner_radius_all(6)
	n.content_margin_left = 12
	n.content_margin_right = 12
	var h := n.duplicate() as StyleBoxFlat
	h.bg_color = bg.lightened(0.12)
	var p := n.duplicate() as StyleBoxFlat
	p.bg_color = bg.darkened(0.35)
	var d := StyleBoxFlat.new()
	d.bg_color = Color(0.20, 0.20, 0.22, 0.95)
	d.set_corner_radius_all(6)
	d.content_margin_left = 12
	d.content_margin_right = 12
	d.border_color = Color(0.32, 0.32, 0.36, 0.9)
	d.set_border_width_all(1)
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", p)
	btn.add_theme_stylebox_override("disabled", d)
	btn.add_theme_color_override("font_disabled_color", Color(0.58, 0.58, 0.60))
	return btn


func _debug_btn(text: String, cb: Callable) -> Button:
	var btn := _make_button(text, Color(0.2, 0.24, 0.32))
	btn.custom_minimum_size = Vector2(140, 32)
	btn.add_theme_font_size_override("font_size", 13)
	btn.pressed.connect(cb)
	return btn
