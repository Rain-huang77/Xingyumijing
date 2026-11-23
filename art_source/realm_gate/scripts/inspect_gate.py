import bpy,bmesh,json
from pathlib import Path
ROOT=Path('E:/godot/星屿秘境/output/realm_gate_refine_20261121');(ROOT/'reports').mkdir(parents=True,exist_ok=True)
report={'file':bpy.data.filepath,'mode':bpy.context.mode,'objects':[],'images':[]}
for ob in bpy.context.scene.objects:
    data={'name':ob.name,'type':ob.type,'location':list(ob.location),'scale':list(ob.scale),'dimensions':list(ob.dimensions)}
    if ob.type=='MESH':
        bm=bmesh.new();bm.from_mesh(ob.data);bm.verts.ensure_lookup_table();bm.edges.ensure_lookup_table()
        boundary=[e for e in bm.edges if e.is_boundary];remaining=set(boundary);groups=[]
        while remaining:
            edge=remaining.pop();stack=[edge];edges=[edge];verts=set(edge.verts)
            while stack:
                for v in stack.pop().verts:
                    for e in v.link_edges:
                        if e in remaining:remaining.remove(e);stack.append(e);edges.append(e);verts.update(e.verts)
            coords=[ob.matrix_world@v.co for v in verts]
            groups.append({'edges':len(edges),'vertices':len(verts),'min':[min(v[i] for v in coords) for i in range(3)],'max':[max(v[i] for v in coords) for i in range(3)],'branch_vertices':sum(sum(e in boundary for e in v.link_edges)!=2 for v in verts)})
        ob.data.calc_loop_triangles()
        data.update(vertices=len(bm.verts),faces=len(bm.faces),triangles=len(ob.data.loop_triangles),boundary_edges=len(boundary),non_manifold_edges=sum(not e.is_manifold for e in bm.edges),wire_edges=sum(e.is_wire for e in bm.edges),boundary_groups=groups,uv_layers=[u.name for u in ob.data.uv_layers],materials=[m.name if m else None for m in ob.data.materials],modifiers=[(m.name,m.type) for m in ob.modifiers])
        bm.free()
    report['objects'].append(data)
for image in bpy.data.images:report['images'].append({'name':image.name,'file':bpy.path.abspath(image.filepath),'size':list(image.size),'packed':bool(image.packed_file)})
(ROOT/'reports/inspection_before.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
print(json.dumps(report,ensure_ascii=False))
