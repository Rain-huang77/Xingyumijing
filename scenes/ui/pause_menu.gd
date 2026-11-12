extends CanvasLayer
## 暂停菜单（ESC）：暂停世界（时间/计时器一并冻结）、释放鼠标；
## 继续游戏（ESC 或按钮）/ 返回标题 / 退出游戏。
## process_mode = WHEN_PAUSED：世界暂停时菜单仍可处理输入。

signal resumed
signal title_requested

@onready var resume_btn: Button = %ResumeButton
@onready var title_btn: Button = %TitleButton
@onready var quit_btn: Button = %QuitButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	visible = false
	resume_btn.pressed.connect(_on_resume)
	title_btn.pressed.connect(_on_title)
	quit_btn.pressed.connect(_on_quit)


func open() -> void:
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	resume_btn.grab_focus()


func _on_resume() -> void:
	visible = false
	get_tree().paused = false
	resumed.emit()


func _on_title() -> void:
	visible = false
	get_tree().paused = false
	title_requested.emit()


func _on_quit() -> void:
	get_tree().paused = false
	get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause_menu"):
		get_viewport().set_input_as_handled()
		_on_resume()
