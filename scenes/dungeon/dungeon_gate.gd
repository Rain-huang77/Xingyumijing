extends Node3D
## 秘境入口：确认后扣体力进灰盒入门图（不改农场 P0）。

@onready var toast_label: Label = $HUD/Toast


func _ready() -> void:
	SceneRouter.current_id = "dungeon"
	GameState.set_region("dungeon")
	var title := get_node_or_null("Title") as Label3D
	if title != null:
		title.text = "入门秘境 · 灰盒"
	var sub := get_node_or_null("Subtitle") as Label3D
	if sub != null:
		sub.text = "门槛已放过 · 进图 −10 体力 · E 进入 · R 回农场"
	_toast("入门秘境 · E 进入（−10 体力）· R 回农场")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.keycode == KEY_R:
			SceneRouter.goto("farm")
		elif k.keycode == KEY_E:
			_try_enter()


func _try_enter() -> void:
	if RaidSession.active:
		SceneRouter.goto("extraction")
		return
	if not RaidSession.begin_run():
		_toast("体力不足（需要 %d）" % int(RaidSession.STAMINA_COST))
		EventBus.emit_toast("体力不足，无法进入秘境")
		return
	SceneRouter.goto("extraction")


func _toast(text: String) -> void:
	toast_label.text = text
	toast_label.modulate.a = 1.0