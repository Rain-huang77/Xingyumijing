"""Run in Blender. Editable modular cottage, full interior and hinged doorway."""
import bpy
import bmesh
import math
import random
import json
import sys
from pathlib import Path
from mathutils import Vector, Matrix

ROOT=Path('E:/godot/星屿秘境/output/cottage_blender_20261120')
sys.path.insert(0,str(ROOT/'source'))
from cottage_detail_geometry import add_flower_stems,trim_chimney_to_roof
TEX=ROOT/'textures'
random.seed(2048)
FLOOR=.40
WALL_H=2.50
EAVE=FLOOR+WALL_H
RIDGE=EAVE+1.56
PITCH=math.radians(38)
PREFIX='XYC_'

# Preserve the user's open file before the first build. Never remove user objects.
original_path=Path(bpy.data.filepath) if bpy.data.filepath else None
backup=ROOT/'source'/'小屋拼装_建模前备份.blend'
if not backup.exists():
    bpy.ops.wm.save_as_mainfile(filepath=str(backup),copy=True)
for ob in list(bpy.data.objects):
    if ob.get('xy_cottage_generated'):
        bpy.data.objects.remove(ob,do_unlink=True)
for col in list(bpy.data.collections):
    if col.name.startswith(PREFIX):
        bpy.data.collections.remove(col)

def collection(name,parent=None):
    c=bpy.data.collections.new(PREFIX+name)
    (parent.children if parent else bpy.context.scene.collection.children).link(c)
    return c

project=collection('模块木屋')
assembly=collection('01_拼装房屋',project)
library=collection('02_独立模块库',project)
stage=collection('03_预览灯光相机',project)
library.hide_render=True
library.hide_viewport=False

def move_to(ob,col):
    for c in list(ob.users_collection):c.objects.unlink(ob)
    col.objects.link(ob)
    ob['xy_cottage_generated']=True
    return ob

def mat(name,color,rough=.8,metal=0,texture=None,alpha=1):
    m=bpy.data.materials.get(PREFIX+name) or bpy.data.materials.new(PREFIX+name)
    m.use_nodes=True; m.node_tree.nodes.clear()
    m.diffuse_color=(*color,alpha)
    nodes=m.node_tree.nodes; links=m.node_tree.links
    bs=nodes.new('ShaderNodeBsdfPrincipled');bs.name='Principled BSDF'; out=nodes.new('ShaderNodeOutputMaterial')
    links.new(bs.outputs['BSDF'],out.inputs['Surface'])
    bs.inputs['Base Color'].default_value=(*color,1)
    bs.inputs['Roughness'].default_value=rough
    bs.inputs['Metallic'].default_value=metal
    bs.inputs['Alpha'].default_value=alpha
    if alpha<1:
        m.surface_render_method='DITHERED'
    if texture:
        m['texture_family']=texture
        for suffix,socket,colorspace in [('basecolor','Base Color','sRGB'),('roughness','Roughness','Non-Color'),('normal_gl',None,'Non-Color')]:
            f=TEX/f'{texture}_{suffix}.png'
            if not f.exists():continue
            image=bpy.data.images.load(str(f),check_existing=True)
            image.reload()
            image.colorspace_settings.name=colorspace
            node=nodes.new('ShaderNodeTexImage');node.image=image;node.label=suffix
            if socket:links.new(node.outputs['Color'],bs.inputs[socket])
            else:
                normal=nodes.new('ShaderNodeNormalMap');normal.inputs['Strength'].default_value=.22
                links.new(node.outputs['Color'],normal.inputs['Color']);links.new(normal.outputs['Normal'],bs.inputs['Normal'])
    return m

M={
 'wood':mat('温棕木材',(.32,.16,.075),.74,texture='wood'),
 'wood_light':mat('端面浅木',(.40,.22,.11),.77,texture='wood'),
 'plaster':mat('奶油灰泥',(.72,.64,.49),.88,texture='plaster'),
 'stone':mat('灰石',(.34,.33,.31),.84,texture='stone'),
 'iron':mat('暗铁',(.035,.039,.043),.47,.7),
 'glass':mat('蓝灰玻璃',(.11,.22,.27),.22,.1,alpha=.43),
 'leaf':mat('叶片',(.19,.34,.065),.82),
 'petal':mat('白花瓣',(.91,.86,.69),.8),
 'pollen':mat('花心',(.72,.39,.045),.77),
 'soil':mat('土壤',(.09,.045,.018),.96),
 'light':mat('暖灯玻璃',(.95,.48,.09),.25),
}
lbs=M['light'].node_tree.nodes.get('Principled BSDF')
lbs.inputs['Emission Color'].default_value=(1,.54,.13,1)
lbs.inputs['Emission Strength'].default_value=2

def uv_box(ob,density=1.0):
    mesh=ob.data
    uv=mesh.uv_layers.new(name='UVMap') if not mesh.uv_layers else mesh.uv_layers[0]
    dims=ob.dimensions
    longest=max(range(3),key=lambda i:dims[i])
    for poly in mesh.polygons:
        axis=max(range(3),key=lambda i:abs(poly.normal[i]))
        axes=[i for i in range(3) if i!=axis]
        if longest in axes:
            vaxis=longest;uaxis=next(i for i in axes if i!=vaxis)
        else:uaxis,vaxis=axes
        offset=random.random()*2
        for li in poly.loop_indices:
            co=mesh.vertices[mesh.loops[li].vertex_index].co
            uv.data[li].uv=(co[uaxis]*density+offset,co[vaxis]*density+offset)

def finish(ob,name,material,bevel=0,segments=1):
    ob.name=PREFIX+name;move_to(ob,library)
    ob.data.materials.append(material)
    bpy.context.view_layer.objects.active=ob
    ob.select_set(True)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    uv_box(ob,1.0)
    if bevel:
        mod=ob.modifiers.new('适度倒角','BEVEL');mod.width=bevel;mod.segments=segments
        mod.affect='EDGES'
        bpy.ops.object.modifier_apply(modifier=mod.name)
    for p in ob.data.polygons:p.use_smooth=False
    ob.select_set(False)
    return ob

def box(name,loc,dims,material='wood',bevel=.012,segments=1):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc)
    ob=bpy.context.object;ob.dimensions=dims
    return finish(ob,name,M[material],bevel,segments)

def mesh_obj(name,verts,faces,material,bevel=0):
    me=bpy.data.meshes.new(PREFIX+name);me.from_pydata(verts,[],faces);me.update()
    bm=bmesh.new();bm.from_mesh(me);bmesh.ops.recalc_face_normals(bm,faces=bm.faces);bm.to_mesh(me);bm.free()
    ob=bpy.data.objects.new(PREFIX+name,me);library.objects.link(ob);ob['xy_cottage_generated']=True
    return finish(ob,name,M[material],bevel)

def cyl(name,loc,radius,depth,material='wood',vertices=12):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices,radius=radius,depth=depth,location=loc)
    return finish(bpy.context.object,name,M[material],.006,1)

def sphere(name,loc,scale,material,subdiv=1):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdiv,radius=1,location=loc)
    ob=bpy.context.object;ob.scale=scale
    return finish(ob,name,M[material])

def torus(name,loc,major,minor,material='iron',rot=(0,0,0)):
    bpy.ops.mesh.primitive_torus_add(major_segments=16,minor_segments=4,location=loc,rotation=rot,major_radius=major,minor_radius=minor)
    return finish(bpy.context.object,name,M[material])

PROTOS={}
def proto(number,name,parts):
    bpy.ops.object.select_all(action='DESELECT')
    for p in parts:p.select_set(True)
    ob=parts[0];bpy.context.view_layer.objects.active=ob
    if len(parts)>1:bpy.ops.object.join()
    ob.data.transform(ob.matrix_world);ob.matrix_world=Matrix.Identity(4)
    ob.name=f'{PREFIX}{number:02}_{name}'
    ob['asset_id']=number;ob['module_name']=name
    ob.asset_mark()
    ob.asset_data.description='木屋模块；原图统一风格；米制；独立可复用'
    ob.select_set(False);PROTOS[number]=ob
    return ob

def instance(number,name,loc=(0,0,0),rot=(0,0,0),scale=(1,1,1),parent=None):
    source=PROTOS[number]
    ob=source.copy();ob.data=source.data;assembly.objects.link(ob)
    ob.name=PREFIX+name;ob.location=loc;ob.rotation_euler=rot;ob.scale=scale
    ob.asset_clear()
    if parent:ob.parent=parent
    return ob

COLLISIONS=[]
def collider(center,size,tag='wall'):
    COLLISIONS.append({'center':list(center),'size':list(size),'tag':tag})

def wall_proto(number,name,width,holes):
    xs=sorted(set([-width/2,width/2]+[v for h in holes for v in h[:2]]))
    zs=sorted(set([0,WALL_H]+[v for h in holes for v in h[2:]]))
    occ={}
    for i in range(len(xs)-1):
        for j in range(len(zs)-1):
            x=(xs[i]+xs[i+1])/2;z=(zs[j]+zs[j+1])/2
            occ[i,j]=not any(a<x<b and c<z<d for a,b,c,d in holes)
    verts=[];faces=[];lookup={}
    def face(points):
        ids=[]
        for p in points:
            p=tuple(round(t,6) for t in p)
            if p not in lookup:lookup[p]=len(verts);verts.append(p)
            ids.append(lookup[p])
        faces.append(ids)
    boxes=[]
    for (i,j),filled in occ.items():
        if not filled:continue
        a,b=xs[i:i+2];c,d=zs[j:j+2];f=-.09;k=.09
        face([(a,f,c),(b,f,c),(b,f,d),(a,f,d)])
        face([(a,k,c),(a,k,d),(b,k,d),(b,k,c)])
        if not occ.get((i-1,j),False):face([(a,f,c),(a,f,d),(a,k,d),(a,k,c)])
        if not occ.get((i+1,j),False):face([(b,f,c),(b,k,c),(b,k,d),(b,f,d)])
        if not occ.get((i,j-1),False):face([(a,f,c),(a,k,c),(b,k,c),(b,f,c)])
        if not occ.get((i,j+1),False):face([(a,f,d),(b,f,d),(b,k,d),(a,k,d)])
        boxes.append(((a+b)/2,(c+d)/2,b-a,d-c))
    ob=proto(number,name,[mesh_obj(name,verts,faces,'plaster',.009)])
    ob['collision_cells']=json.dumps(boxes)

# 01--04 roof components. Flat single-slope module, geometry carries overlaps.
parts=[box('屋面底板',(1.435,0,-.045),(2.87,3.6,.09),bevel=.012)]
for row in range(5):
    for col in range(8):
        y=-1.8+(col+.5)*.45
        x=(row+.5)*.574
        parts.append(box('木瓦',(x,y,.052+(4-row)*.013),(.64,.442,.065),bevel=.012))
proto(1,'单侧木瓦屋面',parts)
proto(2,'屋脊木梁',[box('屋脊',(0,0,0),(.23,3.78,.24),bevel=.035,segments=2)])
proto(3,'山墙斜边木梁',[box('斜封檐',(0,0,0),(2.95,.19,.18),bevel=.025,segments=2)])
proto(4,'檐口横梁',[box('檐梁',(0,0,0),(.17,3.65,.18),bevel=.022,segments=2)])

# 05--08 thick walls, actual through openings, closed interior surfaces.
wall_proto(5,'正面开洞墙板',4,[(-.94,.14,0,2.15),(.65,1.50,.90,1.90)])
wall_proto(6,'侧面开窗墙板',3,[(-.425,.425,.90,1.90)])
wall_proto(7,'背面封闭墙板',4,[])
verts=[(-2,-.08,0),(2,-.08,0),(0,-.08,1.56),(-2,.08,0),(2,.08,0),(0,.08,1.56)]
proto(8,'三角山墙板',[mesh_obj('山墙',verts,[(0,2,1),(3,4,5),(0,1,4,3),(1,2,5,4),(2,0,3,5)],'plaster',.008)])

def stone_run(length=1,corner=False):
    parts=[]
    for row in range(3):
        count=(2 if row%2==0 else 3) if length==1 else max(1,round(length/.34))
        pitch=length/count
        for k in range(count):
            parts.append(box('基石',(-length/2+(k+.5)*pitch,0,(row+.5)*.22),
                (pitch-.012,.25,.214),'stone',.024,1))
    return parts
proto(9,'石墙基直段',stone_run())
parts=[]
for row in range(3):
    parts.append(box('转角石A',(.12,0,(row+.5)*.22),(.50,.25,.214),'stone',.023))
    parts.append(box('转角石B',(-.005,.245,(row+.5)*.22),(.25,.26,.214),'stone',.023))
proto(10,'石墙基转角',parts)
proto(11,'木立柱',[box('立柱',(0,0,1.25),(.19,.19,2.5),bevel=.022,segments=2),box('柱脚',(0,0,.10),(.25,.25,.20),bevel=.018)])
proto(12,'墙面横梁',[box('横梁',(0,0,0),(4,.18,.20),bevel=.022,segments=2)])
proto(13,'山墙斜撑',[box('短撑',(0,0,0),(1,.12,.12),bevel=.014)])

# 14 door leaf origin is the hinge-side lower corner. Hardware moves with leaf.
parts=[]
for i in range(5):parts.append(box('门板',(.035+(i+.5)*.19,0,1.035),(.187,.065,2.07),bevel=.009))
for z in [.38,1.65]:parts.append(box('门横条',(.51,-.042,z),(.65,.025,.085),bevel=.008))
for x,z in [(.16,.90),(.85,.96)]:
    knob=cyl('门铁件',(x,-.075,z),.042,.035,'iron',12);knob.rotation_euler.x=math.pi/2;parts.append(knob)
for z in [.30,1.77]:parts.append(box('铰链',(.105,.043,z),(.20,.018,.045),'iron',.006))
proto(14,'木门扇',parts)
parts=[box('门框L',(-.59,0,1.10),(.17,.19,2.20),bevel=.02),box('门框R',(.59,0,1.10),(.17,.19,2.20),bevel=.02),box('门楣',(0,-.012,2.19),(1.42,.23,.20),bevel=.025)]
proto(15,'门框与门楣',parts)
parts=[]
for x in [-.46,.46]:parts.append(box('窗竖框',(x,0,0),(.10,.15,1.08),bevel=.014))
for z in [-.55,.55]:parts.append(box('窗横框',(0,0,z),(1.10,.18,.12),bevel=.016))
parts += [box('窗十字竖',(0,-.012,0),(.055,.095,1.0),bevel=.008),box('窗十字横',(0,-.012,0),(.90,.095,.055),bevel=.008)]
for x in [-.225,.225]:
    for z in [-.255,.255]:parts.append(box('玻璃',(x,.01,z),(.395,.016,.45),'glass',0))
proto(16,'四格窗组件',parts)

parts=[]
for i in range(12):parts.append(box('室内地板',(-1.91+(i+.5)*(3.82/12),0,-.055),(3.82/12-.008,2.82,.11),bevel=.008))
proto(17,'室内木地板',parts)
parts=[]
for i in range(10):parts.append(box('门廊面板',(-2.15+(i+.5)*.43,0,.07),(.424,1.0,.14),bevel=.015))
proto(18,'门廊平台面板',parts)
proto(19,'平台边梁',[box('平台边梁',(0,0,0),(4.3,.17,.19),bevel=.018)])
proto(20,'平台短支腿',[box('短支腿',(0,0,.15),(.18,.18,.30),bevel=.018)])
parts=[box('下踏步',(0,-.49,.105),(1.25,.34,.13),bevel=.02),box('上踏步',(0,-.16,.26),(1.25,.34,.13),bevel=.02)]
for x in [-.55,.55]:
    parts.append(box('梯撑',(x,-.48,.065),(.14,.36,.13),bevel=.012))
    parts.append(box('梯撑',(x,-.16,.15),(.14,.36,.30),bevel=.012))
proto(21,'门前两级台阶',parts)

# 22 hollow chimney with an open stone cap.
parts=[]
for row in range(6):
    z=(row+.5)*.205
    for x,y,dx,dy in [(0,-.18,.43,.12),(0,.18,.43,.12),(-.18,0,.12,.24),(.18,0,.12,.24)]:
        parts.append(box('烟囱石',(x,y,z),(dx,dy,.199),'stone',.018))
for x,y,dx,dy in [(0,-.235,.60,.13),(0,.235,.60,.13),(-.235,0,.13,.34),(.235,0,.13,.34)]:
    parts.append(box('烟囱石帽',(x,y,1.26),(dx,dy,.17),'stone',.018))
proto(22,'灰石烟囱',parts)

# 23 lantern with a wall bracket, low-poly frame and emitting glass.
parts=[box('灯背座',(0,.06,.41),(.10,.045,.20),'iron',.009),box('灯挂臂',(0,-.06,.50),(.035,.22,.035),'iron',.008),box('灯玻璃',(0,-.14,.20),(.20,.18,.26),'light',.008)]
for x in [-.115,.115]:
    for y in [-.245,-.035]:parts.append(box('灯框',(x,y,.20),(.025,.025,.30),'iron',.004))
parts.append(box('灯底',(0,-.14,.045),(.28,.25,.05),'iron',.008))
verts=[(-.16,-.28,.36),(.16,-.28,.36),(.16,0,.36),(-.16,0,.36),(0,-.14,.49)]
parts.append(mesh_obj('灯顶',verts,[(0,3,2,1),(0,1,4),(1,2,4),(2,3,4),(3,0,4)],'iron',.008))
parts.append(torus('挂环',(0,-.14,.52),.055,.014,rot=(math.pi/2,0,0)))
proto(23,'壁挂灯',parts)

# 24 low-poly barrel staves, continuous outer wall and two iron bands.
parts=[]
for k in range(14):
    angle=k*2*math.pi/14
    points=[]
    for z,r in [(0,.23),(.44,.27)]:
        for rr in [r-.025,r]:
            for aa in [angle-.215,angle+.215]:points.append((rr*math.cos(aa),rr*math.sin(aa),z))
    parts.append(mesh_obj('桶木板',points,[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)],'wood',.005))
parts.append(cyl('桶土',(0,0,.38),.245,.035,'soil',14))
for z,r in [(.08,.237),(.36,.265)]:parts.append(torus('桶铁箍',(0,0,z),r,.015))
proto(24,'空木桶花盆',parts)
parts=[]
for i in range(12):
    a=i*2.4;r=.10+.10*(i%3)/2
    leaf=sphere('叶',(r*math.cos(a),r*math.sin(a),.10+.035*(i%3)),(.12,.05,.032),'leaf',1)
    leaf.rotation_euler=(.2,(-1 if i%2 else 1)*.35,a);parts.append(leaf)
for i in range(7):
    a=i*2.4;r=.16 if i else 0;center=Vector((r*math.cos(a),r*math.sin(a),.22+.055*(i%3)))
    parts.append(sphere('花心',center,(.026,.026,.015),'pollen',1))
    for k in range(5):
        aa=k*2*math.pi/5
        pet=sphere('花瓣',center+Vector((.037*math.cos(aa),.037*math.sin(aa),-.008)),(.037,.024,.011),'petal',1)
        pet.rotation_euler.z=aa;parts.append(pet)
proto(25,'白花绿叶花丛',parts)
add_flower_stems(PROTOS[25])

# Assemble from reusable module data. No filled door opening / no hidden room box.
instance(1,'屋面_右',(0,0,RIDGE),(0,PITCH,0))
instance(1,'屋面_左',(0,0,RIDGE),(0,PITCH,math.pi))
instance(2,'屋脊',(0,0,RIDGE+.14))
for x in [-2.23,2.23]:instance(4,'侧檐梁',(x,0,EAVE-.12))
for y in [-1.84,1.84]:
    for side in [-1,1]:instance(3,'山墙封檐',(side*1.12,y,(RIDGE+EAVE-.15)/2),(0,side*PITCH,0))
front=instance(5,'前墙',(0,-1.50,FLOOR))
rear=instance(7,'后墙',(0,1.50,FLOOR))
for x in [-2,2]:instance(6,'侧墙',(x,0,FLOOR),(0,0,math.pi/2))
for y in [-1.50,1.50]:instance(8,'三角山墙',(0,y,EAVE))

for x in [-2.03,2.03]:
    for y in [-1.53,1.53]:instance(11,'墙角木柱',(x,y,FLOOR))
for y in [-1.61,1.61]:
    instance(12,'墙顶横梁',(0,y,EAVE))
    instance(12,'山墙中柱',(0,y,EAVE+.77),(0,math.pi/2,0),(.385,.78,.70))
    for x in [-.84,.84]:instance(12,'山墙竖撑',(x,y,EAVE+.42),(0,math.pi/2,0),(.20,.66,.60))
    for side in [-1,1]:instance(13,'山墙斜撑',(side*.65,y,EAVE+.48),(0,-side*.68,0),(.90,1,1))

for width,y in [(4,-1.63),(4,1.63)]:
    count=4
    for k in range(count):
        x=-2+(k+.5)
        if y<0:continue
        instance(9,'前后石墙基',(x,y,0))
for x in [-2.12,2.12]:
    for k in range(3):instance(9,'侧石墙基',(x,-1+(k),0),(0,0,math.pi/2))
# Close front foundation exactly on either side of the door without blocking it.
instance(9,'门左基石',(-1.49,-1.63,0),scale=(1.02,1,1))
instance(9,'门右基石',(1.07,-1.63,0),scale=(1.86,1,1))

instance(15,'门框',(-.40,-1.64,FLOOR))
doorpivot=bpy.data.objects.new('DoorPivot',None);assembly.objects.link(doorpivot)
doorpivot['xy_cottage_generated']=True;doorpivot['open_angle_degrees']=100.
doorpivot.location=(-.89,-1.66,FLOOR+.025)
instance(14,'DoorLeaf',parent=doorpivot)
doorpivot.rotation_euler.z=0;doorpivot.keyframe_insert(data_path='rotation_euler',frame=1)
doorpivot.rotation_euler.z=math.radians(100);doorpivot.keyframe_insert(data_path='rotation_euler',frame=28)
doorpivot.rotation_euler.z=0
instance(16,'正面窗',(1.075,-1.63,FLOOR+1.4))
instance(16,'左侧窗',(-2.12,0,FLOOR+1.4),(0,0,-math.pi/2))
instance(16,'右侧窗',(2.12,0,FLOOR+1.4),(0,0,math.pi/2))
instance(17,'室内地板',(0,0,FLOOR))
instance(18,'门廊平台',(0,-2.06,FLOOR-.14))
instance(19,'平台前沿',(0,-2.56,.245))
for x in [-2.06,2.06]:instance(19,'平台侧沿',(x,-2.06,.245),(0,0,math.pi/2),(.23,1,1))
for x in [-2.0,-.7,.7,2.0]:instance(20,'平台支腿',(x,-2.46,0))
instance(21,'入户台阶',(-.40,-2.57,0))
installed_chimney=instance(22,'烟囱',(.75,.77,3.70))
bpy.context.view_layer.update()
trim_chimney_to_roof(installed_chimney)
instance(23,'门灯',(-1.36,-1.70,FLOOR+1.05))
instance(24,'花桶',(-1.43,-2.10,FLOOR))
instance(25,'花丛',(-1.43,-2.10,FLOOR+.39))

# Future-decoration anchor and structural collision metadata use a walkable room.
for name,loc in [('InteriorOrigin',(0,0,FLOOR)),('DoorSocket',(-.40,-2.05,FLOOR)),('InteriorBedSocket',(-1.1,.7,FLOOR)),('DecorationArea',(0,0,FLOOR)),('ChimneySocket',(.75,.77,3.70))]:
    e=bpy.data.objects.new(name,None);assembly.objects.link(e);e.location=loc;e['xy_cottage_generated']=True;e.empty_display_size=.15

for number,loc,angle in [(5,(0,-1.5,FLOOR),0),(7,(0,1.5,FLOOR),0),(6,(-2,0,FLOOR),math.pi/2),(6,(2,0,FLOOR),math.pi/2)]:
    for x,z,w,h in json.loads(PROTOS[number]['collision_cells']):
        center=(loc[0]+x*math.cos(angle),loc[1]+x*math.sin(angle),loc[2]+z)
        size=(w,.18,h) if angle==0 else (.18,w,h)
        collider(center,size)
collider((0,0,FLOOR-.06),(3.86,2.86,.12),'floor')
collider((0,-2.06,FLOOR-.07),(4.3,1,.14),'porch')

scene=bpy.context.scene
scene.unit_settings.system='METRIC';scene.unit_settings.scale_length=1
scene.render.engine='BLENDER_EEVEE';scene.render.resolution_x=1200;scene.render.resolution_y=1200;scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG';scene.render.film_transparent=False
scene.world.color=(.22,.22,.22)
scene.world.use_nodes=True
background=next(n for n in scene.world.node_tree.nodes if n.type=='BACKGROUND')
background.inputs[0].default_value=(.60,.66,.72,1)
background.inputs[1].default_value=.45
scene.view_settings.view_transform='AgX'

def aim(ob,target):ob.rotation_euler=(Vector(target)-ob.location).to_track_quat('-Z','Y').to_euler()
for name,loc,power,size in [('主光',(-3,-5,8),1100,5),('补光',(5,-1,6),800,4),('轮廓光',(0,5,7),900,4)]:
    data=bpy.data.lights.new(PREFIX+name,'AREA');data.energy=power;data.shape='DISK';data.size=size
    ob=bpy.data.objects.new(PREFIX+name,data);stage.objects.link(ob);ob['xy_cottage_generated']=True;ob.location=loc;aim(ob,(0,0,2))
data=bpy.data.cameras.new(PREFIX+'预览相机');cam=bpy.data.objects.new(PREFIX+'预览相机',data);stage.objects.link(cam)
cam['xy_cottage_generated']=True;cam.location=(-7,-9,6.8);aim(cam,(0,-.3,2.0));data.type='ORTHO';data.ortho_scale=7.4;scene.camera=cam
scene.frame_start=1;scene.frame_end=28;scene.frame_set(1)

for old in scene.objects:
    if not old.get('xy_cottage_generated') and old.type in {'LIGHT','CAMERA'}:old.hide_render=True

library.hide_viewport=True
deps=bpy.context.evaluated_depsgraph_get()
stats=[]
for ob in assembly.objects:
    if ob.type=='MESH':
        me=ob.evaluated_get(deps).to_mesh();me.calc_loop_triangles()
        stats.append({'name':ob.name,'asset_id':ob.get('asset_id'),'vertices':len(me.vertices),'triangles':len(me.loop_triangles)})
        ob.evaluated_get(deps).to_mesh_clear()
report={'triangles':sum(o['triangles'] for o in stats),'vertices':sum(o['vertices'] for o in stats),'mesh_objects':len(stats),'module_types':len(PROTOS),'room_clear_size_m':[3.82,2.82,2.5],'door_clear_size_m':[1.08,2.15],'floor_z':FLOOR,'hinge_blender':list(doorpivot.location),'door_leaf_size_m':[.95,.065,2.07],'objects':stats,'normal_convention':'OpenGL +Y','coordinates':'Blender X right, -Y front, +Z up; glTF/Godot front +Z'}
(ROOT/'reports'/'geometry.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
(ROOT/'reports'/'collision_boxes.json').write_text(json.dumps({'boxes':COLLISIONS,'door_hinge':list(doorpivot.location),'door_size':[.95,.065,2.07],'door_local_center':[.51,0,1.035],'stair_ramp':{'x':-.4,'width':1.25,'back_y':-2.57,'front_y':-3.23,'height':FLOOR},'floor_z':FLOOR},ensure_ascii=False,indent=2),encoding='utf-8')

# Make the assembled house immediately visible in the already-open Blender.
bpy.ops.object.select_all(action='DESELECT')
for ob in assembly.objects:
    if ob.type=='MESH':ob.select_set(True)
for area in bpy.context.screen.areas if bpy.context.screen else []:
    if area.type=='VIEW_3D':
        area.spaces.active.shading.type='MATERIAL'
        region=next((r for r in area.regions if r.type=='WINDOW'),None)
        if region:
            with bpy.context.temp_override(area=area,region=region):
                bpy.ops.view3d.view_selected(use_all_regions=False)

blendpath=ROOT/'小屋_模块拼装_可进入.blend'
bpy.ops.wm.save_as_mainfile(filepath=str(blendpath))
if original_path:
    bpy.ops.wm.save_as_mainfile(filepath=str(original_path))
print('COTTAGE_BUILD_OK',json.dumps({k:v for k,v in report.items() if k!='objects'},ensure_ascii=False))
