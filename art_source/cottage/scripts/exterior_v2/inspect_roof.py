import bpy,json
o=next(o for o in bpy.data.collections['XYV2_01_原图重建外壳'].objects if '屋面_左' in o.name)
result=[]
for i,m in enumerate(o.data.materials):
    faces=[p for p in o.data.polygons if p.material_index==i and p.area>.05]
    if not faces:continue
    p=faces[0];uv=o.data.uv_layers.active
    result.append({'material':m.name,'uv_layers':[(l.name,len(l.data)) for l in o.data.uv_layers],
       'sample_poly_uv':[list(uv.data[l].uv) for l in p.loop_indices],
       'textures':[(n.image.name,n.image.filepath,n.image.size[:]) for n in m.node_tree.nodes if n.type=='TEX_IMAGE']})
print(json.dumps(result,ensure_ascii=False))
