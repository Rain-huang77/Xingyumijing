@tool
extends EditorScenePostImport
## 在导入时保留斜视地面纹理细节，编辑器与游戏使用相同材质。

func _post_import(scene: Node) -> Object:
	_set_terrain_filter(scene)
	return scene


func _set_terrain_filter(node: Node) -> void:
	if node is MeshInstance3D and node.mesh != null:
		for surface in range(node.mesh.get_surface_count()):
			var material := node.get_active_material(surface) as BaseMaterial3D
			if material != null:
				material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	for child in node.get_children():
		_set_terrain_filter(child)
