import bpy,json
from pathlib import Path
ROOT=Path('E:/godot/星屿秘境/output/cottage_rebuild_v2_20261120')
col=bpy.data.collections['XYV2_01_原图重建外壳']
mat=bpy.data.materials.get('XYV2_台阶木端纹') or bpy.data.materials.new('XYV2_台阶木端纹')
mat.use_nodes=True
bs=next(n for n in mat.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
bs.inputs['Base Color'].default_value=(.24,.13,.065,1)
bs.inputs['Roughness'].default_value=.8
for x in [-.95,.15]:
    name='XYV2_台阶实木端头_'+str(x)
    ob=bpy.data.objects.get(name)
    if ob is None:
        bpy.ops.object.select_all(action='DESELECT')
        bpy.ops.mesh.primitive_cube_add(size=1,location=(x,-3.281,.16))
        ob=bpy.context.object;ob.name=name;ob.dimensions=(.158,.025,.286)
        bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
        for c in list(ob.users_collection):c.objects.unlink(ob)
        col.objects.link(ob)
        bevel=ob.modifiers.new('端头圆边','BEVEL');bevel.width=.012;bevel.segments=2
        bpy.ops.object.modifier_apply(modifier=bevel.name)
        ob.data.materials.append(mat)
        ob['xy_v2']=True;ob['asset_id']=21;ob['xy_cottage_generated']=True
        ob.modifiers.new('导出三角化','TRIANGULATE')
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'小屋_v2_原图重建.blend'),copy=True)
bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath)
print('STAIR_SOLID_END_GRAIN_CAPS_FITTED')
