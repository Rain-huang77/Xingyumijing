"""Replace two source maps whose generated board outlines would duplicate mesh seams."""
import sys,shutil
from pathlib import Path
from PIL import Image
ROOT=Path(__file__).resolve().parents[1]
OLD=ROOT.parent/'cottage_blender_20261120'
sys.path.insert(0,str(ROOT/'source'));sys.path.insert(0,str(OLD/'source'))
from generate_materials import process,matched_maps
from generate_textures import generate,get_key

key=get_key()
with Image.open(OLD/'textures'/'raw'/'wood_albedo_model.png') as im:
    reference=im.crop((100,50,900,950))
for name,desc in [('wood_roof_a','Chestnut brown with readable gently waving grain, a few small knots and darker fiber streaks'),('wood_roof_b','Slightly lighter golden chestnut wood with a distinct flowing vertical grain pattern and a few natural tiny knots'),('wood_floor','Warm amber brown porch timber with longer alternating grain streaks and subtle broad weathering')]:
    prompt=f'''A flat square BASE COLOR game texture showing ONLY a close microscopic continuous patch INSIDE ONE wooden plank. {desc}. Match the reference warm stylized game timber, but introduce a different natural grain pattern. All grain runs vertically from top to bottom. The whole image is one continuous wood surface. Absolutely no plank edges, no seams, no rows, no separate boards, no geometry, no shadows, no perspective, no highlights, no objects, no text. Visible grain, not plastic or blank.'''
    raw=ROOT/'textures'/'raw'/f'{name}_continuous_model.png'
    print('REFINE_MATERIAL '+name,flush=True);generate(prompt,reference,raw,key)
    with Image.open(raw) as im:final=process(im,name)
    final.save(ROOT/'textures'/f'{name}_basecolor.png');matched_maps(final,name)
    print('REFINED_OK '+name,flush=True)
