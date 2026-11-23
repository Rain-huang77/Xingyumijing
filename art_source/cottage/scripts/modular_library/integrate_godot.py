from pathlib import Path
import json
import re
import shutil

PROJECT=Path('E:/godot/星屿秘境')
ROOT=PROJECT/'output'/'cottage_blender_20261120'
DEST=PROJECT/'assets'/'art'/'buildings'/'modular_cottage'
DEST.mkdir(parents=True,exist_ok=True)
shutil.copy2(ROOT/'exports'/'cottage_enterable.glb',DEST/'cottage_enterable.glb')
data=json.loads((ROOT/'reports'/'collision_boxes.json').read_text(encoding='utf-8'))
values=[]
for b in data['boxes']:
    x,y,z=b['center'];w,d,h=b['size']
    values.extend([x,z,-y,w,h,d])
tres='[gd_resource type="Resource" format=3]\n\n[resource]\nmetadata/boxes = PackedFloat32Array('+', '.join(f'{v:.6f}' for v in values)+')\n'
(DEST/'collision_data.tres').write_text(tres,encoding='utf-8')
(DEST/'texture_generation.json').write_bytes((ROOT/'reports'/'texture_generation.json').read_bytes())
scene='''[gd_scene load_steps=3 format=3]

[ext_resource type="PackedScene" path="res://assets/art/buildings/modular_cottage/cottage_enterable.glb" id="1"]
[ext_resource type="Script" path="res://scenes/farm/modular_cottage.gd" id="2"]

[node name="ModularCottage" type="Node3D"]
script = ExtResource("2")

[node name="Model" parent="." instance=ExtResource("1")]
'''
(PROJECT/'scenes'/'farm'/'modular_cottage.tscn').write_text(scene,encoding='utf-8')

backup=ROOT/'reports'/'before_game_integration'
backup.mkdir(exist_ok=True)
for name in ['farm.tscn','farm.gd']:
    f=PROJECT/'scenes'/'farm'/name
    if not (backup/name).exists():shutil.copy2(f,backup/name)

farm_scene=PROJECT/'scenes'/'farm'/'farm.tscn'
text=farm_scene.read_bytes().decode('utf-8')
nl='\r\n' if '\r\n' in text else '\n'
old=re.search(r'^\[ext_resource[^\r\n]+path="res://assets/art/hd2d/farm/mesh/farm_mesh_cabin_tripo.glb"[^\r\n]*',text,re.M)
if old:
    text=text[:old.start()]+'[ext_resource type="PackedScene" path="res://assets/art/buildings/modular_cottage/cottage_enterable.glb" id="7_1g5ot"]'+text[old.end():]
if 'id="40_modular_cabin"' not in text:
    anchor='[ext_resource type="PackedScene" path="res://assets/art/buildings/modular_cottage/cottage_enterable.glb" id="7_1g5ot"]'
    assert anchor in text
    text=text.replace(anchor,anchor+nl+'[ext_resource type="Script" path="res://scenes/farm/modular_cottage.gd" id="40_modular_cabin"]',1)
if 'script = ExtResource("40_modular_cabin")' not in text:
    match=re.search(r'^\[node name="Cabin"[^\r\n]+',text,re.M)
    assert match
    text=text[:match.end()]+nl+'script = ExtResource("40_modular_cabin")'+text[match.end():]
farm_scene.write_bytes(text.encode('utf-8'))

farm=PROJECT/'scenes'/'farm'/'farm.gd'
text=farm.read_bytes().decode('utf-8')
nl='\r\n' if '\r\n' in text else '\n'
old='''## F 交互：靠近木屋门或床时休息。
func _interact() -> void:
	if _near(socket_bed, Hd2d.REACH_PROP) or _near(socket_door, Hd2d.REACH_PROP):
		_sleep()
		return
	hud.toast("靠近木屋门口按 F 休息")'''.replace('\n',nl)
new='''## 门口F开关门；真正走入房间后，床位F保留休息功能。
func _interact() -> void:
	var cottage := get_node_or_null("Cabin")
	if cottage != null and cottage.has_method("contains_point"):
		var in_room: bool = cottage.call("contains_point", player.global_position)
		if in_room and _near(socket_bed, 1.0):
			_sleep()
			return
		if cottage.call("can_interact_door", player.global_position):
			cottage.call("toggle_door")
			hud.toast("木门已打开 · 可走入房间" if cottage.get("is_open") else "木门已关闭")
			return
		hud.toast("门口按 F 开关门 · 进屋后靠近床位按 F 休息")
		return
	if _near(socket_bed, Hd2d.REACH_PROP) or _near(socket_door, Hd2d.REACH_PROP):
		_sleep()
		return
	hud.toast("靠近木屋门口按 F 交互")'''.replace('\n',nl)
if old in text:text=text.replace(old,new,1)
else:assert '真正走入房间' in text,'Farm interaction changed concurrently; source was left unmodified.'
if '"cabin": $Cabin.get_save_data(),' not in text:
    text=text.replace('"ground_grid": ground_grid.get_save_data(),','"ground_grid": ground_grid.get_save_data(),'+nl+'\t\t"cabin": $Cabin.get_save_data(),',1)
if 'var cabin_data: Variant' not in text:
    anchor='\thud.toast("读档完成 · %s" % GameClock.day_text())'
    assert anchor in text
    text=text.replace(anchor,'\tvar cabin_data: Variant = data.get("cabin", {})'+nl+'\tif cabin_data is Dictionary:'+nl+'\t\t$Cabin.apply_save_data(cabin_data)'+nl+anchor,1)
farm.write_bytes(text.encode('utf-8'))
(ROOT/'.gdignore').write_text('',encoding='utf-8')
print('GODOT_INTEGRATION_PREPARED')
