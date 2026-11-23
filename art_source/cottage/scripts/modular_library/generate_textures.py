"""Authorized DashScope texture generation plus tangent-normal validation."""
import base64
import io
import json
from pathlib import Path
import sys
import urllib.request
from PIL import Image, ImageFilter
import numpy as np

sys.path.insert(0,str(Path(__file__).resolve().parents[2]/'imagegen'/'cottage_modular_assets_20261120'))
from generate_assets import api_json,get_key,API,MODEL

ROOT=Path(__file__).resolve().parents[1]
TEX=ROOT/'textures'
REF=Path('D:/豆包下载/游戏主题风格记录 (8).png')
SPECS={
 'wood': ((890,920,945,1025), 'warm chestnut honey-brown timber, simple broad vertical wood grain, clean smooth wood, subtle painted grain, warm brown medium value, coherent grain direction. A single continuous wood surface, not assembled planks; no tile outlines, knots are small and sparse.'),
 'plaster': ((650,950,700,1020),'warm cream ivory plaster, broad very subtle beige mottling, clean smooth surface, extremely fine gentle handmade texture. No cracks, dirt, bricks or holes.'),
 'stone': ((945,280,1035,390),'neutral medium warm gray stone face, subtle broad stone mottling, clean stylized cut stone, soft low-frequency variation. One continuous stone surface, no masonry joints or brick outlines.'),
}

def data_url(im):
    b=io.BytesIO(); im.convert('RGB').save(b,format='JPEG',quality=96)
    return 'data:image/jpeg;base64,'+base64.b64encode(b.getvalue()).decode('ascii')

def generate(prompt,im,target,key):
    if target.exists():
        return
    body={'model':MODEL,'input':{'messages':[{'role':'user','content':[{'image':data_url(im)},{'text':prompt}]}]},
        'parameters':{'n':1,'size':'1024*1024','prompt_extend':False,'watermark':False}}
    req=urllib.request.Request(API,data=json.dumps(body).encode('utf-8'),headers={'Authorization':'Bearer '+key,'Content-Type':'application/json'},method='POST')
    result=api_json(req,key)
    urls=[p['image'] for c in result.get('output',{}).get('choices',[]) for p in c['message']['content'] if 'image' in p]
    if not urls: raise RuntimeError('No generated texture returned')
    with urllib.request.urlopen(urls[0],timeout=120) as r: target.write_bytes(r.read())
    target.with_suffix('.json').write_text(json.dumps({'model':MODEL,'request_id':result.get('request_id'),'usage':result.get('usage'),'prompt':prompt},ensure_ascii=False,indent=2),encoding='utf-8')

def make_periodic(im):
    # Mirrored quadrants make both image boundaries continuous and retain pixels.
    im=im.resize((512,512),Image.Resampling.LANCZOS)
    out=Image.new('RGB',(1024,1024))
    out.paste(im,(0,0)); out.paste(im.transpose(Image.Transpose.FLIP_LEFT_RIGHT),(512,0))
    out.paste(im.transpose(Image.Transpose.FLIP_TOP_BOTTOM),(0,512))
    out.paste(im.transpose(Image.Transpose.ROTATE_180),(512,512))
    return out

def albedo_process(raw,kind):
    im=raw.convert('RGB').filter(ImageFilter.MedianFilter(3)).filter(ImageFilter.GaussianBlur(.45))
    a=np.asarray(im,dtype=float)/255
    lum=a.mean(2)
    # Ensure a material remains a flat material even if model introduced illumination.
    low=np.asarray(Image.fromarray((lum*255).astype('uint8')).filter(ImageFilter.GaussianBlur(20)),dtype=float)/255
    detail=np.clip(lum-low,-.12,.12)
    broad=(low-low.mean())*.9
    target={'wood':np.array([.43,.255,.14]),'plaster':np.array([.74,.685,.57]),'stone':np.array([.405,.395,.365])}[kind]
    variation=detail*.75+broad*1.1 if kind=='wood' else detail*.36+broad*.30
    color=np.clip(target[None,None,:]+variation[:,:,None],.04,.93)
    return make_periodic(Image.fromarray((color*255).astype('uint8')))

def normal_process(albedo,raw,kind):
    gray=np.asarray(albedo.convert('L').filter(ImageFilter.GaussianBlur(1.0)),dtype=float)/255
    dx=(np.roll(gray,-1,1)-np.roll(gray,1,1))*.5
    dy=(np.roll(gray,-1,0)-np.roll(gray,1,0))*.5
    strength={'wood':5.,'plaster':2.,'stone':4.}[kind]
    matched=np.stack([-dx*strength,dy*strength,np.ones_like(gray)],axis=2)
    matched/=np.linalg.norm(matched,axis=2,keepdims=True)
    a=np.asarray(raw.convert('RGB').resize(albedo.size),dtype=float)/255
    valid=bool(a[:,:,2].mean()>.70 and abs(a[:,:,0].mean()-.5)<.22 and abs(a[:,:,1].mean()-.5)<.22)
    if valid:
        ai=a*2-1
        ai[:,:,:2]*=.25
        ai[:,:,2]=np.maximum(ai[:,:,2],.6)
        ai/=np.linalg.norm(ai,axis=2,keepdims=True)
        normal=matched*.80+ai*.20
    else:
        normal=matched
    normal/=np.linalg.norm(normal,axis=2,keepdims=True)
    return Image.fromarray(((normal*.5+.5)*255).clip(0,255).astype('uint8')),valid

def main():
    TEX.mkdir(exist_ok=True); (TEX/'raw').mkdir(exist_ok=True)
    key=get_key(); report={}
    for kind,(box,description) in SPECS.items():
        with Image.open(REF) as r: reference=r.crop(box).resize((512,512))
        prompt=f'Create a tileable flat BASE COLOR texture for a stylized 3D cottage game material. Match the reference material colors and clean stylized finish. {description} The whole square is filled edge-to-edge with material. Orthographic close surface scan, uniform neutral diffuse light, no shading gradients, no cast shadows, no object silhouette, no background, no perspective, no text.'
        raw=TEX/'raw'/f'{kind}_albedo_model.png'
        print('START ALBEDO '+kind,flush=True); generate(prompt,reference,raw,key)
        with Image.open(raw) as im: albedo=albedo_process(im,kind)
        albedo.save(TEX/f'{kind}_basecolor.png')
        normal_prompt='Convert this exact material texture to an OpenGL tangent-space NORMAL MAP for a game shader. Preserve the position of its surface features. The output is ONLY a normal map: flat regions RGB(128,128,255), shallow bumps with subtle red-green changes, predominantly lavender blue. Uniform strength, no albedo colors, no lighting, no objects, no labels. Fine shallow surface relief only.'
        raw_normal=TEX/'raw'/f'{kind}_normal_model.png'
        print('START NORMAL '+kind,flush=True); generate(normal_prompt,albedo,raw_normal,key)
        with Image.open(raw_normal) as im: normal,valid=normal_process(albedo,im,kind)
        normal.save(TEX/f'{kind}_normal_gl.png')
        Image.new('L',(1024,1024),{'wood':190,'plaster':218,'stone':205}[kind]).save(TEX/f'{kind}_roughness.png')
        report[kind]={'model':MODEL,'ai_normal_color_valid':valid,'normal_processing':'80% spatially matched albedo-derived normal + 20% validated low-amplitude model normal' if valid else 'Model output failed normal-color validation; reconstructed matched tangent normals from generated albedo.', 'resolution':[1024,1024],'periodic':True,'normal_convention':'OpenGL +Y'}
        print('OK TEXTURES '+kind,flush=True)
    (ROOT/'reports'/'texture_generation.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')

if __name__=='__main__':main()
