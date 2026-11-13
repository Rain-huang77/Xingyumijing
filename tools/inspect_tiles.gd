extends SceneTree
## 检测瓦片 GLB 的尺寸/原点/贴图，为拼接地面提供依据。
## 用法：godot --headless --path <工程> -s res://tools/inspect_tiles.gd


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for path in ["res://assets/art/tiles/tile_grass.glb", "res://assets/art/tiles/tile_dirt.glb"]:
		var packed: PackedScene = load(path) as PackedScene
		if packed == null:
			print("LOAD FAIL: ", path)
			continue
		var inst := packed.instantiate() as Node3D
		root.add_child(inst)
		var aabb := _combined_aabb(inst)
		var fname := String(path).get_file()
		print("[%s] 节点数=%d 尺寸=(%.2f, %.2f, %.2f) 米  AABB位置min=(%.2f,%.2f,%.2f) max=(%.2f,%.2f,%.2f)" % [
			fname, _count_nodes(inst),
			aabb.size.x, aabb.size.y, aabb.size.z,
			aabb.position.x, aabb.position.y, aabb.position.z,
			aabb.position.x + aabb.size.x, aabb.position.y + aabb.size.y, aabb.position.z + aabb.size.z,
		])
		_list_materials(inst)
		inst.queue_free()
	quit(0)


func _combined_aabb(n: Node) -> AABB:
	var result := AABB()
	var first := true
	var stack: Array = [n]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			var rel: AABB = mi.get_aabb()
			var xform := _global_xform(mi)
			var corners := [
				rel.position, rel.position + Vector3(rel.size.x, 0, 0),
				rel.position + Vector3(0, rel.size.y, 0), rel.position + Vector3(rel.size.x, rel.size.y, 0),
				rel.position + Vector3(0, 0, rel.size.z), rel.position + Vector3(rel.size.x, 0, rel.size.z),
				rel.position + Vector3(0, rel.size.y, rel.size.z), rel.position + rel.size,
			]
			for c: Vector3 in corners:
				var wc: Vector3 = xform * c
				if first:
					result = AABB(wc, Vector3.ONE * 0.001)
					result.position = wc
					first = false
				else:
					result = result.expand(wc)
		for ch in cur.get_children():
			stack.append(ch)
	return result


func _global_xform(mi: MeshInstance3D) -> Transform3D:
	var t := mi.transform
	var cur: Node = mi.get_parent()
	while cur != null and cur is Node3D:
		t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t


func _count_nodes(n: Node) -> int:
	var c := 1
	for ch in n.get_children():
		c += _count_nodes(ch)
	return c


func _list_materials(n: Node) -> void:
	var seen := {}
	var stack: Array = [n]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			for i in mi.mesh.get_surface_count():
				var mat := mi.mesh.surface_get_material(i)
				if mat != null and not seen.has(mat):
					seen[mat] = true
					var tex_info := "无贴图"
					if mat is StandardMaterial3D and (mat as StandardMaterial3D).albedo_texture != null:
						var t := (mat as StandardMaterial3D).albedo_texture
						tex_info = "贴图 %dx%d" % [t.get_width(), t.get_height()]
					print("    材质:", mat.resource_name, " (", tex_info, ")")
		for ch in cur.get_children():
			stack.append(ch)
