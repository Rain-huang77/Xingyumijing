"""Generate distinct material sources; preserve grain and mottling rather than flattening it."""
import sys
import json
import io
from pathlib import Path
import numpy as np
from PIL import Image,ImageFilter

ROOT=Path(__file__).resolve().parents[1]
OLD=ROOT.parent/'cottage_blender_20261120'
sys.path.insert(0,str(OLD/'source'))
from generate_textures import generate,get_key

REF=Path('D:/豆包下载/游戏主题风格记录 (8).png')
SPECS=[
 ('wood_roof_a',(360,380,510,470),'warm medium chestnut wood shingles, long flowing visible wood grain, fine fibers, a few small knots, subtle darker grain streaks, warm brown color variation, gently weathered handmade timber, no dirt crust'),
 ('wood_roof_b',(275,565,455,670),'slightly lighter golden chestnut roofing wood, flowing wavy grain, sparse small knots, visible natural fibers and occasional fine splits, restrained warm brown variations'),
 ('wood_beam',(500,170,650,245),'structural chestnut timber, longer flowing grain and subtle annual growth rings, a few characterful knots, darker warm brown streaks, hand-hewn but clean timber, not splintered'),
 ('wood_floor',(1005,1070,1150,1140),'warm amber brown aged porch timber, long streaks, subtle worn broad patches, visible natural grain, a little dark wear in grain creases'),
 ('stone_gray',(975,285,1028,340),'medium gray natural building stone surface with irregular broad mineral patches, gray beige flecks, fine stone grain, subtle fractured surface, no geometric outlines'),
 ('stone_warm',(240,1000,295,1060),'slightly warm gray beige fieldstone, broad mineral mottling, fine pitting, natural gray to taupe tone variation, no geometric outlines'),
 ('plaster',(650,950,699,1020),'warm ivory beige lime plaster, broad uneven warm beige mottling, gentle trowel marks, small faded patches and subtle wear, not uniformly clean, not cracked or moldy'),
]
TEX=ROOT/'textures'

def process(im,name):
    a=np.array(im.convert('RGB').resize((1024,1024)),dtype=np.float32)/255
    # Keep the model's real hue and grain detail. Only shift overall mean toward reference.
    target={
      'wood_roof_a':[.43,.275,.17],'wood_roof_b':[.47,.31,.20],
      'wood_beam':[.40,.255,.155],'wood_floor':[.46,.30,.19],
      'stone_gray':[.44,.425,.40],'stone_warm':[.48,.46,.42],'plaster':[.76,.70,.59],
    }[name]
    mean=a.mean(axis=(0,1));a=np.clip(a*np.array(target)/np.maximum(mean,.08),.025,.96)
    return Image.fromarray((a*255).astype('uint8'))

def matched_maps(im,name):
    gray=np.asarray(im.convert('L').filter(ImageFilter.GaussianBlur(.65)),dtype=float)/255
    # Derive exact spatially matching tangent normals; bevel and relief geometry do the large shapes.
    dx=(np.roll(gray,-1,1)-np.roll(gray,1,1))*.5
    dy=(np.roll(gray,-1,0)-np.roll(gray,1,0))*.5
    s=5.5 if name.startswith('wood') else 3.5
    n=np.stack([-dx*s,dy*s,np.ones_like(gray)],2)
    n/=np.linalg.norm(n,axis=2,keepdims=True)
    Image.fromarray(((n*.5+.5)*255).astype('uint8')).save(TEX/f'{name}_normal_gl.png')
    rough=np.clip((.74 if name.startswith('wood') else .83)+(gray-gray.mean())*.15,.55,.95)
    Image.fromarray((rough*255).astype('uint8')).save(TEX/f'{name}_roughness.png')

def main():
    key=get_key();report=[]
    for name,box,description in SPECS:
        with Image.open(REF) as image:crop=image.crop(box).resize((512,512))
        prompt=f'''Generate a square BASE COLOR texture for the exact stylized wooden cottage in the reference. {description}. Strong enough natural material detail to read on an individual board or stone. Continuous close-up material surface filling the entire image. Parallel wood grain runs vertically where applicable. Neutral flat diffuse illumination, no cast shadows or highlights, no perspective, no surrounding object or background, no lettering, no grid of samples, no board outlines, no brick mortar. Retain the reference's warm stylized 3D game look, no photographic grunge, no plastic smoothness.'''
        raw=TEX/'raw'/f'{name}_model.png'
        print('GENERATE '+name,flush=True)
        generate(prompt,crop,raw,key)
        with Image.open(raw) as im:final=process(im,name)
        final.save(TEX/f'{name}_basecolor.png');matched_maps(final,name)
        report.append({'material':name,'basecolor':'qwen-image-2.0-pro image-to-image generation',
            'normal':'OpenGL tangent normal reconstructed from exact generated basecolor; small-scale relief only',
            'roughness':'spatially varied roughness derived from material luminance',
            'resolution':[1024,1024],'source_crop':box})
        print('MATERIAL_OK '+name,flush=True)
    (ROOT/'reports'/'material_generation.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')

if __name__=='__main__':main()
