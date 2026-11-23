extends Control
## 标题入口：开始 → 农场；继续 stub。

@onready var continue_btn: Button = %ContinueButton
@onready var hint: Label = %HintLabel
const U := preload("res://scenes/ui/warm_ui.gd")
var _settings: Panel


func _ready() -> void:
	_build_warm_title()
	print("[boot] 标题就绪（有存档=%s）" % str(SaveSystem.has_save()))
	SceneRouter.current_id = "boot"
	GameState.set_region("boot")
	var has := SaveSystem.has_save()
	continue_btn.disabled = not has
	hint.text = "" if has else "暂无存档 · 开始一段新的旅程"
	# 保险：tscn 信号 from 路径若漏写 Center/，场景连接会静默失效；运行时补连兜底
	var start_btn := $WarmCanvas/StartButton as Button
	if start_btn and not start_btn.pressed.is_connected(_on_start_pressed):
		start_btn.pressed.connect(_on_start_pressed)
		push_warning("[boot] StartButton.pressed 未从场景绑定，已运行时补连")
	if continue_btn and not continue_btn.pressed.is_connected(_on_continue_pressed):
		continue_btn.pressed.connect(_on_continue_pressed)
	(continue_btn if has else start_btn).grab_focus()


func _build_warm_title() -> void:
	$Bg.hide()
	$Center.hide()
	var view := U.canvas(self)
	var image := U.icon(view, "", Rect2(0, 0, 1920, 1080))
	image.texture = load(U.ROOT + "title_background.jpg")
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	U.label(view, "星屿秘境", Rect2(140, 160, 680, 160), 88, true)
	var start_btn := $Center/StartButton as Button
	for node in [continue_btn, start_btn, hint]:
		node.get_parent().remove_child(node)
		view.add_child(node)
	continue_btn.text = "继续游戏"
	U.style_button(continue_btn, false, true)
	U.rect(continue_btn, Rect2(160, 396, 510, 88))
	U.style_button(start_btn)
	U.rect(start_btn, Rect2(160, 512, 510, 88))
	U.button(view, "设置", Rect2(160, 628, 510, 88), func(): _settings.show())
	U.button(view, "退出游戏", Rect2(160, 744, 510, 88), func(): get_tree().quit())
	U.rect(hint, Rect2(160, 854, 530, 100))
	hint.add_theme_font_size_override("font_size", 24)
	hint.add_theme_color_override("font_color", U.PAPER)
	_settings = U.panel(view, Rect2(760, 300, 780, 510))
	_settings.mouse_filter = Control.MOUSE_FILTER_STOP
	U.label(_settings, "设置", Rect2(40, 30, 700, 70), 40, false, true)
	U.label(_settings, "主音量", Rect2(60, 143, 250, 45), 28)
	var volume := HSlider.new()
	volume.min_value = 0
	volume.max_value = 100
	volume.value = AudioServer.get_bus_volume_linear(0) * 100
	U.rect(volume, Rect2(300, 152, 380, 35))
	_settings.add_child(volume)
	volume.value_changed.connect(func(value): AudioServer.set_bus_volume_linear(0, value / 100.0))
	var fullscreen := CheckButton.new()
	fullscreen.text = "全屏显示"
	fullscreen.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	U.rect(fullscreen, Rect2(60, 244, 620, 54))
	_settings.add_child(fullscreen)
	fullscreen.toggled.connect(func(on): DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED))
	U.button(_settings, "返回", Rect2(240, 384, 300, 72), func(): _settings.hide())
	_settings.hide()


func _on_start_pressed() -> void:
	print("[boot] 点击了开始游戏 → farm")
	SceneRouter.goto("farm")


func _on_continue_pressed() -> void:
	if SaveSystem.load_game():
		SceneRouter.goto("farm")
	else:
		hint.text = "未能读取存档，请检查存档文件后重试"
