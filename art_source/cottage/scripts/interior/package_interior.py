import json
import shutil
import struct
import zipfile
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont

OUT=Path(__file__).resolve().parents[1]
PROJECT=OUT.parents[1]
im=Image.open(OUT/'renders'/'01_基础装修_俯视布局.png').convert('RGBA')
overlay=Image.new('RGBA',im.size,(0,0,0,0));draw=ImageDraw.Draw(overlay)
font=ImageFont.truetype('C:/Windows/Fonts/msyh.ttc',28)
small=ImageFont.truetype('C:/Windows/Fonts/msyh.ttc',24)
sx=1200/5.5
def rect(x0,y0,x1,y1):return (round(600+x0*sx),round(550-y1*sx),round(600+x1*sx),round(550-y0*sx))
zone=rect(.375,-1.375,1.875,1.375)
draw.rectangle(zone,fill=(76,153,142,55),outline=(43,113,104,230),width=3)
cx=(zone[0]+zone[2])//2
for n,line in enumerate(['玩家自由摆放区','1.50 × 2.75 米','0.25 米网格']):
    draw.text((cx,435+n*44),line,anchor='mm',font=font if n==0 else small,fill=(30,67,57,255))
aisle=rect(-.625,-1.375,.25,1.375)
draw.rectangle(aisle,outline=(173,142,76,220),width=2)
draw.text(((aisle[0]+aisle[2])//2,745),'通道',anchor='mm',font=small,fill=(89,64,28,255))
draw.text((355,855),'床与床边休息区',anchor='mm',font=small,fill=(67,49,31,255))
im=Image.alpha_composite(im,overlay)
footer=Image.new('RGB',(1200,1210),'#f2efe7');footer.paste(im.convert('RGB'),(0,0))
d=ImageDraw.Draw(footer)
d.text((45,1125),'小屋基础装修：睡眠区 + 固定照明 + 玩家自由布置空间',font=font,fill='#3c3529')
d.text((45,1170),'绿色区域与通道边框仅为设计标注，游戏内地面不显示这些线。',font=small,fill='#696153')
footer.save(OUT/'renders'/'小屋室内分区设计.png')
files=[
 'scenes/farm/modular_cottage.gd','scenes/farm/cottage_interior_layout.gd',
 'scenes/farm/furniture_starter_bed.tscn','scenes/farm/furniture_starter_rug.tscn',
 'assets/art/buildings/modular_cottage/interior/interior_layout.tres',
 'tools/verify_cottage_interior.gd','tools/capture_cottage_interior.gd',
]
for name in files:
    target=OUT/'godot_project_files'/name;target.parent.mkdir(parents=True,exist_ok=True)
    shutil.copy2(PROJECT/name,target)
blob=(OUT/'exports'/'cottage_furnished.glb').read_bytes()
n=struct.unpack_from('<I',blob,12)[0];glb=json.loads(blob[20:20+n])
counts=[sum(glb['accessors'][p['indices']]['count']//3 for p in m['primitives']) for m in glb['meshes']]
triangles=sum(counts[node['mesh']] for node in glb['nodes'] if 'mesh' in node)
assert triangles==21764,triangles
report={'furnished_triangles':triangles,'furnished_glb_bytes':len(blob),'independent_assets':['starter_bed.glb','starter_rug.glb','fixed_interior.glb'],
 'placement_grid':.25,'free_zone_m':[1.5,2.75],'validation_checks':16,'build_ui_implemented':False}
(OUT/'reports'/'delivery_validation.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
dest=OUT/'小屋_基础装修与建造预留.zip'
chosen=[OUT/'小屋_基础装修_可扩展.blend',OUT/'室内装修与建造接口.md']
chosen += [f for folder in ['exports','renders','reports','source','godot_project_files'] for f in (OUT/folder).rglob('*') if f.is_file() and f.suffix not in ['.blend','.blend1','.pyc','.log']]
with zipfile.ZipFile(dest,'w',zipfile.ZIP_DEFLATED) as archive:
    for file in chosen:archive.write(file,str(Path('小屋_基础装修')/file.relative_to(OUT)))
with zipfile.ZipFile(dest) as archive:assert archive.testzip() is None
print(json.dumps({'triangles':triangles,'zip_bytes':dest.stat().st_size,'files':len(chosen)},ensure_ascii=False))
