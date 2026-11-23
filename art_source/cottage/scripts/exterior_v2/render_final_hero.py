from pathlib import Path
ROOT=Path('E:/godot/星屿秘境/output/cottage_rebuild_v2_20261120')
source=(ROOT/'source'/'render_review.py').read_text(encoding='utf-8')
prefix=source.split("shot('v2_01_")[0]
exec(compile(prefix,str(ROOT/'source'/'render_review.py'),'exec'))
shot('v2_01_原图角度.png',(-7,-9,6.8),(0,-.35,2.02),7.4)
shot('v2_06_门廊与木板端头.png',(-4,-5,2.9),(-.6,-2.3,.5),3.7)
print('HERO_AND_PORCH_REVIEW_COMPLETE')
