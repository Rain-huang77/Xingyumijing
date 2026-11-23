extends Node
## Camera-facing walls fade visually; physical walls and saved furniture never change.

const FADE_SECONDS := 0.55
const WALL_NORMALS := {"front": Vector3(0, 0, 1), "back": Vector3(0, 0, -1),
	"left": Vector3(-1, 0, 0), "right": Vector3(1, 0, 0)}
const ROOF_IDS := [1, 2, 3, 4, 8, 22]
const WALL_IDS := [5, 6, 7, 9, 11, 12, 15, 16, 23]
var _cottage: Node3D
var _meshes: Dictionary = {"roof": [], "front": [], "back": [], "left": [], "right": []}
var _progress: Dictionary = {"roof": 0.0, "front": 0.0, "back": 0.0, "left": 0.0, "right": 0.0}
var _hidden: Dictionary = {"roof": false, "front": false, "back": false, "left": false, "right": false}
var _active := false


func initialize(cottage: Node3D, visual: Node3D, fixed: Node3D) -> void:
	_cottage = cottage
	# Evaluate after the orbit camera has updated its final orientation.
	process_priority = 110
	for node in visual.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var extras: Dictionary = mesh.get_meta("extras", {})
		var id := int(extras.get("asset_id", -1))
		if id in ROOF_IDS or (id == 12 and str(mesh.name).contains("山墙")):
			_register("roof", mesh)
		elif id in WALL_IDS:
			_partition_walls(mesh)
	# Door leaf keeps its hinge and collision; only its rendering follows the front wall.
	var leaf := visual.find_child("XYV2_DoorLeaf", true, false) as MeshInstance3D
	if leaf != null:
		_register("front", leaf)
	for node in fixed.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if str(mesh.name).contains("灯"):
			_register("back", mesh)
		else:
			_partition_walls(mesh)


func _register(group: String, mesh: MeshInstance3D) -> void:
	mesh.set_meta("dollhouse_original_shadow", mesh.cast_shadow)
	_meshes[group].append(mesh)


func _wall_for_point(point: Vector3) -> String:
	# Closest exterior plane; this also classifies window frames and corner trim.
	var x_distance := absf(absf(point.x) - 2.0)
	var z_distance := absf(absf(point.z) - 1.5)
	if x_distance < z_distance:
		return "right" if point.x > 0 else "left"
	return "front" if point.z > 0 else "back"


func _partition_walls(source: MeshInstance3D) -> void:
	var relative := _cottage.global_transform.affine_inverse() * source.global_transform
	# Classify connected pieces as a whole. Classifying individual triangles cuts
	# bevels and irregular corner stones into floating fragments when a wall fades.
	var piece_sides := _connected_piece_sides(source, relative)
	var partitions: Dictionary = {}
	for surface in source.mesh.get_surface_count():
		var arrays := source.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if indices.is_empty():
			for index in vertices.size():
				indices.append(index)
		var groups: Dictionary = {}
		for index in range(0, indices.size(), 3):
			var side: String = piece_sides[_vertex_key(vertices[indices[index]])]
			if not groups.has(side):
				groups[side] = PackedInt32Array()
			var subset: PackedInt32Array = groups[side]
			subset.append_array(indices.slice(index, index + 3))
			groups[side] = subset
		for side in groups:
			if not partitions.has(side):
				partitions[side] = ArrayMesh.new()
			var subset_arrays := arrays.duplicate()
			subset_arrays[Mesh.ARRAY_INDEX] = groups[side]
			var part := partitions[side] as ArrayMesh
			part.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, subset_arrays)
			part.surface_set_material(part.get_surface_count() - 1, source.get_active_material(surface))
	for side in partitions:
		var part := MeshInstance3D.new()
		part.name = "Cutaway_" + side
		part.mesh = partitions[side]
		part.cast_shadow = source.cast_shadow
		part.layers = source.layers
		source.add_child(part)
		_register(side, part)
	# Children are visible independently of whether the source has a mesh.
	source.mesh = null


func _vertex_key(point: Vector3) -> Vector3i:
	return Vector3i(roundi(point.x * 100000), roundi(point.y * 100000), roundi(point.z * 100000))


func _connected_piece_sides(source: MeshInstance3D, relative: Transform3D) -> Dictionary:
	var adjacent: Dictionary = {}
	var positions: Dictionary = {}
	for surface in source.mesh.get_surface_count():
		var arrays := source.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if indices.is_empty():
			for i in vertices.size():
				indices.append(i)
		for i in range(0, indices.size(), 3):
			var keys: Array[Vector3i] = []
			for j in 3:
				var position := vertices[indices[i + j]]
				var key := _vertex_key(position)
				keys.append(key)
				positions[key] = relative * position
				if not adjacent.has(key):
					adjacent[key] = []
			for j in 3:
				adjacent[keys[j]].append(keys[(j + 1) % 3])
				adjacent[keys[(j + 1) % 3]].append(keys[j])
	var sides: Dictionary = {}
	var visited: Dictionary = {}
	for key in adjacent:
		if visited.has(key):
			continue
		var stack: Array = [key]
		var component: Array = []
		visited[key] = true
		var bounds := AABB(positions[key], Vector3.ZERO)
		while not stack.is_empty():
			var current: Vector3i = stack.pop_back()
			component.append(current)
			bounds = bounds.expand(positions[current])
			for neighbor in adjacent[current]:
				if not visited.has(neighbor):
					visited[neighbor] = true
					stack.append(neighbor)
		var side := _wall_for_point(bounds.get_center())
		for vertex in component:
			sides[vertex] = side
	return sides


func _process(delta: float) -> void:
	if not is_instance_valid(_cottage):
		return
	var player := _cottage.get_parent().get_node_or_null("Player") as Node3D
	var camera := _cottage.get_viewport().get_camera_3d()
	if player == null or camera == null:
		return
	var position_local := _cottage.to_local(player.global_position)
	var margin := 0.10 if _active else 0.0
	_active = player.get("is_fp") != true and absf(position_local.x) < 1.90 + margin and absf(position_local.z) < 1.40 + margin and position_local.y > 0.1 and position_local.y < 4.5
	_hidden.roof = _active
	# An orthographic view has parallel rays: use orientation, not camera displacement.
	var to_camera := camera.global_basis.z if camera.projection == Camera3D.PROJECTION_ORTHOGONAL else camera.global_position - player.global_position
	to_camera = (_cottage.global_basis.inverse() * to_camera) * Vector3(1, 0, 1)
	to_camera = to_camera.normalized()
	for side in WALL_NORMALS:
		var facing: float = (WALL_NORMALS[side] as Vector3).dot(to_camera)
		# A small hysteresis band avoids flicker when orbiting exactly along a wall.
		_hidden[side] = _active and facing > (0.08 if _hidden[side] else 0.16)
	for group in _meshes:
		var progress := move_toward(float(_progress[group]), 1.0 if _hidden[group] else 0.0, delta / FADE_SECONDS)
		_progress[group] = progress
		var alpha := smoothstep(0.0, 1.0, progress)
		for mesh: MeshInstance3D in _meshes[group]:
			mesh.visible = progress < 1.0
			mesh.transparency = alpha
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if progress > 0.01 else int(mesh.get_meta("dollhouse_original_shadow"))


func get_view_state() -> Dictionary:
	return {"active": _active, "hidden": _hidden.duplicate(), "progress": _progress.duplicate()}
