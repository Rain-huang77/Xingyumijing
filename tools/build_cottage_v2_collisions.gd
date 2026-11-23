extends SceneTree
## Bake collision from the current V2 mesh; never wrap the whole house in one hull.

const MODEL := "res://assets/art/buildings/modular_cottage/cottage_exterior_v2.glb"
const STRUCTURE := "res://assets/art/buildings/modular_cottage/cottage_v2_structure_collision.tscn"
const DOOR := "res://assets/art/buildings/modular_cottage/cottage_v2_door_collision.tscn"
const REPORT := "res://output/cottage_rebuild_v2_20261120/reports/collision_rebuild.json"
var _triangles := 0
var _boxes := 0


func _initialize() -> void:
	_build.call_deferred()


func _shape(parent: Node3D, shape_name: String, resource: Shape3D, transform_local := Transform3D.IDENTITY) -> CollisionShape3D:
	var node := CollisionShape3D.new()
	node.name = shape_name
	node.shape = resource
	node.transform = transform_local
	parent.add_child(node)
	node.owner = parent.owner if parent.owner != null else parent
	return node


func _box(parent: Node3D, shape_name: String, bounds: AABB) -> void:
	var box := BoxShape3D.new()
	box.size = bounds.size
	_box_at(parent, shape_name, box, Transform3D(Basis.IDENTITY, bounds.get_center()))


func _box_at(parent: Node3D, shape_name: String, box: BoxShape3D, transform_local: Transform3D) -> void:
	_shape(parent, shape_name, box, transform_local)
	_boxes += 1


func _save(node: Node, path: String) -> void:
	var packed := PackedScene.new()
	assert(packed.pack(node) == OK)
	assert(ResourceSaver.save(packed, path) == OK)


func _build() -> void:
	var model := (load(MODEL) as PackedScene).instantiate() as Node3D
	root.add_child(model)
	for animation in model.find_children("*", "AnimationPlayer", true, false):
		(animation as AnimationPlayer).stop()
	var structure := Node3D.new()
	structure.name = "V2StructureCollisions"
	structure.set_meta("source_model", MODEL)
	var surfaces := StaticBody3D.new()
	surfaces.name = "WallsAndFoundation"
	structure.add_child(surfaces)
	surfaces.owner = structure
	var floors := StaticBody3D.new()
	floors.name = "FloorsAndTimbers"
	structure.add_child(floors)
	floors.owner = structure
	var step_bounds := AABB()
	var door_mesh: MeshInstance3D
	var door_pivot := model.find_child("DoorPivot", true, false) as Node3D
	assert(door_pivot != null)
	var surface_count := 0
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		var extras: Dictionary = instance.get_meta("extras", {})
		var asset_id := int(extras.get("asset_id", -1))
		var relative := model.global_transform.affine_inverse() * instance.global_transform
		var bounds: AABB = relative * instance.get_aabb()
		if asset_id in [5, 6, 7, 8, 9, 15, 16]:
			# Exact static surfaces retain the modeled door/window openings and stone profiles.
			var faces := instance.mesh.get_faces()
			for i in range(faces.size()):
				faces[i] = relative * faces[i]
			var shape := ConcavePolygonShape3D.new()
			shape.set_faces(faces)
			shape.backface_collision = true
			_shape(surfaces, str(instance.name), shape)
			_triangles += faces.size() / 3
			surface_count += 1
		elif asset_id in [11, 17, 18, 19, 20, 24]:
			# Floor, porch and solid posts use inexpensive proxies fitted to their actual bounds.
			_box(floors, str(instance.name), bounds)
		elif asset_id == 21 and str(instance.name).contains("入户台阶"):
			step_bounds = bounds
		elif asset_id == 14:
			door_mesh = instance
	if door_mesh == null or surface_count <= 10 or not step_bounds.has_volume():
		push_error("Missing collision source data: door=%s surfaces=%d stairs=%s" % [door_mesh, surface_count, step_bounds])
		quit(1)
		return
	# A continuous walk surface avoids the player capsule catching on individual stair risers.
	var ramp := StaticBody3D.new()
	ramp.name = "StairWalkRamp"
	structure.add_child(ramp)
	ramp.owner = structure
	var points := PackedVector3Array()
	var ramp_end := 2.57
	for x in [step_bounds.position.x, step_bounds.end.x]:
		points.append(Vector3(x, step_bounds.position.y - 0.01, step_bounds.end.z))
		points.append(Vector3(x, 0.02, step_bounds.end.z))
		points.append(Vector3(x, step_bounds.position.y - 0.01, ramp_end))
		points.append(Vector3(x, 0.4, ramp_end))
	var wedge := ConvexPolygonShape3D.new()
	wedge.points = points
	wedge.margin = 0.005
	_shape(ramp, "StairWalkSurface", wedge)
	var roofs := StaticBody3D.new()
	roofs.name = "RoofSlopes"
	structure.add_child(roofs)
	roofs.owner = structure
	for side in [-1.0, 1.0]:
		var box := BoxShape3D.new()
		box.size = Vector3(2.90, 0.12, 3.65)
		_box_at(roofs, "LeftSlope" if side < 0 else "RightSlope", box,
			Transform3D(Basis(Vector3.FORWARD, side * deg_to_rad(38)), Vector3(side * 1.13, 3.60, 0)))
	_save(structure, STRUCTURE)
	var door := AnimatableBody3D.new()
	door.name = "DoorCollision"
	door.sync_to_physics = false
	var relative_door := door_pivot.global_transform.affine_inverse() * door_mesh.global_transform
	var leaf_bounds: AABB = relative_door * door_mesh.get_aabb()
	# Keep the physical leaf thin, excluding the decorative doorknobs from the slab depth.
	leaf_bounds.position.z = -0.0325
	leaf_bounds.size.z = 0.065
	_box(door, "DoorLeafShape", leaf_bounds)
	_save(door, DOOR)
	var report := {"source_model": MODEL, "static_triangle_count": _triangles,
		"static_mesh_shapes": surface_count, "box_shapes": _boxes, "stair_convex_shapes": 1,
		"structure_scene": STRUCTURE, "door_scene": DOOR,
		"door_bounds": var_to_str(leaf_bounds), "stairs_bounds": var_to_str(step_bounds)}
	FileAccess.open(REPORT, FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print("COTTAGE_V2_COLLISION_BUILT ", JSON.stringify(report))
	model.queue_free()
	structure.free()
	door.free()
	quit()
