extends CanvasLayer
## Developer tuning overlay. Toggle with F3; values are runtime-only.

const USER_DATA_PATH := "user://test_tuning_live.json"
const PROJECT_DATA_PATH := "res://.godot/qa/test_tuning_live.json"
var panel: PanelContainer
var rows: Dictionary = {}
var status: Label
var visible_state := false
var _write_timer := 0.0
var _time_slider_initialized := false

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		_set_visible(not visible_state)
		get_viewport().set_input_as_handled()

func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_set_visible(false)

func _process(delta: float) -> void:
	if not _time_slider_initialized:
		var clock := get_node_or_null("/root/GameClock")
		if clock != null and rows.has("time_hour"):
			(rows["time_hour"].slider as HSlider).value = float(clock.hour())
			_time_slider_initialized = true
	_write_timer += delta
	if _write_timer >= 0.15:
		_write_timer = 0.0
		_write_live_data()
	_update_status()

func _build() -> void:
	panel = PanelContainer.new()
	panel.name = "DeveloperTuningPanel"
	panel.position = Vector2(24, 150)
	panel.size = Vector2(370, 410)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.035, 0.045, 0.06, 0.94)
	box.border_color = Color(0.35, 0.65, 0.92, 0.9)
	box.set_border_width_all(2)
	box.set_corner_radius_all(8)
	box.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", box)
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 7)
	panel.add_child(col)
	var close := Button.new()
	close.text = "隐藏面板 (F3)"
	close.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	close.pressed.connect(func(): _set_visible(false))
	col.add_child(close)
	var title := Label.new()
	title.text = "开发测试调参面板  (F3 显示/隐藏)"
	title.add_theme_font_size_override("font_size", 18)
	col.add_child(title)
	var hint := Label.new()
	hint.text = "实时修改不会写入正式存档；确认后可回填默认值。"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.modulate = Color(0.72, 0.8, 0.9)
	col.add_child(hint)
	_add_slider(col, "time_hour", "当前时间", 6.0, 25.99, 0.05, " 时")
	_add_slider(col, "time_scale", "时间速度", 0.05, 8.0, 0.05, " 倍")
	_add_slider(col, "walk_speed", "走路速度", 0.5, 12.0, 0.1, " m/s")
	_add_slider(col, "run_speed", "奔跑速度", 0.5, 18.0, 0.1, " m/s")
	_add_slider(col, "jump_height", "跳跃高度", 0.2, 6.0, 0.05, " m")
	_add_slider(col, "gravity", "重力", 1.0, 35.0, 0.5, " m/s²")
	_add_slider(col, "ground_accel", "地面加速度", 1.0, 50.0, 0.5, " m/s²")
	_add_slider(col, "ground_decel", "地面刹车", 1.0, 60.0, 0.5, " m/s²")
	_add_slider(col, "air_accel", "空中起步加速", 0.5, 25.0, 0.5, " m/s²")
	_add_slider(col, "air_turn_rate", "空中转向", 1.0, 20.0, 0.5, " /秒")
	var buttons := HBoxContainer.new()
	var reset := Button.new()
	reset.text = "恢复默认"
	reset.pressed.connect(func(): TestTuning.reset(); _sync_sliders())
	buttons.add_child(reset)
	var save := Button.new()
	save.text = "确认并写入默认"
	save.pressed.connect(_write_config)
	buttons.add_child(save)
	col.add_child(buttons)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.modulate = Color(0.58, 0.9, 0.7)
	col.add_child(status)
	_sync_sliders()

func _add_slider(parent: VBoxContainer, key: String, label_text: String, min_value: float, max_value: float, step: float, suffix: String) -> void:
	var row := VBoxContainer.new()
	var label := Label.new()
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(value: float):
		TestTuning.set_value(key, value)
		if key == "time_hour":
			var clock := get_node_or_null("/root/GameClock")
			if clock != null and clock.has_method("set_debug_hour"):
				clock.set_debug_hour(value)
	)
	row.add_child(slider)
	parent.add_child(row)
	rows[key] = {"slider": slider, "label": label, "text": label_text, "suffix": suffix}

func _sync_sliders() -> void:
	for key in rows:
		var item: Dictionary = rows[key]
		item.slider.value = TestTuning.get_value(key)
		_update_row_label(key)

func _update_status() -> void:
	if status == null:
		return
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	var speed := 0.0
	var grounded := false
	if player != null:
		speed = Vector2(player.get_real_velocity().x, player.get_real_velocity().z).length()
		grounded = player.is_on_floor()
	var clock := get_node_or_null("/root/GameClock")
	status.text = "实时：%s  速度 %.2f  %s\n位置 %.2f, %.2f, %.2f\n数据：%s" % [clock.clock_text() if clock else "--:--", speed, "落地" if grounded else "空中", player.global_position.x if player else 0.0, player.global_position.y if player else 0.0, player.global_position.z if player else 0.0, TestTuning.live_path()]
	for key in rows:
		_update_row_label(key)

func _update_row_label(key: String) -> void:
	var item: Dictionary = rows[key]
	item.label.text = "%s：%.2f%s" % [item.text, float(item.slider.value), item.suffix]

func _write_live_data() -> void:
	var data := {"timestamp": Time.get_ticks_msec(), "tuning": TestTuning.snapshot()}
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if player != null:
		data["player"] = {"position": [player.global_position.x, player.global_position.y, player.global_position.z], "velocity": [player.velocity.x, player.velocity.y, player.velocity.z], "grounded": player.is_on_floor()}
	var clock := get_node_or_null("/root/GameClock")
	if clock != null:
		data["clock"] = clock.call("get_debug_state") if clock.has_method("get_debug_state") else {"day": clock.day, "season": clock.season, "minute": clock.minute, "text": clock.clock_text()}
	var text := JSON.stringify(data, "\t")
	for path in [USER_DATA_PATH, PROJECT_DATA_PATH]:
		if path == PROJECT_DATA_PATH:
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path).get_base_dir())
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file != null:
			file.store_string(text)
			file.close()

func get_live_snapshot() -> Dictionary:
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	var clock := get_node_or_null("/root/GameClock")
	return {"tuning": TestTuning.snapshot(),
		"player": player.get_debug_state() if player != null and player.has_method("get_debug_state") else {},
		"clock": clock.get_debug_state() if clock != null and clock.has_method("get_debug_state") else {}}

func _write_config() -> void:
	if TestTuning.save_confirmed_defaults():
		status.text = "已写入项目默认配置，重启游戏后仍会使用这些数值。"
	else:
		status.text = "写入失败，请检查项目目录权限。"

func _set_visible(value: bool) -> void:
	visible_state = value
	panel.visible = value if panel != null else false
