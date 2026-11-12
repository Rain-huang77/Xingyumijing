extends Node
## 补拍四角：上一轮误用 GroundBackdrop 超大 AABB（约 ±50m）拍到了场地外。
## 本脚本只追加 ground / 可见草甸四角，不覆盖已拍好的 01–34。

const SHOT_REL := ["grokbot工作目录", "种田", "xingyu_runtime_shots", "farm_look_polish_qa"]

var _desk: String = ""


func _ready() -> void:
	if get_parent() != get_tree().root or self == get_tree().current_scene:
		var persist := Node.new()
		persist.name = "QaFarmLookPolishCornersPersist"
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
	print("POLISH_QA_CORNER_DIR=", _desk)

	var sr := get_tree().root.get_node_or_null("SceneRouter")
	if sr != null:
		sr.call("goto", "farm")
	else:
		get_tree().change_scene_to_file("res://scenes/farm/farm.tscn")
	await _wait(90)

	var farm := get_tree().current_scene as Node3D
	if farm == null or not str(farm.name).contains("Farm"):
		push_error("QA FAIL no farm")
		get_tree().quit(1)
		return
	await _wait(16)
	farm.set_process(false)

	var cam := farm.get_node_or_null("Camera3D") as Camera3D
	var player := farm.get_node_or_null("Player") as Node3D
	if cam == null:
		push_error("QA FAIL no camera")
		get_tree().quit(1)
		return
	if player != null:
		player.visible = false

	var ground := farm.get_node_or_null("Ground") as Node3D
	var gabb := _aabb_of(ground)
	print("AABB_GROUND=", gabb)
	# Ground: P=(-7.70,-0.05,-8.19) S=(21.36,0.11,19.39)
	# inset slightly so we see meadow at the corner, then also shoot the seam just outside
	var minx := gabb.position.x
	var maxx := gabb.position.x + gabb.size.x
	var minz := gabb.position.z
	var maxz := gabb.position.z + gabb.size.z
	if gabb.size == Vector3.ZERO:
		minx = -7.70
		maxx = 13.67
		minz = -8.19
		maxz = 11.20
	print("GROUND_EXTENT x=[", minx, ",", maxx, "] z=[", minz, ",", maxz, "]")

	# inset 0.6m onto the meadow
	var nw := Vector3(minx + 0.6, 0.05, minz + 0.6)
	var ne := Vector3(maxx - 0.6, 0.05, minz + 0.6)
	var sw := Vector3(minx + 0.6, 0.05, maxz - 0.6)
	var se := Vector3(maxx - 0.6, 0.05, maxz - 0.6)
	# just outside ground, onto backdrop / former color fringe
	var nw_out := Vector3(minx - 1.2, 0.05, minz - 1.2)
	var ne_out := Vector3(maxx + 1.2, 0.05, minz - 1.2)
	var sw_out := Vector3(minx - 1.2, 0.05, maxz + 1.2)
	var se_out := Vector3(maxx + 1.2, 0.05, maxz + 1.2)

	# 官方机位四角：size26、16:9，估算地面投影角落（中心 3.2,2）
	# 正交 size=竖直高度 26，宽约 46.2；yaw45/pitch-50 下用稍保守的可见边
	_aim(cam, Vector3(3.2, 0.0, 2.0), 45.0, -50.0, 26.0, 36.0)
	await _shot("35_overview_size26_corners.png")
	_aim(cam, Vector3(3.2, 0.0, 2.0), 45.0, -70.0, 32.0, 44.0)
	await _shot("36_overview_topdown_field.png")

	# ground 四角近景俯视
	_aim(cam, nw, 45.0, -55.0, 7.0, 12.0)
	await _shot("37_ground_corner_nw.png")
	_aim(cam, ne, 45.0, -55.0, 7.0, 12.0)
	await _shot("38_ground_corner_ne.png")
	_aim(cam, sw, 45.0, -55.0, 7.0, 12.0)
	await _shot("39_ground_corner_sw.png")
	_aim(cam, se, 45.0, -55.0, 7.0, 12.0)
	await _shot("40_ground_corner_se.png")

	# 地坪外沿 / 与 backdrop 交界，专看是否还露底色圈
	_aim(cam, nw_out, 45.0, -45.0, 8.0, 14.0)
	await _shot("41_ground_corner_nw_out.png")
	_aim(cam, ne_out, 45.0, -45.0, 8.0, 14.0)
	await _shot("42_ground_corner_ne_out.png")
	_aim(cam, sw_out, 45.0, -45.0, 8.0, 14.0)
	await _shot("43_ground_corner_sw_out.png")
	_aim(cam, se_out, 45.0, -45.0, 8.0, 14.0)
	await _shot("44_ground_corner_se_out.png")

	# 低机位贴边
	_aim(cam, nw, 225.0, -22.0, 6.0, 10.0)
	await _shot("45_ground_corner_nw_edge.png")
	_aim(cam, ne, 135.0, -22.0, 6.0, 10.0)
	await _shot("46_ground_corner_ne_edge.png")
	_aim(cam, sw, 315.0, -22.0, 6.0, 10.0)
	await _shot("47_ground_corner_sw_edge.png")
	_aim(cam, se, 45.0, -22.0, 6.0, 10.0)
	await _shot("48_ground_corner_se_edge.png")

	var report := _desk.path_join("qa_look_polish_corners.txt")
	var f := FileAccess.open(report, FileAccess.WRITE)
	if f:
		f.store_string("AABB_GROUND=%s\n" % str(gabb))
		f.store_string("GROUND_EXTENT x=[%s,%s] z=[%s,%s]\n" % [minx, maxx, minz, maxz])
		f.store_string("INSET nw=%s ne=%s sw=%s se=%s\n" % [nw, ne, sw, se])
		f.store_string("OUT nw=%s ne=%s sw=%s se=%s\n" % [nw_out, ne_out, sw_out, se_out])
		f.store_string("CAPTURE=OK\n")
		f.close()
	print("QA_FARM_LOOK_POLISH_CORNERS_OK")
	get_tree().quit(0)


func _aabb_of(n: Node) -> AABB:
	var acc := AABB()
	var any := false
	if n == null:
		return acc
	var stack: Array[Node] = [n]
	while stack.size() > 0:
		var cur: Node = stack.pop_back()
		if cur is VisualInstance3D:
			var vi := cur as VisualInstance3D
			var a := vi.get_aabb()
			a = vi.global_transform * a
			if not any:
				acc = a
				any = true
			else:
				acc = acc.merge(a)
		for c in cur.get_children():
			stack.append(c)
	if not any:
		return AABB()
	return acc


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
	for j in range(14):
		await get_tree().process_frame
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		push_error("SHOT_FAIL " + fname)
		return
	img.save_png(_desk.path_join(fname))
	print("SAVED ", fname, " ", img.get_width(), "x", img.get_height(), " bytes_approx_later")


func _shot_dir() -> String:
	var p := OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP)
	for seg in SHOT_REL:
		p = p.path_join(seg)
	return p


func _wait(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame
