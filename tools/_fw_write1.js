const fs = require('fs');
const path = require('path');
const root = process.cwd();
function write(rel, content) {
  const full = path.join(root, rel);
  fs.mkdirSync(path.dirname(full), { recursive: true });
  fs.writeFileSync(full, content, { encoding: 'utf8' });
  console.log('wrote', rel);
}

// ---------- scripts/hd2d.gd ----------
write('scripts/hd2d.gd', `extends Object
class_name Hd2d
## HD-2D 统一缩放常量（庭胥 2026-11-05 定案）
##
## 逻辑世界：1 世界单位 ≈ 64px 画布（phase1_hd）。
## 旧 assets/sprites 多为 12~16 占位，**禁止与 HD 混用同一缩放公式**。
## 场景几何用 3D mesh；角色/道具用 Quad / Sprite3D billboard 挂透明 PNG。
## 建模（.glb）管线另档，本阶段不强制真模型。

const PX_PER_UNIT := 64.0
const CELL := 1.0 ## 一格农场/地块边长（世界单位）

## 将像素尺寸转为世界单位（宽/高）。
static func px_to_world(px_w: float, px_h: float) -> Vector2:
\treturn Vector2(px_w / PX_PER_UNIT, px_h / PX_PER_UNIT)


## phase1_hd 常用路径（过审可导入套）。
const PATH_PLAYER_IDLE := "res://assets/art/phase1_hd/chars/farm_char_player_farmwork_idle_01.png"
const PATH_PLAYER_HOE_01 := "res://assets/art/phase1_hd/chars/farm_char_player_farmwork_hoe_01.png"
const PATH_TILE_TILLED := "res://assets/art/phase1_hd/tiles/farm_tile_soil_tilled_01.png"
const PATH_TILE_WET := "res://assets/art/phase1_hd/tiles/farm_tile_soil_wet_01.png"
const PATH_TILE_SEEDLING := "res://assets/art/phase1_hd/tiles/farm_tile_soil_seedling_01.png"
const PATH_TILE_SEEDLING_LAYER := "res://assets/art/phase1_hd/tiles/farm_tile_soil_seedling_layer_01.png"
const PATH_WEED := "res://assets/art/phase1_hd/props/farm_prop_weed_01.png"
const PATH_RUBBLE := "res://assets/art/phase1_hd/props/farm_prop_rubble_01.png"
const PATH_CABIN := "res://assets/art/phase1_hd/props/farm_prop_cabin_01.png"
const PATH_POND := "res://assets/art/phase1_hd/props/farm_prop_pond_01.png"
const PATH_TREE_01 := "res://assets/art/phase1_hd/trees/farm_prop_tree_chop_01.png"
`);

write('autoloads/scene_router.gd', `extends Node
## 场景路由（autoload: SceneRouter）
## 统一换场景入口；区域 id 与策划案「农场/城镇/郊区/秘境」对齐。

signal scene_changing(from_id: String, to_id: String)
signal scene_changed(id: String)

const SCENES := {
\t"boot": "res://scenes/boot/boot.tscn",
\t"farm": "res://scenes/farm.tscn",
\t"town": "res://scenes/town/town.tscn",
\t"suburb": "res://scenes/suburb/suburb.tscn",
\t"dungeon": "res://scenes/dungeon/dungeon_gate.tscn",
}

var current_id := ""


func goto(path_or_id: String) -> void:
\tvar path := path_or_id
\tvar id := path_or_id
\tif SCENES.has(path_or_id):
\t\tpath = SCENES[path_or_id]
\telse:
\t\tid = _id_for_path(path_or_id)
\tvar from := current_id
\tscene_changing.emit(from, id)
\tif GameState:
\t\tGameState.set_region(id)
\tvar err := get_tree().change_scene_to_file(path)
\tif err != OK:
\t\tpush_error("SceneRouter.goto failed: %s (%s)" % [path, error_string(err)])
\t\treturn
\tcurrent_id = id
\tscene_changed.emit(id)


func _id_for_path(path: String) -> String:
\tfor k in SCENES.keys():
\t\tif SCENES[k] == path:
\t\t\treturn k
\treturn path.get_file().get_basename()
`);

write('autoloads/save_system.gd', `extends Node
## 存档系统骨架（autoload: SaveSystem）
## 对接策划案：每日回住所睡觉存档；死亡/昏迷不可读档（见知识库 §2）。
## 本阶段为 stub：接口齐全，落盘格式后续定。

signal save_requested(slot: int)
signal load_requested(slot: int)
signal save_completed(slot: int, ok: bool)
signal load_completed(slot: int, ok: bool)

const SAVE_DIR := "user://saves"
const DEFAULT_SLOT := 0


func save_game(slot: int = DEFAULT_SLOT) -> bool:
\tsave_requested.emit(slot)
\t# TODO: 序列化 PlayerData / GameClock / GameState / 农场田块
\t# 睡觉回住所时调用；昏迷/死亡不走此路径的「读档复活」。
\tpush_warning("SaveSystem.save_game stub — slot %d 未真正落盘" % slot)
\tsave_completed.emit(slot, false)
\treturn false


func load_game(slot: int = DEFAULT_SLOT) -> bool:
\tload_requested.emit(slot)
\tpush_warning("SaveSystem.load_game stub — slot %d 无存档可读" % slot)
\tload_completed.emit(slot, false)
\treturn false


func has_save(slot: int = DEFAULT_SLOT) -> bool:
\tvar path := "%s/slot_%d.json" % [SAVE_DIR, slot]
\treturn FileAccess.file_exists(path)
`);

write('autoloads/game_state.gd', `extends Node
## 全局轻量状态（autoload: GameState）
## 当前区域、是否在秘境局内、季节快照等。
## 季节效果进秘境时快照锁定（知识库 §2.7）——局内读 dungeon_season_snapshot。

signal region_changed(region_id: String)
signal dungeon_run_changed(active: bool)

var current_region := "boot"
var in_dungeon_run := false
## 进秘境瞬间锁定的季节索引；-1 表示未在局内。
var dungeon_season_snapshot := -1


func set_region(region_id: String) -> void:
\tif current_region == region_id:
\t\treturn
\tcurrent_region = region_id
\tregion_changed.emit(region_id)


func begin_dungeon_run() -> void:
\tin_dungeon_run = true
\tdungeon_season_snapshot = GameClock.season if GameClock else 0
\tdungeon_run_changed.emit(true)


func end_dungeon_run() -> void:
\tin_dungeon_run = false
\tdungeon_season_snapshot = -1
\tdungeon_run_changed.emit(false)
`);

write('autoloads/event_bus.gd', `extends Node
## 轻量事件总线（autoload: EventBus）
## 跨系统解耦用；具体玩法信号优先放在各系统自身。
## 预留：UI toast、区域提示、剧情触发等。

signal toast(text: String)
signal region_hint(text: String)


func emit_toast(text: String) -> void:
\ttoast.emit(text)


func emit_region_hint(text: String) -> void:
\tregion_hint.emit(text)
`);

write('scenes/boot/boot.gd', `extends Control
## 启动 / 标题屏。开始游戏 → 农场；继续为 stub（无存档时禁用）。

@onready var continue_btn: Button = %ContinueButton
@onready var hint: Label = %HintLabel


func _ready() -> void:
\tif SceneRouter:
\t\tSceneRouter.current_id = "boot"
\tif GameState:
\t\tGameState.set_region("boot")
\tvar has := SaveSystem.has_save() if SaveSystem else false
\tcontinue_btn.disabled = not has
\thint.text = "WASD 移动 · 1-6 工具 · E 使用 · T 城镇 · U 郊区 · I 秘境入口" if not has else "检测到存档（读档尚未实现）"


func _on_start_pressed() -> void:
\tSceneRouter.goto("farm")


func _on_continue_pressed() -> void:
\tif SaveSystem and SaveSystem.load_game():
\t\tSceneRouter.goto("farm")
\telse:
\t\thint.text = "继续：存档系统尚未实现"
`);

write('scenes/boot/boot.tscn', `[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://scenes/boot/boot.gd" id="1_script"]

[node name="Boot" type="Control"]
layout_mode = 3
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2
script = ExtResource("1_script")

[node name="Bg" type="ColorRect" parent="."]
layout_mode = 1
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2
color = Color(0.05, 0.06, 0.1, 1)

[node name="Center" type="VBoxContainer" parent="."]
layout_mode = 1
anchors_preset = 8
anchor_left = 0.5
anchor_top = 0.5
anchor_right = 0.5
anchor_bottom = 0.5
offset_left = -180.0
offset_top = -120.0
offset_right = 180.0
offset_bottom = 140.0
grow_horizontal = 2
grow_vertical = 2
theme_override_constants/separation = 16

[node name="Title" type="Label" parent="Center"]
layout_mode = 2
theme_override_font_sizes/font_size = 42
text = "星屿秘境"
horizontal_alignment = 1

[node name="Subtitle" type="Label" parent="Center"]
layout_mode = 2
theme_override_colors/font_color = Color(0.7, 0.75, 0.85, 1)
text = "HD-2D · 农场经营 × 秘境肉鸽"
horizontal_alignment = 1

[node name="StartButton" type="Button" parent="Center"]
unique_name_in_owner = true
layout_mode = 2
text = "开始游戏"

[node name="ContinueButton" type="Button" parent="Center"]
unique_name_in_owner = true
layout_mode = 2
disabled = true
text = "继续（未开放）"

[node name="HintLabel" type="Label" parent="Center"]
unique_name_in_owner = true
layout_mode = 2
theme_override_font_sizes/font_size = 13
theme_override_colors/font_color = Color(0.55, 0.6, 0.7, 1)
text = ""
horizontal_alignment = 1
autowrap_mode = 2

[connection signal="pressed" from="StartButton" to="." method="_on_start_pressed"]
[connection signal="pressed" from="ContinueButton" to="." method="_on_continue_pressed"]
`);

// Shared region scene template helper content for .gd files
const regionGd = (classComment, regionName, backHint) => `extends Node3D
## ${classComment}

@onready var hud_layer: CanvasLayer = $HUD
@onready var toast_label: Label = $HUD/Toast


func _ready() -> void:
\tif SceneRouter:
\t\tSceneRouter.current_id = "${regionName}"
\t_toast("进入「${backHint}」· 按 R 回农场")


func _unhandled_input(event: InputEvent) -> void:
\tif event is InputEventKey and event.pressed and not event.echo:
\t\tvar k := event as InputEventKey
\t\tif k.keycode == KEY_R:
\t\t\tSceneRouter.goto("farm")
\t\telif k.keycode == KEY_T and "${regionName}" != "town":
\t\t\tSceneRouter.goto("town")
\t\telif k.keycode == KEY_U and "${regionName}" != "suburb":
\t\t\tSceneRouter.goto("suburb")
\t\telif k.keycode == KEY_I and "${regionName}" != "dungeon":
\t\t\tSceneRouter.goto("dungeon")


func _toast(text: String) -> void:
\ttoast_label.text = text
\ttoast_label.modulate.a = 1.0
\tvar tw := create_tween()
\ttw.tween_interval(2.0)
\ttw.tween_property(toast_label, "modulate:a", 0.35, 0.8)
`;

function regionTscn(rootName, scriptPath, groundColor, title, subtitle) {
  return `[gd_scene load_steps=5 format=3]

[ext_resource type="Script" path="${scriptPath}" id="1_script"]

[sub_resource type="Environment" id="Env"]
background_mode = 1
background_color = Color(0.05, 0.06, 0.11, 1)
ambient_light_source = 2
ambient_light_color = Color(0.5, 0.52, 0.62, 1)
tonemap_mode = 2

[sub_resource type="StandardMaterial3D" id="GroundMat"]
albedo_color = ${groundColor}

[sub_resource type="BoxMesh" id="GroundMesh"]
material = SubResource("GroundMat")
size = Vector3(24, 0.4, 24)

[node name="${rootName}" type="Node3D"]
script = ExtResource("1_script")

[node name="WorldEnvironment" type="WorldEnvironment" parent="."]
environment = SubResource("Env")

[node name="Sun" type="DirectionalLight3D" parent="."]
transform = Transform3D(0.866, -0.354, 0.354, 0, 0.707, 0.707, -0.5, -0.612, 0.612, 6, 12, 4)
light_color = Color(1, 0.92, 0.78, 1)
light_energy = 1.2
shadow_enabled = true

[node name="Camera3D" type="Camera3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 0.766, 0.643, 0, -0.643, 0.766, 0, 10, 12)
fov = 50.0

[node name="Ground" type="MeshInstance3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, -0.2, 0)
mesh = SubResource("GroundMesh")

[node name="Title" type="Label3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 2.2, 0)
text = "${title}"
font_size = 64
outline_size = 8
modulate = Color(1, 0.95, 0.85, 1)

[node name="Subtitle" type="Label3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1.4, 0)
text = "${subtitle}"
font_size = 28
outline_size = 4
modulate = Color(0.75, 0.8, 0.9, 1)

[node name="HUD" type="CanvasLayer" parent="."]

[node name="Toast" type="Label" parent="HUD"]
anchors_preset = 7
anchor_left = 0.5
anchor_top = 1.0
anchor_right = 0.5
anchor_bottom = 1.0
offset_left = -280.0
offset_top = -80.0
offset_right = 280.0
offset_bottom = -40.0
grow_horizontal = 2
grow_vertical = 0
theme_override_font_sizes/font_size = 16
text = ""
horizontal_alignment = 1
`;
}

write('scenes/town/town.gd', regionGd('城镇占位（HD-2D 空壳）。六店门面与 12NPC 后续接 phase1_hd / 新美术。', 'town', '城镇'));
write('scenes/town/town.tscn', regionTscn('Town', 'res://scenes/town/town.gd', 'Color(0.35, 0.38, 0.42, 1)', '城镇（占位）', '按 R 回农场 · 后续：六店 / 12NPC'));

write('scenes/suburb/suburb.gd', regionGd('郊区占位（河岸 / 林地 / 矿洞口入口后续接美术）。', 'suburb', '郊区'));
write('scenes/suburb/suburb.tscn', regionTscn('Suburb', 'res://scenes/suburb/suburb.gd', 'Color(0.28, 0.42, 0.28, 1)', '郊区（占位）', '按 R 回农场 · 后续：河岸/林地/矿洞'));

write('scenes/dungeon/dungeon_gate.gd', `extends Node3D
## 秘境入口占位。局内战斗场景尚未实现。

@onready var toast_label: Label = $HUD/Toast


func _ready() -> void:
\tif SceneRouter:
\t\tSceneRouter.current_id = "dungeon"
\t_toast("秘境入口 · 按 E 尝试进入（未实现）· R 回农场")


func _unhandled_input(event: InputEvent) -> void:
\tif event is InputEventKey and event.pressed and not event.echo:
\t\tvar k := event as InputEventKey
\t\tif k.keycode == KEY_R:
\t\t\tSceneRouter.goto("farm")
\t\telif k.keycode == KEY_E or k.keycode == KEY_SPACE:
\t\t\t_toast("秘境局内未实现 — 仅入口占位")
\t\t\tif EventBus:
\t\t\t\tEventBus.emit_toast("秘境局内未实现")


func _toast(text: String) -> void:
\ttoast_label.text = text
\ttoast_label.modulate.a = 1.0
`);
write('scenes/dungeon/dungeon_gate.tscn', regionTscn('DungeonGate', 'res://scenes/dungeon/dungeon_gate.gd', 'Color(0.22, 0.16, 0.28, 1)', '秘境入口（占位）', 'E 进入局内（未实现）· R 回农场'));

console.log('batch1 done');
