extends SceneTree
## QA 分镜截图（多机位）：总览+HUD / 田格斜俯 / 田格俯视 / 屋塘三角 / 小屋 / 水塘 / 镇口 / 角色比例 / 锄地动作
## Godot_v4.7 --path <proj> -s res://tools/capture_farm_qa.gd

const OUT_REL := "res://docs/build/qa/farm_p0_runtime/"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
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
	for i in range(90):
		await process_frame
	## QA：露出五态贴图；sprout 只靠贴图里的苗，不叠 3D 苗块
	if farm.plots.size() >= 15:
		farm.plots[12]["state"] = "tilled"
		farm.plots[13]["state"] = "wet"
		farm.plots[14]["state"] = "sprout"
		farm._refresh_plot(farm.plots[12])
		farm._refresh_plot(farm.plots[13])
		farm._refresh_plot(farm.plots[14])
	var cam := farm.get_node("Camera3D") as Camera3D
	var player := farm.get_node_or_null("Player") as Node3D
	var abs_out := ProjectSettings.globalize_path(OUT_REL)
	DirAccess.make_dir_recursive_absolute(abs_out)
	var desk := OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP).path_join("grokbot工作目录").path_join("xingyu-art").path_join("hd2d").path_join("runtime_shots")
	DirAccess.make_dir_recursive_absolute(desk)

	## 1) 玩法机位总览（跟玩家，官方 -50/45/size12），带正式 HUD
	await _snap(cam, abs_out, desk, "farm_cam_overview.png", {})

	## 之后锁相机，不再被 farm._process 拽走
	farm.set_process(false)

	## 2) 田格 6×3：官方斜俯、构图对准田区
	await _snap(cam, abs_out, desk, "farm_plots_6x3.png", {
		"look": Vector3(3.0, 0.0, 1.5), "yaw": 45.0, "pitch": -50.0, "size": 8.0, "dist": 16.0
	})
	## 3) 田格俯视：验证干净网格
	await _snap(cam, abs_out, desk, "farm_plots_topdown.png", {
		"look": Vector3(3.0, 0.0, 1.5), "yaw": 45.0, "pitch": -80.0, "size": 7.5, "dist": 10.0
	})
	## 4) 屋 / 塘 / 田 三角
	await _snap(cam, abs_out, desk, "farm_cabin_pond.png", {
		"look": Vector3(3.5, 0.4, 0.0), "yaw": 45.0, "pitch": -42.0, "size": 16.0, "dist": 22.0
	})
	## 5) 小屋近景
	await _snap(cam, abs_out, desk, "farm_cabin_close.png", {
		"look": Vector3(-4.0, 0.8, -6.0), "yaw": 28.0, "pitch": -24.0, "size": 6.0, "dist": 10.0
	})
	## 6) 水塘近景
	await _snap(cam, abs_out, desk, "farm_pond_close.png", {
		"look": Vector3(11.5, 0.35, 4.5), "yaw": 68.0, "pitch": -28.0, "size": 6.0, "dist": 10.0
	})
	## 7) 镇口门路
	await _snap(cam, abs_out, desk, "farm_gate_road.png", {
		"look": Vector3(3.0, 0.5, 8.5), "yaw": 45.0, "pitch": -36.0, "size": 8.0, "dist": 13.0
	})
	## 8) 角色 1.6m / 脚底贴地（贴近玩家，田格作尺）
	var look_p := Vector3(3.0, 0.8, 4.0)
	if player != null:
		look_p = player.global_position + Vector3(0, 0.8, 0)
	await _snap(cam, abs_out, desk, "farm_player_scale.png", {
		"look": look_p, "yaw": 135.0, "pitch": -30.0, "size": 5.0, "dist": 8.0
	})
	## 9) 锄地动作帧
	if player != null and player.has_method("play_farmwork"):
		player.call("play_farmwork", "hoe")
		for k in range(16):
			await process_frame
	await _snap(cam, abs_out, desk, "farm_player_farmwork.png", {
		"look": look_p, "yaw": 145.0, "pitch": -26.0, "size": 5.0, "dist": 8.0
	})

	print("QA shots complete")
	quit(0)


func _snap(cam: Camera3D, abs_out: String, desk: String, fname: String, s: Dictionary) -> void:
	if not s.is_empty():
		_aim(cam, s)
	for j in range(14):
		await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("capture failed " + fname)
		return
	img.save_png(abs_out.path_join(fname))
	img.save_png(desk.path_join(fname))
	print("QA saved ", abs_out.path_join(fname))


func _aim(cam: Camera3D, s: Dictionary) -> void:
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = float(s["size"])
	cam.near = 0.05
	cam.far = 80.0
	var yaw := deg_to_rad(float(s["yaw"]))
	var pitch := deg_to_rad(float(s["pitch"]))
	var dist := float(s["dist"])
	var offset := Vector3(
		sin(yaw) * cos(pitch) * dist,
		-sin(pitch) * dist,
		cos(yaw) * cos(pitch) * dist
	)
	var look: Vector3 = s["look"]
	cam.global_position = look + offset
	cam.look_at(look, Vector3.UP)