"""Run with Blender --background --python tools/import_farm_island.py.

Preserves the source mesh/UV topology; generates a matte, nonmetal PBR set.
The normal map adds subtle texture detail inferred from color, not baked geometry.
"""
import bpy
import json
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

PROJECT = Path(__file__).resolve().parents[1]
SOURCE = Path(r'C:\Users\Admin（无密码）\Desktop\秘境素材\地图素材\tripo_convert_f7570568-bdd7-474b-bd30-479345a08812')
OUTPUT = PROJECT / 'assets/art/hd2d/farm/mesh/farm_mesh_island_f757'
OUTPUT.mkdir(parents=True, exist_ok=True)
SCALE = 64.0
HEIGHT_OFFSET = -5.58


def make_maps():
    source = next(SOURCE.rglob('*basecolor.jpg'))
    original = Image.open(source).convert('RGB').resize((4096, 4096), Image.Resampling.LANCZOS)
    rgb = np.asarray(original, dtype=np.float32) / 255.0
    valid = rgb.max(axis=2) > 0.1
    grass = np.clip((rgb[:, :, 1] - rgb[:, :, 0]) * 12, 0, 1) * np.clip((rgb[:, :, 1] - rgb[:, :, 2]) * 8, 0, 1)
    sand = np.clip((rgb[:, :, 0] - rgb[:, :, 2]) * 5, 0, 1) * (1 - grass)
    rgb[:, :, 0] *= 1 - grass * 0.06
    rgb[:, :, 1] *= 1 + grass * 0.04
    rgb[:, :, 2] *= 1 + grass * 0.10
    rgb += (1 - grass - sand)[:, :, None] * 0.018 * valid[:, :, None]
    rgb = np.clip(rgb, 0, 1)
    # Suppress bumps at UV island edges. Only high-frequency texture contributes.
    gray = Image.fromarray(np.uint8((rgb @ np.array([0.2126, 0.7152, 0.0722])) * 255))
    detail = (np.asarray(gray.filter(ImageFilter.GaussianBlur(0.65)), dtype=np.float32)
              - np.asarray(gray.filter(ImageFilter.GaussianBlur(3.0)), dtype=np.float32)) / 255.0
    interior = np.asarray(Image.fromarray(np.uint8(valid)*255).filter(ImageFilter.MinFilter(11)).filter(ImageFilter.GaussianBlur(2)), dtype=np.float32) / 255.0
    dy, dx = np.gradient(detail)
    normal = np.stack((-dx * 1.5 * interior, dy * 1.5 * interior, np.ones_like(dx)), axis=2)
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    normal = np.uint8(np.clip(normal * 0.5 + 0.5, 0, 1) * 255)
    rough = np.clip(0.86 + grass * 0.10 + sand * 0.06 + detail * 0.06, 0.82, 0.98)
    # Eight texels of dilation prevent black seams in lower mip levels.
    for _ in range(8):
        sums = np.zeros_like(rgb)
        rough_sum = np.zeros_like(rough)
        count = np.zeros(valid.shape, dtype=np.float32)
        for axis, step in [(0,1),(0,-1),(1,1),(1,-1)]:
            m = np.roll(valid, step, axis=axis)
            if axis == 0: m[0 if step == 1 else -1, :] = False
            else: m[:, 0 if step == 1 else -1] = False
            sums += np.roll(rgb, step, axis=axis) * m[:, :, None]
            rough_sum += np.roll(rough, step, axis=axis) * m
            count += m
        fill = (~valid) & (count > 0)
        rgb[fill] = sums[fill] / count[fill, None]
        rough[fill] = rough_sum[fill] / count[fill]
        valid |= fill
    Image.fromarray(np.uint8(rgb*255)).save(OUTPUT/'farm_island_albedo.jpg', quality=96, subsampling=0)
    Image.fromarray(normal).save(OUTPUT/'farm_island_normal.png', compress_level=6)
    # glTF: R=unused/white, G=roughness, B=metallic (zero for all terrain).
    orm = np.stack((np.full_like(rough,255), rough*255, np.zeros_like(rough)), axis=2).astype(np.uint8)
    Image.fromarray(orm).save(OUTPUT/'farm_island_metallic_roughness.png', compress_level=6)


def build_model():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(next(SOURCE.glob('*.fbx'))), use_image_search=False)
    mat = bpy.data.materials.new('FarmIsland_Matte_PBR')
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    bsdf = nodes.new('ShaderNodeBsdfPrincipled'); bsdf.location=(380,0)
    out = nodes.new('ShaderNodeOutputMaterial'); out.location=(680,0)
    links = mat.node_tree.links; links.new(bsdf.outputs['BSDF'],out.inputs['Surface'])
    def texture(name, space, location):
        node=nodes.new('ShaderNodeTexImage');node.image=bpy.data.images.load(str(OUTPUT/name));node.image.colorspace_settings.name=space;node.location=location
        return node
    color=texture('farm_island_albedo.jpg','sRGB',(-600,300))
    mr=texture('farm_island_metallic_roughness.png','Non-Color',(-600,0))
    normal=texture('farm_island_normal.png','Non-Color',(-600,-320))
    sep=nodes.new('ShaderNodeSeparateColor');sep.location=(-260,0)
    nmap=nodes.new('ShaderNodeNormalMap');nmap.location=(-220,-270);nmap.inputs['Strength'].default_value=0.65
    links.new(color.outputs['Color'],bsdf.inputs['Base Color'])
    links.new(mr.outputs['Color'],sep.inputs[0]);links.new(sep.outputs[1],bsdf.inputs['Roughness']);links.new(sep.outputs[2],bsdf.inputs['Metallic'])
    links.new(normal.outputs['Color'],nmap.inputs['Color']);links.new(nmap.outputs[0],bsdf.inputs['Normal'])
    meshes = [obj for obj in bpy.context.scene.objects if obj.type=='MESH']
    for obj in meshes:
        # Bake all original translations and axis corrections before meter scaling.
        obj.data.transform(obj.matrix_world)
        obj.matrix_world=Matrix.Identity(4)
        for v in obj.data.vertices:
            v.co = v.co*SCALE + Vector((0,0,HEIGHT_OFFSET))
        obj.data.materials.clear();obj.data.materials.append(mat)
        # Keep existing surface normals and original mesh topology.
        obj.data.update()
    terrain=next(o for o in meshes if o.name=='FarmBase_Terrain')
    bvh=BVHTree.FromPolygons([v.co for v in terrain.data.vertices],[list(p.vertices) for p in terrain.data.polygons])
    def height(x,z):
        point,_,_,_=bvh.ray_cast(Vector((x,-z,20)),Vector((0,0,-1)))
        if point is None: raise RuntimeError(f'No terrain below {x},{z}')
        return round(point.z,6)
    cabin_heights=[height(-4+dx,-6+dz) for dx in [-2.3,0,2.3] for dz in [-2,0,2]]
    layout={'scale':SCALE,'height_offset':HEIGHT_OFFSET,'cabin_y':max(cabin_heights)-0.025,
        'cabin_ground_range':[min(cabin_heights),max(cabin_heights)],
        'player_y':height(3.002645,4.006418)+0.08,
        'gate_y':height(3,10),
        'trees':[{'name':name,'height':height(x,z)} for name,x,z in [('Tree1',-12,-8),('Tree2',-8,6),('Tree3',10,-6),('Tree4',14,8),('Tree5',-15,3)]],
        'plots':[{'index':row*6+col,'height':height(0.5+col,0.5+row)} for row in range(3) for col in range(6)],
        'sea_level':-4.80}
    (OUTPUT/'farm_island_layout.json').write_text(json.dumps(layout,indent=2),encoding='utf-8')
    bpy.ops.object.select_all(action='DESELECT')
    for obj in meshes:obj.select_set(True)
    bpy.context.view_layer.objects.active=terrain
    # Godot uses an external editable PBR material; avoid duplicated embedded maps.
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT/'farm_island.glb'),export_format='GLB',use_selection=True,
        export_yup=True,export_animations=False,export_materials='NONE',export_texcoords=True,export_normals=True,export_tangents=True)
    bpy.ops.file.pack_all()
    blend=SOURCE/'农场岛屿_PBR.blend'
    bpy.ops.wm.save_as_mainfile(filepath=str(blend))
    print('ISLAND_PBR_COMPLETE '+json.dumps(layout))


make_maps()
build_model()
