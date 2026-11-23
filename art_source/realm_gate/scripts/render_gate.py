import bpy,math,json,sys
from pathlib import Path
from mathutils import Vector
ROOT=Path('E:/godot/星屿秘境/output/realm_gate_refine_20261121');(ROOT/'renders').mkdir(exist_ok=True,parents=True)
scene=bpy.context.scene
obj=next(o for o in scene.objects if o.type=='MESH')
coords=[obj.matrix_world@v.co for v in obj.data.vertices]
low=Vector(tuple(min(v[i] for v in coords) for i in range(3)));high=Vector(tuple(max(v[i] for v in coords) for i in range(3)));center=(low+high)/2
size=max(high-low)
for ob in list(scene.objects):
    if ob.type in ['LIGHT','CAMERA']:bpy.data.objects.remove(ob,do_unlink=True)
scene.render.engine='CYCLES';scene.cycles.samples=24;scene.cycles.use_denoising=True
scene.render.threads_mode='FIXED';scene.render.threads=8
scene.render.resolution_x=1100;scene.render.resolution_y=1100;scene.render.resolution_percentage=100
scene.world.use_nodes=True
background=next(n for n in scene.world.node_tree.nodes if n.type=='BACKGROUND')
background.inputs[0].default_value=(.34,.37,.42,1)
background.inputs[1].default_value=.5
scene.view_settings.view_transform='AgX'
def area(name,location,power,scale):
    data=bpy.data.lights.new(name,'AREA');data.energy=power;data.shape='DISK';data.size=scale
    ob=bpy.data.objects.new(name,data);scene.collection.objects.link(ob);ob.location=center+Vector(location)*size;ob.rotation_euler=(center-ob.location).to_track_quat('-Z','Y').to_euler()
area('Review_Key',(1.5,-1,2.3),130,2.2*size);area('Review_Fill',(-1.5,1,1.3),90,2.5*size)
area('Review_Rim',(.7,2,2),95,1.8*size)
data=bpy.data.cameras.new('ReviewCamera');camera=bpy.data.objects.new('ReviewCamera',data);scene.collection.objects.link(camera);scene.camera=camera;data.type='ORTHO';data.ortho_scale=size*1.37;data.clip_start=.001
phase='after' if '--after' in sys.argv else 'before'
views=[('front',(2.8,-1.6,1.7)),('back',(-2.8,1.5,1.6)),('bottom',(2,-1,-2.8))]
if '--bottom' in sys.argv:views=[views[-1]]
for name,offset in views:
    camera.location=center+Vector(offset)*size
    camera.rotation_euler=(center-camera.location).to_track_quat('-Z','Y').to_euler()
    scene.render.filepath=str(ROOT/'renders'/f'{phase}_{name}.png')
    bpy.ops.render.render(write_still=True)
    print('GATE_RENDER_SAVED',phase,name,flush=True)
print('GATE_RENDER_COMPLETE',phase,flush=True)
