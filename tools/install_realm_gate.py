from pathlib import Path
import re
ROOT=Path(__file__).resolve().parents[1]
farm=ROOT/'scenes/farm/farm.gd'
text=farm.read_text(encoding='utf-8-sig')
text,n=re.subn(r'^func _build_realm_gate\(\)[^\n]*:\n.*?(?=^func _near\()',
'''func _build_realm_gate() -> void:
	# The authored scene owns both the refined mesh and its new fitted collision.
	realm_gate = get_node_or_null("RealmGate") as Node3D
	if realm_gate == null:
		realm_gate = preload("res://scenes/farm/realm_gate.tscn").instantiate() as Node3D
		realm_gate.position = REALM_GATE_POS
		add_child(realm_gate)
	if ground_grid != null:
		ground_grid.call_deferred("refresh_occupied_cells")


''',text,flags=re.M|re.S)
assert n==1,n
text=text.replace('var d := player.global_position - REALM_GATE_POS','var d := player.global_position - (realm_gate.global_position if is_instance_valid(realm_gate) else REALM_GATE_POS)')
farm.write_text(text,encoding='utf-8')
scene=ROOT/'scenes/farm/farm.tscn'
backup=ROOT/'output/realm_gate_import_20261121/before/farm.tscn'
if not backup.exists():backup.write_bytes(scene.read_bytes())
text=scene.read_bytes().decode('utf-8')
assert '42_realm_gate' not in text
resource='[ext_resource type="PackedScene" path="res://scenes/farm/realm_gate.tscn" id="42_realm_gate"]\n\n'
text=text.replace('[sub_resource',resource+'[sub_resource',1)
node='[node name="RealmGate" parent="." instance=ExtResource("42_realm_gate")]\nposition = Vector3(-10, 0, -12)\n\n'
text=text.replace('[node name="Cabin"',node+'[node name="Cabin"',1)
scene.write_bytes(text.encode('utf-8'))
print('INSTALLED_REFINED_GATE_REMOVED_PLACEHOLDER_BUILDER')
