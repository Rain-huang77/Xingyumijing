extends SceneTree
## Bake only the original lantern glass panels; never change the cabin GLB.

const SPEC := "res://assets/art/hd2d/farm/mesh/farm_cabin_lantern_glass.json"
const OUTPUT := "res://assets/art/hd2d/farm/mesh/farm_cabin_lantern_glass.res"


func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SPEC))
	var center := _vec3(data.lamp_center)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in data.vertices.size():
		var triangle: Array = data.vertices[i]
		var a := _vec3(triangle[0])
		var b := _vec3(triangle[1])
		var c := _vec3(triangle[2])
		var normal := (b - a).cross(c - a).normalized()
		# glTF uses counterclockwise triangles; Godot uses clockwise.
		for j in [0, 2, 1]:
			surface.set_normal(normal)
			var uv: Array = data.uv[i][j]
			surface.set_uv(Vector2(float(uv[0]), float(uv[1])))
			surface.add_vertex(_vec3(triangle[j]) - center + normal * 0.0015)
	var mesh := surface.commit()
	var error := ResourceSaver.save(mesh, OUTPUT)
	print("LANTERN_GLASS_BUILD_OK" if error == OK else "LANTERN_GLASS_BUILD_FAILED")
	quit(0 if error == OK else 1)


func _vec3(value: Array) -> Vector3:
	return Vector3(float(value[0]), float(value[1]), float(value[2]))
