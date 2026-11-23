extends SceneTree
## Rebuild reusable tree/fence wrappers after changing their source GLB models.

const PROP_SCRIPT := preload("res://scenes/farm/farm_prop_collision.gd")
const MESH_DIR := "res://assets/art/hd2d/farm/mesh/"
var failures := 0


func _initialize() -> void:
	_build.call_deferred()


func _build_prop(model_name: String, output_name: String, group_name: String, trunk_only: bool) -> void:
	var prop := Node3D.new()
	prop.name = "FarmTree" if trunk_only else "FarmFenceWood"
	prop.set_script(PROP_SCRIPT)
	prop.add_to_group(group_name, true)
	root.add_child(prop)
	var visual := (load(MESH_DIR + model_name) as PackedScene).instantiate() as Node3D
	visual.name = "Visual"
	prop.add_child(visual)
	visual.owner = prop
	var source_parts: Array[Shape3D] = []
	var settings := MeshConvexDecompositionSettings.new()
	settings.max_convex_hulls = 12 if trunk_only else 8
	settings.max_num_vertices_per_convex_hull = 32
	settings.resolution = 100000
	settings.max_concavity = 0.002
	settings.min_volume_per_convex_hull = 0.0001
	for node in visual.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if trunk_only and not str(mesh.name).begins_with("树干"):
			continue
		var to_prop := prop.global_transform.affine_inverse() * mesh.global_transform
		if trunk_only:
			# Exact static trunk surfaces preserve the space between large branches.
			var faces := mesh.mesh.get_faces()
			for index in faces.size():
				faces[index] = to_prop * faces[index]
			var trunk := ConcavePolygonShape3D.new()
			trunk.backface_collision = true
			trunk.set_faces(faces)
			var shape_path := MESH_DIR + "farm_tree_trunk_collision.res"
			var saved := ResourceSaver.save(trunk, shape_path)
			if saved != OK:
				failures += 1
				push_error("Could not save trunk collision: " + str(saved))
			trunk.take_over_path(shape_path)
			source_parts.append(trunk)
			continue
		mesh.create_multiple_convex_collisions(settings)
		for shape_node in mesh.find_children("*", "CollisionShape3D", true, false):
			var part := (shape_node as CollisionShape3D).shape as ConvexPolygonShape3D
			if part == null:
				continue
			var shape_to_prop := to_prop * (shape_node as Node3D).transform
			var points := part.points
			for index in points.size():
				points[index] = shape_to_prop * points[index]
			var source := ConvexPolygonShape3D.new()
			source.margin = 0.005
			source.points = points
			source_parts.append(source)
		# Temporary generated mesh bodies are not part of the visual GLB instance.
		for child in mesh.get_children():
			if child is StaticBody3D:
				child.free()
	if source_parts.is_empty():
		push_error("No convex collision generated for " + model_name)
		failures += 1
		prop.free()
		return
	prop.set("collision_parts", source_parts)
	var body := StaticBody3D.new()
	body.name = "CollisionBody"
	body.top_level = true
	body.collision_layer = 1
	body.collision_mask = 1
	prop.add_child(body)
	body.owner = prop
	var vertex_count := 0
	for index in source_parts.size():
		var collision := CollisionShape3D.new()
		collision.name = "Part%d" % (index + 1)
		collision.shape = source_parts[index]
		collision.debug_color = Color(0.1, 0.85, 0.4, 0.4) if trunk_only else Color(1.0, 0.6, 0.1, 0.4)
		body.add_child(collision)
		collision.owner = prop
		vertex_count += source_parts[index].get_faces().size() if source_parts[index] is ConcavePolygonShape3D else source_parts[index].points.size()
	var packed := PackedScene.new()
	var result := packed.pack(prop)
	if result == OK:
		result = ResourceSaver.save(packed, "res://scenes/farm/" + output_name)
	if result != OK:
		failures += 1
		push_error("Could not save prop collision: " + str(result))
	print("PROP_COLLISION_BUILT ", model_name, " shapes=", source_parts.size(), " points=", vertex_count, " error=", result)
	prop.free()


func _build() -> void:
	_build_prop("farm_mesh_tree_tripo.glb", "farm_tree.tscn", "farm_tree", true)
	_build_prop("farm_mesh_fence_wood.glb", "farm_fence_wood.tscn", "farm_fence", false)
	quit(0 if failures == 0 else 1)
