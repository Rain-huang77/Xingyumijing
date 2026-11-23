import bpy
import json
import sys
from pathlib import Path

ROOT=Path('E:/godot/星屿秘境/output/cottage_blender_20261120')
sys.path.insert(0,str(ROOT/'source'))
from cottage_detail_geometry import add_flower_stems,trim_chimney_to_roof

original=bpy.data.filepath
backup=ROOT/'source'/'小屋_花茎烟囱修正前.blend'
if not backup.exists():bpy.ops.wm.save_as_mainfile(filepath=str(backup),copy=True)
library=bpy.data.collections['XYC_02_独立模块库']
assembly=bpy.data.collections['XYC_01_拼装房屋']
flower=next(o for o in library.objects if o.get('asset_id')==25)
add_flower_stems(flower)
chimney=next(o for o in assembly.objects if o.get('asset_id')==22)
bpy.context.view_layer.update()
clearance=trim_chimney_to_roof(chimney)
bpy.context.view_layer.update()
deps=bpy.context.evaluated_depsgraph_get()
triangles=0
for ob in assembly.objects:
    if ob.type=='MESH':
        evaluated=ob.evaluated_get(deps);mesh=evaluated.to_mesh()
        mesh.calc_loop_triangles();triangles+=len(mesh.loop_triangles)
        evaluated.to_mesh_clear()
report={'flower_stem_segments':flower.data.get('stem_segment_count'),
        'flower_instances_share_repaired_mesh':all(o.data==flower.data for o in assembly.objects if o.get('asset_id')==25),
        'chimney_min_distance_above_roof_cut_m':clearance,
        'chimney_does_not_enter_room':clearance is None or clearance>=-1e-5,
        'assembled_triangles':triangles}
assert report['flower_instances_share_repaired_mesh']
assert report['chimney_does_not_enter_room']
(ROOT/'reports'/'flower_chimney_fix.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'小屋_模块拼装_可进入.blend'),copy=True)
bpy.ops.wm.save_as_mainfile(filepath=original)
print('FLOWER_CHIMNEY_FIXED',json.dumps(report,ensure_ascii=False))
