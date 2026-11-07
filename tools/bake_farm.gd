extends SceneTree
## 一次性烘焙工具：把 farm._ready 的运行时生成结果（田台/GLB/田块）固化进 farm.tscn，
## 让编辑器工作台里能看到并直接微调地图。烘焙后运行时因防重护栏自动跳过再生成。
## 用法：godot --headless --path <工程> -s res://tools/bake_farm.gd
## Player / HUD 子树不烘焙（player.gd 已 @tool 自带编辑器预览；HUD 本身是静态场景）。


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed: PackedScene = load("res://scenes/farm/farm.tscn") as PackedScene
	if packed == null:
		push_error("farm.tscn missing")
		quit(1)
		return
	var farm := packed.instantiate() as Node3D
	root.add_child(farm)
	for i in range(6):
		await process_frame # 等 _ready 的生成逻辑跑完

	_own(farm, farm)

	var out := PackedScene.new()
	var err := out.pack(farm)
	if err != OK:
		push_error("pack failed: %s" % error_string(err))
		quit(1)
		return
	err = ResourceSaver.save(out, "res://scenes/farm/farm.tscn")
	if err == OK:
		print("[bake_farm] 已烘焙写入 farm.tscn（FieldPad/GLB/18 田块含 plot_state 元数据）")
	else:
		push_error("save failed: %s" % error_string(err))
	quit(0 if err == OK else 1)


## 递归设置 owner（Pack 只收录 owner 指向场景根的节点）；跳过 Player / HUD 实例子树。
## 实例化场景（GLB）只记实例节点本身，不递归内部——否则内部节点会被显式烘焙进 tscn，
## 加载时与 GLB 自动实例化的节点重名冲突（geometry_0 冲突弹窗的根源）。
func _own(n: Node, scene_root: Node) -> void:
	for c in n.get_children():
		if c.name == "Player" or c.name == "HUD":
			continue
		c.owner = scene_root
		if c.scene_file_path == "":
			_own(c, scene_root)
