extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	change_scene_to_file("res://scenes/farm/farm.tscn")
	await process_frame
	await process_frame
	var cabin := current_scene.get_node("Cabin")
	for node in cabin.find_children("*", "", true, false):
		if node is CollisionObject3D or node is CollisionShape3D:
			print("CABIN_COLLISION_NODE ", node.get_path(), " type=", node.get_class(), " shape=", node.shape if node is CollisionShape3D else "")
	print("CABIN_POS ", cabin.position)
	quit(0)
