import bpy
from pathlib import Path
ROOT=Path('E:/godot/星屿秘境/output/cottage_rebuild_v2_20261120')
for im in bpy.data.images:
    if im.source=='FILE' and str(ROOT/'textures') in bpy.path.abspath(im.filepath):
        if im.packed_file:im.unpack(method='REMOVE')
        im.reload()
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'小屋_v2_原图重建.blend'),copy=True)
bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath)
print('V2_PACKED_TEXTURES_RELOADED')
