"""Segment actual icon silhouettes, remove pale matte, and bleed edge RGB into alpha."""
import sys,json,shutil
from pathlib import Path
sys.path.insert(0,'C:/Users/Admin（无密码）/.codex/tmp/warm-ui-image-libs')
import cv2
import numpy as np
from PIL import Image,ImageDraw
ROOT=Path(__file__).resolve().parents[1]
ASSET=ROOT/'assets/art/ui/warm_starlight'
OUT=ROOT/'output/ui_integration_20261121'
BACK=OUT/'before_alpha_cleanup';BACK.mkdir(exist_ok=True)
for path in ASSET.glob('*.png'):
    if not (BACK/path.name).exists():shutil.copy2(path,BACK/path.name)
RAW=ROOT/'output/ui_design_20261120/第一版生图'
comp=Image.open(RAW/'08_组件风格板.png').convert('RGB')
def bleed(rgb,alpha):
    # Transparent pixels inherit their nearest edge colour so bilinear sampling
    # cannot mix a white matte into the visible silhouette.
    filled=rgb.copy();known=alpha>120
    for _ in range(8):
        dilated=cv2.dilate(known.astype('uint8'),np.ones((3,3),np.uint8)).astype(bool)
        frontier=dilated&~known
        sums=np.zeros_like(rgb,dtype=np.float32);counts=np.zeros(alpha.shape,np.float32)
        for dy,dx in [(0,1),(1,0),(0,-1),(-1,0),(-1,-1),(-1,1),(1,-1),(1,1)]:
            moved=np.roll(known,(dy,dx),(0,1));sums+=np.roll(filled,(dy,dx),(0,1))*moved[:,:,None];counts+=moved
        filled[frontier]=(sums/np.maximum(counts[:,:,None],1))[frontier].astype('uint8')
        known=dilated
    return filled

stats=[]
for name in ['coin','bag','hoe','watercan','seed','axe','pick','food','herb','ring','shard']:
    if name=='coin':image=comp.crop((1076,870,1202,1011)).resize((256,256),Image.Resampling.LANCZOS)
    elif name=='bag':image=comp.crop((1353,874,1483,1005)).resize((256,256),Image.Resampling.LANCZOS)
    else:image=Image.open(BACK/(name+'.png')).convert('RGB').resize((256,256),Image.Resampling.LANCZOS)
    rgb=np.array(image);r,g,b=[rgb[:,:,i].astype(float) for i in range(3)]
    mask=np.full((256,256),cv2.GC_PR_BGD,np.uint8)
    mask[21:235,21:235]=cv2.GC_PR_FGD
    mask[:14]=0;mask[-14:]=0;mask[:,:14]=0;mask[:,-14:]=0
    if name in ['coin','bag']:
        mask[:]=cv2.GC_PR_BGD;mask[5:251,5:251]=cv2.GC_PR_FGD
        mask[:3]=0;mask[-3:]=0;mask[:,:3]=0;mask[:,-3:]=0
        candidate=(r-g>25)&(g-b>8)&(r>80)
    elif name=='herb':candidate=(g>r+10)&(g>b+12)
    elif name=='shard':candidate=(b>r+35)&(g>r+15)
    elif name=='ring':candidate=(r>g+35)&(r>b+55)&(r>120)
    else:candidate=((r<130)&(g<130)&(b<130))|((b>r*1.04)&(b>g*.98))|((r>g*1.35)&(r>b*1.5)&(r<220))
    candidate[:26]=False;candidate[-26:]=False;candidate[:,:26]=False;candidate[:,-26:]=False
    mask[candidate]=cv2.GC_FGD
    # Include the spout that reaches the source tile edge.
    if name=='watercan':
        mask[67:111,1:50]=cv2.GC_PR_FGD
        mask[(b>r*1.10)&(g>r*1.07)]=cv2.GC_FGD
    cv2.grabCut(cv2.cvtColor(rgb,cv2.COLOR_RGB2BGR),mask,None,np.zeros((1,65)),np.zeros((1,65)),7,cv2.GC_INIT_WITH_MASK)
    binary=((mask==1)|(mask==3)).astype('uint8')
    if name=='herb':
        binary=((g>r*1.04)&(g>b*1.18)&(g>32)).astype('uint8')
        binary=cv2.morphologyEx(binary,cv2.MORPH_CLOSE,np.ones((3,3),np.uint8))
        binary=cv2.dilate(binary,np.ones((3,3),np.uint8))
    elif name=='shard':
        binary=((b>r+25)&(g>r+12)&(b>75)).astype('uint8')
        binary=cv2.morphologyEx(binary,cv2.MORPH_CLOSE,np.ones((3,3),np.uint8))
    # Keep silhouettes, dropping small disconnected matte noise.
    count,labels,info,centers=cv2.connectedComponentsWithStats(binary)
    keep=np.zeros_like(binary)
    for i in range(1,count):
        if info[i,cv2.CC_STAT_AREA]>=90:keep[labels==i]=1
    # Slight inward antialiasing removes source matte without a blurry glow.
    inside=cv2.distanceTransform(keep,cv2.DIST_L2,3)
    alpha=np.clip(inside-.35,0,1)*255
    alpha=alpha.astype('uint8')
    rgb=bleed(rgb,alpha)
    result=Image.fromarray(np.dstack([rgb,alpha]),'RGBA')
    bounds=result.getbbox()
    result=result.crop(bounds)
    result.thumbnail((112,112),Image.Resampling.LANCZOS)
    final=Image.new('RGBA',(128,128));final.paste(result,((128-result.width)//2,(128-result.height)//2))
    final.save(ASSET/(name+'.png'))
    stats.append({'file':name+'.png','alpha':'foreground silhouette with edge colour dilation','opaque_pixels':int(np.sum(np.asarray(final)[:,:,3]>250))})

for name in ['paper_panel','night_panel']:
    rgba=np.array(Image.open(BACK/(name+'.png')).convert('RGBA'))
    # The wood frame is a single rounded silhouette. Erode off the old matte
    # and discard tiny exterior remnants, preserving the original wood inside.
    alpha=(rgba[:,:,3]>127).astype('uint8')
    count,labels,info,_=cv2.connectedComponentsWithStats(alpha)
    largest=1+int(np.argmax(info[1:,cv2.CC_STAT_AREA]));alpha=(labels==largest).astype('uint8')
    alpha=cv2.erode(alpha,np.ones((3,3),np.uint8),iterations=2)
    distance=cv2.distanceTransform(alpha,cv2.DIST_L2,3)
    alpha=(np.clip(distance-.25,0,1)*255).astype('uint8')
    core=cv2.erode(alpha,np.ones((7,7),np.uint8))>200
    _,nearest=cv2.distanceTransformWithLabels((~core).astype('uint8'),cv2.DIST_L2,5,labelType=cv2.DIST_LABEL_PIXEL)
    palette=np.zeros((nearest.max()+1,3),np.uint8)
    palette[nearest[core]]=rgba[:,:,:3][core]
    edge=(alpha>0)&~core
    rgba[:,:,:3][edge]=palette[nearest[edge]]
    rgba[:,:,:3]=bleed(rgba[:,:,:3],alpha);rgba[:,:,3]=alpha
    Image.fromarray(rgba,'RGBA').save(ASSET/(name+'.png'))
    stats.append({'file':name+'.png','alpha':'connected wood silhouette, inward matte removal and edge colour dilation'})

# Validate every edge against dark, middle and light backgrounds.
names=['paper_panel','night_panel','coin','bag','hoe','watercan','seed','axe','pick','food','herb','ring','shard']
board=Image.new('RGB',(1440,1050));d=ImageDraw.Draw(board)
for row,color in enumerate(['#101920','#677477','#f0ede5']):
    d.rectangle((0,row*350,1440,row*350+350),fill=color)
    for j,name in enumerate(names):
        im=Image.open(ASSET/(name+'.png')).convert('RGBA')
        if j<2:im.thumbnail((370,215));x=20+j*400;y=row*350+20
        else:im.thumbnail((76,76));x=20+(j-2)*127;y=row*350+260
        board.paste(im,(x,y),im)
        d.text((x,y+im.height+3),name,fill='white' if row<2 else '#302b26')
board.save(OUT/'透明边缘_深中浅背景复查.png')
(OUT/'alpha_cleanup.json').write_text(json.dumps(stats,ensure_ascii=False,indent=2),encoding='utf-8')
print('CLEANED_ALPHA',len(stats))
