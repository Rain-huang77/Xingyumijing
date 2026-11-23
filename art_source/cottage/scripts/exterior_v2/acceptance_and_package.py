import json,shutil,struct,zipfile
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont

ROOT=Path(__file__).resolve().parents[1]
PROJECT=ROOT.parents[1]
REF=Path('D:/豆包下载/游戏主题风格记录 (8).png')
font=ImageFont.truetype('C:/Windows/Fonts/msyh.ttc',28)
small=ImageFont.truetype('C:/Windows/Fonts/msyh.ttc',22)

def fit_image(image,size):
    image=image.convert('RGB');image.thumbnail(size,Image.Resampling.LANCZOS)
    bg=Image.new('RGB',size,'#eeede9');bg.paste(image,((size[0]-image.width)//2,(size[1]-image.height)//2));return bg

# Make review imagery directly from the source and actual Blender renders.
board=Image.new('RGB',(1600,900),'#eeede9');d=ImageDraw.Draw(board)
with Image.open(REF) as im:board.paste(fit_image(im,(800,800)),(0,60))
with Image.open(ROOT/'renders'/'v2_01_原图角度.png') as im:board.paste(fit_image(im,(800,800)),(800,60))
d.text((28,16),'用户原始参考',font=font,fill='#30291f')
d.text((828,16),'Blender 重建实渲染 · V2',font=font,fill='#30291f')
d.text((28,865),'同类角度对照；非像素配准评分。实际模型及材质可在 Blender 中继续编辑。',font=small,fill='#625747')
board.save(ROOT/'renders'/'原图与重建_最终对比.jpg',quality=95)
detail=Image.new('RGB',(1600,1180),'#eeede9');d=ImageDraw.Draw(detail)
with Image.open(REF) as im:
    detail.paste(fit_image(im.crop((100,200,950,900)),(800,530)),(0,45))
    detail.paste(fit_image(im.crop((160,830,650,1320)),(800,530)),(0,630))
with Image.open(ROOT/'renders'/'v2_02_木瓦搭接特写.png') as im:detail.paste(fit_image(im,(800,530)),(800,45))
with Image.open(ROOT/'renders'/'v2_03_石墙基特写.png') as im:detail.paste(fit_image(im,(800,530)),(800,630))
for xy,text in [((25,8),'原图：木瓦厚度与层叠'),((825,8),'重建：独立板边、错缝、真实起伏'),((25,592),'原图：不规则石块与深浅变化'),((825,592),'重建：不同轮廓、宽度、深度与材质')]:d.text(xy,text,font=font,fill='#30291f')
detail.save(ROOT/'renders'/'木瓦与石墙_细节对照.jpg',quality=94)

geometry=json.loads((ROOT/'reports'/'geometry_v2.json').read_text(encoding='utf-8'))
validation=json.loads((ROOT/'reports'/'export_validation_v2.json').read_text(encoding='utf-8'))
binary=(ROOT/'exports'/'cottage_exterior_v2.glb').read_bytes()
n=struct.unpack_from('<I',binary,12)[0];glb=json.loads(binary[20:20+n])
mesh_tris=[sum(glb['accessors'][p['indices']]['count']//3 for p in m['primitives']) for m in glb['meshes']]
triangles=sum(mesh_tris[n['mesh']] for n in glb['nodes'] if 'mesh' in n)
assert triangles==validation['exterior_triangles']
assert any(n.get('name')=='DoorPivot' for n in glb['nodes'])
stats={'exterior_triangles':triangles,'furnished_triangles':triangles+3936,'shingles':len(geometry['roof_tiles']),
 'fieldstones':len(geometry['fieldstones']),'source_material_families':7,'embedded_images':len(glb.get('images',[])),
 'glb_bytes':len(binary),'roof_uv_issues':validation['uv_issues'],'claimed_visual_percentage':None}
(ROOT/'reports'/'final_delivery_stats.json').write_text(json.dumps(stats,ensure_ascii=False,indent=2),encoding='utf-8')
geometry['exterior_triangles']=triangles
geometry['final_note']='Final export includes the last end-grain closure pass. Use export_validation_v2.json for per-object current counts.'
(ROOT/'reports'/'geometry_v2.json').write_text(json.dumps(geometry,ensure_ascii=False,indent=2),encoding='utf-8')

readme=f'''# 木屋 V2 原图细节重建

## 结果

本版重建屋面、梁柱、门廊、台阶、烟囱、石墙基、花桶和花草；保留具备厚度与贯穿洞口的房间、独立铰链门、已完成的床和可摆放区。

- {stats['shingles']}块单独生成的木瓦轮廓，左右两坡各自不同。每坡五排，板宽变化、错缝搭接、板前端实际抬高约8.9cm；不是把木纹贴在整面平板上。
- {stats['fieldstones']}块单独生成的墙基石形状，含六边形与八边形、不等宽、不等高、不同深度与倒角，错缝组合，按灰/暖灰多个深浅材质分配。
- 七组AI生成的材料源：屋面木材A/B、结构梁、地板、灰石、暖灰石、灰泥。为避免贴图中的接缝重复到几何上，两组木材另外生成连续纹理，仍保留原始生成结果供审查。
- 材质有各自1024×1024 Base Color、变化粗糙度和空间匹配的OpenGL法线。法线由生成的Base Color重建；不将无匹配关系的随机蓝色图片当作有效法线。
- 外壳{triangles:,}三角面；含室内装修约{triangles+3936:,}三角面。完整外壳GLB约{len(binary)/1e6:.2f}MB。独立零件保留不同几何与UV，导出时按区域组合以控制物件数量。

## 文件与编辑

- 当前 Blender 文件：`C:/Users/Admin（无密码）/Desktop/秘境素材/建筑素材/小屋拼装.blend`。
- 新版源文件：`小屋_v2_原图重建.blend`，已打包贴图。
- `XYV2_01_原图重建外壳`是当前外壳；旧`XYC_01_拼装房屋`隐藏保留，不能与新版同时开启，否则会重叠。
- `XYI_*`室内集合继续独立；床、地垫和玩家摆放区不与房壳合并。
- `exports/cottage_exterior_v2.glb`为游戏外壳；`cottage_furnished_v2.glb`为包含装修的整屋；`components/`是可单独使用的屋面、石基、门廊和装饰。
- 原图、生成提示词/请求记录、法线来源和阶段渲染均保留。API密钥未写入项目。
- 石材贴图仅保留石面内部纹理，剔除生成图中的砂浆边缘，避免一个几何石块上又出现另一套砖缝。

## 实际审查过程

1. 第一轮：看全景、屋面和墙基，与原图并排。发现木瓦合并后使用了空UV、梁端外露和纹理中已有板缝。
2. 第二轮：统一UV层、按木板组件映射木纹，重生成连续木纹，裁切梁端；修门楣分块与山墙竖梁。
3. 第三轮：调整石块六/八边形轮廓、深浅、倒角，保留更多真实几何；将过强写实碎纹压回原图风格。
4. 第四轮：增加窗边石墙与墙基到灰泥的高度过渡；修正部分木梁端面的切线法线与屋脊端头收口。
5. 最终：同角度全景、木瓦特写、石墙基特写、正视和左视重新截图；接入当前游戏并重新拍照。
6. 交付前追加复查：修正窄石块轮廓交叉造成的黑缝；将踏步端头与侧撑的共面表面分开，消除黑色矩形伪影。更新截图并重跑开门进屋、室内摆放与存档检查。

## 验收判断与限制

原图的核心建筑轮廓、双坡屋面、五层木瓦、门窗与木框位置、门楣分块、石墙基、烟囱、门廊、花桶和壁灯均有对应模型。木瓦搭接和不规则石块由真实几何承担，多组纹理保留自然差异。

本版没有宣称“客观达到90%”：单张风格图没有可复现的百分比标尺，未用任意主观分数替代视觉验收。最终对照图可直接审查。仍有差异：木纹和石纹不能逐笔对应原图，石块排列不是逐块描摹的同一套排布，灯笼与花草的细节、摄影光照和未显示的背面有合理补全。原图目标相似度90%以上仍应由用户结合对照图确认。

## 游戏兼容

采用独立`modular_cottage_v2.gd`继承当前小屋控制器。农场已实际删除旧`farm_col_cabin`节点及旧碰撞资源引用，使用从新版GLB重建的`cottage_v2_structure_collision.tscn`和独立`cottage_v2_door_collision.tscn`。墙体、窗框、石基保留模型表面和真实洞口；地板、门廊、柱脚采用简化盒体，屋面采用两个斜面代理，台阶采用连续步行斜坡，门碰撞挂在铰链下随门转动。共46个静态碰撞形状及1个动态门形状，不再将旧整屋碰撞仅关闭后保留在场景中。23项安装/穿墙检查、9项开门/进屋检查和16项室内检查通过。门口F开关、实际玩家进屋、床边休息、家具摆放/存档与俯视隐藏屋顶继续有效。当前农场资源引用指向`cottage_exterior_v2.glb`。

地面位置以当前岛屿入口处实际碰撞高度对齐，避免模型悬空。接入前场景备份位于`reports/game_before_v2/`。

## 游戏内穿模修正与娃娃屋视角

- 草的避让改用房屋局部占地，覆盖房间、门廊和台阶，不依赖旧碰撞节点名称。实际实例检查：屋内和门廊下草根为0。
- 游戏内初始床移至右侧靠后；左后方保留1.25×1.925米摆放区，中间通道继续开放。床位置由游戏布局控制，Blender原始装修预览不代替游戏内新布局。
- 摆放规则保护开门扫过的区域；旧存档的原始床位迁移至新位置，玩家已有合法自定义位置仍按保存内容恢复。51个开门角度检查中门与床相交数为0。
- 新增`cottage_dollhouse.gd`：屋顶、天花板所在上部构件与朝向相机的墙面使用0.55秒平滑淡入淡出。四面墙按当前正交/透视相机方向重新计算，角度阈值带滞回以防抖动；离屋或切第一人称恢复完整房屋。
- 窗、门框、墙柱、石基和踢脚线随所属墙面隐藏；按完整连通构件拆分，避免倒角和石块边缘残留三角碎片。只改变显示，不删除物理碰撞。
- `renders/dollhouse/`包含过渡动画、四方向视图与第一人称床位检查图。背面检查临时隐藏遮挡测试相机的树，仅用于验收截图，不改变游戏内树木显示。
- `reports/dollhouse_validation.json`记录13项检查全部通过；室内16项、进屋9项和墙体/门碰撞23项也重新通过。
'''
(ROOT/'重建与验收说明.md').write_text(readme,encoding='utf-8')
shutil.copy2(REF,ROOT/'原始参考.png')
gamefiles=[
 'scenes/farm/modular_cottage_v2.gd','scenes/farm/modular_cottage.gd','scenes/farm/modular_cottage.tscn',
 'scenes/farm/cottage_interior_layout.gd','scenes/farm/furniture_starter_bed.tscn','scenes/farm/furniture_starter_rug.tscn',
 'assets/art/buildings/modular_cottage/cottage_v2_structure_collision.tscn',
 'assets/art/buildings/modular_cottage/cottage_v2_door_collision.tscn',
 'assets/art/buildings/modular_cottage/interior/interior_layout.tres',
 'tools/build_cottage_v2_collisions.gd','tools/verify_cottage_v2_collisions.gd',
 'scenes/farm/cottage_dollhouse.gd','scenes/farm/farm_grass.gd',
 'tools/verify_cottage_dollhouse.gd','tools/capture_cottage_dollhouse.gd',
 'tools/verify_cottage_interior.gd','tools/verify_modular_cottage_in_farm.gd',
]
for rel in gamefiles:
    target=ROOT/'godot_project_files'/rel;target.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(PROJECT/rel,target)
legacy_copy=ROOT/'godot_project_files/assets/art/buildings/modular_cottage/collision_data.tres'
if legacy_copy.exists():legacy_copy.unlink()
for source in [
    PROJECT/'output'/'cottage_blender_20261120'/'reports'/'farm_placement_validation.json',
    PROJECT/'output'/'cottage_interior_20261120'/'reports'/'interior_validation.json',
]:
    shutil.copy2(source,ROOT/'reports'/source.name)
for filename in ['04_游戏内_闭门.png','05_游戏内_开门.png','06_游戏内_室内.png','09_游戏内_屋顶穿模修正.png','10_游戏内_花茎修正.png']:
    source=PROJECT/'output'/'cottage_blender_20261120'/'renders'/filename
    shutil.copy2(source,ROOT/'renders'/('v2_game_'+filename))
files=[ROOT/'小屋_v2_原图重建.blend',ROOT/'原始参考.png',ROOT/'重建与验收说明.md']
for folder in ['textures','exports','source','godot_project_files']:
    files += [p for p in (ROOT/folder).rglob('*') if p.is_file() and p.suffix not in ['.blend','.blend1','.pyc']]
files += [p for p in (ROOT/'renders').glob('*') if p.is_file() and (p.name.startswith('v2_') or p.name in ['原图与重建_最终对比.jpg','木瓦与石墙_细节对照.jpg'])]
files += [p for p in (ROOT/'renders'/'dollhouse').glob('*') if p.is_file() and not p.name.startswith('fade_')]
files += [p for p in (ROOT/'reports').glob('*.json') if p.is_file()]
dest=ROOT/'木屋_V2_原图重建与验收.zip'
with zipfile.ZipFile(dest,'w',zipfile.ZIP_DEFLATED) as z:
    for p in files:z.write(p,str(Path('木屋_V2原图重建')/p.relative_to(ROOT)))
with zipfile.ZipFile(dest) as z:assert z.testzip() is None
print(json.dumps({**stats,'zip_bytes':dest.stat().st_size,'files':len(files)},ensure_ascii=False))
