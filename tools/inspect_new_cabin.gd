extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene := load("res://assets/art/hd2d/farm/mesh/farm_mesh_cabin_tripo.glb") as PackedScene
	if scene == null:
		push_error("new cabin scene missing")
		quit(1)
		return
	var model := scene.instantiate() as Node3D
	root.add_child(model)
	print("CABIN_ROOT ", model.name, " children=", model.get_child_count())
	for node in model.find_children("*", "", true, false):
		if node is Node3D:
			print("CABIN_NODE ", node.get_path(), " type=", node.get_class())
	var bounds := AABB()
	var first := true
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var box: AABB = mesh.transform * mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	print("CABIN_BOUNDS ", bounds)
	model.free()
	quit(0)
