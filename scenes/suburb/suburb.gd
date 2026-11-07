extends Node3D
## 郊区占位（HD-2D 空壳）

@onready var toast_label: Label = $HUD/Toast


func _ready() -> void:
	SceneRouter.current_id = "suburb"
	GameState.set_region("suburb")
	_toast("「郊区」占位 · R 回农场")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.keycode == KEY_R:
			SceneRouter.goto("farm")


func _toast(text: String) -> void:
	toast_label.text = text
	toast_label.modulate.a = 1.0
