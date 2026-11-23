import bpy
import json
from pathlib import Path
from mathutils import Vector,Quaternion

OUT=Path('E:/godot/星屿秘境/output/cottage_interior_20261120')
BASE=Path('E:/godot/星屿秘境/output/cottage_blender_20261120')
original=bpy.data.filepath
export_objects=[]
for name in ['XYC_01_拼装房屋','XYI_01_固定装修','XYI_02_初始可移动家具']:
    export_objects+=list(bpy.data.collections[name].objects)
bpy.ops.object.select_all(action='DESELECT')
for ob in export_objects:ob.select_set(True)
bpy.context.view_layer.objects.active=next(o for o in export_objects if o.type=='MESH')
bpy.context.scene.frame_set(1)
bpy.ops.export_scene.gltf(filepath=str(OUT/'exports'/'cottage_furnished.glb'),export_format='GLB',use_selection=True,
    export_yup=True,export_animations=True,export_apply=True,export_tangents=True,export_extras=True)
bpy.ops.object.select_all(action='DESELECT')
for ob in bpy.data.collections['XYC_01_拼装房屋'].objects:
    if ob.get('asset_id') in [1,2,3,4,8,22] or any(s in ob.name for s in ['山墙中柱','山墙竖撑','山墙斜撑']):
        ob.hide_set(True)
bpy.data.collections['XYI_03_摆放边界_仅辅助'].hide_viewport=True
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        area.spaces.active.shading.type='MATERIAL'
        area.spaces.active.overlay.show_overlays=False
        region=area.spaces.active.region_3d
        region.view_perspective='ORTHO';region.view_location=Vector((0,-.15,.65))
        region.view_rotation=Quaternion((1,0,0,0));region.view_distance=6.6
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'小屋_基础装修_可扩展.blend'),copy=True)
bpy.ops.wm.save_as_mainfile(filepath=str(BASE/'小屋_模块拼装_可进入.blend'),copy=True)
bpy.ops.wm.save_as_mainfile(filepath=original)
print('INTERIOR_SOURCE_AND_FURNISHED_GLB_SAVED')
