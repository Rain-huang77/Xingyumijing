from pathlib import Path
from PIL import Image
import sys
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'source'))
from generate_materials import matched_maps
path=ROOT/'textures'/'stone_warm_basecolor.png'
backup=ROOT/'textures'/'raw'/'stone_warm_before_mortar_crop.png'
if not backup.exists():Image.open(path).save(backup)
with Image.open(backup) as image:
    final=image.crop((35,295,555,790)).resize((1024,1024),Image.Resampling.LANCZOS)
final.save(path);matched_maps(final,'stone_warm')
print('REMOVED_GENERATED_MORTAR_FROM_SINGLE_STONE_SURFACE')
