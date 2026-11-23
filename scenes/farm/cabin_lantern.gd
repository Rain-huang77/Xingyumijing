@tool
extends Node3D
## 门廊小灯由 FarmEnvironment 统一驱动，不单独推进时间。

@export_range(0.0, 3.0, 0.05) var brightness := 0.9
@export_range(1.0, 6.0, 0.1) var light_range := 3.2
@export var warm_color := Color("ffd49a")

var _night_amount := 0.0
var _glass_material: StandardMaterial3D


func _ready() -> void:
	var glass := get_node_or_null("GlassGlow") as MeshInstance3D
	if glass != null and glass.material_override is StandardMaterial3D:
		_glass_material = glass.material_override.duplicate() as StandardMaterial3D
		glass.material_override = _glass_material
	set_night_amount(_night_amount)


func set_night_amount(amount: float) -> void:
	_night_amount = clampf(amount, 0.0, 1.0)
	var light := get_node_or_null("Light") as OmniLight3D
	if light != null:
		light.light_color = warm_color
		light.omni_range = light_range
		light.light_energy = brightness * _night_amount
		light.visible = _night_amount > 0.001 and brightness > 0.0
	var glass := get_node_or_null("GlassGlow") as MeshInstance3D
	if glass != null:
		glass.visible = _night_amount > 0.001 and brightness > 0.0
	if _glass_material != null:
		_glass_material.albedo_color = Color(1.0, 1.0, 1.0, _night_amount)
		_glass_material.emission = warm_color
		_glass_material.emission_energy_multiplier = 0.7 * _night_amount
