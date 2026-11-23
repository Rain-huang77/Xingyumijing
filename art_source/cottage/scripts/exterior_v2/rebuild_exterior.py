"""Reference-led exterior rebuild: individually authored shingles and fieldstones.

Reuses existing through-opening room shell, hinged door and interior scene. New
timber/stone components are unique meshes, not repeated copies of a single cube.
"""
import bpy,bmesh,math,random,json,sys
from pathlib import Path
from mathutils import Vector,Matrix

ROOT=Path('E:/godot/星屿秘境/output/cottage_rebuild_v2_20261120')
OLD=ROOT.parent/'cottage_blender_20261120'
sys.path.insert(0,str(OLD/'source'))
from cottage_detail_geometry import trim_chimney_to_roof,add_flower_stems
R=random.Random(91831)
for image in bpy.data.images:
    if str(ROOT/'textures') in bpy.path.abspath(image.filepath) and image.source=='FILE':
        if image.packed_file:image.unpack(method='REMOVE')
        image.reload()
original=bpy.data.filepath
backup=ROOT/'source'/'小屋_v2重建前.blend'
if not backup.exists():bpy.ops.wm.save_as_mainfile(filepath=str(backup),copy=True)
for ob in list(bpy.data.objects):
    if ob.get('xy_v2'):bpy.data.objects.remove(ob,do_unlink=True)
for c in list(bpy.data.collections):
    if c.name.startswith('XYV2_'):bpy.data.collections.remove(c)
oldassembly=bpy.data.collections['XYC_01_拼装房屋']
oldassembly.hide_viewport=False
new=bpy.data.collections.new('XYV2_01_原图重建外壳');bpy.context.scene.collection.children.link(new)
F=.4;E=2.9;RIDGE=4.46;P=math.radians(38)
REPORT={'roof_tiles':[],'fieldstones':[],'new_objects':[]}

def material(family,tone=1.,name=None):
    key='XYV2_'+(name or f'{family}_{tone:.2f}')
    m=bpy.data.materials.get(key) or bpy.data.materials.new(key);m.use_nodes=True
    m.node_tree.nodes.clear()
    bs=m.node_tree.nodes.new('ShaderNodeBsdfPrincipled');out=m.node_tree.nodes.new('ShaderNodeOutputMaterial')
    m.node_tree.links.new(bs.outputs['BSDF'],out.inputs['Surface'])
    bs.inputs['Roughness'].default_value=.78
    bs.inputs['Specular IOR Level'].default_value=.22
    for suffix,socket,space in [('basecolor','Base Color','sRGB'),('roughness','Roughness','Non-Color'),('normal_gl',None,'Non-Color')]:
        path=ROOT/'textures'/f'{family}_{suffix}.png'
        if not path.exists():raise RuntimeError('Texture not ready: '+str(path))
        image=bpy.data.images.load(str(path),check_existing=True);image.colorspace_settings.name=space
        tex=m.node_tree.nodes.new('ShaderNodeTexImage');tex.image=image
        if suffix=='basecolor':
            tint=m.node_tree.nodes.new('ShaderNodeMixRGB');tint.blend_type='MULTIPLY';tint.inputs[0].default_value=1
            tint.inputs[2].default_value=(tone,tone,tone,1)
            m.node_tree.links.new(tex.outputs['Color'],tint.inputs[1]);m.node_tree.links.new(tint.outputs[0],bs.inputs[socket])
        elif socket:m.node_tree.links.new(tex.outputs['Color'],bs.inputs[socket])
        else:
            n=m.node_tree.nodes.new('ShaderNodeNormalMap');n.inputs['Strength'].default_value=.16 if 'wood' in family else .10
            m.node_tree.links.new(tex.outputs['Color'],n.inputs['Color']);m.node_tree.links.new(n.outputs['Normal'],bs.inputs['Normal'])
    return m

roofmats=[material(f,t) for f in ['wood_roof_a','wood_roof_b'] for t in [.90,1.,1.08]]
beammats=[material('wood_beam',t) for t in [.88,.98,1.08]]
floormats=[material('wood_floor',t) for t in [.90,1.,1.09]]
stonemats=[material(f,t) for f in ['stone_gray','stone_warm'] for t in [.78,.92,1.05,1.17]]
plastermat=material('plaster')

def uvmap(ob,grain_axis=None):
    me=ob.data;uv=me.uv_layers[0] if me.uv_layers else me.uv_layers.new(name='UVMap')
    uv.name='UVMap'
    coords=[v.co for v in me.vertices];mins=[min(c[i] for c in coords) for i in range(3)];maxs=[max(c[i] for c in coords) for i in range(3)]
    sizes=[max(maxs[i]-mins[i],.001) for i in range(3)]
    longest=grain_axis if grain_axis is not None else max(range(3),key=lambda i:sizes[i])
    offu=R.uniform(.02,.25);offv=R.uniform(.01,.16)
    for poly in me.polygons:
        axis=max(range(3),key=lambda i:abs(poly.normal[i]));axes=[i for i in range(3) if i!=axis]
        v=longest if longest in axes else axes[1];u=next(i for i in axes if i!=v)
        for li in poly.loop_indices:
            c=me.vertices[me.loops[li].vertex_index].co
            uv.data[li].uv=(offu+((c[u]-mins[u])/sizes[u])*.70,offv+((c[v]-mins[v])/sizes[v])*.80)

def finish(ob,name,mat,bevel=.012,segments=1,grain_axis=None):
    for c in list(ob.users_collection):c.objects.unlink(ob)
    new.objects.link(ob);ob.name='XYV2_'+name;ob['xy_v2']=True
    ob.data.materials.clear();ob.data.materials.append(mat)
    bpy.context.view_layer.objects.active=ob;ob.select_set(True)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    uvmap(ob,grain_axis)
    if bevel:
        mod=ob.modifiers.new('手工边缘倒角','BEVEL');mod.width=bevel;mod.segments=segments
        bpy.ops.object.modifier_apply(modifier=mod.name)
    # Recalculate the bevel-generated polygons too. A few previous n-gon end caps
    # displayed black with flat shading; weighted normals make the planar caps read cleanly.
    bm=bmesh.new();bm.from_mesh(ob.data);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(ob.data);bm.free()
    for p in ob.data.polygons:p.use_smooth=False
    ob.select_set(False)
    return ob

def box(name,loc,dims,mat=None,bevel=.018,segments=1):
    bpy.ops.object.select_all(action='DESELECT');bpy.ops.mesh.primitive_cube_add(size=1,location=loc)
    ob=bpy.context.object;ob.dimensions=dims
    return finish(ob,name,mat or R.choice(beammats),bevel,segments)

def uv_components(ob):
    me=ob.data
    uv=me.uv_layers[0] if me.uv_layers else me.uv_layers.new(name='UVMap');uv.name='UVMap'
    adjacency={v.index:[] for v in me.vertices}
    for e in me.edges:
        a,b=e.vertices;adjacency[a].append(b);adjacency[b].append(a)
    seen=set();groups=[];group_for={}
    for vertex in me.vertices:
        if vertex.index in seen:continue
        stack=[vertex.index];seen.add(vertex.index);ids=[]
        while stack:
            index=stack.pop();ids.append(index)
            for neighbor in adjacency[index]:
                if neighbor not in seen:seen.add(neighbor);stack.append(neighbor)
        lo=[min(me.vertices[i].co[a] for i in ids) for a in range(3)]
        hi=[max(me.vertices[i].co[a] for i in ids) for a in range(3)]
        sizes=[max(hi[a]-lo[a],.001) for a in range(3)];axis=max(range(3),key=lambda i:sizes[i])
        group=(lo,sizes,axis,R.uniform(.02,.20),R.uniform(.02,.15))
        for i in ids:group_for[i]=group
    for face in me.polygons:
        lo,sizes,longest,ou,ov=group_for[face.vertices[0]]
        normal_axis=max(range(3),key=lambda i:abs(face.normal[i]));axes=[i for i in range(3) if i!=normal_axis]
        v=longest if longest in axes else axes[1];u=next(i for i in axes if i!=v)
        for li in face.loop_indices:
            co=me.vertices[me.loops[li].vertex_index].co
            uv.data[li].uv=(ou+(co[u]-lo[u])/sizes[u]*.7,ov+(co[v]-lo[v])/sizes[v]*.8)

def mesh(name,verts,faces,mat,bevel=.010,grain_axis=None):
    me=bpy.data.meshes.new('XYV2_'+name);me.from_pydata(verts,[],faces);me.update()
    bm=bmesh.new();bm.from_mesh(me);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(me);bm.free()
    ob=bpy.data.objects.new(name,me);new.objects.link(ob)
    return finish(ob,name,mat,bevel,1,grain_axis)

def join(name,objects,asset_id):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objects:o.select_set(True)
    bpy.context.view_layer.objects.active=objects[0]
    if len(objects)>1:bpy.ops.object.join()
    ob=objects[0];ob.data.transform(ob.matrix_world);ob.matrix_world=Matrix.Identity(4)
    ob.name='XYV2_'+name;ob['asset_id']=asset_id;ob['xy_v2']=True
    ob['construction']='Unique component geometry with independent grain, shape and tone.'
    ob.select_set(False);return ob

def prism(name,points,depth,mat,plane='xz',bevel=.015):
    # Extrude an irregular stone profile. No two fieldstones share mesh data.
    if plane=='xz':verts=[(x,y,z) for y in [-depth/2,depth/2] for x,z in points]
    else:verts=[(x,y,z) for x in [-depth/2,depth/2] for y,z in points]
    n=len(points);faces=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]
    faces += [(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    return mesh(name,verts,faces,mat,bevel)

# Keep the existing room dimensions and real openings, duplicating editable data.
keep_ids={5,6,7,8,14,15,16,17,23}
oldpivot=bpy.data.objects.get('DoorPivot')
if oldpivot and oldpivot.get('xy_v2'):oldpivot=None
if oldpivot is None:oldpivot=bpy.data.objects.get('PREV_DoorPivot')
if oldpivot:oldpivot.name='PREV_DoorPivot'
pivot=bpy.data.objects.new('DoorPivot',None);new.objects.link(pivot);pivot['xy_v2']=True
pivot.location=oldpivot.location.copy() if oldpivot else (-.89,-1.66,.425)
if oldpivot and oldpivot.animation_data:
    pivot.animation_data_create();pivot.animation_data.action=oldpivot.animation_data.action
for old in list(oldassembly.objects):
    aid=old.get('asset_id')
    if old.type=='MESH' and aid in keep_ids:
        ob=old.copy();ob.data=old.data.copy();new.objects.link(ob);ob.name=old.name.replace('XYC_','XYV2_');ob['xy_v2']=True
        ob.hide_set(False);ob.hide_render=False
        if aid==14:ob.parent=pivot
        ob.modifiers.clear()
        if aid in [5,6,7,8]:
            ob.data.materials.clear();ob.data.materials.append(plastermat)
            for face in ob.data.polygons:face.material_index=0
            uv_components(ob)
        elif aid in [14,15,16,17]:
            for i,mat in enumerate(ob.data.materials):
                if mat and ('木' in mat.name):ob.data.materials[i]=R.choice(floormats if aid==17 else beammats)
            uv_components(ob)
            # Distinct, subtle hand-made edge profile per placed timber object.
            if aid!=16:
                for v in ob.data.vertices:
                    v.co.x+=R.uniform(-.0015,.0015);v.co.y+=R.uniform(-.001,.001)
        if aid==15:
            # Remove only the connected top lintel component, keeping both jambs.
            bm=bmesh.new();bm.from_mesh(ob.data);seen=set();remove=[]
            for vert in list(bm.verts):
                if vert in seen:continue
                group=[];stack=[vert];seen.add(vert)
                while stack:
                    v=stack.pop();group.append(v)
                    for edge in v.link_edges:
                        other=edge.other_vert(v)
                        if other not in seen:seen.add(other);stack.append(other)
                width=max(v.co.x for v in group)-min(v.co.x for v in group)
                if width>1.0 and min(v.co.z for v in group)>2.0:remove+=group
            if remove:bmesh.ops.delete(bm,geom=remove,context='VERTS')
            bm.to_mesh(ob.data);bm.free();ob.data.update()

for i in range(4):
    block=box('门楣分块',(-.40- .525+i*.35,-1.655,F+2.19),(.344,.235,.19),beammats[i%3],.012,2)
    block['asset_id']=15

# Real overlapping shingles: five courses; distinct variable-width boards each side.
for side in [-1,1]:
    boards=[]
    backing=box('屋面底板', (side*1.435*math.cos(P),0,RIDGE-1.435*math.sin(P)-.032), (2.87,3.64,.045),beammats[0],.005)
    backing.rotation_euler.y=side*P
    boards.append(backing)
    for row in range(5):
        count=7 if row%2==0 else 8
        widths=[R.uniform(.78,1.22) for i in range(count)];widths=[w/sum(widths)*3.65 for w in widths]
        v=-1.825
        for col,w in enumerate(widths):
            a=max(.025,row*.574-.105);b=(row+1)*.574+R.uniform(.025,.065)
            low=v+.007;high=v+w-.007;v+=w
            # Slightly irregular front edge and clipped corners; no aligned grid seams.
            corner=R.uniform(.009,.021);lead=R.uniform(-.015,.015)
            poly=[(a,low+corner),(a+corner,low),(b-corner,low+R.uniform(-.004,.004)),
                  (b+lead,(low+high)/2),(b-corner,high),(a+corner,high),(a,high-corner)]
            verts=[]
            extra=R.uniform(-.004,.004)
            for layer in [0,1]:
                for u,vv in poly:
                    t=(u-a)/(b-a);top=.033+.089*t+extra
                    z=top if layer else top-R.uniform(.047,.057)
                    verts.append((u,vv,z))
            n=len(poly);faces=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
            ob=mesh('木瓦_%d_%d_%d'%(side,row,col),verts,faces,R.choice(roofmats),R.uniform(.006,.010),0)
            # Local u grain direction was mapped before transformation onto the roof.
            for vertex in ob.data.vertices:
                u,vv,z=vertex.co
                vertex.co=(side*(u*math.cos(P)+z*math.sin(P)),vv,RIDGE-u*math.sin(P)+z*math.cos(P))
            if side<0:
                bm=bmesh.new();bm.from_mesh(ob.data);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(ob.data);bm.free()
            boards.append(ob)
            REPORT['roof_tiles'].append({'side':side,'course':row,'tile':col,'width':w,'length':b-a,'front_lift_m':.089,'mesh_name':ob.data.name})
    join('屋面_'+('左' if side<0 else '右'),boards,1)

# Heavy, warm structural wood with separate end pieces and small non-identical edges.
ridge=box('屋脊木梁',(0,0,RIDGE+.14),(.25,3.82,.25),beammats[1],.032,2);ridge['asset_id']=2
for y in [-1.87,1.87]:
    cap=box('屋脊端头',(0,y,RIDGE+.015),(.24,.11,.38),R.choice(beammats),.017,2);cap['asset_id']=2
for side in [-1,1]:
    eave=box('侧檐梁',(side*2.24,0,E-.13),(.17,3.69,.20),R.choice(beammats),.023,2);eave['asset_id']=4
    for y in [-1.86,1.86]:
        rake=box('山墙封檐',(side*1.135,y,(RIDGE+E-.13)/2),(2.97,.19,.19),R.choice(beammats),.023,2)
        rake.rotation_euler.y=side*P;rake['asset_id']=3
for x in [-2.03,2.03]:
    for y in [-1.53,1.53]:
        post=box('墙角木柱',(x,y,F+1.25),(.195,.195,2.50),R.choice(beammats),.019,2);post['asset_id']=11
        foot=box('木柱脚',(x,y,F+.10),(.255,.255,.20),R.choice(beammats),.014);foot['asset_id']=11
for y in [-1.61,1.61]:
    beam=box('墙顶横梁',(0,y,E),(4.14,.19,.22),R.choice(beammats),.024,2);beam['asset_id']=12
    # Trim beam ends to the roof profile; horizontal beam corners must not poke through shingles.
    bpy.context.view_layer.update()
    bm=bmesh.new();bm.from_mesh(beam.data)
    for side in [-1,1]:
        normal=Vector((side*math.tan(P),0,1)).normalized()
        co=beam.matrix_world.inverted() @ Vector((0,0,RIDGE+.025))
        local_normal=(beam.matrix_world.to_3x3().transposed() @ normal).normalized()
        cut=bmesh.ops.bisect_plane(bm,geom=list(bm.verts)+list(bm.edges)+list(bm.faces),plane_co=co,plane_no=local_normal,clear_outer=True,clear_inner=False,dist=1e-6)
        edges=[e for e in cut['geom_cut'] if isinstance(e,bmesh.types.BMEdge) and e.is_boundary]
        if edges:bmesh.ops.holes_fill(bm,edges=edges,sides=0)
    bm.to_mesh(beam.data);bm.free();beam.data.update()
    # Reference gable has vertical uprights, not the earlier unnecessary X braces.
    for x in [-.86,0,.86]:
        height=1.56-abs(x)*math.tan(P)-.11
        ob=box('山墙竖梁',(x,y,E+height/2),(.16 if x else .20,.15,height),R.choice(beammats),.014,2);ob['asset_id']=12
for y in [-1.61,1.61]:
    for x,l in [(-1.47,1.0),(1.05,1.88)]:
        foot=box('墙脚压木',(x,y,F+.15),(l,.12,.14),R.choice(beammats),.014);foot['asset_id']=12

def stone_strip(label,start,end,fixed,axis,height,zbase=0):
    parts=[];levels=3 if height>.8 else 2
    bounds=[height*i/levels for i in range(levels+1)]
    for row in range(levels):
        count=max(2,round((end-start)/(.50 if row%2==0 else .42)))
        weights=[R.uniform(.70,1.32) for _ in range(count)];widths=[w/sum(weights)*(end-start) for w in weights]
        left=start
        for col,width in enumerate(widths):
            right=left+width;z0=zbase+bounds[row]+R.uniform(-.015,.015);z1=zbase+bounds[row+1]+R.uniform(-.025,.025)
            if row==levels-1:z1+=R.uniform(-.055,.055)
            ch=R.uniform(.035,.075);a=left+.006;b=right-.006
            if (row+col)%3==0:
                points=[(a+ch*.4,z0),(b-ch*.8,z0+.012),(b,z0+(z1-z0)*.38),
                    (b-ch*.9,z1),(a+ch*1.7,z1+.015),(a,z0+(z1-z0)*.42)]
            else:
                points=[(a+ch,z0+R.uniform(-.009,.009)),(b-ch*R.uniform(.6,1.5),z0),(b,z0+ch*.8),
                    (b+R.uniform(-.009,.008),z1-ch),(b-ch*.9,z1),
                    (a+ch*R.uniform(.5,1.6),z1+R.uniform(-.018,.018)),(a,z1-ch*.9),(a,z0+ch)]
            ob=prism(label,points,R.uniform(.245,.30),R.choice(stonemats),'xz' if axis=='x' else 'yz',R.uniform(.014,.026))
            if axis=='x':ob.location.y=fixed
            else:ob.location.x=fixed
            ob['asset_id']=9;parts.append(ob)
            REPORT['fieldstones'].append({'wall':label,'row':row,'width':width,'height':z1-z0,'shape_vertices':len(points),'mesh':ob.data.name,'material':ob.data.materials[0].name})
            left=right
    return join(label,parts,9)

stone_strip('左侧不规则石墙基',-1.50,1.50,-2.075,'y',1.12)
stone_strip('右侧不规则石墙基',-1.50,1.50,2.075,'y',1.10)
stone_strip('后侧不规则石墙基',-1.95,1.95,1.58,'x',1.06)
stone_strip('门左不规则石墙基',-1.96,-.95,-1.58,'x',.48)
stone_strip('窗下不规则石墙基',.15,1.96,-1.58,'x',1.24)
stone_strip('窗左上延石墙',.15,.59,-1.575,'x',1.20,1.25)
stone_strip('窗右上延石墙',1.56,1.96,-1.575,'x',1.20,1.25)
# Partial-height stones make the sidewall top edge irregular like the reference.
stone_strip('左后灰泥过渡石',.78,1.44,-2.06,'y',.31,1.08)
stone_strip('左前灰泥过渡石',-1.42,-.86,-2.06,'y',.26,1.08)

# Porch boards run along the front, broken into staggered lengths as in the source.
deck=[]
for row in range(4):
    count=3 if row%2==0 else 4
    values=[R.uniform(.8,1.3) for _ in range(count)];lengths=[v/sum(values)*4.3 for v in values]
    start=-2.15
    for length in lengths:
        deck.append(box('门廊独立木板',(start+length/2,-2.06-.375+row*.25,F-.065+R.uniform(-.002,.002)),
            (length-.009,.241,.13),R.choice(floormats),.012,2));start+=length
join('门廊平台',deck,18)
for i,(a,b) in enumerate([(-2.15,-.65),(-.65,.75),(.75,2.15)]):
    band=box('平台前侧拼接板',((a+b)/2,-2.57,.25),(b-a-.007,.18,.21),R.choice(floormats),.015,2);band['asset_id']=19
for x in [-2.07,2.07]:
    band=box('平台侧沿',(x,-2.06,.25),(.17,1.03,.20),R.choice(floormats),.016,2);band['asset_id']=19
for x in [-2.,-.75,.75,2.]:
    leg=box('门廊支腿',(x,-2.43,.17),(.19,.19,.34),R.choice(beammats),.017,2);leg['asset_id']=20
steps=[]
for x in [-.95,.15]:
    steps.append(box('台阶侧撑',(x,-2.94,.16),(.16,.66,.30),R.choice(beammats),.018,2))
for i,(y,z) in enumerate([(-3.07,.17),(-2.75,.33)]):
    steps.append(box('踏步木板',(-.40,y,z),(1.26,.34,.14),R.choice(floormats),.019,2))
join('入户台阶',steps,21)

# Chimney: unique varied blocks, hollow top, lower stones trimmed outside the roof.
chim=[]
for row in range(6):
    z=(row+.5)*.205
    for wall in range(4):
        length=.45 if wall<2 else .25
        count=2 if (row+wall)%2==0 else 1
        vals=[R.uniform(.9,1.1) for _ in range(count)];widths=[v/sum(vals)*length for v in vals];left=-length/2
        for width in widths:
            center=left+width/2;left+=width
            if wall<2:loc=(center,(-.18 if wall==0 else .18),z);dims=(width-.006,.13,.20)
            else:loc=((- .18 if wall==2 else .18),center,z);dims=(.13,width-.006,.20)
            chim.append(box('烟囱独立石块',loc,dims,R.choice(stonemats[1:7]),.014,1))
for x,y,dx,dy in [(0,-.235,.60,.13),(0,.235,.60,.13),(-.235,0,.13,.34),(.235,0,.13,.34)]:
    chim.append(box('烟囱顶帽',(x,y,1.26),(dx,dy,.17),stonemats[5],.018,2))
chimney=join('烟囱',chim,22);chimney.location=(.75,.77,3.70)
bpy.context.view_layer.update();trim_chimney_to_roof(chimney)

# A curved stave barrel, each stave has its own widths, taper and UV selection.
pot=[]
for i in range(16):
    angle=i*math.tau/16;half=math.pi/16-.006
    h=.46+R.uniform(-.008,.008);verts=[]
    for z,radius in [(0,.23),(.23,.274),(h,.263)]:
        for r in [radius-.024,radius]:
            for a in [angle-half,angle+half]:verts.append((r*math.cos(a),r*math.sin(a),z))
    faces=[(0,1,3,2),(8,10,11,9)]
    for level in range(2):
        a=4*level;b=a+4
        faces += [(a,a+1,b+1,b),(a+2,b+2,b+3,a+3),(a,b,b+2,a+2),(a+1,a+3,b+3,b+1)]
    pot.append(mesh('花桶木板',verts,faces,R.choice(beammats),.006,2))
iron=bpy.data.materials['XYC_暗铁']
for z,r in [(.08,.249),(.37,.272)]:
    bpy.ops.mesh.primitive_torus_add(major_segments=32,minor_segments=4,major_radius=r,minor_radius=.014,location=(0,0,z))
    pot.append(finish(bpy.context.object,'花桶铁箍',iron,0))
bpy.ops.mesh.primitive_cylinder_add(vertices=24,radius=.244,depth=.025,location=(0,0,.395))
pot.append(finish(bpy.context.object,'花桶土',bpy.data.materials['XYC_土壤'],0))
barrel=join('花桶',pot,24);barrel.location=(-1.43,-2.10,F)

# Rebuild flowers with smooth oval petals and broad gently curved leaves.
leafmat=bpy.data.materials['XYC_叶片'];petalmat=bpy.data.materials['XYC_白花瓣'];pollen=bpy.data.materials['XYC_花心']
flowers=[]
def oval(name,center,rx,ry,depth,mat,angle=0):
    n=12;verts=[]
    for k in range(n):
        a=k*math.tau/n;x=rx*math.cos(a);y=ry*math.sin(a)
        verts.append((center[0]+x*math.cos(angle)-y*math.sin(angle),center[1]+x*math.sin(angle)+y*math.cos(angle),center[2]))
    verts += [(center[0],center[1],center[2]+depth),(center[0],center[1],center[2]-depth*.4)]
    faces=[(k,(k+1)%n,n) for k in range(n)]+[((k+1)%n,k,n+1) for k in range(n)]
    ob=mesh(name,verts,faces,mat,0)
    for face in ob.data.polygons:face.use_smooth=True
    return ob
for i in range(12):
    a=i*2.4;r=.10+.10*(i%3)/2;c=(r*math.cos(a),r*math.sin(a),.10+.035*(i%3))
    flowers.append(oval('绿叶',c,.12,.05,.027,leafmat,a))
for i in range(7):
    a=i*2.4;r=.16 if i else 0;c=Vector((r*math.cos(a),r*math.sin(a),.22+.055*(i%3)))
    flowers.append(oval('花心',c,.024,.024,.013,pollen))
    for k in range(5):
        angle=k*math.tau/5
        center=c+Vector((.039*math.cos(angle),.039*math.sin(angle),-.009))
        flowers.append(oval('花瓣',center,.040,.025,.008,petalmat,angle))
flower=join('花丛',flowers,25);add_flower_stems(flower);flower.location=(-1.43,-2.1,.81);flower.scale=(1.25,1.25,1.25)

# Preserve the bedroom arrangement, but bring its timber into the same material language.
for col_name in ['XYI_01_固定装修','XYI_02_初始可移动家具']:
    if col_name in bpy.data.collections:
        for ob in bpy.data.collections[col_name].objects:
            if ob.type=='MESH':
                for i,mat in enumerate(ob.data.materials):
                    if mat and ('木' in mat.name or 'wood_beam' in mat.name):ob.data.materials[i]=R.choice(beammats)
                uv_components(ob)

# Consolidate export modifiers, verify individual assets, preserve the existing room.
oldassembly.hide_render=True;oldassembly.hide_viewport=True
for col in [bpy.data.collections['XYC_02_独立模块库']]:col.hide_render=True;col.hide_viewport=True
for ob in new.objects:
    if ob.type=='MESH':
        mod=ob.modifiers.new('导出三角化','TRIANGULATE');mod.keep_custom_normals=True
        ob['xy_cottage_generated']=True
        REPORT['new_objects'].append({'name':ob.name,'asset_id':ob.get('asset_id'),'mesh':ob.data.name})
scene=bpy.context.scene;scene.frame_set(1);bpy.context.view_layer.update()
deps=bpy.context.evaluated_depsgraph_get();triangles=0
for ob in new.objects:
    if ob.type=='MESH':
        eo=ob.evaluated_get(deps);me=eo.to_mesh();me.calc_loop_triangles();triangles+=len(me.loop_triangles);eo.to_mesh_clear()
REPORT['exterior_triangles']=triangles
REPORT['unique_shingle_shapes']=len(REPORT['roof_tiles']);REPORT['unique_stone_shapes']=len(REPORT['fieldstones'])
REPORT['material_families']=7
(ROOT/'reports'/'geometry_v2.json').write_text(json.dumps(REPORT,ensure_ascii=False,indent=2),encoding='utf-8')
bpy.ops.object.select_all(action='DESELECT')
for ob in new.objects:ob.select_set(True)
bpy.context.view_layer.objects.active=next(o for o in new.objects if o.type=='MESH')
bpy.ops.export_scene.gltf(filepath=str(ROOT/'exports'/'cottage_exterior_v2.glb'),export_format='GLB',use_selection=True,
    export_animations=True,export_apply=True,export_tangents=True,export_extras=True)
bpy.ops.object.select_all(action='DESELECT')
for ob in bpy.context.scene.objects:
    if ob.get('xy_v2'):ob.hide_set(False)
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        area.spaces.active.region_3d.view_perspective='CAMERA'
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'小屋_v2_原图重建.blend'),copy=True)
bpy.ops.wm.save_as_mainfile(filepath=original)
print('REBUILD_V2_OK',json.dumps({k:REPORT[k] for k in ['exterior_triangles','unique_shingle_shapes','unique_stone_shapes','material_families']},ensure_ascii=False))
