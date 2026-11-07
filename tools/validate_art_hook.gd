extends SceneTree
func _initialize() -> void:
	call_deferred("_go")
func _go() -> void:
	var errs := []
	for p in [
		"res://scenes/player/player.gd",
		"res://scenes/hud/hud.gd",
		"res://scenes/farm/farm.gd",
		"res://scripts/hd2d.gd",
	]:
		var s = load(p)
		if s == null:
			errs.append("load fail " + p)
		else:
			print("OK load ", p)
	# load farm scene
	var farm = load("res://scenes/farm/farm.tscn")
	if farm == null:
		errs.append("farm.tscn fail")
	else:
		var n = farm.instantiate()
		root.add_child(n)
		for i in range(30):
			await process_frame
		var player = n.get_node_or_null("Player")
		if player:
			print("player frames left=", player._frames.get("left", []).size(),
				" right=", player._frames.get("right", []).size(),
				" up=", player._frames.get("up", []).size(),
				" down=", player._frames.get("down", []).size(),
				" hoe=", player._work.get("hoe", []).size())
			if player.has_method("play_farmwork"):
				player.play_farmwork("hoe")
		var hud = n.get_node_or_null("HUD")
		if hud:
			print("hud gold=", hud.gold_label.text if hud.gold_label else "?",
				" slots=", hud.hotbar.get_child_count() if hud.hotbar else -1)
	if errs.size():
		for e in errs: push_error(e)
		quit(1)
	print("VALIDATE_OK")
	quit(0)