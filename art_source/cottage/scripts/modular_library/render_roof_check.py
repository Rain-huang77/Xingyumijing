import bpy
from pathlib import Path
from mathutils import Vector

root=Path('E:/godot/星屿秘境/output/cottage_blender_20261120')
scene=bpy.context.scene
camera=scene.camera
camera.location=(.05,-.35,1.95)
camera.rotation_euler=(Vector((.75,.77,3.85))-camera.location).to_track_quat('-Z','Y').to_euler()
camera.data.type='PERSP';camera.data.lens=22
data=bpy.data.lights.new('CheckOnlyInteriorLight','POINT');data.energy=110;data.shadow_soft_size=.45
ob=bpy.data.objects.new('CheckOnlyInteriorLight',data);scene.collection.objects.link(ob);ob.location=(.1,-.25,2.1)
scene.render.engine='CYCLES';scene.cycles.samples=20;scene.cycles.use_denoising=True
scene.render.threads_mode='FIXED';scene.render.threads=8
scene.render.resolution_x=1000;scene.render.resolution_y=1000;scene.render.resolution_percentage=100
scene.render.filepath=str(root/'renders'/'08_修正_室内屋顶无烟囱穿模.png')
bpy.ops.render.render(write_still=True)
print('ROOF_UNDERSIDE_CHECK_RENDER_OK')
