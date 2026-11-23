from pathlib import Path
import re
root=Path(__file__).resolve().parents[1]
p=root/'scenes/dungeon/dungeon_gate.gd';s=p.read_text(encoding='utf-8-sig')
s=s.replace('const CANCEL_TOAST', 'const U := preload("res://scenes/ui/warm_ui.gd")\nvar _cost_label: Label\nvar _stats_label: Label\n\nconst CANCEL_TOAST',1)
def rep(name,body):
    global s
    s,n=re.subn(r'^func '+name+r'\([^\n]*\)[^\n]*:\n.*?(?=^func |\Z)',lambda m:body.strip()+'\n\n\n',s,flags=re.S|re.M)
    assert n==1
rep('_build_panel','''func _build_panel() -> void:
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
	U.label(view, "入门秘境", Rect2(245, 713, 550, 58), 35, false, true)
	U.label(view, "局时 15:00\\n入场消耗 10 体力", Rect2(245, 778, 550, 90), 27, false, true)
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
	_pay_btn.grab_focus()''')
rep('_refresh','''func _refresh() -> void:
	var value := EntryThreshold.equipped_value(PlayerData.equipped)
	var limit := EntryThreshold.threshold()
	var need := EntryThreshold.shortfall(PlayerData.equipped)
	_value_label.text = "装备价值   %d G\\n本图门槛   %d G\\n还差          %d G" % [value, limit, need]
	_loadout_label.text = "已装备\\n" + EntryThreshold.loadout_text(PlayerData.equipped)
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
	_status_label.add_theme_color_override("font_color", Color("a15d50") if _pay_btn.disabled else Color("426a60"))''')
p.write_text(s,encoding='utf-8')
print('WARM_GATE_READY')
