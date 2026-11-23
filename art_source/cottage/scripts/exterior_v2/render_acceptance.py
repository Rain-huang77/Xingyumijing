from pathlib import Path
ROOT=Path('E:/godot/星屿秘境/output/cottage_rebuild_v2_20261120')
source=(ROOT/'source'/'render_review.py').read_text(encoding='utf-8')
exec(compile(source.split("shot('v2_01_")[0],str(ROOT/'source'/'render_review.py'),'exec'))
shot('v2_01_原图角度.png',(-7,-9,6.8),(0,-.35,2.02),7.4)
shot('v2_03_石墙基特写.png',(-4.8,-4.6,2.1),(-1.10,-.85,.76),3.60)
print('ACCEPTANCE_RENDER_COMPLETE')
