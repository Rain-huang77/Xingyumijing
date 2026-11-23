@tool
extends MeshInstance3D
## Dense around the island, progressively coarser offshore. A uniform 4 km
## plane cannot resolve short waves without millions of unnecessary vertices.

static var _shared_mesh: ArrayMesh


func _ready() -> void:
	if _shared_mesh == null:
		_shared_mesh = _build_mesh()
	mesh = _shared_mesh


static func _coordinates() -> PackedFloat32Array:
	var positive := PackedFloat32Array([0.0])
	for region in [Vector3(0.0, 96.0, 0.5), Vector3(96.0, 192.0, 2.0),
		Vector3(192.0, 512.0, 8.0), Vector3(512.0, 2000.0, 48.0)]:
		var x: float = region.x + region.z
		while x < region.y:
			positive.append(x)
			x += region.z
		positive.append(region.y)
	var coordinates := PackedFloat32Array()
	for i in range(positive.size() - 1, 0, -1):
		coordinates.append(-positive[i])
	coordinates.append_array(positive)
	return coordinates


static func _build_mesh() -> ArrayMesh:
	var coordinates := _coordinates()
	var count := coordinates.size()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	vertices.resize(count * count)
	normals.resize(count * count)
	tangents.resize(count * count * 4)
	uvs.resize(count * count)
	indices.resize((count - 1) * (count - 1) * 6)
	for z in count:
		for x in count:
			var index := z * count + x
			vertices[index] = Vector3(coordinates[x], 0.0, coordinates[z])
			normals[index] = Vector3.UP
			tangents[index * 4] = 1.0
			tangents[index * 4 + 3] = 1.0
			uvs[index] = Vector2(coordinates[x], coordinates[z]) / 4000.0 + Vector2(0.5, 0.5)
	var index := 0
	for z in count - 1:
		for x in count - 1:
			var a := z * count + x
			indices[index] = a
			indices[index + 1] = a + 1
			indices[index + 2] = a + count
			indices[index + 3] = a + 1
			indices[index + 4] = a + count + 1
			indices[index + 5] = a + count
			index += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result
