extends Node
## 会话内场景状态快照：环境改动 → 离开（内存快照）→ 重进（恢复）。
## 运行：godot --headless --path <工程> res://tools/test_scene_state.tscn
## 只操作内存，不写入玩家存档。

var _fails := 0


func _ready() -> void:
	var clock := get_tree().root.get_node("GameClock")
	clock.set("paused", true)
	clock.set("minute", 540.0)
	var farm1: Node3D = (load("res://scenes/farm/farm.tscn") as PackedScene).instantiate()
	add_child(farm1)
	await get_tree().process_frame
	var environment1 := farm1.get_node("FarmEnvironment")
	environment1.apply_save_data({
		"seed": 126847, "cloud": 0.7, "overcast": 0.3, "rain": 0.2,
		"wind_x": 0.04, "wind_y": -0.02, "ocean_time": 12.5,
	})
	var expected: Dictionary = environment1.get_save_data()
	var saved: Dictionary = farm1.get_save_data()
	if saved.has("plots") or not saved.has("environment"):
		_fail("农场快照应保存环境，不再保存已移除的田块")

	# SceneRouter 离开场景时使用的协议；capture_session 仅保存在内存。
	get_tree().root.get_node("SaveSystem").capture_session()
	farm1.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	var farm2: Node3D = (load("res://scenes/farm/farm.tscn") as PackedScene).instantiate()
	add_child(farm2)
	await get_tree().process_frame
	await get_tree().process_frame
	var environment2 := farm2.get_node("FarmEnvironment")
	if environment2.get_save_data() != expected:
		_fail("重新进入农场后环境状态未恢复")

	# 旧版本只有田块的存档仍可加载，且不会覆盖当前环境。
	farm2.apply_save_data({"plots": ["bare", "tilled", "sprout"]})
	if environment2.get_save_data() != expected:
		_fail("旧田块存档意外改变了环境")
	for removed in ["Plots", "PlotSelector", "PathToTown", "farm_socket_gate_town"]:
		if farm2.has_node(removed):
			_fail("重进农场或加载旧存档时重建了已移除节点：" + removed)
	_finish()


func _fail(msg: String) -> void:
	_fails += 1
	print("[test_scene] FAIL: %s" % msg)


func _finish() -> void:
	if _fails == 0:
		print("[test_scene] 全部通过 ✔")
	else:
		print("[test_scene] %d 项失败 ✘" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)
