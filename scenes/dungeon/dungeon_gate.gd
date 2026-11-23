extends Node3D
## 秘境入口：出征面板显示当前装备价值 / 本图门槛；未达标可一次补交差价金币。
## 不改农场 P0，不改灰盒鉴定 / 保险箱 / 撤离 / F9 F10。

const U := preload("res://scenes/ui/warm_ui.gd")
var _cost_label: Label
var _stats_label: Label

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
		title.text = "星陨矿谷 · 出征"
	_build_panel()
	if not PlayerData.gold_changed.is_connected(_on_stats_changed):
		PlayerData.gold_changed.connect(_on_stats_changed)
	if not PlayerData.stamina_changed.is_connected(_on_stats_changed):
		PlayerData.stamina_changed.connect(_on_stats_changed)
	if not PlayerData.loadout_changed.is_connected(_on_loadout_changed):
		PlayerData.loadout_changed.connect(_on_loadout_changed)
	_refresh()
	_toast("星陨矿谷 · 先看装备价值 / 本图门槛")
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
	_value_label.text = "装备价值   %d G\n本图门槛   %d G\n还差          %d G" % [value, limit, need]
	_loadout_label.text = "已装备\n" + EntryThreshold.loadout_text(PlayerData.equipped)
	_stats_label.text = "当前体力  %d / %d    金币 %d G" % [PlayerData.stamina, PlayerData.STAMINA_MAX, PlayerData.gold]
	_cost_label.text = "本次消耗：%d G + %d 体力" % [need, RaidSession.STAMINA_COST]
	_pay_btn.text = "补交差价 %d G 并进入" % need if need > 0 else "进入秘境 · 消耗10体力"
	_pay_btn.disabled = PlayerData.gold < need or PlayerData.stamina < RaidSession.STAMINA_COST
	if PlayerData.stamina < RaidSession.STAMINA_COST:
		_status_label.text = "体力不足，还需 %d 点体力" % ceil(RaidSession.STAMINA_COST - PlayerData.stamina)
	elif PlayerData.gold < need:
		_status_label.text = "金币不足，还差 %d G" % (need - PlayerData.gold)
	else:
		_status_label.text = "已达入场条件" if need == 0 else "可补交本次差价进入，装备本身不会升级"
	_status_label.add_theme_color_override("font_color", Color("a15d50") if _pay_btn.disabled else Color("426a60"))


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
	var hud := get_node("HUD") as CanvasLayer
	toast_label.hide()
	$Title.hide()
	$Subtitle.hide()
	U.dim(hud)
	var view := U.canvas(hud)
	U.panel(view, Rect2(170, 90, 1580, 900))
	U.label(view, "出征准备", Rect2(245, 132, 1430, 76), 46, false, true)
	var image := U.icon(view, "", Rect2(245, 254, 550, 428))
	image.texture = load(U.ROOT + "gate_preview.png")
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	U.label(view, "星陨矿谷 · 第 1 层", Rect2(245, 713, 550, 58), 35, false, true)
	U.label(view, "局时 15:00\n入场消耗 10 体力", Rect2(245, 778, 550, 90), 27, false, true)
	_loadout_label = U.label(view, "", Rect2(920, 248, 700, 115), 27)
	_loadout_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_value_label = U.label(view, "", Rect2(920, 391, 700, 155), 32)
	_stats_label = U.label(view, "", Rect2(920, 572, 700, 48), 27)
	_hint_label = U.label(view, "失败仅保留保险箱物品", Rect2(920, 645, 700, 48), 26)
	_hint_label.add_theme_color_override("font_color", Color("a15d50"))
	_cost_label = U.label(view, "", Rect2(920, 707, 700, 48), 30)
	_status_label = U.label(view, "", Rect2(920, 772, 700, 85), 25)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pay_btn = U.button(view, "", Rect2(1160, 884, 490, 68), _on_pay_pressed, false, true)
	_cancel_btn = U.button(view, "返回农场", Rect2(245, 884, 300, 68), _on_cancel_pressed)
	_debug_section = U.label(view, "F2 卸下装备 · F3 默认装 · F4 达标装 · F6/F7 金币", Rect2(450, 1015, 1200, 44), 23, true, true)
	_debug_section.visible = _debug_visible
	_pay_btn.grab_focus()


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
