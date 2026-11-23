import bpy
import math
from pathlib import Path
from mathutils import Vector

ROOT=Path('E:/godot/星屿秘境/output/cottage_blender_20261120')
# Run only the existing validated export/save section, not the old preview set.
export_source=(ROOT/'source'/'export_render.py').read_text(encoding='utf-8')
exec(compile(export_source.split('# Render-only ground')[0],str(ROOT/'source'/'export_render.py'),'exec'))
scene=bpy.context.scene
scene.render.engine='CYCLES';scene.cycles.samples=24;scene.cycles.use_denoising=True
scene.cycles.device='CPU';scene.render.threads_mode='FIXED';scene.render.threads=8
scene.render.resolution_x=1000;scene.render.resolution_y=1000;scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG'
camera=scene.camera

def aim(location,target,scale=None):
    camera.location=location
    camera.rotation_euler=(Vector(target)-camera.location).to_track_quat('-Z','Y').to_euler()
    camera.data.type='ORTHO' if scale else 'PERSP'
    if scale:camera.data.ortho_scale=scale
    else:camera.data.lens=22

def render(name):
    scene.render.filepath=str(ROOT/'renders'/name)
    bpy.ops.render.render(write_still=True)
    print('DETAIL_RENDER_OK '+name,flush=True)

aim((-2.05,-3.25,1.13),(-1.43,-2.10,.92),.88)
render('07_修正_花茎叶柄.png')
aim((.05,-.35,1.95),(.75,.77,3.85))
render('08_修正_室内屋顶无烟囱穿模.png')

groundmat=bpy.data.materials.new('RenderGround');groundmat.diffuse_color=(.62,.64,.62,1)
bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.025))
bpy.context.object.data.materials.append(groundmat)
aim((-7,-9,6.8),(0,-.3,2),7.4)
render('01_外观_闭门.png')
print('DETAIL_FIX_EXPORT_COMPLETE',flush=True)
