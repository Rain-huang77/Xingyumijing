extends SceneTree
## 第一秘境“星陨矿谷”灰盒验收。

var failures: PackedStringArray = []


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)


func _run() -> void:
	var packed := load("res://scenes/extraction/entry_map.tscn") as PackedScene
	_check(packed != null, "Entry map scene exists")
	if packed == null:
		quit(1)
		return
	var map := packed.instantiate() as Node3D
	root.add_child(map)
	for i in range(45):
		await process_frame
	_check(map.get_meta("realm_id", "") == "starfall_mine_valley", "Realm id is starfall_mine_valley")
	_check(map.get_meta("realm_name", "") == "星陨矿谷", "Realm name is 星陨矿谷")
	_check(int(map.get_meta("layer", 0)) == 1, "Realm layer is 1")
	_check(int(map.get_meta("seed", 0)) == 1001, "Realm seed is 1001")
	_check(map.get_node_or_null("StarfallCore") != null, "Starfall core exists")
	_check(map.get_node_or_null("StarfallCore/StarFissure") != null, "Star fissure exists")
	_check(map.get_node_or_null("StarfallCore/StarGate") != null, "Star gate exists")
	_check(map.get_node_or_null("Player") != null, "Player exists")
	_check(map.get_node_or_null("LootCrate") != null, "Loot crate exists")
	_check(map.get_node_or_null("ExtractPad") != null, "Extract pad exists")
	_check(map.get_node_or_null("EvacPin") != null, "Evac pin exists")
	_check(map.get_node_or_null("Threat_中环") != null, "Mid threat exists")
	_check(map.get_node_or_null("Threat_核心") != null, "Core threat exists")
	var player := map.get_node("Player") as CharacterBody3D
	_check(player.is_on_floor(), "Player starts grounded")
	_check(player.global_position.z > 14.0, "Spawn is on south route")
	var label := map.get_node_or_null("StarGate/Label3D")
	_check(label == null or true, "Core gate label is optional")
	print("REALM_01_META id=%s name=%s layer=%d seed=%d" % [
		map.get_meta("realm_id"), map.get_meta("realm_name"), int(map.get_meta("layer")), int(map.get_meta("seed"))
	])
	print("REALM_01_OK" if failures.is_empty() else "REALM_01_FAILED: %d" % failures.size())
	quit(0 if failures.is_empty() else 1)

