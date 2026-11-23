extends SceneTree
## Build matching static collision and ground the existing farm layout once.

const DIR := "res://assets/art/hd2d/farm/mesh/farm_mesh_island_f757/"

func _initialize() -> void:
	_build.call_deferred()


func _build() -> void:
	var packed := load(DIR + "farm_island.glb") as PackedScene
	if packed == null:
		quit(1)
		return
	var model := packed.instantiate() as Node3D
	root.add_child(model)
	var faces := PackedVector3Array()
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var relative := model.global_transform.affine_inverse() * mi.global_transform
		var vertices := mi.mesh.get_faces()
		for i in range(vertices.size()):
			vertices[i] = relative * vertices[i]
		faces.append_array(vertices)
	var collision := ConcavePolygonShape3D.new()
	collision.set_faces(faces)
	# The supplied open beach skirt contains downward-facing polygons.
	# Match the material's double-sided rendering without changing source topology.
	collision.backface_collision = true
	if ResourceSaver.save(collision, DIR + "farm_island_collision.res") != OK:
		quit(1)
		return
	print("ISLAND_COLLISION_BUILT triangles=", faces.size()/3)
	model.free()
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "farm_island_layout.json"))
	var farm_path := "res://scenes/farm/farm.tscn"
	var farm := (load(farm_path) as PackedScene).instantiate() as Node3D
	root.add_child(farm)
	var text := FileAccess.get_file_as_string(farm_path)
	text = _set_y(text, "Cabin", ".", float(layout.cabin_y))
	text = _set_y(text, "Player", ".", float(layout.player_y))
	for info in layout.trees:
		var tree := farm.get_node("Trees/" + str(info.name)) as Node3D
		var bottom := INF
		for mesh_node in tree.find_children("*", "MeshInstance3D", true, false):
			var instance := mesh_node as MeshInstance3D
			bottom = minf(bottom, (instance.global_transform * instance.get_aabb()).position.y)
		var new_y := tree.position.y + float(info.height) - bottom - 0.025
		text = _set_y(text, str(info.name), "Trees", new_y)
	text = text.replace('[ext_resource type="PackedScene" uid="uid://b1lyqptkje5jy" path="res://assets/art/hd2d/farm/mesh/farm_mesh_ground_hills.glb" id="30_terrain"]',
		'[ext_resource type="PackedScene" path="res://scenes/farm/farm_island.tscn" id="30_terrain"]')
	if not 'id="33_ocean"' in text:
		text = text.replace('[sub_resource type="ProceduralSkyMaterial"', '[ext_resource type="PackedScene" path="res://scenes/farm/farm_ocean.tscn" id="33_ocean"]\n\n[sub_resource type="ProceduralSkyMaterial"')
		text = text.replace('[node name="farm_nav_region"', '[node name="Ocean" parent="." instance=ExtResource("33_ocean")]\n\n[node name="farm_nav_region"')
	var file := FileAccess.open(farm_path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	farm.free()
	quit(0)


func _set_y(text: String, node_name: String, parent_path: String, y: float) -> String:
	var pattern := RegEx.new()
	pattern.compile('(?m)(\\[node name="' + node_name + '"[^\\n]*parent="' + parent_path.replace(".", "\\.") + '"[^\\n]*\\]\\r?\\n)transform = Transform3D\\(([^)]+)\\)')
	var found := pattern.search(text)
	if found == null:
		push_error("Cannot ground node " + node_name)
		return text
	var values := found.get_string(2).split(", ")
	values[10] = str(y)
	return text.substr(0, found.get_start()) + found.get_string(1) + "transform = Transform3D(" + ", ".join(values) + ")" + text.substr(found.get_end())
