from pathlib import Path
ROOT=Path('E:/godot/星屿秘境/output/cottage_rebuild_v2_20261120')
source=(ROOT/'source'/'render_review.py').read_text(encoding='utf-8')
exec(compile(source.split("shot('v2_01_")[0],str(ROOT/'source'/'render_review.py'),'exec'))
shot('v2_04_正视.png',(0,-10,2.15),(0,-.2,2.15),6.5)
shot('v2_05_左视.png',(-10,0,2.15),(0,0,2.15),6.5)
shot('v2_06_门廊与木板端头.png',(-4.8,-6,2.3),(-.4,-2.3,.55),3.8)
print('FINAL_SUPPLEMENT_COMPLETE',flush=True)
