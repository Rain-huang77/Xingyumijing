extends Node
## 只验木屋顶是否翻正：脊梁在最高处、两面坡向下。场景启动，不引用 Autoload 标识符。

const SHOT_REL := ["grokbot工作目录", "种田", "xingyu_runtime_shots", "farm_tex_qa"]

var _desk: String = ""


func _ready() -> void:
	if get_parent() != get_tree().root or self == get_tree().current_scene:
		var persist := Node.new()
		persist.name = "QaCabinRidgePersist"
		persist.set_script(get_script())
		get_tree().root.add_child.call_deferred(persist)
		return
	call_deferred("_run")


func _run() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 900))
	var clock := get_tree().root.get_node_or_null("GameClock")
	if clock != null:
		clock.set("minute", 12.0 * 60.0)
	_desk = _shot_dir()
	DirAccess.make_dir_recursive_absolute(_desk)
	print("RIDGE_QA_DIR=", _desk)

	var sr := get_tree().root.get_node_or_null("SceneRouter")
	if sr != null:
		sr.call("goto", "farm")
	else:
		get_tree().change_scene_to_file("res://scenes/farm/farm.tscn")
	await _wait(90)

	var farm := get_tree().current_scene as Node3D
	if farm == null or not str(farm.name).contains("Farm"):
		push_error("RIDGE QA FAIL no farm")
		get_tree().quit(1)
		return
	print("FARM_SCENE=", farm.name)
	await _wait(16)
	farm.set_process(false)

	var cam := farm.get_node_or_null("Camera3D") as Camera3D
	var player := farm.get_node_or_null("Player") as Node3D
	var cabin := farm.get_node_or_null("Cabin") as Node3D
	var door := farm.get_node_or_null("Cabin/farm_socket_cabin_door") as Node3D
	if cam == null or cabin == null:
		push_error("RIDGE QA FAIL missing cam/cabin")
		get_tree().quit(1)
		return

	var cpos := cabin.global_position
	var dpos := door.global_position if door else cpos
	print("POS cabin=", cpos, " door=", dpos)
	if player != null:
		player.global_position = Vector3(dpos.x + 2.0, player.global_position.y, dpos.z + 1.8)

	# 与上一轮 07b 相近的略俯机位，便于对比脊的位置
	_aim(cam, cpos + Vector3(0, 2.4, 0), 70.0, -28.0, 5.0, 9.0)
	await _shot("30_cabin_roof_ridge_fixed.png")

	# 侧面：最容易看出脊在上还是在下
	_aim(cam, cpos + Vector3(0, 1.6, 0), 110.0, -16.0, 6.0, 10.0)
	await _shot("31_cabin_side_ridge.png")

	# 屋后
	_aim(cam, cpos + Vector3(0, 1.6, 0), 200.0, -18.0, 6.0, 10.0)
	await _shot("32_cabin_back_ridge.png")

	# 门朝向 + 瓦面材质
	_aim(cam, dpos + Vector3(0, 1.2, 0), 28.0, -18.0, 5.5, 9.0)
	await _shot("33_cabin_front_door.png")

	# 烟囱一侧再补一刀
	_aim(cam, cpos + Vector3(0.4, 2.2, 0), 50.0, -8.0, 4.5, 8.0)
	await _shot("34_cabin_chimney_ridge.png")

	print("QA_CABIN_RIDGE_CAPTURE_OK")
	get_tree().quit(0)


func _aim(cam: Camera3D, look: Vector3, yaw_deg: float, pitch_deg: float, size: float, dist: float) -> void:
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = size
	cam.near = 0.05
	cam.far = 80.0
	var yaw := deg_to_rad(yaw_deg)
	var pitch := deg_to_rad(pitch_deg)
	var offset := Vector3(
		sin(yaw) * cos(pitch) * dist,
		-sin(pitch) * dist,
		cos(yaw) * cos(pitch) * dist
	)
	cam.global_position = look + offset
	cam.look_at(look, Vector3.UP)


func _shot(fname: String) -> void:
	for j in range(16):
		await get_tree().process_frame
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		push_error("SHOT_FAIL " + fname)
		return
	var path := _desk.path_join(fname)
	img.save_png(path)
	print("SAVED ", path)


func _shot_dir() -> String:
	var p := OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP)
	for seg in SHOT_REL:
		p = p.path_join(seg)
	return p


func _wait(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame
