@tool
extends EditorScenePostImport
## Apply the external PBR material so it remains editable in Godot.

func _post_import(scene: Node) -> Object:
	var material := load("res://assets/art/hd2d/farm/mesh/farm_mesh_island_f757/farm_island_pbr.tres") as Material
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		node.material_override = material
	return scene
