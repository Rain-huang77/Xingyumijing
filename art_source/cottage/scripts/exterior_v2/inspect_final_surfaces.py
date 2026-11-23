import bpy,json
out=[]
for o in bpy.data.collections['XYV2_01_原图重建外壳'].objects:
    if o.get('asset_id')==21 and '入户' in o.name:
        for p in o.data.polygons:
            if abs(p.normal.x)>.95 and p.area>.02:
                m=o.data.materials[p.material_index]
                out.append({'center':list(p.center),'area':p.area,'material':m.name,'custom_normals':o.data.has_custom_normals,
                'shader_links':[(l.from_node.type,l.to_socket.name) for l in m.node_tree.links if l.to_node.type=='BSDF_PRINCIPLED']})
print(json.dumps(out,ensure_ascii=False))
