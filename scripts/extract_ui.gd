class_name ExtractUi
extends Object
## 搜打撤 UI P0 路径与格子公式（32px 格，2× 整数缩放，Nearest）。

const ROOT := "res://assets/art/hd2d/extract_ui"
const SCALE := 2
const CELL := 32
const PAD := 8
const TITLE_H := 16
const ART_CELL_X := 10
const ART_CELL_Y := 26
const FPS := 11.0
const MAG_FRAMES := 8

const SLOT_EMPTY := ROOT + "/container/extract_slot_cell_empty_default.png"
const SLOT_MASK := ROOT + "/container/extract_slot_cell_mask_silhouette.png"
const SLOT_SELECT := ROOT + "/container/extract_slot_cell_select_gold.png"
const PANEL_FRAME := ROOT + "/container/extract_panel_frame_idle_ring.png"
const PANEL_5X5 := ROOT + "/container/extract_panel_container_idle_5x5.png"
const PANEL_5X5_MASK := ROOT + "/container/extract_panel_container_mask_5x5.png"
const PANEL_4X6 := ROOT + "/container/extract_panel_container_idle_4x6.png"
const PANEL_3X3 := ROOT + "/container/extract_panel_container_idle_3x3.png"
const SAFE_OPEN := ROOT + "/safebox/extract_panel_safebox_open_4slot.png"
const SAFE_CLOSED := ROOT + "/safebox/extract_panel_safebox_closed_4slot.png"
const EVAC_PIN := ROOT + "/optional/extract_icon_evacpin_idle_32.png"
const TIMER_BG := ROOT + "/optional/extract_bar_timer_idle_bg.png"
const TIMER_FILL := ROOT + "/optional/extract_bar_timer_idle_fill.png"
const TIMER_WARN_FILL := ROOT + "/optional/extract_bar_timer_warn_fill.png"

const SETTLE_SUCCESS := ROOT + "/settle/extract_panel_settle_success_idle.png"
const SETTLE_FAIL_DEATH := ROOT + "/settle/extract_panel_settle_fail_death_idle.png"
const SETTLE_FAIL_TIMEOUT := ROOT + "/settle/extract_panel_settle_fail_timeout_idle.png"
const SETTLE_BTN_IDLE := ROOT + "/settle/extract_btn_settle_return_idle.png"
const SETTLE_BTN_HOVER := ROOT + "/settle/extract_btn_settle_return_hover.png"
const SETTLE_PANEL_PX := Vector2(512, 320)
const SETTLE_BTN_PX := Vector2(160, 32)

const QUALITY_KEYS: PackedStringArray = ["white", "green", "blue", "purple", "gold", "red"]


static func quality_frame_path(q: int) -> String:
	var i: int = clampi(q, 0, QUALITY_KEYS.size() - 1)
	return ROOT + "/quality/extract_frame_quality_idle_%s.png" % QUALITY_KEYS[i]


static func quality_bar_path(q: int) -> String:
	var i: int = clampi(q, 0, QUALITY_KEYS.size() - 1)
	return ROOT + "/quality/extract_bar_quality_idle_%s.png" % QUALITY_KEYS[i]


static func magnifier_path(frame_i: int) -> String:
	var n: int = clampi(frame_i, 0, MAG_FRAMES - 1) + 1
	return ROOT + "/identify/extract_anim_magnifier_spin_f%02d.png" % n


static func item_icon_path(item_id: String) -> String:
	return ROOT + "/items/extract_icon_item_%s_idle.png" % item_id


static func identify_sfx_path(q: int) -> String:
	var i: int = clampi(q, 0, QUALITY_KEYS.size() - 1)
	return ROOT + "/sfx/extract_sfx_identify_%s.wav" % QUALITY_KEYS[i]


static func settle_panel_path(kind: String) -> String:
	match kind:
		"extract":
			return SETTLE_SUCCESS
		"death":
			return SETTLE_FAIL_DEATH
		_:
			return SETTLE_FAIL_TIMEOUT


static func tex(path: String) -> Texture2D:
	return load(path) as Texture2D


static func audio(path: String) -> AudioStream:
	return load(path) as AudioStream


static func nearest_rect(texture: Texture2D, px: Vector2) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = texture
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.custom_minimum_size = px
	tr.size = px
	tr.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tr.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


static func slot_origin(col: int, row: int) -> Vector2:
	return Vector2(
		float(ART_CELL_X + col * CELL) * float(SCALE),
		float(ART_CELL_Y + row * CELL) * float(SCALE)
	)


static func grid_origin() -> Vector2:
	return Vector2(float(ART_CELL_X * SCALE), float(ART_CELL_Y * SCALE))


static func slot_px() -> Vector2:
	return Vector2(float(CELL * SCALE), float(CELL * SCALE))


static func panel_px(cols: int, rows: int, titled: bool = true) -> Vector2:
	var h: int = PAD + PAD + rows * CELL
	if titled:
		h += TITLE_H
	return Vector2(float((PAD + PAD + cols * CELL) * SCALE), float(h * SCALE))