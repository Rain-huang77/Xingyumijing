"""Small reusable geometry repairs, used by both the live patch and full build."""
import bpy
import bmesh
import math
from mathutils import Matrix, Vector


def add_flower_stems(ob):
    if ob.data.get('has_connected_stems'):
        return
    name='XYC_花茎深绿'
    material=bpy.data.materials.get(name) or bpy.data.materials.new(name)
    material.diffuse_color=(.075,.19,.025,1)
    material.use_nodes=True
    bs=next(n for n in material.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    bs.inputs['Base Color'].default_value=(.075,.19,.025,1)
    bs.inputs['Roughness'].default_value=.83
    ob.data.materials.append(material)
    index=len(ob.data.materials)-1
    bm=bmesh.new();bm.from_mesh(ob.data)
    segments=0

    def branch(start,end,radius):
        nonlocal segments
        start,end=Vector(start),Vector(end)
        delta=end-start
        transform=Matrix.Translation((start+end)*.5) @ delta.to_track_quat('Z','Y').to_matrix().to_4x4()
        result=bmesh.ops.create_cone(bm,cap_ends=True,cap_tris=False,segments=6,
            radius1=radius,radius2=radius*.72,depth=delta.length,matrix=transform)
        for vertex in result['verts']:
            for face in vertex.link_faces:face.material_index=index
        segments+=1

    for i in range(7):
        angle=i*2.4;r=.16 if i else 0
        flower=Vector((r*math.cos(angle),r*math.sin(angle),.22+.055*(i%3)))
        root=Vector((flower.x*.22,flower.y*.22,-.04))
        joint=Vector((flower.x*.62,flower.y*.62,flower.z*.45))
        branch(root,joint,.008)
        # Ends inside the flower center, joining the formerly floating petals.
        branch(joint,flower+Vector((0,0,-.004)),.007)
    for i in range(12):
        angle=i*2.4;r=.10+.10*(i%3)/2
        end=Vector((r*math.cos(angle),r*math.sin(angle),.10+.035*(i%3)))
        branch((end.x*.18,end.y*.18,-.025),end,.006)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.to_mesh(ob.data);bm.free();ob.data.update()
    ob.data['has_connected_stems']=True
    ob.data['stem_segment_count']=segments
    ob['stem_description']='7 two-segment flower stems and 12 leaf petioles connect into the flower-pot soil.'


def trim_chimney_to_roof(ob,ridge_z=4.46,pitch_degrees=38,surface_offset=.045):
    if ob.data.get('roof_trimmed'):
        return
    # Trim the installed chimney only. The reusable free-standing module stays whole.
    ob.data=ob.data.copy()
    ob.data.name='XYC_烟囱_屋面齐口'
    world_normal=Vector((math.tan(math.radians(pitch_degrees)),0,1)).normalized()
    world_point=Vector((0,0,ridge_z+surface_offset))
    local_point=ob.matrix_world.inverted() @ world_point
    local_normal=(ob.matrix_world.to_3x3().transposed() @ world_normal).normalized()
    bm=bmesh.new();bm.from_mesh(ob.data)
    result=bmesh.ops.bisect_plane(bm,geom=list(bm.verts)+list(bm.edges)+list(bm.faces),
        dist=1e-6,plane_co=local_point,plane_no=local_normal,clear_inner=True,clear_outer=False)
    cut_edges=[e for e in result['geom_cut'] if isinstance(e,bmesh.types.BMEdge) and e.is_boundary]
    if cut_edges:
        bmesh.ops.holes_fill(bm,edges=cut_edges,sides=0)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.to_mesh(ob.data);bm.free();ob.data.update()
    ob.data['roof_trimmed']=True
    ob['roof_cut_plane']='z = 4.46 - tan(38deg)*x + 0.045m; bottom capped within roof thickness'
    return min(world_normal.dot(ob.matrix_world @ v.co-world_point) for v in ob.data.vertices)
