extends SceneTree
## Exercise real scene data and controls without saving the user's game.

const OUT := "res://output/ui_integration_20261121/"
var passed: Array[String] = []
var failed: Array[String] = []
var capture := false
var SaveSystem: Node
var PlayerData: Node
var RaidSession: Node
var SceneRouter: Node


func _initialize() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	_run.call_deferred()


func check(ok: bool, title: String) -> void:
	(passed if ok else failed).append(title)
	print("PASS " if ok else "FAIL ", title)


func frames(count := 5) -> void:
	for i in count: await process_frame


func key(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await frames(2)
	event = InputEventAction.new()
	event.action = action
	event.pressed = false
	Input.parse_input_event(event)
	await frames(2)


func click(control: Control) -> void:
	var point := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	Input.parse_input_event(motion)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		Input.parse_input_event(event)
		await frames(2)


func shot(title: String) -> void:
	if not capture: return
	await frames(8)
	await create_timer(0.22).timeout
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png(OUT + title + ".png")
	check(error == OK, "Screenshot " + title)


func bounds(parent: Node, viewport: Vector2, tag: String) -> void:
	var outside: Array[String] = []
	for node in parent.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or control is ScrollContainer: continue
		var in_scroll := false
		var ancestor := control.get_parent()
		while ancestor != parent and ancestor != null:
			if ancestor is ScrollContainer: in_scroll = true
			ancestor = ancestor.get_parent()
		if in_scroll: continue
		if control is Button or control is Label:
			var box := control.get_global_rect()
			if box.position.x < -2 or box.position.y < -2 or box.end.x > viewport.x + 2 or box.end.y > viewport.y + 2:
				outside.append(str(control.get_path()) + " " + str(box))
	check(outside.is_empty(), tag + " controls fit " + str(viewport))
	if not outside.is_empty(): print(outside)


func load_scene(path: String) -> Node:
	check(change_scene_to_file(path) == OK, "Scene loads " + path)
	await frames(10)
	return current_scene


func _run() -> void:
	SaveSystem = root.get_node("SaveSystem")
	PlayerData = root.get_node("PlayerData")
	RaidSession = root.get_node("RaidSession")
	SceneRouter = root.get_node("SceneRouter")
	DirAccess.make_dir_recursive_absolute(OUT)
	root.size = Vector2i(1280, 720)
	if capture: DisplayServer.window_set_size(Vector2i(1280, 720))
	var boot := await load_scene("res://scenes/boot/boot.tscn")
	check(boot.get_node("WarmCanvas/StartButton").pressed.is_connected(boot._on_start_pressed), "Start button retains its scene-routing handler")
	check(boot.continue_btn.disabled == not SaveSystem.has_save(), "Continue reflects actual save availability")
	bounds(boot.get_node("WarmCanvas"), root.get_visible_rect().size, "Title")
	await shot("01_title")
	boot._settings.show()
	await shot("02_settings")
	boot._settings.hide()
	boot.get_node("WarmCanvas/StartButton").pressed.emit()
	await frames(35)
	var farm := current_scene
	root.get_node("GameClock").set("minute", 660.0)
	farm.player.global_position = farm.get_node("Cabin").to_global(Vector3(-0.4, 0.42, 4.2))
	await frames(10)
	check(farm.name == "FarmOpening", "Start enters the current farm")
	var hud := farm.get_node("HUD")
	PlayerData.set_gold(517)
	PlayerData.stamina = 73
	PlayerData.stamina_changed.emit(PlayerData.stamina)
	check(hud.gold_label.text == "517 G" and hud.stamina_bar.value == 73, "HUD reads live gold and stamina")
	hud.toast_label.hide()
	await shot("03_farm_hud")
	var inventory := farm.get_node("InventoryPanel")
	PlayerData.inventory = {"veg_seed": 15, "vegetable": 8, "wild_herb": 3, "copper_ring": 1}
	PlayerData.inventory_changed.emit()
	hud.inventory_requested.emit()
	check(inventory.visible, "HUD backpack button opens actual inventory")
	check(farm.player.process_mode == Node.PROCESS_MODE_DISABLED, "Inventory blocks movement and first-person input")
	check(inventory.item_list.get_child_count() == 4, "Inventory lists the actual item counts")
	await shot("04_inventory")
	inventory._tabs["种子"].pressed.emit()
	check(inventory.item_list.get_child_count() == 1, "Inventory category buttons filter actual items")
	for size in [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(2560, 1080)]:
		root.size = size
		root.content_scale_size = size
		await frames(3)
		bounds(inventory.get_node("WarmCanvas"), root.get_visible_rect().size, "Inventory")
		bounds(hud.get_node("WarmCanvas"), root.get_visible_rect().size, "Farm HUD")
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
	inventory.close()
	check(not inventory.visible and farm.player.process_mode != Node.PROCESS_MODE_DISABLED, "Closing inventory restores movement")
	await key("open_inventory")
	check(inventory.visible, "B key opens inventory through the real input route")
	await click(inventory.close_btn)
	check(not inventory.visible, "Pointer hits the scaled inventory close button")
	await key("open_inventory")
	await key("pause_menu")
	check(not inventory.visible and not farm.pause_menu.visible, "Escape closes inventory without also opening pause")
	farm.player.call("set_fp_mode", true)
	farm.is_fp_view = true
	farm._open_inventory()
	inventory.close()
	check(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or DisplayServer.get_name() == "headless", "First-person inventory close recaptures the mouse (renderer check)")
	farm.player.call("set_fp_mode", false)
	farm.is_fp_view = false
	farm.camera.current = true
	farm._open_pause()
	check(paused and farm.pause_menu.visible, "Pause freezes the game")
	await shot("05_pause")
	farm.pause_menu._on_resume()
	check(not paused, "Resume restores the game")
	var gate := await load_scene("res://scenes/dungeon/dungeon_gate.tscn")
	PlayerData.stamina = 0
	gate._refresh()
	check(gate._pay_btn.disabled and "体力不足" in gate._status_label.text, "Entry button explains insufficient stamina")
	PlayerData.stamina = 73
	PlayerData.set_gold(0)
	gate._refresh()
	check(gate._pay_btn.disabled, "Entry button blocks insufficient gold")
	PlayerData.set_gold(517)
	gate._refresh()
	check(not gate._pay_btn.disabled and str(EntryThreshold.threshold()) in gate._value_label.text, "Entry displays actual threshold and payable cost")
	bounds(gate.get_node("HUD/WarmCanvas"), root.get_visible_rect().size, "Entry")
	await shot("06_departure")
	var before_gold: int = PlayerData.gold
	var cost := EntryThreshold.shortfall(PlayerData.equipped)
	gate._pay_btn.pressed.emit()
	await frames(20)
	var raid := current_scene
	check(RaidSession.active and SceneRouter.current_id == "extraction", "Entry action begins the real raid")
	check(PlayerData.gold == before_gold - cost and PlayerData.stamina == 63, "Entry deducts actual shortfall and 10 stamina once")
	var timer_before_pause: float = RaidSession.remaining
	raid._warm_pause.open()
	await frames(4)
	check(is_equal_approx(RaidSession.remaining, timer_before_pause), "Raid pause freezes the actual countdown")
	raid._warm_pause._on_resume()
	raid._cam_locked = true
	raid.debug_overview_cam()
	raid.toast_label.hide()
	await shot("07_raid_hud")
	var loot: CanvasLayer = raid.container_ui
	RaidSession.container.fill(null)
	RaidSession.container[0] = {"item_id": "void_shard", "name": "虚空碎片", "quality": 3, "identified": false}
	RaidSession.backpack.clear()
	RaidSession.safe.clear()
	raid.debug_open_container()
	check(loot._grid_host.find_child("*", false, false) != null, "Loot presentation exists")
	check(loot._cells.size() == 25 and loot._bp_host.find_children("*", "GridContainer", false, false)[0].get_child_count() == 20 and loot._safe_host.find_children("*", "GridContainer", false, false)[0].get_child_count() == 4, "Loot uses exactly 25, 20 and 4 real slots")
	loot.debug_identify_index(0)
	check(loot._transfer_bp.disabled and loot._close_btn.disabled, "Identification disables transfer and close buttons")
	check(not "紫" in loot._hint.text and not "紫" in loot._info.text, "Unknown item does not leak its quality")
	loot.close_ui()
	check(loot.visible, "Escape cannot close an identification in progress")
	var time_before: float = RaidSession.remaining
	await frames(8)
	check(RaidSession.remaining < time_before, "Raid timer continues while looting")
	await shot("08_loot_identifying")
	loot._finish_identify()
	loot._transfer_bp.pressed.emit()
	check(RaidSession.backpack.size() == 1 and RaidSession.container[0] == null, "Transfer button moves the identified real item")
	check(not loot._close_btn.disabled, "Identification unlocks closing")
	for size in [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(2560, 1080)]:
		root.size = size
		root.content_scale_size = size
		await frames(3)
		bounds(loot.get_node("WarmCanvas"), root.get_visible_rect().size, "Loot")
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
	loot.close_ui()
	check(raid.player.process_mode != Node.PROCESS_MODE_DISABLED, "Closing loot restores the player")
	RaidSession.safe.append({"item_id": "copper_ring", "name": "铜戒", "quality": 1, "identified": true})
	for kind in ["extract", "death", "timeout"]:
		raid._show_settle(kind)
		check(raid.settle_layer.visible, "Settlement displays " + kind)
		var clock: String = raid.settle_layer._clock.text
		check(("次日" in clock) == (kind == "death"), "Settlement time rule " + kind)
		await shot("09_settlement_" + kind)
	FileAccess.open(OUT + "validation.json", FileAccess.WRITE).store_string(JSON.stringify({"passed": passed, "failed": failed}, "\t"))
	print("WARM_UI_VALIDATION ", passed.size(), " passed ", failed.size(), " failed")
	quit(0 if failed.is_empty() else 1)
