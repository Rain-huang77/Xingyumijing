import bpy
import json
from pathlib import Path

root=Path('E:/godot/星屿秘境/output/cottage_blender_20261120')
deps=bpy.context.evaluated_depsgraph_get()
path=root/'reports'/'geometry.json'
report=json.loads(path.read_text(encoding='utf-8'))
objects=[]
for ob in bpy.data.collections['XYC_01_拼装房屋'].objects:
    if ob.type=='MESH':
        evaluated=ob.evaluated_get(deps);mesh=evaluated.to_mesh();mesh.calc_loop_triangles()
        objects.append({'name':ob.name,'asset_id':ob.get('asset_id'),'vertices':len(mesh.vertices),'triangles':len(mesh.loop_triangles)})
        evaluated.to_mesh_clear()
report.update(objects=objects,vertices=sum(o['vertices'] for o in objects),triangles=sum(o['triangles'] for o in objects))
path.write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
print('GEOMETRY_REPORT_UPDATED',report['triangles'])
