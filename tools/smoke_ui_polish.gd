extends SceneTree
## 灰盒视觉轻问题冒烟：倒计时填充可见 / 鉴定提示不叠格 / 结算无「E 撤离」

const OUT_REL := "res://docs/build/qa/extraction_ui_polish/"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	var packed: PackedScene = load("res://scenes/extraction/entry_map.tscn") as PackedScene
	if packed == null:
		push_error("entry_map.tscn missing")
		quit(1)
		return
	var map: Node3D = packed.instantiate() as Node3D
	root.add_child(map)
	for i in range(60):
		await process_frame

	var abs_out := ProjectSettings.globalize_path(OUT_REL)
	DirAccess.make_dir_recursive_absolute(abs_out)
	var desk := OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP).path_join("grokbot工作目录").path_join("种田").path_join("xingyu_runtime_shots").path_join("extraction_ui_polish")
	DirAccess.make_dir_recursive_absolute(desk)
	print("POLISH_DESK=", desk)

	var rs: Node = root.get_node_or_null("RaidSession")
	if rs == null:
		push_error("no RaidSession autoload")
		quit(1)
		return

	# 1) 倒计时填充：剩 45% 好看清橙色条
	var raid_secs: float = float(rs.get("RAID_SECONDS"))
	rs.call("set_remaining", raid_secs * 0.45)
	for i in range(8):
		await process_frame
	if map.has_method("debug_overview_cam"):
		map.call("debug_overview_cam")
	await _shot(abs_out, desk, "timer_fill_visible.png")
	var fill_clip: Control = map.get("timer_fill_clip") as Control
	var fill_w := 0.0
	if fill_clip != null:
		fill_w = fill_clip.size.x
	print("TIMER_FILL_W=", fill_w)
	# 低时 warn_fill 截一张
	rs.call("set_remaining", raid_secs * 0.15)
	for i in range(8):
		await process_frame
	await _shot(abs_out, desk, "timer_fill_warn.png")
	var tf: TextureRect = map.get("timer_fill") as TextureRect
	if tf != null and tf.texture != null:
		print("TIMER_WARN_TEX=", tf.texture.resource_path)
	if fill_w < 180.0:
		push_error("timer fill too narrow / invisible track")
		quit(2)
		return

	# 2) 开箱鉴定：提示应在三栏下方，不压背包
	if map.has_method("debug_look_crate"):
		map.call("debug_look_crate")
	if map.has_method("debug_open_container"):
		map.call("debug_open_container")
	for i in range(12):
		await process_frame
	var idx: int = int(rs.call("first_unidentified_index"))
	if map.has_method("debug_identify"):
		map.call("debug_identify", idx)
	for i in range(10):
		await process_frame
	await _shot(abs_out, desk, "identify_hint_no_overlap.png")
	var cui: Node = map.get("container_ui")
	if cui == null:
		push_error("container_ui missing")
		quit(3)
		return
	var hint: Label = cui.get("_hint") as Label
	var bp: Control = cui.get("_bp_host") as Control
	if hint == null or bp == null:
		push_error("hint or backpack host missing")
		quit(3)
		return
	var hy: float = hint.global_position.y
	var bp_bottom: float = bp.global_position.y + bp.size.y
	print("HINT_Y=", hy, " BP_BOTTOM=", bp_bottom, " HINT_TEXT=", hint.text)
	if hy < bp_bottom + 12.0:
		push_error("identify hint still overlaps backpack vertically")
		quit(4)
		return
	print("HINT_OK_BELOW_BACKPACK")
	var world_hint: Label = map.get("hint_label") as Label
	if world_hint != null and world_hint.visible:
		push_error("world hint_label still visible during identify")
		quit(7)
		return

	# 3) 结算时底栏「E 撤离」应隐藏
	if map.has_method("debug_reveal_all"):
		map.call("debug_reveal_all")
	for i in range(6):
		await process_frame
	var hl: Label = map.get("hint_label") as Label
	if hl != null:
		hl.visible = true
		hl.text = "E 撤离（常开）· 成功将带回背包+装备+保险箱"
	if map.has_method("debug_settle"):
		map.call("debug_settle", "extract")
	for i in range(16):
		await process_frame
	await _shot(abs_out, desk, "settle_no_evac_hint.png")
	hl = map.get("hint_label") as Label
	var hint_vis := true
	var hint_txt := ""
	if hl != null:
		hint_vis = hl.visible
		hint_txt = str(hl.text)
	print("SETTLE_HINT_VISIBLE=", hint_vis, " TEXT=", hint_txt)
	if hint_vis or hint_txt.contains("E 撤离"):
		push_error("settle still shows E tip")
		quit(5)
		return

	# 死亡结算再截一张
	map.set("_settled", false)
	var sl: CanvasLayer = map.get("settle_layer") as CanvasLayer
	if sl != null:
		sl.visible = false
	if hl != null:
		hl.visible = true
		hl.text = "E 撤离（常开）· 成功将带回背包+装备+保险箱"
	rs.set("result", "")
	if map.has_method("debug_settle"):
		map.call("debug_settle", "death")
	for i in range(12):
		await process_frame
	await _shot(abs_out, desk, "settle_death_no_evac_hint.png")
	hl = map.get("hint_label") as Label
	if hl != null and (hl.visible or str(hl.text).contains("E 撤离")):
		push_error("death settle still shows E tip")
		quit(6)
		return

	print("UI_POLISH_SMOKE_OK")
	quit(0)


func _shot(abs_out: String, desk: String, fname: String) -> void:
	await process_frame
	await process_frame
	await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("no image for " + fname)
		return
	var a: String = abs_out.path_join(fname)
	var b: String = desk.path_join(fname)
	img.save_png(a)
	img.save_png(b)
	print("SAVED ", fname)