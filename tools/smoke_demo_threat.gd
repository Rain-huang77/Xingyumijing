extends SceneTree
## 入门图占位威胁冒烟：可发现、接触掉血、挥击可打掉、血尽走 F9 同款死亡结算。
## 注意：-s 脚本编译期看不到 autoload 名，一律用 root.get_node。

const SHOT_REL := ["grokbot工作目录", "种田", "xingyu_runtime_shots", "demo_threat"]

var _pd: Node
var _rs: Node
var _gc: Node


func _initialize() -> void:
	call_deferred("_run")


func _bind() -> void:
	_pd = root.get_node("PlayerData")
	_rs = root.get_node("RaidSession")
	_gc = root.get_node("GameClock")


func _run() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	_bind()
	var failed: PackedStringArray = []
	var desk := _shot_dir()
	DirAccess.make_dir_recursive_absolute(desk)

	_pd.call("reset_starter_loadout")
	_pd.call("set_gold", 500)
	_pd.set("stamina", _pd.get("STAMINA_MAX"))

	var err := change_scene_to_file("res://scenes/extraction/entry_map.tscn")
	print("SMOKE extraction err=", err)
	await _wait(80)
	var map := current_scene
	if map == null:
		push_error("SMOKE FAIL no extraction")
		quit(1)
		return

	var threats: Array = _threats()
	_expect(failed, "spawn_count", threats.size() == 2)
	var zones: PackedStringArray = []
	for t in threats:
		zones.append(str(t.get("zone_tag")))
	_expect(failed, "has_mid", "中环" in zones)
	_expect(failed, "has_core", "核心" in zones)
	print("THREATS ", " ".join(zones))

	var mid_skin := ""
	var core_skin := ""
	for t in threats:
		var tag := str(t.get("zone_tag"))
		var sid := str(t.get("skin_id"))
		var spr: Node = t.get_node_or_null("Sprite")
		_expect(failed, "sprite_%s" % tag, spr is AnimatedSprite3D)
		if spr is AnimatedSprite3D:
			var aspr: AnimatedSprite3D = spr
			_expect(failed, "frames_%s" % tag, aspr.sprite_frames != null and aspr.sprite_frames.has_animation("idle") and aspr.sprite_frames.has_animation("death"))
		if tag == "中环":
			mid_skin = sid
		elif tag == "核心":
			core_skin = sid
	_expect(failed, "mid_skin_a", mid_skin == "a")
	_expect(failed, "core_skin_b", core_skin == "b")

	if map.has_method("debug_overview_cam"):
		map.call("debug_overview_cam")
	await _wait(20)
	await _shot(desk, "threats_overview.png")
	if map.has_method("debug_look_threat"):
		map.call("debug_look_threat", "中环")
		await _wait(16)
		await _shot(desk, "threat_a_mid.png")
		map.call("debug_look_threat", "核心")
		await _wait(16)
		await _shot(desk, "threat_b_core.png")
		map.call("debug_overview_cam")
		await _wait(10)
	print("CASE1_SPAWN mid_skin=", mid_skin, " core_skin=", core_skin)

	var mid: Node3D = _by_tag("中环")
	_expect(failed, "mid_exists", mid != null)
	var hp0: float = float(_rs.get("hp"))
	_expect(failed, "hp_full", hp0 >= 99.0)
	var player: Node3D = map.get("player")
	if mid != null and player != null:
		player.global_position = mid.global_position + Vector3(0.6, 0.0, 0.0)
	await _wait(45)
	var hp1: float = float(_rs.get("hp"))
	_expect(failed, "contact_damage", hp1 < hp0 and hp1 > 0.0)
	await _shot(desk, "threat_contact_hit.png")
	print("CASE2_CONTACT hp ", hp0, " -> ", hp1)

	var swings := 0
	while swings < 8 and _by_tag("中环") != null:
		mid = _by_tag("中环")
		if mid != null and player != null and is_instance_valid(mid):
			player.global_position = mid.global_position + Vector3(0.7, 0.0, 0.0)
		await _wait(8)
		if map.has_method("debug_swing"):
			map.call("debug_swing")
		swings += 1
		await _wait(40)
	_expect(failed, "mid_killed", _by_tag("中环") == null)
	_expect(failed, "still_alive", float(_rs.get("hp")) > 0.0)
	_expect(failed, "raid_active", bool(_rs.get("active")) and str(_rs.get("result")) == "")
	await _shot(desk, "threat_mid_killed.png")
	print("CASE3_SWING_KILL swings=", swings)

	var day0 := str(_gc.call("day_text"))
	var core: Node3D = _by_tag("核心")
	_expect(failed, "core_exists", core != null)
	if core != null and player != null:
		var guard := 0
		while bool(_rs.get("active")) and str(_rs.get("result")) == "" and guard < 20:
			if is_instance_valid(core):
				player.global_position = core.global_position + Vector3(0.5, 0.0, 0.0)
			guard += 1
			await _wait(40)
	await _wait(40)
	_expect(failed, "death_result", str(_rs.get("result")) == "death")
	_expect(failed, "death_inactive", not bool(_rs.get("active")))
	var day1 := str(_gc.call("day_text"))
	_expect(failed, "death_nextday", day1 != day0)
	var settled := bool(map.get("_settled")) if map != null else false
	_expect(failed, "death_settle_ui", settled)
	await _shot(desk, "threat_death_settle.png")
	print("CASE4_DEATH_SETTLE ", day0, " -> ", day1)

	if failed.is_empty():
		print("DEMO_THREAT_SMOKE_OK")
		quit(0)
	else:
		push_error("DEMO_THREAT_SMOKE_FAIL " + " | ".join(failed))
		print("DEMO_THREAT_SMOKE_FAIL ", " | ".join(failed))
		quit(1)


func _threats() -> Array:
	var out: Array = []
	for n in get_nodes_in_group("raid_threats"):
		if n != null and is_instance_valid(n):
			out.append(n)
	return out


func _by_tag(tag: String) -> Node3D:
	for n in _threats():
		if str(n.get("zone_tag")) == tag:
			return n
	return null


func _expect(failed: PackedStringArray, tag: String, ok: bool) -> void:
	if ok:
		print("PASS ", tag)
	else:
		failed.append(tag)
		print("FAIL ", tag)


func _shot_dir() -> String:
	var p := OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP)
	for seg in SHOT_REL:
		p = p.path_join(seg)
	return p


func _shot(desk: String, fname: String) -> void:
	for j in range(4):
		await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	if img:
		img.save_png(desk.path_join(fname))
		print("SAVED ", fname)


func _wait(frames: int) -> void:
	for i in range(frames):
		await process_frame
