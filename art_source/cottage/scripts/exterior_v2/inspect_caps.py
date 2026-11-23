import bpy,json
out=[]
for o in bpy.data.collections['XYV2_01_原图重建外壳'].objects:
    if any(s in o.name for s in ['台阶','封檐','端头']):
        out.append({'name':o.name,'scale':list(o.scale),'mods':[(m.name,m.type) for m in o.modifiers],
                    'normals':[(list(p.center),list(p.normal),p.area) for p in o.data.polygons if p.area>.005][:15]})
print(json.dumps(out,ensure_ascii=False))
