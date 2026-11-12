extends Area3D
## 入门图接触伤害威胁。中环挂剪影 A、核心挂剪影 B。
## 可绕开，也可被挥击打掉；不追出中环。接触伤害 / 挥击 / 死亡结算逻辑保持原口径。

const CONTACT_DAMAGE := 25.0
const HIT_COOLDOWN := 1.0
const MOVE_SPEED := 1.7
const AGGRO_RANGE := 4.5
const SWING_RANGE := 2.05
const CONTACT_RANGE := 1.0
const OUTER_HALF := 12.0
## 与玩家同一 pixel_size：玩家画布高 64px = CHAR_HEIGHT 1.6m。
const PIXEL_SIZE := 1.6 / 64.0
const FRAMES_DIR := "res://assets/art/hd2d/extract_threat/frames"
const HURT_HOLD := 0.14
const CANVAS := {
	"a": Vector2(64, 64),
	"b": Vector2(64, 80),
}

var zone_tag: String = "中环"
var skin_id: String = "a"
var max_hp: int = 3
var hp: int = 3
var home: Vector3 = Vector3.ZERO
var patrol_extent: float = 3.0
var _cd: float = 0.0
var _patrol_t: float = 0.0
var _dead: bool = false
var _label: Label3D
var _flash: float = 0.0
var _hurt_t: float = 0.0
var _sprite: AnimatedSprite3D
var _frames: SpriteFrames


func setup(pos: Vector3, tag: String, extent: float = 3.0) -> void:
	zone_tag = tag
	skin_id = "a" if tag == "中环" else "b"
	home = pos
	patrol_extent = extent
	hp = max_hp
	if _sprite == null:
		_build_visual()
	else:
		_apply_skin()
		_update_label()
	global_position = Vector3(pos.x, 0.0, pos.z)
	if not is_in_group("raid_threats"):
		add_to_group("raid_threats")
	monitoring = true
	monitorable = true
	collision_layer = 2
	collision_mask = 1
	name = "Threat_%s" % tag


func is_dead() -> bool:
	return _dead


func try_take_hit(from: Node3D) -> bool:
	if _dead or from == null:
		return false
	var d: Vector3 = global_position - from.global_position
	d.y = 0.0
	if d.length() > SWING_RANGE:
		return false
	hp -= 1
	_flash = 0.18
	_update_label()
	print("[Threat] hit zone=%s hp=%d skin=%s" % [zone_tag, hp, skin_id])
	if hp <= 0:
		_die()
	else:
		_begin_hurt()
	return true


func _ready() -> void:
	if _sprite == null:
		_build_visual()


func _process(delta: float) -> void:
	if _dead:
		return
	if _raid_locked():
		if _sprite != null and _hurt_t <= 0.0:
			_play_anim("idle")
		return
	_cd = maxf(0.0, _cd - delta)
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
		if _sprite:
			var pulse := fmod(_flash, 0.08) < 0.04
			_sprite.modulate = Color(1.45, 1.2, 1.05) if pulse else Color(1, 1, 1)
		if _flash <= 0.0 and _sprite:
			_sprite.modulate = Color(1, 1, 1)
	if _hurt_t > 0.0:
		_hurt_t = maxf(0.0, _hurt_t - delta)
	_move(delta)
	_try_contact()


func _build_visual() -> void:
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.55
	shape.height = 1.4
	col.shape = shape
	col.position = Vector3(0.0, 0.7, 0.0)
	add_child(col)

	_sprite = AnimatedSprite3D.new()
	_sprite.name = "Sprite"
	_sprite.pixel_size = PIXEL_SIZE
	_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.centered = true
	_sprite.alpha_cut = Sprite3D.ALPHA_CUT_DISCARD
	_sprite.shaded = false
	add_child(_sprite)
	_apply_skin()

	_label = Label3D.new()
	_label.font_size = 28
	_label.outline_size = 6
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.modulate = Color(1.0, 0.82, 0.72)
	add_child(_label)
	_update_label()


func _apply_skin() -> void:
	_frames = _make_frames(skin_id)
	if _sprite == null:
		return
	_sprite.sprite_frames = _frames
	var canvas: Vector2 = CANVAS.get(skin_id, Vector2(64, 64))
	_sprite.position = Vector3(0.0, canvas.y * PIXEL_SIZE * 0.5, 0.0)
	if _label != null:
		_label.position = Vector3(0.0, canvas.y * PIXEL_SIZE + 0.25, 0.0)
	_sprite.play("idle")


func _make_frames(skin: String) -> SpriteFrames:
	var sf := SpriteFrames.new()
	_add_clip(sf, skin, "idle", 4, 8.0, true)
	_add_clip(sf, skin, "walk", 4, 10.0, true)
	_add_clip(sf, skin, "death", 3, 8.0, false)
	return sf


func _add_clip(sf: SpriteFrames, skin: String, anim: String, count: int, fps: float, loop: bool) -> void:
	if sf.has_animation(anim):
		sf.clear(anim)
	else:
		sf.add_animation(anim)
	sf.set_animation_speed(anim, fps)
	sf.set_animation_loop(anim, loop)
	for i in range(1, count + 1):
		var path := "%s/extract_char_threat_%s_%s_%02d.png" % [FRAMES_DIR, skin, anim, i]
		var tex := load(path) as Texture2D
		if tex:
			sf.add_frame(anim, tex)
		else:
			push_warning("[Threat] missing frame %s" % path)


func _begin_hurt() -> void:
	_hurt_t = HURT_HOLD
	if _sprite == null:
		return
	_sprite.play("death")
	_sprite.pause()
	_sprite.frame = 0


func _play_anim(anim: String) -> void:
	if _sprite == null or _dead or _hurt_t > 0.0:
		return
	if _sprite.animation != anim or not _sprite.is_playing():
		_sprite.play(anim)


func _update_flip(dir: Vector3) -> void:
	if _sprite == null or dir.length_squared() < 0.0001:
		return
	var right := Vector3.RIGHT
	var vp := get_viewport()
	if vp != null:
		var cam := vp.get_camera_3d()
		if cam != null:
			right = cam.global_transform.basis.x
			right.y = 0.0
			if right.length_squared() > 0.0001:
				right = right.normalized()
			else:
				right = Vector3.RIGHT
	_sprite.flip_h = dir.dot(right) < 0.0


func _update_label() -> void:
	if _label == null:
		return
	if _dead:
		_label.text = ""
		return
	_label.text = "威胁·%s  %d/%d" % [zone_tag, hp, max_hp]


func _raid_locked() -> bool:
	var map := get_parent()
	if map != null and bool(map.get("_settled")):
		return true
	if not RaidSession.active or RaidSession.result != "":
		return true
	var ui: Variant = map.get("container_ui") if map != null else null
	if ui != null and bool(ui.get("visible")):
		return true
	return false


func _player() -> Node3D:
	var map := get_parent()
	if map == null:
		return null
	var p: Variant = map.get("player")
	if p is Node3D:
		return p
	return null


func _move(delta: float) -> void:
	var p := _player()
	var target := home
	var chasing := false
	if p != null:
		var to_p: Vector3 = p.global_position - global_position
		to_p.y = 0.0
		if to_p.length() <= AGGRO_RANGE and to_p.length() > 0.7:
			var next: Vector3 = global_position + to_p.normalized() * MOVE_SPEED * delta
			if _in_mid_or_core(next):
				target = p.global_position
				chasing = true
	var moved := Vector3.ZERO
	if chasing:
		var step: Vector3 = target - global_position
		step.y = 0.0
		if step.length() > 0.001:
			var nxt: Vector3 = global_position + step.normalized() * MOVE_SPEED * delta
			nxt.y = 0.0
			if _in_mid_or_core(nxt):
				moved = nxt - global_position
				global_position = nxt
	else:
		_patrol_t += delta
		var ox := sin(_patrol_t * 0.7) * patrol_extent
		var wanted := Vector3(home.x + ox, 0.0, home.z)
		var step2: Vector3 = wanted - global_position
		step2.y = 0.0
		if step2.length() > 0.05:
			var nxt2: Vector3 = global_position + step2.normalized() * (MOVE_SPEED * 0.6) * delta
			nxt2.y = 0.0
			if _in_mid_or_core(nxt2):
				moved = nxt2 - global_position
				global_position = nxt2
	moved.y = 0.0
	if moved.length() > 0.0001:
		_update_flip(moved)
		_play_anim("walk")
	else:
		_play_anim("idle")


func _in_mid_or_core(pos: Vector3) -> bool:
	return absf(pos.x) <= OUTER_HALF and absf(pos.z) <= OUTER_HALF


func _try_contact() -> void:
	if _cd > 0.0:
		return
	var p := _player()
	if p == null:
		return
	var d: Vector3 = global_position - p.global_position
	d.y = 0.0
	if d.length() > CONTACT_RANGE:
		return
	if RaidSession.has_method("apply_hit"):
		RaidSession.apply_hit(CONTACT_DAMAGE)
	_cd = HIT_COOLDOWN
	print("[Threat] contact dmg=%.0f zone=%s player_hp=%s" % [CONTACT_DAMAGE, zone_tag, str(RaidSession.get("hp"))])


func _die() -> void:
	_dead = true
	_hurt_t = 0.0
	monitoring = false
	if is_in_group("raid_threats"):
		remove_from_group("raid_threats")
	if _sprite != null:
		_sprite.modulate = Color(1, 1, 1)
		_sprite.play("death")
	_update_label()
	print("[Threat] down zone=%s" % zone_tag)
