import bpy,bmesh,json,math,shutil
from pathlib import Path
from mathutils import Vector
ROOT=Path('E:/godot/星屿秘境/output/realm_gate_refine_20261121')
ROOT.mkdir(parents=True,exist_ok=True)
(ROOT/'exports').mkdir(exist_ok=True)
source=Path(bpy.data.filepath)
backup=ROOT/'秘境入口_微调前备份.blend'
if not backup.exists():bpy.ops.wm.save_as_mainfile(filepath=str(backup),copy=True)
meshes=[o for o in bpy.context.scene.objects if o.type=='MESH']
assert len(meshes)==1,'Expected exactly the user gate mesh'
ob=meshes[0];me=ob.data;world=ob.matrix_world.copy()
bm=bmesh.new();bm.from_mesh(me);bm.verts.ensure_lookup_table()
report={'source':str(source),'mesh':ob.name,'changes':[]}
report['before']={'vertices':len(bm.verts),'faces':len(bm.faces),'boundary_edges':sum(e.is_boundary for e in bm.edges),'nonmanifold_edges':sum(not e.is_manifold for e in bm.edges)}
# Only zero-length/zero-area debris, not the visible hand-hewn stone edges.
bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.000001)
degenerate=[f for f in bm.faces if f.calc_area()<1e-10]
report['degenerate_faces_removed']=len(degenerate)
if degenerate:bmesh.ops.delete(bm,geom=degenerate,context='FACES_ONLY')
loose=[e for e in bm.edges if e.is_wire]
if loose:bmesh.ops.delete(bm,geom=loose,context='EDGES')
vertices=[v for v in bm.verts if not v.link_edges]
if vertices:bmesh.ops.delete(bm,geom=vertices,context='VERTS')

def boundary_groups():
    remaining={e for e in bm.edges if e.is_boundary};groups=[]
    while remaining:
        edge=remaining.pop();stack=[edge];group=[edge]
        while stack:
            for v in stack.pop().verts:
                for other in v.link_edges:
                    if other in remaining:remaining.remove(other);stack.append(other);group.append(other)
        groups.append(group)
    return groups

bottom=min((world@v.co).z for v in bm.verts)
uv=bm.loops.layers.uv.active
# Bottom receives a quiet stone face sampled from the original material atlas.
material=me.materials[0]
base_image=next((n.image for n in material.node_tree.nodes if n.type=='TEX_IMAGE' and n.image and 'rgb' in n.image.name.lower()),None)
pixels=list(base_image.pixels) if base_image else []
filled=[]
for group in boundary_groups():
    verts={v for e in group for v in e.verts};coords=[world@v.co for v in verts]
    zmax=max(v.z for v in coords);zmin=min(v.z for v in coords)
    extent=Vector(tuple(max(v[i] for v in coords)-min(v[i] for v in coords) for i in range(3)))
    closed=all(sum(e in group for e in v.link_edges)==2 for v in verts)
    if not closed or zmax>bottom+.014:continue
    # The large missing sole is nearly planar; level only that landing perimeter.
    is_main=len(group)>50 and extent.y>.5
    if is_main:
        inverse=world.inverted()
        for v in verts:
            point=world@v.co;point.z=bottom;v.co=inverse@point
    samples=[]
    if pixels and uv:
        width,height=base_image.size
        for v in verts:
            for loop in v.link_loops:
                coord=loop[uv].uv
                x=max(0,min(width-1,int(coord.x*(width-1))));y=max(0,min(height-1,int(coord.y*(height-1))))
                i=(y*width+x)*4;samples.append(pixels[i:i+3])
    color=[sum(c[i] for c in samples)/len(samples) for i in range(3)] if samples else [.33,.31,.27]
    # Image samples are in scene-linear; use directly in the principled shader.
    capmat=bpy.data.materials.new('Gate_底面原石色_'+str(len(filled)+1));capmat.use_nodes=True
    bs=next((n for n in capmat.node_tree.nodes if n.type=='BSDF_PRINCIPLED'),None)
    if bs is None:
        bs=capmat.node_tree.nodes.new('ShaderNodeBsdfPrincipled');out=capmat.node_tree.nodes.new('ShaderNodeOutputMaterial');capmat.node_tree.links.new(bs.outputs['BSDF'],out.inputs['Surface'])
    bs.inputs['Base Color'].default_value=(*color,1);bs.inputs['Roughness'].default_value=.92;bs.inputs['Specular IOR Level'].default_value=.2
    me.materials.append(capmat);slot=len(me.materials)-1
    result=bmesh.ops.holes_fill(bm,edges=group,sides=0)
    caps=list(result['faces'])
    assert caps,'Bottom boundary did not produce cap faces'
    for face in caps:
        face.material_index=slot;face.smooth=False
        if uv:
            for loop in face.loops:
                p=world@loop.vert.co;loop[uv].uv=((p.x+.25)/.5,(p.y+.5))
    bmesh.ops.triangulate(bm,faces=caps,quad_method='BEAUTY',ngon_method='BEAUTY')
    filled.append({'boundary_edges':len(group),'main_sole':is_main,'min_z':zmin,'max_z':zmax})
assert any(g['main_sole'] for g in filled),'Main underside opening was not found'
bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
bm.to_mesh(me);bm.free();me.update();me.calc_loop_triangles()
report['bottom_openings_closed']=filled
report['after']={'vertices':len(me.vertices),'faces':len(me.polygons),'triangles':len(me.loop_triangles)}
check=bmesh.new();check.from_mesh(me)
report['after']['boundary_edges']=sum(e.is_boundary for e in check.edges)
report['after']['nonmanifold_edges']=sum(not e.is_manifold for e in check.edges)
main_bottom_open=[e for e in check.edges if e.is_boundary and max((world@v.co).z for v in e.verts)<bottom+.004]
report['after']['lowest_open_edges']=len(main_bottom_open)
check.free()
assert report['after']['boundary_edges']<report['before']['boundary_edges']
report['changes']=['Closed the structural underside and small low-lying stone-foot openings','Leveled the main sole boundary only','Removed zero-area debris and recalculated face normals','Preserved original texture UVs on all existing surface faces','Retained open leaf/petal/stem decorations rather than capping all open boundaries','Kept original scale, orientation, origin and stone silhouette']
for image in bpy.data.images:
    if image.source=='FILE' and image.filepath:
        path=Path(bpy.path.abspath(image.filepath))
        assert path.exists(),str(path)
bpy.ops.file.pack_all()
refined=ROOT/'秘境入口_底部封口微调.blend'
bpy.ops.wm.save_as_mainfile(filepath=str(refined))
bpy.ops.object.select_all(action='DESELECT');ob.select_set(True);bpy.context.view_layer.objects.active=ob
bpy.ops.export_scene.gltf(filepath=str(ROOT/'exports/realm_gate_refined.glb'),export_format='GLB',use_selection=True,export_apply=True,export_tangents=True)
(ROOT/'reports/refinement.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
print('GATE_REFINEMENT_COMPLETE',json.dumps(report,ensure_ascii=False),flush=True)
