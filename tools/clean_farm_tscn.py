# -*- coding: utf-8 -*-
"""farm.tscn 装饰清理：删除 Decor/PathCabin/Fences/LookPolish 四容器子树 +
田块下的 Visual/Debris 子树 + 未引用的 ext_resource。"""
import io, re, sys

PATH = 'scenes/farm/farm.tscn'
lines = io.open(PATH, encoding='utf-8').read().split('\n')

DECOR_TOPS = ['[node name="Decor"', '[node name="PathCabin"',
              '[node name="Fences"', '[node name="LookPolish"']

out = []
dec = False   # 在装饰容器子树内
pv = False    # 在田块 Visual/Debris 子树内
removed = 0
for line in lines:
    if line.startswith('[node'):
        is_top = 'parent="."' in line
        if is_top:
            dec = False
            pv = False
        if dec or pv:
            removed += 1
            # 检查这一行是否开始新的顶层节点（结束跳过）
            continue
        for top in DECOR_TOPS:
            if line.startswith(top):
                dec = True
                removed += 1
                break
        if dec:
            continue
        if line.startswith('[node name="Visual" parent="Plots/') or \
           line.startswith('[node name="Debris" parent="Plots/') or \
           line.startswith('[node name="Pad" parent="Plots/'):
            pv = True
            removed += 1
            continue
    else:
        if dec or pv:
            removed += 1
            continue
    out.append(line)

# 删除失去引用的 ext_resource（五态贴图 / 旧地面 / backdrop / path_cabin / fence / 装饰 glb / plot_xz shader）
text = '\n'.join(out)
drop_patterns = [
    'farm_tex_plot_bare_256', 'farm_tex_plot_cleared_256', 'farm_tex_plot_tilled_256',
    'farm_tex_plot_wet_256', 'farm_tex_plot_sprout_256',
    'farm_tex_ground_albedo', 'farm_tex_ground_backdrop', 'farm_tex_road_albedo',
    'farm_tex_wood_albedo', 'farm_tex_props_albedo', 'farm_tex_stump_albedo',
    'farm_tex_tree_albedo', 'farm_tex_cabin_albedo', 'farm_tex_pond_albedo',
    'plot_xz.gdshader',
    'farm_mesh_ground_backdrop', 'farm_mesh_path_cabin', 'farm_mesh_fence_segment',
    'farm_mesh_tree_lod0', 'farm_mesh_tree_lod1', 'farm_mesh_stump',
    'farm_mesh_plot_lod0', 'farm_mesh_debris',
    'farm_mesh_lilypad', 'farm_mesh_reed', 'farm_mesh_grasstuft',
    'farm_mesh_flower', 'farm_mesh_rock', 'farm_mesh_shrub',
]
kept_ext = []
for line in text.split('\n'):
    if line.startswith('[ext_resource') and any(p in line for p in drop_patterns):
        removed += 1
        continue
    kept_ext.append(line)
text = '\n'.join(kept_ext)

io.open(PATH, 'w', encoding='utf-8', newline='\n').write(text)
print('removed lines:', removed)
print('final lines:', text.count('\n') + 1)
for p in ['LookPolish', 'PathCabin', 'Fences', 'name="Decor"', 'Visual" parent="Plots', 'plot_xz']:
    print(p, '残留:', text.count(p))
