extends SceneTree
## 校验灰盒新资源可加载（items/settle/sfx）+ entry_map 可实例化

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var missing: PackedStringArray = PackedStringArray()
	var ids: PackedStringArray = PackedStringArray([
		"rags", "rusty_nail", "wild_herb", "copper_ring",
		"void_shard", "sun_coin", "blood_gem", "iron_hoe", "cloth_shirt"
	])
	for id in ids:
		var p: String = ExtractUi.item_icon_path(id)
		if ExtractUi.tex(p) == null:
			missing.append(p)
	for q in range(6):
		var sp: String = ExtractUi.identify_sfx_path(q)
		if ExtractUi.audio(sp) == null:
			missing.append(sp)
	for kind in ["extract", "death", "timeout"]:
		var pp: String = ExtractUi.settle_panel_path(kind)
		if ExtractUi.tex(pp) == null:
			missing.append(pp)
	if ExtractUi.tex(ExtractUi.SETTLE_BTN_IDLE) == null:
		missing.append(ExtractUi.SETTLE_BTN_IDLE)
	if ExtractUi.tex(ExtractUi.SETTLE_BTN_HOVER) == null:
		missing.append(ExtractUi.SETTLE_BTN_HOVER)
	var packed: PackedScene = load("res://scenes/extraction/entry_map.tscn") as PackedScene
	if packed == null:
		missing.append("entry_map.tscn")
	else:
		var map: Node = packed.instantiate()
		if map == null:
			missing.append("entry_map.instantiate")
		else:
			root.add_child(map)
			for i in range(30):
				await process_frame
			map.queue_free()
	if missing.is_empty():
		print("WIRE_ASSETS_OK icons=9 sfx=6 settle=3+btn entry_map=ok")
		quit(0)
	else:
		for m in missing:
			push_error("MISSING " + m)
		print("WIRE_ASSETS_FAIL count=", missing.size())
		quit(1)