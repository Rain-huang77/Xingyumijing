from pathlib import Path
from PIL import Image,ImageDraw,ImageFilter
from collections import deque
import shutil,json
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'assets/art/ui/warm_starlight';OUT.mkdir(parents=True,exist_ok=True)
RAW=ROOT/'output/ui_design_20261120/第一版生图'
BACK=ROOT/'output/ui_integration_20261121/before';BACK.mkdir(parents=True,exist_ok=True)
for rel in ['scenes/hud/hud.gd','scenes/ui/inventory_panel.gd','scenes/ui/pause_menu.gd','scenes/boot/boot.gd','scenes/extraction/container_ui.gd','scenes/extraction/entry_map.gd','scenes/dungeon/dungeon_gate.gd','scenes/farm/farm.gd']:
    dest=BACK/rel;dest.parent.mkdir(parents=True,exist_ok=True)
    if not dest.exists():shutil.copy2(ROOT/rel,dest)
art=Image.open(RAW/'01_农场常驻HUD.png').convert('RGBA')
loot=Image.open(RAW/'03_搜刮与鉴定.png').convert('RGBA')
comp=Image.open(RAW/'08_组件风格板.png').convert('RGBA')
def tile(name,image,box):
    image=image.crop(box).resize((128,128),Image.Resampling.LANCZOS)
    mask=Image.new('L',image.size);ImageDraw.Draw(mask).rounded_rectangle((0,0,127,127),12,fill=255);image.putalpha(mask);image.save(OUT/(name+'.png'))
for name,box in {'hoe':(572,902,673,1009),'watercan':(706,902,808,1009),'seed':(843,902,946,1009),'axe':(978,902,1081,1009),'pick':(1113,902,1217,1009),'food':(1251,902,1352,1009),'bag':(1787,33,1880,124),'coin':(1480,31,1565,119)}.items():tile(name,art,box)
for name,box in {'herb':(857,235,961,337),'ring':(857,365,961,467),'shard':(980,492,1083,593)}.items():tile(name,loot,box)
for name,box in [('paper_panel',(386,64,894,374)),('night_panel',(1015,64,1517,374))]:
    image=comp.crop(box);d=ImageDraw.Draw(image);d.rounded_rectangle((45,41,image.width-46,image.height-42),8,fill='#F3E8CE' if name=='paper_panel' else '#1C2935')
    pixels=image.load();queue=deque([(x,y) for x in range(image.width) for y in [0,image.height-1]]+[(x,y) for y in range(image.height) for x in [0,image.width-1]]);seen=set()
    while queue:
        x,y=queue.popleft()
        if (x,y) in seen or not 0<=x<image.width or not 0<=y<image.height:continue
        seen.add((x,y));r,g,b,a=pixels[x,y]
        if min(r,g,b)<140 or max(r,g,b)-min(r,g,b)>25:continue
        pixels[x,y]=(r,g,b,0)
        queue.extend([(x-1,y),(x+1,y),(x,y-1),(x,y+1)])
    image.save(OUT/(name+'.png'))
image=Image.open(RAW/'06_标题菜单.png').convert('RGB')
overlay=Image.new('RGBA',image.size);pix=overlay.load()
for x in range(940):
    alpha=255 if x<790 else round(255*(940-x)/150)
    for y in range(image.height):pix[x,y]=(25,40,50,alpha)
Image.alpha_composite(image.convert('RGBA'),overlay).convert('RGB').save(OUT/'title_background.jpg',quality=93)
Image.open(RAW/'04_出征准备.png').crop((110,150,530,527)).save(OUT/'gate_preview.png')
(OUT/'README.md').write_text('本目录组件由用户指定的暖木星辉第一版生图拆分整理。文字、数值、选中状态与容量由Godot动态绘制。来源：output/ui_design_20261120/第一版生图；模型qwen-image-2.0-pro。图稿仅作为视觉来源，不改变玩法规则。\n',encoding='utf-8')
print('WARM_UI_ASSETS_READY',len(list(OUT.glob('*.png'))))
cleanup=ROOT/'tools/clean_warm_ui_alpha.py'
if cleanup.exists():
    import subprocess,sys
    subprocess.run([sys.executable,str(cleanup)],check=True)
