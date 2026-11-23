import bpy,math,sys
from pathlib import Path
from mathutils import Vector

ROOT=Path('E:/godot/星屿秘境/output/cottage_rebuild_v2_20261120')
scene=bpy.context.scene;scene.frame_set(1)
for ob in bpy.data.collections['XYV2_01_原图重建外壳'].objects:ob.hide_set(False)
for name in ['XYI_03_摆放边界_仅辅助']:
    if name in bpy.data.collections:bpy.data.collections[name].hide_render=True
scene.render.engine='CYCLES';scene.cycles.samples=40;scene.cycles.use_denoising=True
scene.render.threads_mode='FIXED';scene.render.threads=8
scene.render.resolution_x=1200;scene.render.resolution_y=1200;scene.render.resolution_percentage=100
scene.render.film_transparent=False
scene.world.node_tree.nodes.get('Background').inputs[1].default_value=.24
for ob in scene.objects:
    if ob.type=='LIGHT' and ob.name.startswith('XYC_'):
        if '补光' in ob.name:ob.data.energy=350
        elif '轮廓光' in ob.name:ob.data.energy=450
        elif '主光' in ob.name:ob.data.energy=1000
data=bpy.data.materials.new('ReviewGround');data.diffuse_color=(.68,.68,.66,1)
bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.025));bpy.context.object.data.materials.append(data)
cam=scene.camera;cam.data.type='ORTHO'

def shot(name,loc,target,scale):
    cam.location=loc;cam.rotation_euler=(Vector(target)-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.ortho_scale=scale
    scene.render.filepath=str(ROOT/'renders'/name);bpy.ops.render.render(write_still=True);print('REVIEW_RENDER_OK '+name,flush=True)

shot('v2_01_原图角度.png',(-7,-9,6.8),(0,-.35,2.02),7.4)
shot('v2_02_木瓦搭接特写.png',(-5.8,-4.6,6.0),(-.95,-.35,3.8),3.65)
shot('v2_03_石墙基特写.png',(-4.8,-4.6,2.1),(-1.10,-.85,.76),3.60)
shot('v2_04_正视.png',(0,-10,2.15),(0,-.2,2.15),6.5)
shot('v2_05_左视.png',(-10,0,2.15),(0,0,2.15),6.5)
print('V2_REVIEW_SET_COMPLETE',flush=True)
