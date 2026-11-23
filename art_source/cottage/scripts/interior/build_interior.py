"""Add starter bedroom furniture to the user's current cottage without rebuilding shell."""
import bpy
import math
import json
from pathlib import Path
from mathutils import Matrix,Vector

OUT=Path('E:/godot/星屿秘境/output/cottage_interior_20261120')
BASE=Path('E:/godot/星屿秘境/output/cottage_blender_20261120')
original=bpy.data.filepath
backup=OUT/'source'/'小屋_装修前.blend'
if not backup.exists():bpy.ops.wm.save_as_mainfile(filepath=str(backup),copy=True)
for ob in list(bpy.data.objects):
    if ob.get('xy_interior_generated'):bpy.data.objects.remove(ob,do_unlink=True)
for c in list(bpy.data.collections):
    if c.name.startswith('XYI_'):bpy.data.collections.remove(c)

def collection(name):
    c=bpy.data.collections.new(name);bpy.context.scene.collection.children.link(c);return c

fixed=collection('XYI_01_固定装修')
furniture=collection('XYI_02_初始可移动家具')
guides=collection('XYI_03_摆放边界_仅辅助')
guides.hide_render=True

def empty(name,col,loc):
    ob=bpy.data.objects.new(name,None);col.objects.link(ob);ob.location=loc
    ob['xy_interior_generated']=True;ob.empty_display_size=.12;return ob

bed=empty('StarterBed',furniture,(-1.30,.10,.40))
bed['furniture_id']='starter_bed';bed['footprint_m']=[1.10,2.10];bed['movable_later']=True
bed['placement_origin']='floor-center';bed['sleep_socket_local_blender']=[.80,-.05,0]
rug=empty('StarterRug',furniture,(-.25,.05,.40))
rug['furniture_id']='starter_rug';rug['footprint_m']=[.60,1.30];rug['blocking']=False
trimroot=empty('FixedInterior',fixed,(0,0,.40))
wood=bpy.data.materials['XYC_温棕木材']

def cloth(name,color):
    m=bpy.data.materials.get(name) or bpy.data.materials.new(name);m.use_nodes=True
    m.diffuse_color=(*color,1)
    bs=next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    bs.inputs['Base Color'].default_value=(*color,1);bs.inputs['Roughness'].default_value=.94
    bs.inputs['Sheen Weight'].default_value=.18
    # A low-strength existing plaster normal gives subtle linen relief, reusing the map.
    f=BASE/'textures'/'plaster_normal_gl.png'
    if not any(n.type=='TEX_IMAGE' for n in m.node_tree.nodes):
        tex=m.node_tree.nodes.new('ShaderNodeTexImage');tex.image=bpy.data.images.load(str(f),check_existing=True)
        tex.image.colorspace_settings.name='Non-Color'
        normal=m.node_tree.nodes.new('ShaderNodeNormalMap');normal.inputs['Strength'].default_value=.07
        m.node_tree.links.new(tex.outputs['Color'],normal.inputs['Color']);m.node_tree.links.new(normal.outputs['Normal'],bs.inputs['Normal'])
    return m

linen=cloth('XYI_亚麻米白',(.69,.63,.48))
sage=cloth('XYI_鼠尾草绿',(.22,.32,.16))
sageedge=cloth('XYI_被褥深绿边',(.14,.22,.095))
matrug=cloth('XYI_床边亚麻地垫',(.38,.29,.17))

def box(name,loc,size,material,parent,bevel=.015,segments=1):
    bpy.ops.object.select_all(action='DESELECT')
    bpy.ops.mesh.primitive_cube_add(size=1)
    ob=bpy.context.object;ob.name=name;ob.dimensions=size
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    ob.data.materials.append(material)
    uv=ob.data.uv_layers[0] if ob.data.uv_layers else ob.data.uv_layers.new(name='UVMap')
    for poly in ob.data.polygons:
        axis=max(range(3),key=lambda i:abs(poly.normal[i]));axes=[i for i in range(3) if i!=axis]
        # Timber grain follows the long face direction.
        axes.sort(key=lambda i:size[i])
        for li in poly.loop_indices:
            co=ob.data.vertices[ob.data.loops[li].vertex_index].co
            uv.data[li].uv=(co[axes[0]]+.3,co[axes[1]]+.4)
    if bevel:
        mod=ob.modifiers.new('适度倒角','BEVEL');mod.width=bevel;mod.segments=segments
        bpy.ops.object.modifier_apply(modifier=mod.name)
    for p in ob.data.polygons:p.use_smooth=False
    for c in list(ob.users_collection):c.objects.unlink(ob)
    parent.users_collection[0].objects.link(ob);ob.parent=parent;ob.location=loc
    ob['xy_interior_generated']=True
    return ob

# A simple solid-timber single bed. Raised legs and real slats, no inaccessible box.
for x in [-.48,.48]:
    for y in [-.92,.92]:box('XYI_床腿',(x,y,.17),(.10,.10,.34),wood,bed,.016,2)
    box('XYI_床侧梁',(x,0,.31),(.11,2.02,.19),wood,bed,.02,2)
for y in [-.96,.96]:box('XYI_床端梁',(0,y,.31),(1.02,.11,.19),wood,bed,.02,2)
for y in [-.72,-.24,.24,.72]:box('XYI_床板',(0,y,.37),(.96,.30,.045),wood,bed,.008)
for x in [-.48,.48]:box('XYI_床头柱',(x,.98,.55),(.10,.10,1.00),wood,bed,.019,2)
for i in range(5):box('XYI_床头板',(-.34+i*.17,.98,.77),(.165,.065,.45),wood,bed,.013,2)
box('XYI_床头顶梁',(0,.98,1.08),(1.09,.13,.10),wood,bed,.028,2)
box('XYI_床尾板',(0,-.98,.42),(1.02,.095,.25),wood,bed,.025,2)
box('XYI_亚麻床垫',(0,0,.46),(.94,1.89,.18),linen,bed,.055,3)
box('XYI_绿色被褥',(0,-.24,.585),(.96,1.38,.13),sage,bed,.055,3)
for x in [-.469,.469]:box('XYI_被褥垂边',(x,-.24,.49),(.045,1.35,.20),sageedge,bed,.017,2)
box('XYI_被褥折边',(0,.43,.655),(.94,.16,.048),linen,bed,.022,2)
pillow=box('XYI_枕头',(0,.69,.615),(.67,.41,.17),linen,bed,.075,4)
pillow.rotation_euler.z=math.radians(-3)
sleep=empty('SleepSocket',furniture,(.80,-.05,0));sleep.parent=bed

box('XYI_床边地垫',(0,0,.009),(.60,1.30,.018),matrug,rug,.015,2)
for y in [-.60,.60]:box('XYI_地垫织边',(0,y,.021),(.56,.035,.012),linen,rug,.006)

# Quiet perimeter trim finishes the room while leaving the right half empty.
for x,length in [(-1.445,.91),(1.05,1.70)]:
    box('XYI_前墙踢脚线',(x,-1.385,.085),(length,.045,.17),wood,trimroot,.008)
box('XYI_后墙踢脚线',(0,1.385,.085),(3.78,.045,.17),wood,trimroot,.008)
for x in [-1.885,1.885]:box('XYI_侧墙踢脚线',(x,0,.085),(.045,2.76,.17),wood,trimroot,.008)
lamp_source=next(o for o in bpy.data.collections['XYC_02_独立模块库'].objects if o.get('asset_id')==23)
lamp=lamp_source.copy();lamp.data=lamp_source.data;fixed.objects.link(lamp);lamp.parent=trimroot
lamp.name='XYI_床头暖光壁灯';lamp.location=(-1.30,1.37,1.35);lamp.asset_clear();lamp['xy_interior_generated']=True
data=bpy.data.lights.new('XYI_室内暖光','POINT');data.energy=38;data.color=(1,.73,.43);data.shadow_soft_size=.35
light=bpy.data.objects.new('XYI_室内暖光',data);fixed.objects.link(light);light.parent=trimroot
light.location=(-1.30,1.05,1.58);light['xy_interior_generated']=True

# Non-rendered guides describe intended zoning, not already-built furniture.
for name,loc,size in [
    ('BuildZone_Player_Free', (1.125,0,.405),(1.5,2.75,.02)),
    ('KeepClear_EntryAndAisle',(-.1875,0,.405),(.875,2.75,.02))]:
    ob=empty(name,guides,loc);ob.empty_display_type='CUBE';ob.empty_display_size=1;ob.scale=Vector(size)*.5
    ob['zone_size_m']=list(size[:2])

scene=bpy.context.scene
scene.frame_set(1)
for ob in scene.objects:
    if ob.get('xy_interior_generated') and ob.type=='MESH':
        mod=ob.modifiers.new('导出三角化','TRIANGULATE');mod.keep_custom_normals=True

def tree(root):return [root]+list(root.children_recursive)
def export(filename,objects):
    bpy.ops.object.select_all(action='DESELECT')
    for ob in objects:ob.select_set(True)
    bpy.context.view_layer.objects.active=objects[0]
    bpy.ops.export_scene.gltf(filepath=str(OUT/'exports'/filename),export_format='GLB',use_selection=True,
        export_yup=True,export_animations=False,export_apply=True,export_tangents=True,export_extras=True)

# Export modules at floor-center origin; reapply their authored placement afterwards.
for root,name in [(bed,'starter_bed.glb'),(rug,'starter_rug.glb'),(trimroot,'fixed_interior.glb')]:
    loc=root.location.copy();root.location=(0,0,0);bpy.context.view_layer.update()
    export(name,tree(root));root.location=loc;bpy.context.view_layer.update()

deps=bpy.context.evaluated_depsgraph_get();parts=[]
for col in [fixed,furniture]:
    for ob in col.objects:
        if ob.type=='MESH':
            e=ob.evaluated_get(deps);me=e.to_mesh();me.calc_loop_triangles()
            parts.append({'name':ob.name,'triangles':len(me.loop_triangles)})
            e.to_mesh_clear()
report={'interior_triangles':sum(p['triangles'] for p in parts),'mesh_objects':len(parts),
    'bed_footprint_m':[1.10,2.10],'bed_position_blender':list(bed.location),
    'player_free_zone_m':[1.5,2.75],'grid_m':.25,'aisle_width_m':.875,'parts':parts}
(OUT/'reports'/'interior_geometry.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
bpy.ops.object.select_all(action='DESELECT')
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'小屋_基础装修_可扩展.blend'),copy=True)
bpy.ops.wm.save_as_mainfile(filepath=str(BASE/'小屋_模块拼装_可进入.blend'),copy=True)
bpy.ops.wm.save_as_mainfile(filepath=original)
print('INTERIOR_BUILD_OK',json.dumps({k:v for k,v in report.items() if k!='parts'},ensure_ascii=False))
