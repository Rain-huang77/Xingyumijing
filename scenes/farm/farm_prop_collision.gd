@tool
extends Node3D
## Keep static collision aligned even when a prop or its parent is scaled unevenly.

@export var collision_parts: Array[Shape3D] = []

var _baked_parts: Array[Shape3D] = []
var _update_queued := false


func _enter_tree() -> void:
	set_notify_transform(true)


func _ready() -> void:
	_update_collision()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and is_node_ready() and not _update_queued:
		_update_queued = true
		_update_collision.call_deferred()


func _update_collision() -> void:
	_update_queued = false
	if not is_inside_tree():
		return
	var body := get_node_or_null("CollisionBody") as StaticBody3D
	if body == null:
		return
	# The body stays at unit scale; the complete visual basis is baked into its points.
	# This also supports shear introduced by rotating under a nonuniformly scaled parent.
	body.global_transform = Transform3D(Basis.IDENTITY, global_position)
	if _baked_parts.size() != collision_parts.size():
		_baked_parts.clear()
		for index in collision_parts.size():
			var baked: Shape3D
			if collision_parts[index] is ConcavePolygonShape3D:
				var mesh_shape := ConcavePolygonShape3D.new()
				mesh_shape.backface_collision = true
				baked = mesh_shape
			else:
				var convex := ConvexPolygonShape3D.new()
				convex.margin = 0.005
				baked = convex
			_baked_parts.append(baked)
			(body.get_child(index) as CollisionShape3D).shape = baked
	for index in collision_parts.size():
		var source := collision_parts[index]
		var points: PackedVector3Array = source.get_faces() if source is ConcavePolygonShape3D else source.points
		for point in points.size():
			points[point] = global_basis * points[point]
		if _baked_parts[index] is ConcavePolygonShape3D:
			(_baked_parts[index] as ConcavePolygonShape3D).set_faces(points)
		else:
			(_baked_parts[index] as ConvexPolygonShape3D).points = points
