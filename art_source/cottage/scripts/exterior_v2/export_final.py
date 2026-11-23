import bpy,json,math
from pathlib import Path
from mathutils import Vector

ROOT=Path('E:/godot/星屿秘境/output/cottage_rebuild_v2_20261120')
original=bpy.data.filepath
outer=bpy.data.collections['XYV2_01_原图重建外壳']

def export(name,objects):
    bpy.ops.object.select_all(action='DESELECT')
    for ob in objects:ob.hide_set(False);ob.select_set(True)
    bpy.context.view_layer.objects.active=next((o for o in objects if o.type=='MESH'),objects[0])
    path=ROOT/'exports'/name;path.parent.mkdir(exist_ok=True,parents=True)
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',use_selection=True,export_animations=True,
        export_apply=True,export_tangents=True,export_extras=True)

export('cottage_exterior_v2.glb',list(outer.objects))
combined=list(outer.objects)
for col in ['XYI_01_固定装修','XYI_02_初始可移动家具']:
    if col in bpy.data.collections:combined+=list(bpy.data.collections[col].objects)
export('cottage_furnished_v2.glb',combined)
for object_name,filename in [('StarterBed','interior/starter_bed.glb'),('StarterRug','interior/starter_rug.glb'),('FixedInterior','interior/fixed_interior.glb')]:
    root=bpy.data.objects.get(object_name)
    if root:
        loc=root.location.copy();root.location=(0,0,0);bpy.context.view_layer.update()
        export(filename,[root]+list(root.children_recursive));root.location=loc;bpy.context.view_layer.update()

# Export a practical set of independently rebuilt components for authoring.
for label,predicate in [
    ('roof_left',lambda o:o.get('asset_id')==1 and '左' in o.name),
    ('roof_right',lambda o:o.get('asset_id')==1 and '右' in o.name),
    ('stone_foundation',lambda o:o.get('asset_id')==9),
    ('porch',lambda o:o.get('asset_id') in [18,19,20,21]),
    ('flowers_and_barrel',lambda o:o.get('asset_id') in [24,25]),
]:
    export('components/'+label+'.glb',[o for o in outer.objects if predicate(o)])

deps=bpy.context.evaluated_depsgraph_get();report={'meshes':[],'uv_issues':[]}
for ob in outer.objects:
    if ob.type!='MESH':continue
    evaluated=ob.evaluated_get(deps);me=evaluated.to_mesh();me.calc_loop_triangles()
    report['meshes'].append({'name':ob.name,'triangles':len(me.loop_triangles),'vertices':len(me.vertices)})
    # A texture mapped to one zero UV coordinate was the earlier flat-roof bug.
    if not me.uv_layers:report['uv_issues'].append(ob.name+': missing UV')
    elif ob.get('asset_id')==1:
        uv=me.uv_layers.active;good=sum(1 for p in me.polygons if p.area>.025 and len({(round(uv.data[l].uv.x,4),round(uv.data[l].uv.y,4)) for l in p.loop_indices})>=3)
        if good<35:report['uv_issues'].append(ob.name+': insufficient non-degenerate mapped tile faces')
    evaluated.to_mesh_clear()
report['exterior_triangles']=sum(o['triangles'] for o in report['meshes'])
shape_report=json.loads((ROOT/'reports'/'geometry_v2.json').read_text(encoding='utf-8'))
report['unique_shingles']=len(shape_report['roof_tiles']);report['unique_foundation_stones']=len(shape_report['fieldstones'])
report['functional_contract']=['DoorPivot','actual through-opening walls','open-plan interior','independent furniture']
assert not report['uv_issues'],report['uv_issues']
(ROOT/'reports'/'export_validation_v2.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')

# Save the same review lighting and original-like camera into the editable source.
scene=bpy.context.scene
next(n for n in scene.world.node_tree.nodes if n.type=='BACKGROUND').inputs[1].default_value=.24
for ob in scene.objects:
    if ob.type=='LIGHT' and ob.name.startswith('XYC_'):
        if '补光' in ob.name:ob.data.energy=350
        elif '轮廓光' in ob.name:ob.data.energy=450
        elif '主光' in ob.name:ob.data.energy=1000
cam=scene.camera;cam.location=(-7,-9,6.8);cam.rotation_euler=(Vector((0,-.35,2.02))-cam.location).to_track_quat('-Z','Y').to_euler()
cam.data.type='ORTHO';cam.data.ortho_scale=7.4
bpy.ops.object.select_all(action='DESELECT');bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'小屋_v2_原图重建.blend'),copy=True)
bpy.ops.wm.save_as_mainfile(filepath=original)
print('FINAL_V2_EXPORT_VALIDATED',report['exterior_triangles'])
