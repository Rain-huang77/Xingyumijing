import bpy
from pathlib import Path

ROOT=Path('E:/godot/星屿秘境/output/cottage_blender_20261120')
original=bpy.data.filepath
for collection_name in ['XYC_01_拼装房屋','XYC_02_独立模块库']:
    for ob in bpy.data.collections[collection_name].objects:
        if ob.type=='MESH' and not any(m.type=='TRIANGULATE' for m in ob.modifiers):
            mod=ob.modifiers.new('导出三角化_保留可编辑源网格','TRIANGULATE')
            mod.keep_custom_normals=True
for image in bpy.data.images:
    if image.source=='FILE' and 'cottage_blender_20261120' in image.filepath:
        image.reload()
bpy.context.scene.frame_set(1)
bpy.ops.object.select_all(action='DESELECT')
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        area.spaces.active.overlay.show_overlays=False
        area.spaces.active.shading.type='MATERIAL'
        area.spaces.active.region_3d.view_perspective='CAMERA'
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'小屋_模块拼装_可进入.blend'),copy=True)
bpy.ops.wm.save_as_mainfile(filepath=original)
print('FINAL_BLENDER_SAVED',original)
