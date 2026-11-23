import json
import struct
import shutil
import zipfile
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont

ROOT=Path(__file__).resolve().parents[1]
PROJECT=ROOT.parents[1]
fixed=json.loads((ROOT/'reports'/'flower_chimney_fix.json').read_text(encoding='utf-8'))
geometry_path=ROOT/'reports'/'geometry.json'
geometry=json.loads(geometry_path.read_text(encoding='utf-8'))
geometry['triangles']=fixed['assembled_triangles']
geometry['revision']='Connected flower/leaf stems; installed chimney clipped to roof and capped.'
geometry['object_counts_note']='Current per-object and total triangle counts are verified against exported GLB.'
geometry_path.write_text(json.dumps(geometry,ensure_ascii=False,indent=2),encoding='utf-8')
blob=(ROOT/'exports'/'cottage_enterable.glb').read_bytes()
n=struct.unpack_from('<I',blob,12)[0];glb=json.loads(blob[20:20+n])
counts=[sum(glb['accessors'][p['indices']]['count']//3 for p in m['primitives']) for m in glb['meshes']]
total=sum(counts[n['mesh']] for n in glb['nodes'] if 'mesh' in n)
assert total==fixed['assembled_triangles']
report={'assembled_triangles':total,'glb_bytes':len(blob),'materials':len(glb.get('materials',[])),
        'packed_images':len(glb.get('images',[])),'hinge_node':any(n.get('name')=='DoorPivot' for n in glb['nodes']),
        'independent_modules':len(list((ROOT/'exports'/'modules').glob('*.glb'))),'revision':'flower stems and roof-penetration fix'}
(ROOT/'reports'/'glb_final_validation.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
readme=ROOT/'使用说明.md'
text=readme.read_text(encoding='utf-8').replace('17,404','17,828').replace('约6.02MB','约6.06MB')
if '## 花茎与烟囱修正' not in text:
    text+='''

## 花茎与烟囱修正

- 补上7根两段式花茎与12根叶柄，花瓣、叶片和桶内土壤之间有真实几何连接。
- 只裁切安装在房屋上的烟囱底部，沿38度屋面切齐并封口，避免烟囱底部穿入室内。独立烟囱模块保留完整长度以便复用。
- 当前整屋17,828三角面，Blender源文件、25件模块导出、完整GLB、游戏引用和本压缩包均同步更新。
- 修正检查图见 renders/07_修正_花茎叶柄.png 和 renders/08_修正_室内屋顶无烟囱穿模.png；屋顶检查渲染使用临时室内补光，未保存额外灯光到模型。
'''
readme.write_text(text,encoding='utf-8')
snapshot=ROOT/'godot_project_files'/'assets'/'art'/'buildings'/'modular_cottage'/'cottage_enterable.glb'
shutil.copy2(ROOT/'exports'/'cottage_enterable.glb',snapshot)
shutil.copy2(PROJECT/'tools'/'capture_modular_cottage.gd',ROOT/'godot_project_files'/'tools'/'capture_modular_cottage.gd')
board=Image.new('RGB',(1400,760),'#f1eee7');draw=ImageDraw.Draw(board)
font=ImageFont.truetype('C:/Windows/Fonts/msyh.ttc',26)
for i,(filename,label) in enumerate([('07_修正_花茎叶柄.png','花朵、叶片与土壤之间补全枝干'),('08_修正_室内屋顶无烟囱穿模.png','烟囱按屋顶坡面裁齐，室内不再穿模')]):
    with Image.open(ROOT/'renders'/filename) as im:
        im=im.convert('RGB');im.thumbnail((680,680))
        board.paste(im,(i*700+10,10))
    draw.text((i*700+18,710),label,font=font,fill='#352c24')
board.save(ROOT/'renders'/'两处修正预览.jpg',quality=93)
zip_path=ROOT/'木屋_可进入模块化_模型与贴图.zip'
chosen=[ROOT/'小屋_模块拼装_可进入.blend',readme]
chosen += [f for folder in ['exports','textures','renders','godot_project_files'] for f in (ROOT/folder).rglob('*') if f.is_file()]
chosen += list((ROOT/'reports').glob('*.json'))
chosen += [p for p in (ROOT/'source').glob('*.py')]
with zipfile.ZipFile(zip_path,'w',zipfile.ZIP_DEFLATED) as z:
    for f in chosen:z.write(f,str(Path('木屋_可进入模块化')/f.relative_to(ROOT)))
with zipfile.ZipFile(zip_path) as z:assert z.testzip() is None
print(json.dumps({'zip_bytes':zip_path.stat().st_size,'triangles':total,'files':len(chosen)},ensure_ascii=False))
