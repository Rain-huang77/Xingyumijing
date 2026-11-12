# 星屿秘境 · 开局农场完整场景（观感精修 v1）

> 日期：2026-11-11（Asia/Shanghai）  
> 用途：按策划下轮清单，把树冠密度、四角底色边、塘边荷叶乱石、草地层次再往官方效果图靠。  
> 状态：可挂。不改已过审玩法骨架与田格五态贴图，不改木屋屋顶朝向与各挂点。镇口木色门架是定稿，本批未改。

气质锁两张官方效果图：

- 总布局 `preview/farm_opening_hd2d_concept.jpg`（木屋在左、田在中、塘在右，泥路通向镇门，木篱笆、簇状树、草地小花）
- 屋塘近景 `preview/farm_cabin_pond_hd2d_concept.jpg`（灰泥墙 + **木瓦顶**、门廊、不规则石岸水塘）

屋顶按近景木瓦，不混总览茅草顶。木屋屋顶几何已翻正，本批未再改朝向。

**与效果图的有意差异 / 本批仍保留的口径：**

- 效果图为构图只画了约 6 块田；实场必须是官方 **18 格 6×3**，本套按 18 格落位。
- 效果图远景是石墙镇门；镇口木色门架是定稿，位置仍是 `(3, 0, 10)`，本批未改成城堡门，也没有做一整面镇墙。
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
| `farm_socket_gate_town` / 门架实例 | **(3.0, 0, 10.0)** | 未改位置，也未改门架模型 |
| 木屋西侧土路 | 实例 **(-6.2, 0, -8.0)** | 仅装饰，不进导航 |
| 木篱笆 | 见 JSON / 下表 | 本批未改落位；不挡 18 格、主路、木屋门、取水点 |

本批篱笆仍是 26 段。分段 mesh：`farm_mesh_fence_segment_lod0_a.glb`（长 1.5 m）与 `_b.glb`（长 1.0 m）。原点在首柱脚底，沿本地 **+X** 延伸。世界朝向用 `yaw_deg`（`g.trs` 约定：yaw=0 朝 +X，yaw=−90 朝 +Z）。

完整实例表见同目录 `farm_opening_scene_layout.json`（含 `fence_runs`，以及本批新增的远景树、荷叶、芦苇、草丛与野花）。

---

## 导入口径（给 @程序）

1. 目标：`res://assets/art/hd2d/farm/mesh/` 与 `.../tex/`（桌面镜像 `种田\\xingyu-art\\hd2d\\`）。
2. **材质不要乘顶点色**（关掉 vertex color / albedo 混合）。本批新 GLB 不写顶点色；木屋旧 GLB 仍可能带 COLOR_0，必须关。
3. 贴图：**Filter = Nearest**，**Mipmaps = Off**。sRGB BaseColor，2 的幂 PNG。
4. **田格五态贴图禁止重绘**，文件仍是 `farm_tex_plot_{bare,cleared,tilled,wet,sprout}_256.png`。建议用 `farm_mesh_plot_lod0_card.glb`，按状态只换贴图；苗态不要再叠 3D 苗块。
5. 木屋：沿用已翻正的 `farm_mesh_cabin_lod0_a.glb` + `farm_tex_cabin_albedo_1024.png`，不要再翻屋顶。
6. 地面：`farm_mesh_ground_lod0_a.glb` + `farm_tex_ground_albedo_1024.png`，实例仍 `(3,0,1.5)`。高低差已加强，田/路/屋/塘范围内仍压平。
7. **backdrop 换了更大的视觉草甸**（约 100×90 m，不规则外沿，略低于地坪），实例仍 `(3,0,1.5)`，**不要进碰撞 / 导航**。用来铺满走一圈时画面四角，避免再露出大块底色。
8. 镇口路、木篱笆、镇口木色门架：沿用上一批文件与落位，本批未改。
9. 树 lod0 / lod1：同文件名换了更密的圆润低多边形簇状冠（原点仍在树根、高度仍约 3.8–4.4 m），贴图 `farm_tex_tree_albedo_512.png`。lod1 近看也应是树冠，不是秃树干。
10. 水塘：同文件名换了半埋草里的不规则乱石岸，实例与取水挂点未挪。水面仍是静态贴图。荷叶、芦苇是独立薄片/簇，**未焊进碰撞**。
11. 请按更新后的 `farm_opening_scene_layout.json` 补挂：远景装饰树 `tree_distant_*`、额外野花/草丛、荷叶 `lilypad_*`、岸边芦苇 `reed_*`。只换旧 mesh 不补实例的话，四角和塘边层次会少一截。
12. 小道具仍共用 `farm_tex_props_albedo_512.png`。新的 `farm_mesh_reed_lod0_a.glb`、`farm_mesh_lilypad_lod0_b.glb`、`farm_mesh_grasstuft_lod0_b.glb` 也走这张图。
13. 美渲角色是预览 billboard，程序仍用自己的角色节点。

---

## 本批更新的文件

| 文件 | 说明 |
|---|---|
| `farm_mesh_ground_lod0_a.glb` + `farm_tex_ground_albedo_1024.png` | 可见高低差的切面草地，田/路/屋/塘压平；花斑更密 |
| `farm_mesh_ground_backdrop_lod0_a.glb` + `farm_tex_ground_backdrop_albedo_1024.png` | 约 100×90 m 视觉草甸，不规则外沿，铺满四角 |
| `farm_mesh_tree_lod0_{a,b,c}.glb` / `lod1_*` + `farm_tex_tree_albedo_512.png` | 更密的簇状圆润低多边形树冠 |
| `farm_mesh_pond_lod0_a.glb` + `farm_tex_pond_albedo_512.png` | 半埋、大小不一的乱石岸（不是一圈方块） |
| `farm_mesh_lilypad_lod0_{a,b}.glb` | 带缺口的不规则荷叶（大/小） |
| `farm_mesh_grasstuft_lod0_{a,b}.glb` | 更满的草丛 |
| `farm_mesh_flower_lod0_{a,b}.glb` | 稍密的野花簇 |
| `farm_mesh_rock_lod0_{a,b}.glb` | 不规则低模石，半埋 |
| `farm_mesh_reed_lod0_a.glb` | 岸边芦苇（新） |

木屋、田格五态贴图、镇口木色门架、篱笆、主路本批未改几何。上一版风格对齐备份仍在 `mesh/_prev_style_align_20261110/`；本批覆盖前备份在 `mesh/_prev_look_polish_20261111/` 与 `tex/_prev_look_polish_20261111/`。

---

## 预览（仅评审，不进工程）

- `hd2d/preview/farm_opening_scene_render_size12.png` — 官方相机 pitch −50° / yaw 45° / size≈12
- `hd2d/preview/farm_opening_scene_render_beauty.png` — 同机位略近（size≈8）
- `hd2d/preview/farm_opening_scene_render_alt.png` — 另一正交斜俯（pitch −50° / yaw −45° / size≈10）

打包：`/workspace/farm_opening_look_polish_v1.zip`，解压到 `种田\\` 后应对齐 `种田\\xingyu-art\\hd2d\\`。

---

## 已知限制 / 仍与效果图不同的地方

- **18 格 vs 效果图约 6 格**，必须保留。
- 镇口木色门架是定稿，不是效果图远处那整面石墙城堡门；远景也没有做一整座镇子。
- 树冠簇块更密了，仍是低多边形簇状，细碎手绘叶片密度还低于效果图。
- 水面仍是静态贴图，无波动 shader；荷叶是独立薄片，不是效果图里那么多层叠加的水彩荷叶。
- 乱石已改成半埋的不规则低模，近看仍比手绘概念的石块转折少。
- 草地有花、草丛和可见高低差，大面仍是切面低模草甸，不是手绘那种软过渡。
- 木屋上原模自带的占位木桶/花盆仍在（未改木屋几何）。
- CPU 正交栅格预览不是引擎帧，接进 Godot 后以最近邻材质 + 场景光为准。
