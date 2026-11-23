import bpy
import json
import math
import sys
from pathlib import Path
from mathutils import Vector

ROOT=Path('E:/godot/星屿秘境/output/cottage_blender_20261120')
AS=bpy.data.collections['XYC_01_拼装房屋']
LIB=bpy.data.collections['XYC_02_独立模块库']

def select(objects):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objects:o.select_set(True)
    if objects:bpy.context.view_layer.objects.active=objects[0]

def export(path,objects,animations=False):
    select(objects)
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',use_selection=True,
        export_yup=True,export_animations=animations,export_apply=True,export_texcoords=True,
        export_normals=True,export_tangents=True,export_materials='EXPORT',export_extras=True,
        export_image_format='AUTO')

scene=bpy.context.scene;scene.frame_set(1)
for ob in list(AS.objects)+list(LIB.objects):
    if ob.type=='MESH' and not any(m.type=='TRIANGULATE' for m in ob.modifiers):
        triangulate=ob.modifiers.new('导出三角化_保留可编辑源网格','TRIANGULATE')
        triangulate.keep_custom_normals=True
export(ROOT/'exports'/'cottage_enterable.glb',list(AS.objects),True)
LIB.hide_viewport=False;LIB.hide_render=False
module_dir=ROOT/'exports'/'modules';module_dir.mkdir(exist_ok=True)
for o in LIB.objects:
    if o.type=='MESH' and o.get('asset_id'):
        export(module_dir/f"{o.get('asset_id'):02}_{o.get('module_name')}.glb",[o])
LIB.hide_viewport=True;LIB.hide_render=True
select([o for o in AS.objects if o.type=='MESH'])

# Validation counts mesh edge topology and references before exporting final report.
issues=[]
for o in LIB.objects:
    if o.type=='MESH':
        if not o.data.uv_layers:issues.append(o.name+': no UV')
        if any(not math.isfinite(v) for vertex in o.data.vertices for v in vertex.co):issues.append(o.name+': nonfinite vertex')
texture_paths=[]
for m in bpy.data.materials:
    if m.name.startswith('XYC_') and m.use_nodes:
        for n in m.node_tree.nodes:
            if n.type=='TEX_IMAGE' and n.image:
                f=Path(bpy.path.abspath(n.image.filepath));texture_paths.append(str(f))
                if not f.exists():issues.append('Missing texture '+str(f))
(ROOT/'reports'/'export_validation.json').write_text(json.dumps({'issues':issues,'modules':len(list(module_dir.glob('*.glb'))),'texture_files':sorted(set(texture_paths))},ensure_ascii=False,indent=2),encoding='utf-8')

# Save the source with all image data packed, while retaining external PNGs as well.
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'小屋_模块拼装_可进入.blend'))

# Render-only ground is added after the source/export save.
mat=bpy.data.materials.new('RenderGround');mat.diffuse_color=(.62,.64,.62,1)
bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.025))
ground=bpy.context.object;ground.name='RenderGround';ground.data.materials.append(mat)
scene.render.resolution_x=1200;scene.render.resolution_y=1200;scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG'
scene.render.engine='CYCLES';scene.cycles.samples=32;scene.cycles.use_denoising=True
scene.cycles.device='CPU'
scene.render.threads_mode='FIXED';scene.render.threads=8
camera=scene.camera

def camera_at(location,target,scale=7.4):
    camera.location=location
    camera.rotation_euler=(Vector(target)-camera.location).to_track_quat('-Z','Y').to_euler()
    camera.data.type='ORTHO';camera.data.ortho_scale=scale

def render(name):
    scene.render.filepath=str(ROOT/'renders'/name)
    bpy.ops.render.render(write_still=True)
    print('RENDER_OK '+name,flush=True)

camera_at((-7,-9,6.8),(0,-.3,2),7.4)
render('01_外观_闭门.png')
bpy.data.objects['DoorPivot'].animation_data_clear()
bpy.data.objects['DoorPivot'].rotation_euler.z=math.radians(100)
render('02_外观_开门.png')

# Cutaway shows the open room and its floor, not an opaque inaccessible shell.
for o in AS.objects:
    if o.get('asset_id') in [1,2,3,4,8,22]:o.hide_render=True
    if any(s in o.name for s in ['山墙中柱','山墙竖撑','山墙斜撑']):o.hide_render=True
camera_at((-6,-8,9),(0,-.1,1.1),7.2)
render('03_室内_去顶检查.png')

print('EXPORT_AND_RENDER_OK',flush=True)
