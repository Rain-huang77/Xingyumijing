from pathlib import Path
import sys
import numpy as np
from PIL import Image,ImageFilter
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'source'))
from generate_materials import matched_maps

# Keep the original reference's broad warm wood grain rather than photographic scratch noise.
for family in ['wood_roof_a','wood_roof_b','stone_gray','stone_warm','plaster']:
    path=ROOT/'textures'/f'{family}_basecolor.png'
    backup=ROOT/'textures'/'raw'/f'{family}_before_reference_tune.png'
    if not backup.exists():Image.open(path).save(backup)
    im=Image.open(backup).convert('RGB')
    if family.startswith('wood'):
        a=np.asarray(im,dtype=float)/255
        broad=np.asarray(im.filter(ImageFilter.GaussianBlur(2.0)),dtype=float)/255
        a=broad+(a-broad)*.55
        mean=a.mean((0,1));a=(a-mean)*.72+mean
        a*=np.array([.88,.87,.86])
    elif family=='plaster':
        a=np.asarray(im,dtype=float)/255;mean=a.mean((0,1));a=(a-mean)*.70+mean
    else:
        a=np.asarray(im.filter(ImageFilter.GaussianBlur(1.5)),dtype=float)/255
        mean=a.mean((0,1));a=(a-mean)*.65+mean
    final=Image.fromarray((a.clip(0,1)*255).astype('uint8'));final.save(path);matched_maps(final,family)
print('REFERENCE_MATERIAL_TUNING_COMPLETE')
