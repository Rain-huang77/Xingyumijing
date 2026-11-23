"""Build the runtime character with Blender 5.2 (source files stay untouched).

blender --background --factory-startup --python tools/import_tripo_character.py -- <source-folder>
Exports one skin with four actions, plus matching first-person arms. Images are
shared by both glTFs. The source Mixamo files already contain in-place motion.
"""
import bpy
import bmesh
import json
import math
import sys
from pathlib import Path
from mathutils import Vector

PROJECT = Path(__file__).resolve().parents[1]
SOURCE = Path(sys.argv[sys.argv.index('--') + 1])
OUTPUT = PROJECT / 'assets/art/characters/tripo_player'
CLIPS = {'Idle': 'Happy Idle.fbx', 'Walk': 'Standard Walk (1).fbx',
         'Run': 'Running.fbx', 'Jump': 'Jumping.fbx'}
OUTPUT.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
actions = {}
arm = mesh = None

def curves(action):
    return [c for layer in action.layers for strip in layer.strips
            for bag in strip.channelbags for c in bag.fcurves]

for name, filename in CLIPS.items():
    before = set(bpy.context.scene.objects)
    bpy.ops.import_scene.fbx(filepath=str(SOURCE / filename), use_image_search=False)
    imported = set(bpy.context.scene.objects) - before
    rig = next(o for o in imported if o.type == 'ARMATURE')
    action = rig.animation_data.action
    action.name = name
    action.use_fake_user = True
    if arm is None:
        arm = rig
        mesh = next(o for o in imported if o.type == 'MESH')
    else:
        assert set(arm.data.bones.keys()) == set(rig.data.bones.keys()), filename
        for bone in arm.data.bones:
            other = rig.data.bones[bone.name]
            error = max(abs(bone.matrix_local[i][j] - other.matrix_local[i][j])
                        for i in range(4) for j in range(4))
            assert error < 0.0001, (filename, bone.name, error)
        for obj in imported:
            bpy.data.objects.remove(obj, do_unlink=True)
    if name != 'Jump':
        # Small numerical differences at the loop endpoint can cause a pop.
        for curve in curves(action):
            if curve.keyframe_points:
                curve.keyframe_points[-1].co.y = curve.keyframe_points[0].co.y
                for key in curve.keyframe_points:
                    key.interpolation = 'LINEAR'
    actions[name] = action

arm.name = 'CharacterRig'
mesh.name = 'CharacterMesh'

# The physics capsule owns the jump trajectory. Remove only the source clip's
# airborne lift; preserve its crouch, joint rotations and landing compression.
arm.animation_data.action = actions['Jump']
arm.animation_data.action_slot = actions['Jump'].slots[0]
hip = arm.data.bones['mixamorig:Hips']
to_local = (arm.matrix_world @ hip.matrix_local).to_3x3().inverted()
corrections = {}
for frame in range(1, 151):
    bpy.context.scene.frame_set(frame)
    evaluated = mesh.evaluated_get(bpy.context.evaluated_depsgraph_get())
    floor = min((mesh.matrix_world @ v.co).z for v in evaluated.data.vertices)
    corrections[frame] = to_local @ Vector((0, 0, -max(0.0, floor)))
for curve in curves(actions['Jump']):
    if curve.data_path == 'pose.bones["mixamorig:Hips"].location':
        for key in curve.keyframe_points:
            key.co.y += corrections[round(key.co.x)][curve.array_index]
            key.interpolation = 'LINEAR'

arm.animation_data.action = actions['Idle']
arm.animation_data.action_slot = actions['Idle'].slots[0]
bpy.context.scene.frame_set(1)
deps = bpy.context.evaluated_depsgraph_get()
points = [mesh.matrix_world @ v.co for v in mesh.evaluated_get(deps).data.vertices]
low = min(p.z for p in points)
height = max(p.z for p in points) - low
scale = 1.6 / height

# Keep the imported rest matrices intact; convert units and facing on a parent.
normalizer = bpy.data.objects.new('Character', None)
bpy.context.scene.collection.objects.link(normalizer)
arm.parent = normalizer
normalizer.scale = (scale,) * 3
normalizer.location.z = -low * scale + 0.002
normalizer.rotation_euler.z = math.pi  # Blender -Y -> Godot -Z.

# Rebuild explicit PBR wiring. FBX's legacy material also includes an opacity
# map; this character is opaque, so do not import it as transparent geometry.
texture_dir = next(SOURCE.glob('*.fbm'))
material = bpy.data.materials.new('CharacterMaterial')
material.use_nodes = True
nodes = material.node_tree.nodes
links = material.node_tree.links
bsdf = nodes.get('Principled BSDF')
for label, pattern, socket, srgb in [
    ('character_albedo', 'tripo_rgb_*.png', 'Base Color', True),
    ('character_roughness', '*roughness.png', 'Roughness', False),
    ('character_metallic', '*metallic.png', 'Metallic', False),
    ('character_normal', 'tripo_normal_*.png', None, False),
]:
    image = bpy.data.images.load(str(next(texture_dir.glob(pattern))), check_existing=False)
    image.name = label
    image.colorspace_settings.name = 'sRGB' if srgb else 'Non-Color'
    image.pack()
    image.filepath_raw = str(OUTPUT / 'textures' / (label + '.png'))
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

# NLA strips give each exported clip a stable, explicit name.
arm.animation_data.action = None
for name, action in actions.items():
    track = arm.animation_data.nla_tracks.new()
    track.name = name
    strip = track.strips.new(name, int(action.frame_range.x), action)
    strip.action_slot = action.slots[0]
    track.mute = True

def export(filename):
    bpy.ops.object.select_all(action='DESELECT')
    for obj in (normalizer, arm, mesh):
        obj.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.gltf(
        filepath=str(OUTPUT / filename), export_format='GLTF_SEPARATE',
        export_texture_dir='textures', use_selection=True, export_yup=True,
        export_animations=True, export_animation_mode='NLA_TRACKS',
        export_force_sampling=True, export_frame_range=False,
        export_skins=True, export_def_bones=False, export_rest_position_armature=True,
        export_materials='EXPORT', export_extras=True)
    doc = json.loads((OUTPUT / filename).read_text(encoding='utf-8'))
    exported = {a['name'] for a in doc.get('animations', [])}
    assert exported == set(CLIPS), exported
    print('EXPORTED', filename, sorted(exported), flush=True)

export('character_world.gltf')

# Extract the new character's sleeves, forearms and hands by skin weights.
# The old user-adjusted FPView already rotates 180 degrees, so keep this export
# facing +Z and retain its existing placement in the player scene.
normalizer.rotation_euler.z = 0.0
mesh.data = mesh.data.copy()
arm_groups = {g.index for g in mesh.vertex_groups
              if any(s in g.name for s in ('Arm', 'Hand'))}
keep = {v.index for v in mesh.data.vertices
        if sum(g.weight for g in v.groups if g.group in arm_groups) >= 0.55}
bm = bmesh.new()
bm.from_mesh(mesh.data)
bm.verts.ensure_lookup_table()
bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.index not in keep], context='VERTS')
bm.to_mesh(mesh.data)
bm.free()
assert 100 < len(mesh.data.vertices) < len(points) * 0.6, len(mesh.data.vertices)
mesh.name = 'FirstPersonArms'
export('character_fp_arms.gltf')

report = {'height_m': 1.6, 'scale': scale, 'world_vertices': len(points),
          'arm_vertices': len(mesh.data.vertices), 'bones':len(arm.data.bones),
          'clips': {name: {'source':CLIPS[name], 'seconds':(a.frame_range.y-a.frame_range.x)/60}
                    for name,a in actions.items()}}
(OUTPUT / 'build_report.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
print('CHARACTER_BUILD_OK', json.dumps(report), flush=True)
