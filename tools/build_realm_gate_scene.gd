extends SceneTree
## Fit the refined stone gate once, then bake collision in the same local space.

const MODEL := "res://assets/art/buildings/realm_gate/realm_gate.glb"
const OUTPUT := "res://scenes/farm/realm_gate.tscn"


func _initialize() -> void:
	_build.call_deferred()


func _build() -> void:
	var gate := Node3D.new()
	gate.name = "RealmGate"
	root.add_child(gate)
	var visual := (load(MODEL) as PackedScene).instantiate() as Node3D
	visual.name = "Model"
	gate.add_child(visual)
	visual.owner = gate
	var bounds := AABB()
	var first := true
	for node in visual.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		var local := visual.global_transform.affine_inverse() * instance.global_transform
		var box: AABB = local * instance.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	assert(not first and bounds.size.y > 0)
	var factor := 3.4 / bounds.size.y
	var basis := Basis(Vector3.UP, -PI / 2).scaled(Vector3.ONE * factor)
	var rotated_bounds: AABB = Transform3D(basis, Vector3.ZERO) * bounds
	visual.transform = Transform3D(basis, -Vector3(rotated_bounds.get_center().x, rotated_bounds.position.y, rotated_bounds.get_center().z))
	var stone := StaticBody3D.new()
	stone.name = "StoneCollision"
	gate.add_child(stone)
	stone.owner = gate
	var faces := PackedVector3Array()
	for node in visual.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		var local := gate.global_transform.affine_inverse() * instance.global_transform
		var points := instance.mesh.get_faces()
		for i in points.size(): points[i] = local * points[i]
		faces.append_array(points)
	var mesh_shape := ConcavePolygonShape3D.new()
	mesh_shape.backface_collision = true
	mesh_shape.set_faces(faces)
	var shape := CollisionShape3D.new()
	shape.name = "FittedStoneSurface"
	shape.shape = mesh_shape
	stone.add_child(shape)
	shape.owner = gate
	# Build only the low tread's smooth walk surface, keeping the doorway hollow.
	await physics_frame
	await physics_frame
	var step_query := PhysicsRayQueryParameters3D.create(Vector3(0, 1.0, 0), Vector3(0, -0.2, 0))
	var step_hit := gate.get_world_3d().direct_space_state.intersect_ray(step_query)
	assert(not step_hit.is_empty(), "Gate threshold should support the player")
	var threshold: float = step_hit.position.y
	# The tread is uneven. Clear its highest stone across the capsule's width,
	# and reach that level before the capsule touches the vertical stone lip.
	for x in [-0.3, 0.0, 0.3]:
		for z in [-0.5, -0.25, 0.0, 0.25, 0.5]:
			var query := PhysicsRayQueryParameters3D.create(Vector3(x, 0.8, z), Vector3(x, -0.2, z))
			var hit := gate.get_world_3d().direct_space_state.intersect_ray(query)
			if not hit.is_empty(): threshold = maxf(threshold, hit.position.y)
	var walk := StaticBody3D.new()
	walk.name = "ThresholdWalkSurface"
	gate.add_child(walk)
	walk.owner = gate
	for direction in [-1.0, 1.0]:
		var points := PackedVector3Array()
		for x in [-0.62, 0.62]:
			points.append(Vector3(x, -0.03, direction * 1.45))
			points.append(Vector3(x, 0.015, direction * 1.45))
			points.append(Vector3(x, threshold + 0.02, direction * 0.60))
			points.append(Vector3(x, -0.03, 0))
			points.append(Vector3(x, threshold + 0.02, 0))
		var wedge := ConvexPolygonShape3D.new()
		wedge.points = points
		wedge.margin = 0.005
		var slope := CollisionShape3D.new()
		slope.name = "FrontApproach" if direction > 0 else "BackApproach"
		slope.shape = wedge
		walk.add_child(slope)
		slope.owner = gate
	var marker := Marker3D.new()
	marker.name = "InteractionPoint"
	marker.position = Vector3(0, threshold, 0.95)
	gate.add_child(marker)
	marker.owner = gate
	var light := OmniLight3D.new()
	light.name = "StarGlow"
	light.position = Vector3(0, 2.35, 0.30)
	light.light_color = Color("78bdb6")
	light.light_energy = 0.5
	light.omni_range = 2.7
	gate.add_child(light)
	light.owner = gate
	gate.set_meta("source_model", MODEL)
	gate.set_meta("threshold_height", threshold)
	gate.set_meta("model_height", 3.4)
	gate.set_meta("footprint", Rect2(-1.94, -1.0, 3.88, 2.0))
	var packed := PackedScene.new()
	assert(packed.pack(gate) == OK)
	assert(ResourceSaver.save(packed, OUTPUT) == OK)
	var report := {"scene": OUTPUT, "source": MODEL, "height": 3.4, "width": rotated_bounds.size.x,
		"depth": rotated_bounds.size.z, "threshold": threshold, "collision_triangles": faces.size() / 3,
		"collision_shapes": 3, "visual_transform": var_to_str(visual.transform)}
	FileAccess.open("res://output/realm_gate_import_20261121/build.json", FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print("REALM_GATE_BUILT ", JSON.stringify(report))
	quit()
