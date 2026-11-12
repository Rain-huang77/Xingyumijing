extends SceneTree
## 屋塘树 albedo v1 挂载后截图（只写 种田，不散桌面）
const OUT_REL := "res://docs/build/qa/farm_tex_v1/"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var clock := root.get_node_or_null("GameClock")
	if clock != null:
		clock.set("minute", 12.0 * 60.0)
	var packed: PackedScene = load("res://scenes/farm/farm.tscn") as PackedScene
	if packed == null:
		push_error("farm.tscn missing")
		quit(1)
		return
	var farm := packed.instantiate() as Node3D
	root.add_child(farm)
	for i in range(60):
		await process_frame
	farm.set_process(false)
	_audit(farm)
	var cam := farm.get_node("Camera3D") as Camera3D
	var shots: Array = [
		{"name": "farm_overview_size26.png", "look": Vector3(3.2, 0.0, 2.0), "yaw": 45.0, "pitch": -50.0, "size": 26.0, "dist": 16.0},
		{"name": "farm_walk_size12.png", "look": Vector3(3.2, 0.0, 2.0), "yaw": 45.0, "pitch": -50.0, "size": 12.0, "dist": 16.0},
		{"name": "farm_cabin_close.png", "look": Vector3(-3.0, 0.8, -5.0), "yaw": 45.0, "pitch": -30.0, "size": 7.0, "dist": 12.0},
		{"name": "farm_cabin_facade.png", "look": Vector3(-3.0, 1.0, -5.2), "yaw": 25.0, "pitch": -22.0, "size": 5.5, "dist": 9.0},
		{"name": "farm_pond_close.png", "look": Vector3(10.0, 0.3, 3.5), "yaw": 45.0, "pitch": -40.0, "size": 6.0, "dist": 10.0},
		{"name": "farm_tree_stump_close.png", "look": Vector3(-6.5, 1.2, -1.5), "yaw": 45.0, "pitch": -25.0, "size": 6.0, "dist": 10.0},
		{"name": "farm_cabin_pond.png", "look": Vector3(3.0, 0.6, -1.0), "yaw": 45.0, "pitch": -40.0, "size": 16.0, "dist": 16.0},
		{"name": "farm_plots_topdown.png", "look": Vector3(3.0, 0.0, 1.5), "yaw": 45.0, "pitch": -78.0, "size": 7.5, "dist": 10.0},
	]
	var abs_out := ProjectSettings.globalize_path(OUT_REL)
	DirAccess.make_dir_recursive_absolute(abs_out)
	var desk := OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP).path_join("grokbot工作目录").path_join("种田").path_join("xingyu_runtime_shots").path_join("farm_tex_v1")
	DirAccess.make_dir_recursive_absolute(desk)
	var viewport := root.get_viewport()
	if viewport != null:
		viewport.size = Vector2i(1600, 900)
	for s in shots:
		_aim(cam, s)
		for j in range(20):
			await process_frame
		var tex: ViewportTexture = root.get_viewport().get_texture()
		if tex == null:
			push_error("TEXQA viewport texture null for " + str(s["name"]))
			continue
		var img: Image = tex.get_image()
		if img == null:
			push_error("TEXQA capture failed " + str(s["name"]))
			continue
		img.save_png(abs_out.path_join(str(s["name"])))
		img.save_png(desk.path_join(str(s["name"])))
		print("TEXQA saved ", desk.path_join(str(s["name"])), " ", img.get_width(), "x", img.get_height())
	print("TEXQA shots complete")
	quit(0)

func _aim(cam: Camera3D, s: Dictionary) -> void:
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = float(s["size"])
	cam.near = 0.05
	cam.far = 80.0
	var yaw := deg_to_rad(float(s["yaw"]))
	var pitch := deg_to_rad(float(s["pitch"]))
	var dist := float(s["dist"])
	var offset := Vector3(sin(yaw) * cos(pitch) * dist, -sin(pitch) * dist, cos(yaw) * cos(pitch) * dist)
	var look: Vector3 = s["look"]
	cam.global_position = look + offset
	cam.look_at(look, Vector3.UP)

func _audit(farm: Node) -> void:
	var report := PackedStringArray()
	_audit_node(farm.get_node_or_null("Cabin"), "Cabin", report)
	_audit_node(farm.get_node_or_null("Pond"), "Pond", report)
	var decor := farm.get_node_or_null("Decor")
	if decor != null:
		for n in ["TreeA", "TreeB", "TreeC", "TreeD", "TreeE", "TreeF", "Stump"]:
			_audit_node(decor.get_node_or_null(n), n, report)
	var plots := farm.get_node_or_null("Plots")
	if plots != null:
		report.append("PLOTS children=%d" % plots.get_child_count())
	var desk := OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP).path_join("grokbot工作目录").path_join("种田").path_join("xingyu_runtime_shots").path_join("farm_tex_v1")
	DirAccess.make_dir_recursive_absolute(desk)
	var f := FileAccess.open(desk.path_join("material_audit.txt"), FileAccess.WRITE)
	if f != null:
		for line in report:
			f.store_line(line)
			print("TEXQA AUDIT ", line)
		f.close()

func _audit_node(root: Node, label: String, report: PackedStringArray) -> void:
	if root == null:
		report.append("%s MISSING" % label)
		return
	var count := 0
	_walk_meshes(root, label, report, count)

func _walk_meshes(n: Node, label: String, report: PackedStringArray, _c: int) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var mat: Material = mi.material_override
		if mat == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
			mat = mi.get_active_material(0)
		var desc := "none"
		if mat is StandardMaterial3D:
			var sm := mat as StandardMaterial3D
			var tex_name := "no-tex"
			if sm.albedo_texture != null:
				tex_name = sm.albedo_texture.resource_path
			desc = "std vcol=%s filter=%s albedo=%s tex=%s" % [
				str(sm.vertex_color_use_as_albedo),
				str(sm.texture_filter),
				str(sm.albedo_color),
				tex_name,
			]
		elif mat != null:
			desc = mat.get_class()
		report.append("%s/%s override=%s mat=%s" % [label, mi.get_path(), mi.material_override != null, desc])
	for c in n.get_children():
		_walk_meshes(c, label, report, 0)
