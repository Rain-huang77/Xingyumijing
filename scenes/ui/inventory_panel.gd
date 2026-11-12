extends CanvasLayer
## 背包面板（B 键开关）：显示 PlayerData 背包与金币。
## 关闭方式：B / ESC / 关闭按钮；close 信号通知场景恢复鼠标（FP 时重新捕获）。

signal closed

const ITEM_NAMES := {
	"veg_seed": "叶菜种子",
	"vegetable": "叶菜",
	"iron_hoe": "铁锄",
	"cloth_shirt": "布衣",
	"rags": "破布",
	"rusty_nail": "锈钉",
	"wild_herb": "野药",
	"copper_ring": "铜戒",
	"void_shard": "虚空碎片",
	"sun_coin": "日轮古币",
	"blood_gem": "血色宝石",
}

@onready var gold_label: Label = %GoldLabel
@onready var item_list: Label = %ItemList
@onready var close_btn: Button = %CloseButton


func _ready() -> void:
	visible = false
	close_btn.pressed.connect(close)
	PlayerData.inventory_changed.connect(_refresh)


func open() -> void:
	_refresh()
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	close_btn.grab_focus()


func close() -> void:
	visible = false
	closed.emit()


func _refresh() -> void:
	gold_label.text = "金币：%d G" % PlayerData.gold
	if PlayerData.inventory.is_empty():
		item_list.text = "（背包是空的）"
		return
	var lines: Array[String] = []
	for id: String in PlayerData.inventory:
		var n: int = int(PlayerData.inventory[id])
		lines.append("%s ×%d" % [ITEM_NAMES.get(id, id), n])
	item_list.text = "\n".join(lines)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("open_inventory") or event.is_action_pressed("pause_menu"):
		get_viewport().set_input_as_handled()
		close()
