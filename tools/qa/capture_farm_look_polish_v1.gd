extends SceneTree
## 观感精修 v1 挂载后 GPU 窗口截图。只写 种田，不散桌面。不要无头。

const SHOT_DIR_NAME := "farm_look_polish_v1"

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 900))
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
	for i in range(120):
		await process_frame
	farm.set_process(false)
	var cam := farm.get_node_or_null("Camera3D") as Camera3D
	if cam == null:
		push_error("Camera3D missing")
		quit(2)
		return

	var desk := _desk_shot_dir()
	DirAccess.make_dir_recursive_absolute(desk)
	_write_audit(farm, desk)

	if "plots" in farm and farm.plots.size() >= 5 and farm.has_method("_refresh_plot"):
		farm.plots[0]["state"] = "bare"
		farm.plots[1]["state"] = "cleared"
		farm.plots[2]["state"] = "tilled"
		farm.plots[3]["state"] = "wet"
		farm.plots[4]["state"] = "sprout"
		for i in range(5):
			farm.call("_refresh_plot", farm.plots[i])

	var cabin := farm.get_node_or_null("Cabin") as Node3D
	var pond := farm.get_node_or_null("Pond") as Node3D
	var gate := farm.get_node_or_null("farm_socket_gate_town") as Node3D
	var cabin_pos := Vector3(-4, 0, -6)
	var pond_pos := Vector3(11.5, 0, 4.5)
	var gate_pos := Vector3(3, 0, 10)
	if cabin != null:
		cabin_pos = cabin.global_position
	if pond != null:
		pond_pos = pond.global_position
	if gate != null:
		gate_pos = gate.global_position

	var tree_look := Vector3(-6.5, 1.8, -1.5)
	var decor := farm.get_node_or_null("Decor")
	if decor != null:
		var tree_n := decor.get_node_or_null("TreeA")
		if tree_n is Node3D:
			tree_look = (tree_n as Node3D).global_position + Vector3(0, 1.8, 0)

	var shots: Array = [
		{"name": "01_overview_wide.png", "look": Vector3(3.0, 0.4, 2.0), "yaw": 45.0, "pitch": -50.0, "size": 28.0, "dist": 36.0},
		{"name": "02_walk_size12.png", "look": Vector3(3.0, 0.4, 1.5), "yaw": 45.0, "pitch": -50.0, "size": 12.0, "dist": 18.0},
		{"name": "03_corners_alt.png", "look": Vector3(3.0, 0.4, 2.0), "yaw": -45.0, "pitch": -50.0, "size": 22.0, "dist": 28.0},
		{"name": "04_tree_canopy.png", "look": tree_look, "yaw": 45.0, "pitch": -18.0, "size": 5.5, "dist": 10.0},
		{"name": "05_tree_canopy_close.png", "look": tree_look, "yaw": 120.0, "pitch": -12.0, "size": 4.5, "dist": 8.0},
		{"name": "06_pond_lilypad_reed.png", "look": pond_pos + Vector3(0.0, 0.4, 0.0), "yaw": 45.0, "pitch": -35.0, "size": 6.0, "dist": 10.0},
		{"name": "07_pond_shore_rocks.png", "look": pond_pos + Vector3(-0.6, 0.3, 0.2), "yaw": 70.0, "pitch": -22.0, "size": 5.0, "dist": 9.0},
		{"name": "08_grass_flowers.png", "look": Vector3(0.5, 0.2, 5.5), "yaw": 50.0, "pitch": -28.0, "size": 6.0, "dist": 10.0},
		{"name": "09_grass_tufts_corner.png", "look": Vector3(-8.0, 0.2, -10.0), "yaw": 35.0, "pitch": -30.0, "size": 8.0, "dist": 12.0},
		{"name": "10_plots_five_states.png", "look": Vector3(3.0, 0.0, 1.5), "yaw": 45.0, "pitch": -78.0, "size": 7.5, "dist": 10.0},
		{"name": "11_plots_oblique.png", "look": Vector3(3.0, 0.0, 1.5), "yaw": 45.0, "pitch": -50.0, "size": 8.0, "dist": 14.0},
		{"name": "12_cabin_ridge.png", "look": cabin_pos + Vector3(0.0, 2.6, 0.0), "yaw": 45.0, "pitch": -22.0, "size": 6.0, "dist": 10.0},
		{"name": "13_cabin_side_ridge.png", "look": cabin_pos + Vector3(0.0, 2.2, 0.0), "yaw": 110.0, "pitch": -15.0, "size": 5.5, "dist": 9.0},
		{"name": "14_gate_town.png", "look": gate_pos + Vector3(0.0, 1.4, 0.0), "yaw": 180.0, "pitch": -18.0, "size": 6.0, "dist": 9.0},
		{"name": "15_distant_trees.png", "look": Vector3(3.0, 0.6, 2.0), "yaw": 45.0, "pitch": -40.0, "size": 36.0, "dist": 40.0},
	]
	var viewport := root.get_viewport()
	if viewport != null:
		viewport.size = Vector2i(1600, 900)
	for s in shots:
		_aim(cam, s)
		for j in range(24):
			await process_frame
		var tex: ViewportTexture = root.get_viewport().get_texture()
		if tex == null:
			push_error("POLISHQA viewport texture null for " + str(s["name"]))
			continue
		var img: Image = tex.get_image()
		if img == null:
			push_error("POLISHQA capture failed " + str(s["name"]))
			continue
		var dest := desk.path_join(str(s["name"]))
		img.save_png(dest)
		print("POLISHQA saved ", dest, " ", img.get_width(), "x", img.get_height())
	print("POLISHQA shots complete ", desk)
	quit(0)


func _desk_shot_dir() -> String:
	return OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP).path_join("grokbot工作目录").path_join("种田").path_join("xingyu_runtime_shots").path_join(SHOT_DIR_NAME)


func _aim(cam: Camera3D, s: Dictionary) -> void:
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = float(s["size"])
	cam.near = 0.05
	cam.far = 160.0
	var yaw := deg_to_rad(float(s["yaw"]))
	var pitch := deg_to_rad(float(s["pitch"]))
	var dist := float(s["dist"])
	var offset := Vector3(sin(yaw) * cos(pitch) * dist, -sin(pitch) * dist, cos(yaw) * cos(pitch) * dist)
	var look: Vector3 = s["look"]
	cam.global_position = look + offset
	cam.look_at(look, Vector3.UP)


func _write_audit(farm: Node, desk: String) -> void:
	var report := PackedStringArray()
	_append_pos(farm, "Cabin", report)
	_append_pos(farm, "Pond", report)
	_append_pos(farm, "Ground", report)
	_append_pos(farm, "PathToTown", report)
	_append_pos(farm, "farm_socket_gate_town", report)
	_append_pos(farm, "GroundBackdrop", report)
	_append_pos(farm, "PathCabin", report)
	_append_pos(farm, "Fences", report)
	_append_pos(farm, "LookPolish", report)
	var polish := farm.get_node_or_null("LookPolish")
	if polish != null:
		report.append("LOOKPOLISH children=%d" % polish.get_child_count())
		var kinds := {"tree_distant": 0, "lilypad": 0, "reed": 0, "flower": 0, "tuft": 0, "shrub": 0, "rock": 0}
		for c in polish.get_children():
			var n := String(c.name)
			if n.begins_with("tree_distant"):
				kinds["tree_distant"] = int(kinds["tree_distant"]) + 1
			elif n.begins_with("lilypad_"):
				kinds["lilypad"] = int(kinds["lilypad"]) + 1
			elif n.begins_with("reed_"):
				kinds["reed"] = int(kinds["reed"]) + 1
			elif n.begins_with("flower"):
				kinds["flower"] = int(kinds["flower"]) + 1
			elif n.begins_with("tuft_"):
				kinds["tuft"] = int(kinds["tuft"]) + 1
			elif n.begins_with("shrub_"):
				kinds["shrub"] = int(kinds["shrub"]) + 1
			elif n.begins_with("rock_"):
				kinds["rock"] = int(kinds["rock"]) + 1
		report.append("LOOKPOLISH kinds=%s" % str(kinds))
	var plots := farm.get_node_or_null("Plots")
	if plots != null:
		report.append("PLOTS children=%d" % plots.get_child_count())
		var n00 := plots.get_node_or_null("farm_socket_plot_00")
		var n17 := plots.get_node_or_null("farm_socket_plot_17")
		if n00 is Node3D:
			report.append("PLOT00 pos=%s" % str((n00 as Node3D).global_position))
		if n17 is Node3D:
			report.append("PLOT17 pos=%s" % str((n17 as Node3D).global_position))
	if "plots" in farm:
		report.append("PLOT_RUNTIME_COUNT=%d" % farm.plots.size())
	var door := farm.get_node_or_null("Cabin/farm_socket_cabin_door")
	var bed := farm.get_node_or_null("Cabin/farm_socket_cabin_bed")
	var water := farm.get_node_or_null("Pond/farm_socket_pond_water")
	if door is Node3D:
		report.append("SOCKET_DOOR pos=%s" % str((door as Node3D).global_position))
	if bed is Node3D:
		report.append("SOCKET_BED pos=%s" % str((bed as Node3D).global_position))
	if water is Node3D:
		report.append("SOCKET_WATER pos=%s" % str((water as Node3D).global_position))
	_audit_node(farm.get_node_or_null("Cabin"), "Cabin", report)
	_audit_node(farm.get_node_or_null("Pond"), "Pond", report)
	_audit_node(farm.get_node_or_null("Ground"), "Ground", report)
	_audit_node(farm.get_node_or_null("GroundBackdrop"), "Backdrop", report)
	var decor := farm.get_node_or_null("Decor")
	if decor != null:
		for n in ["TreeA", "TreeB", "TreeC", "TreeD", "TreeE", "TreeF", "Stump"]:
			_audit_node(decor.get_node_or_null(n), n, report)
	_audit_node(farm.get_node_or_null("farm_socket_gate_town"), "Gate", report)
	if polish != null:
		var sample := ["tree_distant_0_a", "lilypad_0", "reed_0", "flower_0", "tuft_0", "rock_pond_0", "rock_cabin_0"]
		for n in sample:
			_audit_node(polish.get_node_or_null(n), n, report)
	var f := FileAccess.open(desk.path_join("material_audit.txt"), FileAccess.WRITE)
	if f != null:
		for line in report:
			f.store_line(line)
			print("POLISHQA AUDIT ", line)
		f.close()


func _append_pos(farm: Node, path: String, report: PackedStringArray) -> void:
	var n := farm.get_node_or_null(path)
	if n is Node3D:
		report.append("%s pos=%s rot_y=%.1f" % [path, str((n as Node3D).global_position), (n as Node3D).rotation_degrees.y])
	else:
		report.append("%s MISSING" % path)


func _audit_node(root: Node, label: String, report: PackedStringArray) -> void:
	if root == null:
		report.append("%s MISSING" % label)
		return
	_walk_meshes(root, label, report)


func _walk_meshes(n: Node, label: String, report: PackedStringArray) -> void:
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
		report.append("%s/%s override=%s mat=%s" % [label, str(mi.get_path()), mi.material_override != null, desc])
	for c in n.get_children():
		_walk_meshes(c, label, report)
