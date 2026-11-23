"""Import the supplied cabin FBX into the farm asset folder.

The source FBX is left on the desktop. Its authored model is about one meter
wide, so the exported asset is scaled to the farm's existing cabin footprint.
"""
import bpy
import json
import math
import sys
from pathlib import Path
from mathutils import Matrix, Vector

PROJECT = Path(__file__).resolve().parents[1]
SOURCE = Path(sys.argv[sys.argv.index('--') + 1])
OUTPUT = PROJECT / 'assets/art/hd2d/farm/mesh/farm_mesh_cabin_tripo.glb'
SCALE = 4.8

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=str(SOURCE), use_image_search=False)
meshes = [obj for obj in bpy.context.scene.objects if obj.type == 'MESH']
if len(meshes) != 1:
    raise RuntimeError('Expected one cabin mesh, got %d' % len(meshes))
mesh = meshes[0]
bpy.context.view_layer.objects.active = mesh
mesh.select_set(True)

# Four-side inspection confirms the source door faces Blender +X. Rotate it
# to -Y (Godot +Z), bake its world transform, then ground the lowest step.
conversion = Matrix.Rotation(-math.pi / 2, 4, 'Z') @ Matrix.Scale(SCALE, 4) @ mesh.matrix_world
mesh.data.transform(conversion)
mesh.matrix_world = Matrix.Identity(4)
low = min(vertex.co.z for vertex in mesh.data.vertices)
mesh.data.transform(Matrix.Translation((0, 0, -low)))
mesh.data.update()
mesh.name = 'FarmCabin'
mesh.data.name = 'FarmCabinMesh'

# The FBX links only color and normals; attach all four supplied PBR maps.
texture_dir = SOURCE.with_suffix('.fbm')
material = bpy.data.materials.new('FarmCabinMaterial')
material.use_nodes = True
nodes = material.node_tree.nodes
links = material.node_tree.links
bsdf = nodes.get('Principled BSDF')
for label, pattern, socket, srgb in [
    ('cabin_albedo', 'tripo_rgb_*.jpg', 'Base Color', True),
    ('cabin_roughness', '*roughness.jpg', 'Roughness', False),
    ('cabin_metallic', '*metallic.jpg', 'Metallic', False),
    ('cabin_normal', 'tripo_normal_*.jpg', None, False),
]:
    image = bpy.data.images.load(str(next(texture_dir.glob(pattern))), check_existing=False)
    image.name = label
    image.colorspace_settings.name = 'sRGB' if srgb else 'Non-Color'
    tex = nodes.new('ShaderNodeTexImage')
    tex.image = image
    if socket:
        links.new(tex.outputs['Color'], bsdf.inputs[socket])
    else:
        normal = nodes.new('ShaderNodeNormalMap')
        links.new(tex.outputs['Color'], normal.inputs['Color'])
        links.new(normal.outputs['Normal'], bsdf.inputs['Normal'])
mesh.data.materials.clear()
mesh.data.materials.append(material)
for face in mesh.data.polygons:
    face.material_index = 0

bpy.ops.object.select_all(action='DESELECT')
mesh.select_set(True)
bpy.context.view_layer.objects.active = mesh
bpy.ops.export_scene.gltf(
    filepath=str(OUTPUT), export_format='GLB', use_selection=True,
    export_yup=True, export_animations=False, export_materials='EXPORT',
    export_image_format='AUTO', export_apply=False, export_texcoords=True,
    export_normals=True, export_tangents=True)

coords = [mesh.matrix_world @ vertex.co for vertex in mesh.data.vertices]
report = {
    'source': str(SOURCE),
    'output': str(OUTPUT),
    'scale': SCALE,
    'bounds_m': [list(map(min, zip(*coords))), list(map(max, zip(*coords)))],
    'vertices': len(mesh.data.vertices),
    'materials': [material.name for material in mesh.data.materials],
}
(OUTPUT.with_suffix('.json')).write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding='utf-8')
print('CABIN_BUILD_OK', json.dumps(report, ensure_ascii=False), flush=True)
