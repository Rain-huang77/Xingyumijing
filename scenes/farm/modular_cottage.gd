extends Node3D
## Modular cottage: real doorway, hinged door, walkable interior and decoration root.

signal door_toggled(is_open: bool)

const FLOOR_Y := 0.4
const DOOR_REACH := 1.8
const INTERIOR_LAYOUT := preload("res://scenes/farm/cottage_interior_layout.gd")
const FIXED_INTERIOR := preload("res://assets/art/buildings/modular_cottage/interior/fixed_interior.glb")
const DOLLHOUSE := preload("res://scenes/farm/cottage_dollhouse.gd")

var is_open := false
var inside := false
var _pivot: Node3D
var _door_tween: Tween
var _visual: Node3D
var decoration_root: Node3D
var door_socket: Marker3D
var bed_socket: Marker3D


func _ready() -> void:
	_visual = get_node_or_null("Model") as Node3D
	if _visual == null:
		_visual = get_node_or_null("Mesh/glb") as Node3D
	assert(_visual != null, "Modular cottage visual is missing")
	_pivot = _visual.find_child("DoorPivot", true, false) as Node3D
	# Door motion belongs to this controller, not the preview animation player.
	for node in _visual.find_children("*", "AnimationPlayer", true, false):
		(node as AnimationPlayer).stop()
	# The V2 controller supplies mesh-fitted structure and hinge-following door collision.
	door_socket = _marker("farm_socket_cabin_door", Vector3(-0.4, FLOOR_Y, 2.0))
	bed_socket = _marker("farm_socket_cabin_bed", Vector3(-1.05, FLOOR_Y, -0.65))
	_marker("InteriorOrigin", Vector3(0, FLOOR_Y, 0))
	decoration_root = get_node_or_null("Decorations") as Node3D
	if decoration_root == null:
		decoration_root = Node3D.new()
		decoration_root.name = "Decorations"
		decoration_root.position.y = FLOOR_Y
		add_child(decoration_root)
	_setup_interior()
	var cutaway := Node.new()
	cutaway.name = "DollhouseView"
	cutaway.set_script(DOLLHOUSE)
	add_child(cutaway)
	cutaway.call("initialize", self, _visual, get_node("FixedInterior"))
	_set_door_angle(false)
	add_to_group("enterable_cottage")


func _marker(marker_name: String, position_local: Vector3) -> Marker3D:
	var marker := get_node_or_null(marker_name) as Marker3D
	if marker == null:
		marker = Marker3D.new()
		marker.name = marker_name
		add_child(marker)
	marker.position = position_local
	return marker


func _process(_delta: float) -> void:
	if decoration_root != null:
		bed_socket.global_position = decoration_root.call("get_bed_interaction_point")
	var player := get_parent().get_node_or_null("Player") as Node3D
	if player == null:
		return
	inside = contains_point(player.global_position)


func contains_point(point_world: Vector3) -> bool:
	var p := to_local(point_world)
	return absf(p.x) < 1.90 and absf(p.z) < 1.40 and p.y > FLOOR_Y - 0.3 and p.y < 4.5


func can_interact_door(player_position: Vector3) -> bool:
	var p := to_local(player_position)
	return Vector2(p.x + 0.4, p.z - 1.65).length() <= DOOR_REACH


func toggle_door() -> void:
	set_open(not is_open)


func set_open(value: bool, animate := true) -> void:
	is_open = value
	if _door_tween != null:
		_door_tween.kill()
	if animate:
		_door_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_door_tween.tween_property(_pivot, "rotation:y", deg_to_rad(100) if value else 0.0, 0.5)
	else:
		_set_door_angle(value)
	door_toggled.emit(is_open)


func _set_door_angle(value: bool) -> void:
	if _pivot != null:
		_pivot.rotation.y = deg_to_rad(100) if value else 0.0


func get_save_data() -> Dictionary:
	return {"door_open": is_open, "interior": decoration_root.call("get_save_data")}


func apply_save_data(data: Dictionary) -> void:
	set_open(bool(data.get("door_open", false)), false)
	var interior: Variant = data.get("interior", {})
	if interior is Dictionary:
		decoration_root.call("apply_save_data", interior)
		bed_socket.global_position = decoration_root.call("get_bed_interaction_point")


func _setup_interior() -> void:
	# The floor-level Decorations node remains the future player-furniture container.
	decoration_root.set_script(INTERIOR_LAYOUT)
	decoration_root.call("initialize_defaults")
	var fixed := FIXED_INTERIOR.instantiate() as Node3D
	fixed.name = "FixedInterior"
	fixed.position.y = FLOOR_Y
	add_child(fixed)
	var light := OmniLight3D.new()
	light.name = "BedsideWarmLight"
	light.position = Vector3(-1.3, FLOOR_Y + 1.58, -1.05)
	light.light_color = Color(1.0, 0.78, 0.52)
	light.light_energy = 0.75
	light.omni_range = 4.0
	light.shadow_enabled = true
	add_child(light)
	bed_socket.global_position = decoration_root.call("get_bed_interaction_point")


func can_interact_bed(player_position: Vector3) -> bool:
	if not contains_point(player_position):
		return false
	var point: Vector3 = decoration_root.call("get_bed_interaction_point")
	return Vector2(point.x, point.z).distance_to(Vector2(player_position.x, player_position.z)) <= 0.8


