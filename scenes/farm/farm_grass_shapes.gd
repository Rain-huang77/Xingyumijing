extends RefCounted
## Three grass silhouettes: a soft low mat, an arching tussock and tall meadow grass.
## UV.y runs from the anchored root to the leaf tip; COLOR.r varies leaf tint.


static func build_variant(kind: int) -> ArrayMesh:
	kind = clampi(kind, 0, 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 73129 + kind * 2797
	var data := {"vertices": [], "normals": [], "uvs": [], "colors": [], "indices": []}
	# Several unequal root groups stop every tuft reading as a single radial star.
	var roots: Array[Vector3] = []
	var group_radius: float = [0.042, 0.060, 0.050][kind]
	for group in 3:
		var angle := float(group) * 2.16 + rng.randf_range(-0.7, 0.7)
		roots.append(Vector3(cos(angle), 0.0, sin(angle)) * group_radius * rng.randf_range(0.65, 1.0))
	var count: int = [14, 15, 12][kind]
	for blade in count:
		var group := blade % 3
		var angle := rng.randf_range(0.0, TAU)
		# A few leaves follow the group's lean; the rest fan out irregularly.
		if blade % 4 == 0:
			angle = float(group) * 2.16 + rng.randf_range(-0.5, 0.5)
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var root := roots[group] + direction * rng.randf_range(0.0, 0.025)
		var height: float
		var reach: float
		var half_width: float
		if kind == 0:
			height = rng.randf_range(0.075, 0.145)
			reach = rng.randf_range(0.065, 0.105)
			half_width = rng.randf_range(0.011, 0.018)
		elif kind == 1:
			height = rng.randf_range(0.17, 0.335)
			reach = rng.randf_range(0.085, 0.190)
			half_width = rng.randf_range(0.016, 0.028)
		else:
			height = rng.randf_range(0.31, 0.59)
			reach = rng.randf_range(0.10, 0.245)
			half_width = rng.randf_range(0.010, 0.019)
		# Outer leaves of each group are shorter; tall blades break the top outline.
		if blade % 5 == 0:
			height *= 0.72
			reach *= 1.05
		_add_leaf(data, root, angle, height, reach, half_width,
			kind, rng.randf_range(-0.32, 0.32), rng.randf())
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(data.vertices)
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(data.normals)
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array(data.uvs)
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray(data.colors)
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(data.indices)
	var mesh := ArrayMesh.new()
	mesh.resource_name = ["Soft_short_grass", "Arching_meadow_tussock", "Tall_meadow_grass"][kind]
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _add_leaf(data: Dictionary, root: Vector3, angle: float,
		height: float, reach: float, half_width: float, kind: int,
		twist: float, tint: float) -> void:
	var base: int = data.vertices.size()
	var direction := Vector3(cos(angle), 0.0, sin(angle))
	var ring_t := [0.0, 0.28, 0.58, 0.84]
	# Broad, rounded middle sections narrow only close to the drooping tip.
	var widths := [0.22, 0.88, 1.0, 0.55]
	var heights: Array
	if kind == 0:
		heights = [0.0, 0.61, 1.0, 0.93]
	elif kind == 1:
		heights = [0.0, 0.40, 0.83, 1.0]
	else:
		heights = [0.0, 0.37, 0.75, 1.0]
	for ring in 4:
		var t: float = ring_t[ring]
		var leaf_angle := angle + twist * t
		var side := Vector3(-sin(leaf_angle), 0.0, cos(leaf_angle))
		# The low mat arches early; the taller grass stays upright near its base.
		var horizontal := pow(t, 1.35 if kind == 0 else 1.8) * reach
		var center := root + direction * horizontal + Vector3.UP * float(heights[ring]) * height
		var width: float = half_width * float(widths[ring])
		var front_normal := (Vector3.UP * 0.86 - direction * 0.34).normalized()
		for column in 3:
			var across := float(column - 1)
			# A shallow fold gives the solid blade a soft central facet.
			var ridge := width * 0.15 if column == 1 and ring > 0 else 0.0
			data.vertices.append(center + side * width * across + Vector3.UP * ridge)
			data.normals.append((front_normal + side * across * 0.12).normalized())
			data.uvs.append(Vector2(float(column) * 0.5, t))
			data.colors.append(Color(clampf(tint + (0.04 if column == 1 else -0.02), 0.0, 1.0), 0.0, 0.0, 1.0))
		if ring > 0:
			var previous := base + (ring - 1) * 3
			var current := base + ring * 3
			for column in 2:
				data.indices.append_array([previous + column, current + column, previous + column + 1,
					previous + column + 1, current + column, current + column + 1])
	var tip_height: float = [0.75, 0.90, 0.95][kind]
	data.vertices.append(root + direction * reach + Vector3.UP * height * tip_height)
	data.normals.append((Vector3.UP * 0.86 - direction * 0.34).normalized())
	data.uvs.append(Vector2(0.5, 1.0))
	data.colors.append(Color(tint, 0.0, 0.0, 1.0))
	var tip := base + 12
	data.indices.append_array([base + 9, tip, base + 10, base + 10, tip, base + 11])
