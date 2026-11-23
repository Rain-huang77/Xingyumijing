import re,json,shutil
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
PROJECT=ROOT.parents[1]
DEST=PROJECT/'assets'/'art'/'buildings'/'modular_cottage'
backup=ROOT/'reports'/'game_before_v2';backup.mkdir(exist_ok=True)
for rel in ['scenes/farm/farm.tscn','scenes/farm/modular_cottage.tscn']:
    path=PROJECT/rel
    if not (backup/path.name).exists():shutil.copy2(path,backup/path.name)
if not (backup/'cottage_enterable_before_v2.glb').exists():
    shutil.copy2(DEST/'cottage_enterable.glb',backup/'cottage_enterable_before_v2.glb')
shutil.copy2(ROOT/'exports'/'cottage_exterior_v2.glb',DEST/'cottage_exterior_v2.glb')
for name in ['starter_bed','starter_rug','fixed_interior']:
    shutil.copy2(ROOT/'exports'/'interior'/f'{name}.glb',DEST/'interior'/f'{name}.glb')
for scene_name,model_id,script_id in [('farm.tscn','7_1g5ot','40_modular_cabin'),('modular_cottage.tscn','1','2')]:
    path=PROJECT/'scenes'/'farm'/scene_name;text=path.read_bytes().decode('utf-8')
    text=re.sub(r'^\[ext_resource[^\r\n]+id="'+re.escape(model_id)+r'"\]',
        '[ext_resource type="PackedScene" path="res://assets/art/buildings/modular_cottage/cottage_exterior_v2.glb" id="'+model_id+'"]',text,count=1,flags=re.M)
    text=re.sub(r'^\[ext_resource[^\r\n]+id="'+re.escape(script_id)+r'"\]',
        '[ext_resource type="Script" path="res://scenes/farm/modular_cottage_v2.gd" id="'+script_id+'"]',text,count=1,flags=re.M)
    if scene_name=='farm.tscn':
        align=json.loads((ROOT/'reports'/'ground_alignment.json').read_text(encoding='utf-8'))
        y=float(align['suggested_model_y'])
        pattern=r'(\[node name="Cabin"[^\r\n]*\]\r?\n(?:[^\[]*?))transform = Transform3D\(([^\r\n]*)\)'
        match=re.search(pattern,text)
        assert match,'Cabin transform not found'
        values=match.group(2).split(',');assert len(values)==12
        values[10]=' '+f'{y:.7f}'
        replacement=match.group(1)+'transform = Transform3D('+','.join(values)+')'
        text=text[:match.start()]+replacement+text[match.end():]
    path.write_bytes(text.encode('utf-8'))
print('V2_GAME_REFERENCES_UPDATED')
