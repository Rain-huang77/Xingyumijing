extends Control
## A readable 1920×1080 UI canvas fitted inside the actual viewport.

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var viewport := get_viewport_rect().size
	var factor := minf(viewport.x / 1920.0, viewport.y / 1080.0)
	size = Vector2(1920, 1080)
	scale = Vector2.ONE * factor
	position = (viewport - size * factor) * 0.5
