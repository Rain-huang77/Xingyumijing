import bpy
from pathlib import Path
from mathutils import Vector

ROOT=Path('E:/godot/星屿秘境/output/cottage_interior_20261120')
scene=bpy.context.scene
scene.frame_set(1)
for ob in bpy.data.collections['XYC_01_拼装房屋'].objects:
    name=ob.name
    if ob.get('asset_id') in [1,2,3,4,8,22] or any(s in name for s in ['山墙中柱','山墙竖撑','山墙斜撑']):ob.hide_render=True
scene.render.engine='CYCLES';scene.cycles.samples=32;scene.cycles.use_denoising=True
scene.render.threads_mode='FIXED';scene.render.threads=8
scene.render.resolution_x=1200;scene.render.resolution_y=1100;scene.render.resolution_percentage=100
camera=scene.camera;camera.data.type='ORTHO'

def shot(name,location,target,scale):
    camera.location=location;camera.rotation_euler=(Vector(target)-camera.location).to_track_quat('-Z','Y').to_euler();camera.data.ortho_scale=scale
    scene.render.filepath=str(ROOT/'renders'/name);bpy.ops.render.render(write_still=True);print('INTERIOR_RENDER_OK '+name,flush=True)

# Top-down view makes the unoccupied half-room and circulation unambiguous.
shot('01_基础装修_俯视布局.png',(0,0,9),(0,0,.4),5.5)
for ob in bpy.data.collections['XYC_01_拼装房屋'].objects:
    if (ob.get('asset_id') in [5,14,15,23,24,25] or
        ('正面窗' in ob.name) or ('墙角木柱' in ob.name and ob.location.y<0) or
        ('墙顶横梁' in ob.name and ob.location.y<0)):
        ob.hide_render=True
shot('02_基础装修_室内剖视.png',(4.8,-6,5.1),(0,0,1.0),5.25)
for ob in bpy.data.collections['XYC_01_拼装房屋'].objects:
    if '侧墙' in ob.name and ob.location.x>0:ob.hide_render=True
shot('03_床与壁灯细节.png',(1.8,-2.8,3.0),(-1.20,.18,1.0),3.4)
