"""Bake distance to the island silhouette for shallow water and shoreline foam."""
import bpy
import numpy as np
from pathlib import Path
from PIL import Image
from mathutils import Vector
from mathutils.bvhtree import BVHTree

root = Path(__file__).resolve().parents[1]
source = Path(r'C:\Users\Admin（无密码）\Desktop\秘境素材\地图素材\tripo_convert_f7570568-bdd7-474b-bd30-479345a08812\农场岛屿_PBR.blend')
bpy.ops.wm.open_mainfile(filepath=str(source))
vertices=[];polygons=[]
for obj in bpy.context.scene.objects:
    if obj.type!='MESH':continue
    offset=len(vertices)
    vertices.extend([obj.matrix_world@v.co for v in obj.data.vertices])
    polygons.extend([[i+offset for i in p.vertices] for p in obj.data.polygons])
bvh=BVHTree.FromPolygons(vertices,polygons)
size=512; span=72.0; sea=-4.80
land=np.zeros((size,size),dtype=bool)
for j in range(size):
    z=-36+(j+.5)*span/size
    for i in range(size):
        x=-36+(i+.5)*span/size
        point,_,_,_=bvh.ray_cast(Vector((x,-z,20)),Vector((0,0,-1)))
        land[j,i]=point is not None and point.z>sea
distance=np.where(land,0.0,100.0).astype(np.float32)
for _ in range(70):
    old=distance.copy()
    for di,dj in [(0,1),(0,-1),(1,0),(-1,0),(1,1),(-1,-1),(1,-1),(-1,1)]:
        neighbor=np.roll(old,(di,dj),axis=(0,1)) + span/size*(1.41421356 if di and dj else 1)
        distance=np.minimum(distance,neighbor)
Image.fromarray(np.uint8(np.clip(distance/8,0,1)*255)).save(root/'assets/art/hd2d/farm/mesh/farm_mesh_island_f757/farm_island_shore_distance.png')
print('ISLAND_SHORE_BAKED pixels=',int(land.sum()))
