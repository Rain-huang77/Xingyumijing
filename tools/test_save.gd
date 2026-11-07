extends Node
## 存档系统无头回归测试。
## 运行：godot --headless --path <工程> res://tools/test_save.tscn
## 用 slot 99 测试并自清理，不影响玩家真实存档（slot 0）。

const SLOT := 99
var _fails := 0


func _ready() -> void:
	# 1) 造脏数据并保存
	GameClock.day = 5
	GameClock.season = 1
	GameClock.minute = 480.0
	PlayerData.stamina = 42.0
	PlayerData.gold = 321
	PlayerData.inventory = {"veg_seed": 7}
	PlayerData.has_water = true
	if not SaveSystem.save_game(SLOT):
		_fail("save_game 返回 false")
	if not SaveSystem.has_save(SLOT):
		_fail("存档文件不存在")

	# 2) 篡改内存数据后读档
	GameClock.day = 1
	GameClock.season = 0
	GameClock.minute = 360.0
	PlayerData.stamina = 100.0
	PlayerData.gold = 0
	PlayerData.inventory = {}
	PlayerData.has_water = false
	if not SaveSystem.load_game(SLOT):
		_fail("load_game 返回 false")

	# 3) 校验恢复
	if GameClock.day != 5 or GameClock.season != 1 or absf(GameClock.minute - 480.0) > 0.01:
		_fail("GameClock 未正确恢复（day=%d season=%d minute=%.1f）" % [GameClock.day, GameClock.season, GameClock.minute])
	if absf(PlayerData.stamina - 42.0) > 0.01:
		_fail("体力未恢复（%.1f）" % PlayerData.stamina)
	if PlayerData.gold != 321:
		_fail("金币未恢复（%d）" % PlayerData.gold)
	if PlayerData.count_item("veg_seed") != 7:
		_fail("背包未恢复（veg_seed=%d）" % PlayerData.count_item("veg_seed"))
	if not PlayerData.has_water:
		_fail("has_water 未恢复")

	# 4) 场景数据暂存协议
	var pending: Variant = SaveSystem.take_scene_data("Farm")
	if pending != null:
		_fail("无人注册 Farm 提供者时不应取到场景数据")
	SaveSystem._pending_scenes = {"Farm": {"plots": ["wet", "sprout"]}}
	var taken: Variant = SaveSystem.take_scene_data("Farm")
	if typeof(taken) != TYPE_DICTIONARY or (taken as Dictionary).get("plots", []).size() != 2:
		_fail("take_scene_data 未正确取回暂存数据")
	if SaveSystem.take_scene_data("Farm") != null:
		_fail("take_scene_data 应只返回一次（取走即清）")

	# 5) 清理测试存档
	SaveSystem.delete_save(SLOT)
	if SaveSystem.has_save(SLOT):
		_fail("测试存档未被清理")

	if _fails == 0:
		print("[test_save] 全部通过 ✔")
	else:
		print("[test_save] %d 项失败 ✘" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _fail(msg: String) -> void:
	_fails += 1
	print("[test_save] FAIL: %s" % msg)
