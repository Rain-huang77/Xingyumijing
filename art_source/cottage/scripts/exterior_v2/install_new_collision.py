from pathlib import Path
import re,shutil
root=Path(__file__).resolve().parents[3]
backup=root/'output/cottage_rebuild_v2_20261120/reports/before_collision_replacement'
backup.mkdir(parents=True,exist_ok=True)
farm=root/'scenes/farm/farm.tscn'
if not (backup/'farm.tscn').exists():shutil.copy2(farm,backup/'farm.tscn')
text=farm.read_bytes().decode('utf-8')
text,n=re.subn(r'^\[ext_resource[^\r\n]*id="32_cabin_collision"\]\r?\n','',text,flags=re.M)
assert n==1,n
text,n=re.subn(r'^\[node name="(?:farm_col_cabin|CollisionShape3D)"[^\r\n]*parent="Cabin(?:/farm_col_cabin)?"[^\r\n]*\]\r?\n[^\[]*','',text,flags=re.M)
assert n==2,n
resource='[ext_resource type="PackedScene" path="res://assets/art/buildings/modular_cottage/cottage_v2_structure_collision.tscn" id="41_cottage_collision"]\n'
text=text.replace('[sub_resource',resource+'\n[sub_resource',1)
node='[node name="V2StructureCollisions" parent="Cabin" instance=ExtResource("41_cottage_collision")]\n\n'
text=text.replace('[node name="Player"',node+'[node name="Player"',1)
assert 'farm_col_cabin' not in text and '32_cabin_collision' not in text
farm.write_bytes(text.encode('utf-8'))
scene=root/'scenes/farm/modular_cottage.tscn'
shutil.copy2(scene,backup/'modular_cottage.tscn')
text=scene.read_text(encoding='utf-8').replace('load_steps=3','load_steps=4')
text=text.replace('[node name="ModularCottage"',resource+'\n[node name="ModularCottage"',1)
text+='\n[node name="V2StructureCollisions" parent="." instance=ExtResource("41_cottage_collision")]\n'
scene.write_text(text,encoding='utf-8')
print('REMOVED_OLD_COLLIDER_AND_INSTALLED_BAKED_V2_COLLISION')
