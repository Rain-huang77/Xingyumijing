extends SceneTree
## After importing the cabin GLB, rebuild its static collision without a second box.

const MODEL := "res://assets/art/hd2d/farm/mesh/farm_mesh_cabin_tripo.glb"
const OUTPUT := "res://assets/art/hd2d/farm/mesh/farm_cabin_collision.res"

func _initialize() -> void:
	_build.call_deferred()


func _build() -> void:
	var scene := load(MODEL) as PackedScene
	if scene == null:
		push_error("Import the new cabin before building collision")
		quit(1)
		return
	var model := scene.instantiate() as Node3D
	root.add_child(model)
	var faces := PackedVector3Array()
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var instance := child as MeshInstance3D
		var transform_to_model := model.global_transform.affine_inverse() * instance.global_transform
		var mesh_faces := instance.mesh.get_faces()
		for index in range(mesh_faces.size()):
			mesh_faces[index] = transform_to_model * mesh_faces[index]
		faces.append_array(mesh_faces)
	if faces.is_empty():
		push_error("Cabin model has no collision faces")
		quit(1)
		return
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var result := ResourceSaver.save(shape, OUTPUT)
	print("CABIN_COLLISION_BUILT faces=", faces.size() / 3, " error=", result)
	model.queue_free()
	quit(0 if result == OK else 1)
