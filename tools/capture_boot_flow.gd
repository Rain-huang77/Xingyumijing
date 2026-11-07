extends SceneTree
## boot→farm 完整流程验证 v5：真实跑"标题 → 开始 → 农场"并逐步截图。
## 用法：godot --path <工程> -s res://tools/capture_boot_flow.gd
## 注意：SceneTree 脚本里用 current_scene（树属性），root 是 Window 没有该属性。
## 日志：user://boot_flow_trace.log；截图：docs/build/qa/boot_flow/

const TRACE := "user://boot_flow_trace.log"
const SNAP_DIR := "res://docs/build/qa/boot_flow/"


func _initialize() -> void:
	call_deferred("_run")


func _log(msg: String) -> void:
	var f := FileAccess.open(TRACE, FileAccess.READ_WRITE if FileAccess.file_exists(TRACE) else FileAccess.WRITE)
	if f != null:
		f.seek_end()
		f.store_line("%6.2fs  %s" % [Time.get_ticks_msec() / 1000.0, msg])
		f.close()


func _run() -> void:
	var f := FileAccess.open(TRACE, FileAccess.WRITE)
	if f != null:
		f.store_line("=== trace v5: boot → start → farm ===")
		f.close()
	_log("start")
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))

	var err := change_scene_to_file("res://scenes/boot/boot.tscn")
	_log("boot change err=%s" % ("OK" if err == OK else error_string(err)))
	for i in range(45):
		await process_frame
	_log("boot shown: %s" % ("null" if current_scene == null else current_scene.name))
	await _snap(SNAP_DIR.path_join("01_boot.png"))

	var router := root.get_node_or_null("SceneRouter")
	if router == null:
		_log("FAIL: SceneRouter 不存在")
		quit(1)
		return
	router.goto("farm")
	_log("goto(farm) called")
	for i in range(150):
		await process_frame
		if i < 3 or i % 50 == 0:
			_log("frame %d scene=%s" % [i, "null" if current_scene == null else current_scene.name])
	await _snap(SNAP_DIR.path_join("02_after_start.png"))

	for i in range(180):
		await process_frame
	await _snap(SNAP_DIR.path_join("03_stable.png"))
	_log("=== 全流程完成，未卡死 ===")
	quit(0)


func _snap(path: String) -> void:
	for j in range(5):
		await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	if img == null:
		_log("snap FAILED " + path)
		return
	var abs_path: String = ProjectSettings.globalize_path(path)
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	img.save_png(abs_path)
	_log("snap saved " + path)
