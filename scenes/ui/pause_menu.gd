extends CanvasLayer
## 暂停菜单（ESC）：暂停世界（时间/计时器一并冻结）、释放鼠标；
## 继续游戏（ESC 或按钮）/ 返回标题 / 退出游戏。
## process_mode = WHEN_PAUSED：世界暂停时菜单仍可处理输入。

signal resumed
signal title_requested

const U := preload("res://scenes/ui/warm_ui.gd")
var resume_btn: Button
var title_btn: Button
var quit_btn: Button
var _view: Control


func _ready() -> void:
	for child in get_children(): child.free()
	U.dim(self)
	_view = U.canvas(self)
	U.panel(_view, Rect2(663, 268, 594, 545))
	U.label(_view, "已暂停", Rect2(713, 315, 494, 66), 42, false, true)
	resume_btn = U.button(_view, "继续游戏（Esc）", Rect2(733, 427, 454, 76), Callable(), false, true)
	title_btn = U.button(_view, "返回标题", Rect2(733, 532, 454, 76), Callable())
	quit_btn = U.button(_view, "退出游戏", Rect2(733, 637, 454, 76), Callable())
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
	U.animate_open(_view)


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
