# 星屿秘境 · 开局农场完整场景 v1（风格对齐）

> 日期：2026-11-10（Asia/Shanghai）  
> 用途：按官方 HD-2D 效果图收地面、泥路、木篱笆、镇口门架；树冠与池岸一并往效果图靠。  
> 状态：可挂。不改已过审玩法骨架与田格五态贴图，不改木屋屋顶朝向与各挂点。

气质锁两张官方效果图：

- 总布局 `preview/farm_opening_hd2d_concept.jpg`（木屋在左、田在中、塘在右，泥路通向镇门，木篱笆、簇状树、草地小花）
- 屋塘近景 `preview/farm_cabin_pond_hd2d_concept.jpg`（灰泥墙 + **木瓦顶**、门廊、不规则石岸水塘）

屋顶按近景木瓦，不混总览茅草顶。木屋屋顶几何已翻正，本批未再改朝向。

**与效果图的有意差异：**

- 效果图为构图只画了约 6 块田；实场必须是官方 **18 格 6×3**，本套按 18 格落位。
- 效果图远景是石墙镇门；实场挂点仍是 `(3, 0, 10)` 的乡土木色门架（木柱 + 石础 + 小木瓦顶），不挡 2 m 主路通行，也没有做一整面镇墙。
- 美渲无 HUD。角色 billboard 仅预览，不是交付 mesh。

---

## 官方落位（本地，1 单位 = 1 m，地面 y=0，+Z 向镇口）

| 节点 | 世界坐标 (x, y, z) | 说明 |
|---|---|---|
| 田区 | x∈[0,6]，z∈[0,3] | 18 格，单格 1×1 m |
| `farm_socket_plot_00`…`_17` | `(0.5+col, 0, 0.5+row)`，`index=row*6+col`，row0 靠木屋（−Z） | 未改 |
| 木屋实例 | **(-1.0, 0, -4.5)** | 门朝 +Z；屋顶已翻正 |
| `farm_socket_cabin_door` | **(-1.0, 0, -2.0)** | 未改 |
| `farm_socket_cabin_bed` | **(-2.0, 0.5, -3.5)** | 未改 |
| 水塘实例 | **(9.5, 0, 1.5)** | 未改 |
| `farm_socket_pond_water` | **(8.0, 0.1, 1.5)** | 未改，靠田一侧西岸 |
| 地坪实例 | **(3.0, 0, 1.5)** | mesh 原点在地坪中心 |
| 镇口路实例 | **(3.0, 0, 3.0)** | 沿本地 +Z 延伸约 8 m，到 z≈11；宽约 2 m |
| `farm_socket_gate_town` / 门架实例 | **(3.0, 0, 10.0)** | 未改位置；换了木色门架 |
| 木屋西侧土路 | 实例 **(-6.2, 0, -8.0)** | 仅装饰，不进导航 |
| 木篱笆 | 见下表 / JSON | 不挡 18 格、主路、木屋门、取水点 |

本批篱笆共 26 段。分段 mesh：`farm_mesh_fence_segment_lod0_a.glb`（长 1.5 m）与 `_b.glb`（长 1.0 m）。原点在首柱脚底，沿本地 **+X** 延伸。世界朝向用 `yaw_deg`（`g.trs` 约定：yaw=0 朝 +X，yaw=−90 朝 +Z）。

完整实例表见同目录 `farm_opening_scene_layout.json`（含 `fence_runs`）。

---

## 导入口径（给 @程序）

1. 目标：`res://assets/art/hd2d/farm/mesh/` 与 `.../tex/`（桌面镜像 `种田\\xingyu-art\\hd2d\\`）。
2. **材质不要乘顶点色**（关掉 vertex color / albedo 混合）。本批新 GLB 不写顶点色；木屋旧 GLB 仍可能带 COLOR_0，必须关。
3. 贴图：**Filter = Nearest**，**Mipmaps = Off**。sRGB BaseColor，2 的幂 PNG。
4. **田格五态贴图禁止重绘**，文件仍是 `farm_tex_plot_{bare,cleared,tilled,wet,sprout}_256.png`。建议用 `farm_mesh_plot_lod0_card.glb`，按状态只换贴图；苗态不要再叠 3D 苗块。
5. 木屋：沿用已翻正的 `farm_mesh_cabin_lod0_a.glb` + `farm_tex_cabin_albedo_1024.png`，不要再翻屋顶。
6. 地面：`farm_mesh_ground_lod0_a.glb` + `farm_tex_ground_albedo_1024.png`，实例 `(3,0,1.5)`。backdrop 仅视觉，**不要进碰撞 / 导航**。
7. 镇口路：新的 `farm_mesh_road_to_town_lod0_a.glb` + `farm_tex_road_albedo_512.png`，实例 `(3,0,3)`。原点约定未改（本地 +Z 0→8 m），边缘改为不切齐的泥路。
8. 镇口门架：新的 `farm_mesh_gate_town_lod0_a.glb` + `farm_tex_wood_albedo_512.png`，实例 `(3,0,10)`。中间净宽约 2.16 m，不挡路。
9. 篱笆：`farm_mesh_fence_segment_lod0_{a,b}.glb` + 同一张 `farm_tex_wood_albedo_512.png`。按 JSON 落位实例化。
10. 树 lod0 / lod1：换了圆润低多边形簇状冠（原点仍在树根、高度仍约 3.8–4.4 m），贴图 `farm_tex_tree_albedo_512.png`。
11. 水塘：换了更圆的不规则石岸，实例与取水挂点未挪。荷叶仍是独立薄片，未焊进碰撞。
12. 小道具仍共用 `farm_tex_props_albedo_512.png`。
13. 美渲角色是预览 billboard，程序仍用自己的角色节点。

---

## 本批更新的文件

| 文件 | 说明 |
|---|---|
| `farm_mesh_ground_lod0_a.glb` + `farm_tex_ground_albedo_1024.png` | 暖色切面草地，外沿不规则，去掉亮绿硬边 |
| `farm_mesh_ground_backdrop_lod0_a.glb` + `farm_tex_ground_backdrop_albedo_1024.png` | 同色系切面草甸，只作视觉延伸 |
| `farm_mesh_road_to_town_lod0_a.glb` + `farm_tex_road_albedo_512.png` | 斑驳泥路，边缘不切齐，宽约 2 m |
| `farm_mesh_path_cabin_lod0_a.glb` | 木屋西侧装饰土路，同样收了边缘 |
| `farm_mesh_fence_segment_lod0_a.glb` / `_b.glb` | 木篱笆段（1.5 m / 1.0 m） |
| `farm_mesh_gate_town_lod0_a.glb` | 乡土木色门架（石础 + 木柱梁 + 小木瓦顶） |
| `farm_tex_wood_albedo_512.png` | 篱笆 / 门架共用（木纹、木瓦、暖色石础） |
| `farm_mesh_tree_lod0_{a,b,c}.glb` / `lod1_*` + `farm_tex_tree_albedo_512.png` | 簇状圆润低多边形树冠 |
| `farm_mesh_pond_lod0_a.glb` + `farm_tex_pond_albedo_512.png` | 不规则石岸圆塘 |

木屋、田格五态贴图、花桶/灯笼/野花等小道具本批未改几何。旧地面 / 路 / 门架 / 树 / 塘备份在 `mesh/_prev_style_align_20261110/` 与 `tex/_prev_style_align_20261110/`。

---

## 预览（仅评审，不进工程）

- `hd2d/preview/farm_opening_scene_render_size12.png` — 官方相机 pitch −50° / yaw 45° / size≈12
- `hd2d/preview/farm_opening_scene_render_beauty.png` — 同机位略近（size≈8）
- `hd2d/preview/farm_opening_scene_render_alt.png` — 另一正交斜俯（pitch −50° / yaw −45° / size≈10）

打包：`/workspace/farm_opening_scene_v1.zip`，解压到 `种田\\` 后应对齐 `种田\\xingyu-art\\hd2d\\`。

---

## 已知限制 / 仍与效果图不同的地方

- **18 格 vs 效果图约 6 格**，必须保留。
- 镇口是单体木色门架，不是效果图远处那整面石墙城堡门。
- 树冠已改成圆润簇状低模，细碎叶片密度仍低于手绘效果图。
- 水塘石岸改为不规则圆岸，取水挂点未挪；水面仍是静态贴图，无波动 shader。
- 木屋上原模自带的占位木桶/花盆仍在（未改木屋几何）。
- CPU 正交栅格预览不是引擎帧，接进 Godot 后以最近邻材质 + 场景光为准。
