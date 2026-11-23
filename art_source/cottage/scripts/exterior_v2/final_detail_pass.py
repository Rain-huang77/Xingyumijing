import bpy,math,json,random
from pathlib import Path
from mathutils import Vector
ROOT=Path('E:/godot/星屿秘境/output/cottage_rebuild_v2_20261120')
col=bpy.data.collections['XYV2_01_原图重建外壳']
# End faces must not sample tangent normals across a UV discontinuity.
endmats={}
for ob in col.objects:
    if ob.type!='MESH' or ob.get('asset_id') not in [2,3,4,11,12,15,19,20,21]:continue
    original_materials=list(ob.data.materials)
    for p in ob.data.polygons:
        if p.area>.055:continue
        original=original_materials[p.material_index]
        if original is None or 'wood' not in original.name:continue
        if original.name not in endmats:
            mat=original.copy();mat.name=original.name+'_端面'
            bs=next(n for n in mat.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
            for link in list(mat.node_tree.links):
                if link.to_node==bs and link.to_socket==bs.inputs['Normal']:mat.node_tree.links.remove(link)
            endmats[original.name]=mat
        mat=endmats[original.name]
        slot=next((i for i,m in enumerate(ob.data.materials) if m==mat),None)
        if slot is None:ob.data.materials.append(mat);slot=len(ob.data.materials)-1
        p.material_index=slot
for ob in col.objects:
    if '屋脊端头' in ob.name:
        ob.scale.y=1.85;ob.scale.z=1.12;ob.location.z-=.025

# Flat reference-style grain remains visible without baking studio light gradients.
for ob in col.objects:
    if ob.type=='MESH' and ob.get('asset_id')==1:
        assert len(ob.data.uv_layers)==1,'Roof UV should have exactly one canonical layer'
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'小屋_v2_原图重建.blend'),copy=True)
bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath)
print('FINAL_ENDGRAIN_AND_RIDGE_CAP_PASS_OK')
