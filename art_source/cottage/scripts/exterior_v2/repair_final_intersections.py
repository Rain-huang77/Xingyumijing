"""Remove crossed narrow-stone profiles and coplanar stair side faces."""
import bpy,bmesh,json,random
from pathlib import Path
ROOT=Path('E:/godot/星屿秘境/output/cottage_rebuild_v2_20261120')
col=bpy.data.collections['XYV2_01_原图重建外壳']
r=random.Random(8101)
report={'stone_components_reclosed':0,'treads_widened':0}

def groups(me):
    adjacent={v.index:[] for v in me.vertices}
    for e in me.edges:
        a,b=e.vertices;adjacent[a].append(b);adjacent[b].append(a)
    seen=set();out=[]
    for v in me.vertices:
        if v.index in seen:continue
        group=[];stack=[v.index];seen.add(v.index)
        while stack:
            i=stack.pop();group.append(i)
            for j in adjacent[i]:
                if j not in seen:seen.add(j);stack.append(j)
        out.append(group)
    return out

for ob in col.objects:
    if ob.type!='MESH':continue
    if ob.get('asset_id')==9:
        old=ob.data;verts=[];faces=[];mats=[]
        for group in groups(old):
            ids=set(group)
            original_faces=[p for p in old.polygons if p.vertices[0] in ids]
            material=max(original_faces,key=lambda p:p.area).material_index
            bm=bmesh.new()
            for i in group:bm.verts.new(old.vertices[i].co)
            result=bmesh.ops.convex_hull(bm,input=list(bm.verts),use_existing_faces=False)
            for key in ['geom_unused','geom_interior']:
                discard=[g for g in result.get(key,[]) if isinstance(g,bmesh.types.BMVert) and g.is_valid and not g.link_faces]
                if discard:bmesh.ops.delete(bm,geom=discard,context='VERTS')
            bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
            bm.verts.index_update();offset=len(verts)
            verts.extend(tuple(v.co) for v in bm.verts)
            for face in bm.faces:faces.append(tuple(offset+v.index for v in face.verts));mats.append(material)
            bm.free();report['stone_components_reclosed']+=1
        me=bpy.data.meshes.new(old.name+'_closed_profiles');me.from_pydata(verts,[],faces);me.update()
        for mat in old.materials:me.materials.append(mat)
        for p,mat in zip(me.polygons,mats):p.material_index=mat
        ob.data=me
        uv=me.uv_layers.new(name='UVMap')
        for group in groups(me):
            ids=set(group);lo=[min(me.vertices[i].co[a] for i in group) for a in range(3)]
            span=[max(max(me.vertices[i].co[a] for i in group)-lo[a],.001) for a in range(3)]
            offsets=[r.uniform(.03,.18),r.uniform(.02,.14)]
            for p in me.polygons:
                if p.vertices[0] not in ids:continue
                normal_axis=max(range(3),key=lambda a:abs(p.normal[a]));axes=[a for a in range(3) if a!=normal_axis]
                for li in p.loop_indices:
                    co=me.vertices[me.loops[li].vertex_index].co
                    uv.data[li].uv=tuple(offsets[k]+.75*(co[a]-lo[a])/span[a] for k,a in enumerate(axes))
    elif ob.get('asset_id')==21 and '入户台阶' in ob.name:
        for group in groups(ob.data):
            lo=min(ob.data.vertices[i].co.x for i in group);hi=max(ob.data.vertices[i].co.x for i in group)
            if hi-lo>1:
                center=(hi+lo)/2
                for i in group:
                    v=ob.data.vertices[i];v.co.x=center+(v.co.x-center)*(1.32/(hi-lo))
                report['treads_widened']+=1
        ob.data.update()
assert report['stone_components_reclosed']==99,report
assert report['treads_widened']==2,report
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'小屋_v2_原图重建.blend'),copy=True)
bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath)
(ROOT/'reports'/'final_intersection_repairs.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
print('REPAIRED_FINAL_INTERSECTIONS',json.dumps(report))
