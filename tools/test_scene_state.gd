extends Node
## 会话内场景状态快照回归测试：模拟"农场改状态 → 离开（快照）→ 重进（恢复）"。
## 运行：godot --headless --path <工程> res://tools/test_scene_state.tscn

var _fails := 0


func _ready() -> void:
	# 1) 第一次进入农场
	var farm1: Node3D = (load("res://scenes/farm/farm.tscn") as PackedScene).instantiate()
	add_child(farm1)
	await get_tree().process_frame
	if farm1.plots.is_empty():
		_fail("farm1 未收集到田块")
		_finish()
		return

	# 2) 干农活：把 5 号田翻土、12 号田播种苗
	farm1.plots[5]["state"] = "tilled"
	farm1._refresh_plot(farm1.plots[5])
	farm1.plots[12]["state"] = "sprout"
	farm1._refresh_plot(farm1.plots[12])
	var plot0_before: String = farm1.plots[0]["state"] ## 释放前留档，供 farm1 释放后对照
	print("[test_scene] 已改动田 5=tilled 12=sprout")

	# 3) 离开农场（SceneRouter.goto 内部会做的动作：capture_session 后销毁场景）
	SaveSystem.capture_session()
	farm1.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# 4) 重新进入农场
	var farm2: Node3D = (load("res://scenes/farm/farm.tscn") as PackedScene).instantiate()
	add_child(farm2)
	await get_tree().process_frame
	await get_tree().process_frame

	# 5) 校验恢复
	if farm2.plots[5]["state"] == "tilled":
		print("[test_scene] 田 5 状态恢复 ✔")
	else:
		_fail("田 5 状态丢失（实际=%s）" % str(farm2.plots[5]["state"]))
	if farm2.plots[12]["state"] == "sprout":
		print("[test_scene] 田 12 状态恢复 ✔")
	else:
		_fail("田 12 状态丢失（实际=%s）" % str(farm2.plots[12]["state"]))
	if plot0_before == farm2.plots[0]["state"]:
		print("[test_scene] 未改动田 0 状态无漂移 ✔")
	else:
		_fail("未改动田 0 的状态意外变化（%s → %s）" % [plot0_before, farm2.plots[0]["state"]])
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
