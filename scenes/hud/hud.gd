extends CanvasLayer
## HUD P0：左上币+精力条；底栏 6 槽+选中框；调试日期/时钟可并存。

const SLOT_COUNT := 6
const TOOL_ICONS := {
	1: "锄",
	2: "壶",
	3: "种",
}

@onready var day_label: Label = %DayLabel
@onready var clock_label: Label = %ClockLabel
@onready var gold_label: Label = %GoldLabel
@onready var stamina_bar: TextureProgressBar = %StaminaBar
@onready var toast_label: Label = %ToastLabel
@onready var hotbar: HBoxContainer = %Hotbar
@onready var tool_debug: Label = %ToolDebug

var _tw: Tween
var _slots: Array[Control] = []
var _selects: Array[TextureRect] = []
var _slot_icons: Array[TextureRect] = []
var _current_tool := 1


func _ready() -> void:
	_setup_textures()
	_style_debug_labels()
	_build_hotbar_if_needed()
	stamina_bar.max_value = PlayerData.STAMINA_MAX
	stamina_bar.value = PlayerData.stamina
	gold_label.text = str(PlayerData.gold)
	PlayerData.stamina_changed.connect(func(v): stamina_bar.value = v)
	PlayerData.gold_changed.connect(func(v): gold_label.text = str(v))
	if EventBus:
		EventBus.toast.connect(toast)
	set_tool_index(_current_tool)


func _style_debug_labels() -> void:
	## 仅调试字（日期/时钟/工具）：深色描边 + 半透明深底，白模地面可读。
	## 不改金币、精力条、底栏图标与选中框。
	_apply_debug_text_style(day_label)
	_apply_debug_text_style(clock_label)
	_apply_debug_text_style(tool_debug)
	var debug_row: Control = day_label.get_parent() as Control
	var top: VBoxContainer = null
	if debug_row:
		top = debug_row.get_parent() as VBoxContainer
	if top == null or debug_row == null:
		return
	if top.get_node_or_null("DebugPanel") != null:
		return
	var insert_idx := debug_row.get_index()
	var panel := PanelContainer.new()
	panel.name = "DebugPanel"
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.07, 0.06, 0.72)
	sb.set_content_margin_all(8)
	sb.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.name = "DebugCol"
	col.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_theme_constant_override("separation", 2)
	top.remove_child(debug_row)
	col.add_child(debug_row)
	if tool_debug.get_parent() == top:
		top.remove_child(tool_debug)
		col.add_child(tool_debug)
	panel.add_child(col)
	top.add_child(panel)
	top.move_child(panel, insert_idx)


func _apply_debug_text_style(lab: Label) -> void:
	if lab == null:
		return
	lab.add_theme_color_override("font_color", Color(0.98, 0.96, 0.9, 0.98))
	lab.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.04, 0.95))
	lab.add_theme_constant_override("outline_size", 6)


func _setup_textures() -> void:
	var leaf: Texture2D = load(Hd2d.PATH_UI_STAMINA_LEAF) as Texture2D
	var coin: Texture2D = load(Hd2d.PATH_UI_COIN) as Texture2D
	var bg: Texture2D = load(Hd2d.PATH_UI_BAR_BG) as Texture2D
	var fill: Texture2D = load(Hd2d.PATH_UI_BAR_FILL) as Texture2D
	var coin_rect := get_node_or_null("%CoinIcon") as TextureRect
	var leaf_rect := get_node_or_null("%LeafIcon") as TextureRect
	if coin_rect and coin:
		coin_rect.texture = coin
	if leaf_rect and leaf:
		leaf_rect.texture = leaf
	if bg:
		stamina_bar.texture_under = bg
	if fill:
		stamina_bar.texture_progress = fill
	stamina_bar.nine_patch_stretch = true


func _build_hotbar_if_needed() -> void:
	if hotbar.get_child_count() >= SLOT_COUNT:
		var existing: Array = hotbar.get_children()
		for i in range(existing.size()):
			var wrap: Control = existing[i] as Control
			_slots.append(wrap)
			_selects.append(wrap.get_node("Select") as TextureRect)
			_ensure_slot_icon(wrap, i + 1)
		return
	var slot_tex: Texture2D = load(Hd2d.PATH_UI_HOTBAR_SLOT) as Texture2D
	var sel_tex: Texture2D = load(Hd2d.PATH_UI_HOTBAR_SELECT) as Texture2D
	for i in range(SLOT_COUNT):
		var wrap := Control.new()
		wrap.custom_minimum_size = Vector2(64, 64)
		wrap.name = "Slot%d" % (i + 1)
		var bg := TextureRect.new()
		bg.name = "Bg"
		bg.texture = slot_tex
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_SCALE
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		wrap.add_child(bg)
		_ensure_slot_icon(wrap, i + 1)
		var sel := TextureRect.new()
		sel.name = "Select"
		sel.texture = sel_tex
		sel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sel.stretch_mode = TextureRect.STRETCH_SCALE
		sel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		sel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sel.visible = false
		wrap.add_child(sel)
		hotbar.add_child(wrap)
		_slots.append(wrap)
		_selects.append(sel)


func _ensure_slot_icon(wrap: Control, slot_index: int) -> void:
	var old_lab := wrap.get_node_or_null("Label") as Label
	if old_lab:
		old_lab.visible = false
		old_lab.text = ""
	var icon := wrap.get_node_or_null("Icon") as TextureRect
	if icon == null:
		icon = TextureRect.new()
		icon.name = "Icon"
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 12.0
		icon.offset_top = 12.0
		icon.offset_right = -12.0
		icon.offset_bottom = -12.0
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrap.add_child(icon)
		var sel_existing := wrap.get_node_or_null("Select") as Node
		if sel_existing:
			wrap.move_child(sel_existing, -1)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.texture = _load_tool_icon(slot_index)
	_slot_icons.append(icon)


func _load_tool_icon(slot_index: int) -> Texture2D:
	var path := ""
	match slot_index:
		1:
			path = Hd2d.PATH_UI_ICON_HOE
		2:
			path = Hd2d.PATH_UI_ICON_WATERCAN
		3:
			path = Hd2d.PATH_UI_ICON_SEED
		_:
			return null
	return load(path) as Texture2D


func _process(_d: float) -> void:
	day_label.text = GameClock.day_text()
	clock_label.text = GameClock.clock_text()


func set_tool(name: String) -> void:
	## 兼容旧 API：根据名字反查索引
	var idx := 1
	match name:
		"喷壶":
			idx = 2
		"种子":
			idx = 3
		_:
			idx = 1
	set_tool_index(idx)


func set_tool_index(idx: int) -> void:
	_current_tool = clampi(idx, 1, SLOT_COUNT)
	for i in range(_selects.size()):
		_selects[i].visible = (i + 1) == _current_tool
	if tool_debug:
		var n: String = str(TOOL_ICONS.get(_current_tool, ""))
		tool_debug.text = "工具：%s (#%d)" % [n, _current_tool]


func toast(text: String) -> void:
	toast_label.text = text
	toast_label.modulate.a = 1.0
	if _tw:
		_tw.kill()
	_tw = create_tween()
	_tw.tween_interval(1.5)
	_tw.tween_property(toast_label, "modulate:a", 0.0, 0.5)