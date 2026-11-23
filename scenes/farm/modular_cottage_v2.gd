extends "res://scenes/farm/modular_cottage.gd"
## Rebuilt openable shell owns segmented structural/door collision, not the old solid cabin.

const STRUCTURE_COLLISION := preload("res://assets/art/buildings/modular_cottage/cottage_v2_structure_collision.tscn")
const DOOR_COLLISION := preload("res://assets/art/buildings/modular_cottage/cottage_v2_door_collision.tscn")


func _ready() -> void:
	var legacy_light := get_node_or_null("DoorLantern") as Node3D
	if legacy_light != null:
		legacy_light.hide()
	if get_node_or_null("V2StructureCollisions") == null:
		add_child(STRUCTURE_COLLISION.instantiate())
	super._ready()
	assert(_pivot != null, "Rebuilt cottage requires a separate DoorPivot")
	if _pivot.get_node_or_null("DoorCollision") == null:
		_pivot.add_child(DOOR_COLLISION.instantiate())
