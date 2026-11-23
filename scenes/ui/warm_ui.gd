extends RefCounted
## Shared theme and assets for the accepted Warm Starlight visual proposal.

const ROOT := "res://assets/art/ui/warm_starlight/"
const PAPER := Color("f3e8ce")
const INK := Color("302b26")
const GOLD := Color("c9a35c")
const GREEN := Color("6e9a65")
const BLUE := Color("1c2935")
const CYAN := Color("78bdb6")
const CANVAS := preload("res://scenes/ui/warm_canvas.gd")
const ICONS := {"iron_hoe": "hoe", "veg_seed": "seed", "vegetable": "herb", "wild_herb": "herb", "copper_ring": "ring", "void_shard": "shard", "sun_coin": "coin", "blood_gem": "shard"}


static func canvas(parent: Node) -> Control:
	var control := Control.new()
	control.name = "WarmCanvas"
	control.set_script(CANVAS)
	var theme := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "sans-serif"])
	theme.default_font = font
	theme.default_font_size = 26
	control.theme = theme
	parent.add_child(control)
	return control


static func rect(control: Control, box: Rect2) -> void:
	control.position = box.position
	control.size = box.size


static func flat(color: Color, edge := GOLD, radius := 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = edge
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(12)
	return style


static func panel(parent: Node, box: Rect2, dark := false) -> Panel:
	var node := Panel.new()
	var style := StyleBoxTexture.new()
	style.texture = load(ROOT + ("night_panel.png" if dark else "paper_panel.png"))
	style.texture_margin_left = 46
	style.texture_margin_right = 46
	style.texture_margin_top = 44
	style.texture_margin_bottom = 44
	style.set_content_margin_all(24)
	node.add_theme_stylebox_override("panel", style if box.size.y > 210 else flat(BLUE if dark else PAPER, GOLD, 10))
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect(node, box)
	parent.add_child(node)
	return node


static func label(parent: Node, value: String, box: Rect2, font_size := 26, dark := false, centered := false) -> Label:
	var node := Label.new()
	node.text = value
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", PAPER if dark else INK)
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect(node, box)
	parent.add_child(node)
	return node


static func button(parent: Node, value: String, box: Rect2, action: Callable, dark := false, primary := false) -> Button:
	var node := Button.new()
	node.text = value
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	style_button(node, dark, primary)
	rect(node, box)
	parent.add_child(node)
	if action.is_valid():
		node.pressed.connect(action)
	return node


static func style_button(node: Button, dark := false, primary := false) -> void:
	var base := Color("426a60") if primary else (BLUE if dark else Color("e8d8b9"))
	for state in ["normal", "hover", "pressed", "disabled"]:
		var color := base
		if state == "hover": color = base.lightened(0.12)
		if state == "pressed": color = base.darkened(0.13)
		if state == "disabled": color = Color("62665f") if dark else Color("c6c0af")
		node.add_theme_stylebox_override(state, flat(color))
	var focus := flat(Color(0, 0, 0, 0), CYAN)
	focus.set_border_width_all(3)
	node.add_theme_stylebox_override("focus", focus)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		node.add_theme_color_override(state, PAPER if dark or primary else INK)
	node.add_theme_color_override("font_disabled_color", Color("d5d6ce") if dark else Color("69685f"))
	node.add_theme_font_size_override("font_size", 26)


static func icon(parent: Node, key: String, box: Rect2) -> TextureRect:
	var node := TextureRect.new()
	node.texture = texture(key)
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect(node, box)
	parent.add_child(node)
	return node


static func texture(key: String) -> Texture2D:
	var name := str(ICONS.get(key, key))
	var path := ROOT + name + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


static func bar(parent: Node, box: Rect2, color := GREEN) -> ProgressBar:
	var node := ProgressBar.new()
	node.show_percentage = false
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_stylebox_override("background", flat(Color("332f2a"), GOLD, 7))
	node.add_theme_stylebox_override("fill", flat(color, color, 5))
	node.max_value = 100
	rect(node, box)
	parent.add_child(node)
	return node


static func dim(parent: Node) -> ColorRect:
	var node := ColorRect.new()
	node.color = Color(0.04, 0.06, 0.07, 0.68)
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(node)
	return node


static func animate_open(node: Control) -> void:
	node.modulate.a = 0
	var tween := node.create_tween()
	tween.tween_property(node, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_SINE)
