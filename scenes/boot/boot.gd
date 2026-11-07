extends Control
## 标题入口：开始 → 农场；继续 stub。

@onready var continue_btn: Button = %ContinueButton
@onready var hint: Label = %HintLabel


func _ready() -> void:
	print("[boot] 标题就绪（有存档=%s）" % str(SaveSystem.has_save()))
	SceneRouter.current_id = "boot"
	GameState.set_region("boot")
	var has := SaveSystem.has_save()
	continue_btn.disabled = not has
	hint.text = "开始后：WASD 移动 · 1锄 2壶 3种 · E 交互 · T 进镇 · I 进秘境入口"


func _on_start_pressed() -> void:
	print("[boot] 点击了开始游戏 → farm")
	SceneRouter.goto("farm")


func _on_continue_pressed() -> void:
	if SaveSystem.load_game():
		SceneRouter.goto("farm")
	else:
		hint.text = "存档尚未实现"
