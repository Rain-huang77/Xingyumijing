# -*- coding: utf-8 -*-
"""Fix stamina table arithmetic (skills*2 + dodge*1 + gate 10) and winter wording."""
import io

NUM = r'E:\godot\星屿秘境\docs\星屿秘境_数值附录_v3.1.md'
PATCH = r'E:\godot\星屿秘境\docs\规则补丁_双时间线体力_v3.4.md'

num_edits = [
    ("| 冬 | 野外作物不可种植 | 矿石稀有率 +20% | 怪物血量 +15% | 冬祭、年末聚会 |",
     "| 冬 | 露天田地不可种植（温室可种） | 矿石稀有率 +20% | 怪物血量 +15% | 冬祭、年末聚会 |"),
    ("| 浅层（约 10 分钟） | 约 15 | 约 30 | 10 | 约 60 |",
     "| 浅层（约 10 分钟） | 约 15 | 约 20 | 10 | 约 60 |"),
    ("| 中层（约 18 分钟） | 约 33 | 约 44 | 10 | 约 110 |",
     "| 中层（约 18 分钟） | 约 32 | 约 36 | 10 | 约 110 |"),
    ("| 深层（约 30 分钟） | 约 48 | 约 64 | 10 | 约 160 |",
     "| 深层（约 30 分钟） | 约 46 | 约 58 | 10 | 约 160 |"),
]

patch_edits = [
    ("| 浅层（约 10 分钟） | 约 20 | 约 30 | 10 | 约 60 |",
     "| 浅层（约 10 分钟） | 约 15 | 约 20 | 10 | 约 60 |"),
    ("| 中层（约 18 分钟） | 约 33 | 约 44 | 10 | 约 110 |",
     "| 中层（约 18 分钟） | 约 32 | 约 36 | 10 | 约 110 |"),
    ("| 深层（约 30 分钟） | 约 48 | 约 64 | 10 | 约 160 |",
     "| 深层（约 30 分钟） | 约 46 | 约 58 | 10 | 约 160 |"),
    ("> | 浅层（约 10 分钟） | 约 20 | 约 30 | 约 60 |",
     "> | 浅层（约 10 分钟） | 约 15 | 约 20 | 约 60 |"),
]


def fix(path, edits):
    t = io.open(path, encoding='utf-8').read()
    for old, new in edits:
        if old in t:
            t = t.replace(old, new, 1)
        else:
            print('  (skip, not found):', old[:40])
    io.open(path, 'w', encoding='utf-8', newline='\n').write(t)
    print('fixed', path)


fix(NUM, num_edits)
fix(PATCH, patch_edits)

# verify arithmetic
print('浅', 15*2+20+10, '中', 32*2+36+10, '深', 46*2+58+10)
