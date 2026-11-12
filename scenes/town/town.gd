extends Node3D
## 城镇占位（HD-2D 空壳）+ 铁匠铺常驻回收。
## 完整六店不做；本档只挂回收。R 回农场。

@onready var toast_label: Label = $HUD/Toast

var recycle: CanvasLayer


func _ready() -> void:
	SceneRouter.current_id = "town"
	GameState.set_region("town")
	var title := get_node_or_null("Title") as Label3D
	if title != null:
		title.text = "城镇 · 铁匠铺"
		title.visible = false
	var sub := get_node_or_null("Subtitle") as Label3D
	if sub != null:
		sub.text = "战利品回收 · R 回农场"
		sub.visible = false
	recycle = load("res://scenes/town/blacksmith_recycle.gd").new() as CanvasLayer
	recycle.name = "BlacksmithRecycle"
	add_child(recycle)
	_toast("铁匠铺回收 · 出售战利品换金币 · R 回农场")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.keycode == KEY_R:
			SceneRouter.goto("farm")


func _toast(text: String) -> void:
	toast_label.text = text
	toast_label.modulate.a = 1.0
