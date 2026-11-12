extends Node
## 场景路由（autoload: SceneRouter）

signal scene_changing(from_id: String, to_id: String)
signal scene_changed(id: String)

const SCENES := {
	"boot": "res://scenes/boot/boot.tscn",
	"farm": "res://scenes/farm/farm.tscn",
	"town": "res://scenes/town/town.tscn",
	"suburb": "res://scenes/suburb/suburb.tscn",
	"dungeon": "res://scenes/dungeon/dungeon_gate.tscn",
	"extraction": "res://scenes/extraction/entry_map.tscn",
}

var current_id := ""


func goto(path_or_id: String) -> void:
	var path := path_or_id
	var id := path_or_id
	if SCENES.has(path_or_id):
		path = SCENES[path_or_id]
	else:
		id = _id_for_path(path_or_id)
	print("[SceneRouter] %s → %s" % [current_id, id])
	var from := current_id
	scene_changing.emit(from, id)
	GameState.set_region(id)
	SaveSystem.capture_session() ## 离场快照：场景即将销毁，把 save_providers 状态缓存进内存供重进恢复
	var err := get_tree().change_scene_to_file(path)
	if err != OK:
		push_error("SceneRouter.goto failed: %s (%s)" % [path, error_string(err)])
		return
	current_id = id
	scene_changed.emit(id)


func _id_for_path(path: String) -> String:
	for k in SCENES.keys():
		if SCENES[k] == path:
			return k
	return path.get_file().get_basename()
