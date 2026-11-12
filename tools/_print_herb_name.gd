extends SceneTree
func _init() -> void:
	var n := LootSell.display_name("wild_herb")
	var cps := ""
	for i in n.length():
		cps += "%04X " % n.unicode_at(i)
	print("DISPLAY_NAME=", n)
	print("CODEPOINTS=", cps)
	quit()
