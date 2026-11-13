extends SceneTree
## 农场视觉清场（节点级，引擎序列化保证格式正确）：
## - 删除装饰容器：Decor（旧树/树桩）/ PathCabin / Fences / LookPolish（205 装饰）
## - 删除田块视觉子树：Visual（五态贴图 pad）/ Debris（只留 Marker 与 plot_state 元数据）
## - 清除所有 MeshInstance3D 的旧刷贴 material_override（瓦片回落 GLB 自带材质）
## - pack 保存（未引用的 ext_resource / sub_resource 自动消失）
## 用法：godot --headless --path <工程> -s res://tools/clean_farm_nodes.gd


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed: PackedScene = load("res://scenes/farm/farm.tscn") as PackedScene
	var farm := packed.instantiate() as Node3D
	root.add_child(farm)
	for i in range(4):
		await process_frame

	# 1) 删装饰容器
	for name_ in ["Decor", "PathCabin", "Fences", "LookPolish", "GroundBackdrop"]:
		var n := farm.get_node_or_null(NodePath(name_))
		if n != null:
			n.free()
			print("[clean_nodes] 已删容器: ", name_)

	# 2) 删田块视觉子树（Visual/Debris），保留 Marker
	var plots := farm.get_node_or_null("Plots")
	var pads := 0
	if plots != null:
		for body in plots.get_children():
			for child_name in ["Visual", "Debris"]:
				var c := body.get_node_or_null(NodePath(child_name))
				if c != null:
					c.free()
					pads += 1
	print("[clean_nodes] 已删田块视觉子树: ", pads)

	# 3) 清除残留 material_override（旧刷贴引用已删贴图）
	var overrides := 0
	var stack: Array = [farm]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and (cur as MeshInstance3D).material_override != null:
			(cur as MeshInstance3D).material_override = null
			overrides += 1
		for ch in cur.get_children():
			stack.append(ch)
	print("[clean_nodes] 已清 material_override: ", overrides)

	for i in range(4):
		await process_frame

	# 4) 提交 pack（未引用的 ext/sub 资源自动消失）
	_own(farm, farm)
	var out := PackedScene.new()
	var err := out.pack(farm)
	if err == OK:
		err = ResourceSaver.save(out, "res://scenes/farm/farm.tscn")
	print("[clean_nodes] 保存结果: ", "OK" if err == OK else error_string(err))
	quit(0 if err == OK else 1)


func _own(n: Node, scene_root: Node) -> void:
	for c in n.get_children():
		if c.name == "Player" or c.name == "HUD":
			continue
		c.owner = scene_root
		if c.scene_file_path == "":
			_own(c, scene_root)
