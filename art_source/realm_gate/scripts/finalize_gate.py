import bpy,bmesh,json,shutil,math
from pathlib import Path
from mathutils import Vector
from mathutils.bvhtree import BVHTree
ROOT=Path('E:/godot/星屿秘境/output/realm_gate_refine_20261121')
source=Path('C:/Users/Admin（无密码）/Desktop/秘境素材/建筑素材/秘境入口.blend')
backup=source.with_name('秘境入口_微调前备份.blend')
if not backup.exists():shutil.copy2(source,backup)
ob=next(o for o in bpy.context.scene.objects if o.type=='MESH');me=ob.data
original_slots=list(me.materials)
cap_slots={i for i,m in enumerate(me.materials) if m and m.name.startswith('Gate_底面原石色_')}
cap_faces=[p for p in me.polygons if p.material_index in cap_slots]
assert cap_faces
total=sum(p.area for p in cap_faces)
colors=[]
for p in cap_faces:
    mat=me.materials[p.material_index];bs=next(n for n in mat.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    colors.append((bs.inputs['Base Color'].default_value[:3],p.area))
color=tuple(sum(c[a]*area for c,area in colors)/total for a in range(3))
keep=original_slots[min(cap_slots)];keep.name='Gate_底部封口_原石色'
bs=next(n for n in keep.node_tree.nodes if n.type=='BSDF_PRINCIPLED');bs.inputs['Base Color'].default_value=(*color,1)
retained=[m for i,m in enumerate(original_slots) if i not in cap_slots]+[keep]
indices=[len(retained)-1 if p.material_index in cap_slots else retained.index(original_slots[p.material_index]) for p in me.polygons]
me.materials.clear()
for mat in retained:me.materials.append(mat)
for p,index in zip(me.polygons,indices):p.material_index=index
bm=bmesh.new();bm.from_mesh(me)
caps=[f for f in bm.faces if f.material_index==len(retained)-1]
cap_boundary=[e for e in bm.edges if e.is_boundary and any(f in caps for f in e.link_faces)]
assert not cap_boundary,'New cap has an unsealed edge'
lowest=min((ob.matrix_world@v.co).z for v in bm.verts)
main=[f for f in caps if f.calc_area()>.0005]
assert all(f.normal.z<-.8 for f in main),'Sole faces should point down'
bm.free();me.calc_loop_triangles()
images=[]
for image in bpy.data.images:
    if image.source=='FILE':
        assert image.packed_file,'Source texture is not embedded'
        images.append({'name':image.name,'packed':True,'resolution':list(image.size)})
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        space=area.spaces.active;space.shading.type='MATERIAL'
        region=space.region_3d
        region.view_location=ob.matrix_world@Vector((0,0,.03))
        region.view_distance=1.8
bpy.ops.object.select_all(action='DESELECT');ob.select_set(True);bpy.context.view_layer.objects.active=ob
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'秘境入口_底部封口微调.blend'))
bpy.ops.wm.save_as_mainfile(filepath=str(source),copy=True)
bpy.ops.export_scene.gltf(filepath=str(ROOT/'exports/realm_gate_refined.glb'),export_format='GLB',use_selection=True,export_apply=True,export_tangents=True)
data=json.loads((ROOT/'reports/refinement.json').read_text(encoding='utf-8'))
data['validation']={'new_cap_boundary_edges':len(cap_boundary),'large_cap_normals_down':True,'final_triangles':len(me.loop_triangles),'material_slots':len(me.materials),'images':images,'desktop_updated':str(source),'desktop_backup':str(backup)}
data['limitations']='Decorative leaf/petal/stem boundaries and minor pre-existing non-manifold details remain; the model is not claimed fully watertight. All newly capped underside boundaries are sealed.'
(ROOT/'reports/final_validation.json').write_text(json.dumps(data,ensure_ascii=False,indent=2),encoding='utf-8')
print('GATE_FINAL_SAVED_VALIDATED',json.dumps(data['validation'],ensure_ascii=False),flush=True)
