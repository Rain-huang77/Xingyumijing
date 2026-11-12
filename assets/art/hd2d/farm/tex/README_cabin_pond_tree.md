# 星屿秘境 · 开局农场 木屋/水塘/树 albedo v1

> 日期：2026-11-10（Asia/Shanghai）  
> 用途：白模换手绘块面 albedo；**不改体量、落位、玩法骨架**；田格五态与地面贴未动。  
> 状态：第一版可挂。正交预览 pitch −50° / yaw 45° / size≈12。

气质：清新治愈、高明度低饱和（米白泥墙 / 木褐瓦面 / 暖岸 / 青蓝水面）。非写实 PBR。门、窗、烟囱、水面荷叶、树干树冠在 size≈12 下应可读。

---

## 必须同时换 mesh

原白模 UV 不够用，本批在**不改顶点形状 / 尺寸 / 原点**的前提下重展了 UV，并关掉顶点色对最终颜色的干扰。  
**只换贴、不换下列 GLB，会对不上。** 旧 GLB 备份在同级 `_prev_whitebox_20261110/`。

需重导入的 mesh：

- `farm_mesh_cabin_lod0_a.glb`
- `farm_mesh_pond_lod0_a.glb`
- `farm_mesh_stump_lod0_a.glb`
- `farm_mesh_tree_lod0_{a,b,c}.glb`
- `farm_mesh_tree_lod1_{a,b,c}.glb`

工程目标：`res://assets/art/hd2d/farm/mesh/` 与 `res://assets/art/hd2d/farm/tex/`  
桌面镜像：`种田\\xingyu-art\\hd2d\\farm_opening_p0\\`（及 `hd2d/tex`、`hd2d/mesh`）

---

## 贴图清单

| 文件 | 尺寸 | 挂到 |
|------|------|------|
| `farm_tex_cabin_albedo_1024.png` | 1024 | 木屋 lod0 a |
| `farm_tex_pond_albedo_512.png` | 512 | 水塘 lod0 a（水面+岸石同一张） |
| `farm_tex_tree_albedo_512.png` | 512 | 树 lod0 a/b/c 与 lod1 a/b/c **共用** |
| `farm_tex_stump_albedo_256.png` | 256 | 树桩 lod0 a |

均为 sRGB、2 的幂、不透明 PNG（BaseColor）。旧占位贴备份在 `tex/_prev_whitebox_20261110/`。

---

## 导入口径（给 @程序）

1. 用本批新 GLB 覆盖对应 mesh，再用上表 albedo 挂到 BaseColor。
2. **材质不要再乘顶点色**（导入后关掉 vertex color / albedo 顶点色混合），否则会洗白或串色。
3. 贴图：**Filter = Nearest**，**Mipmaps = Off**（硬边块面，开线性或 mip 会糊）。
4. 不强制 Normal；轻 AO 已烤进 albedo。
5. 不要改田格五态、地面、路；本批只动屋 / 塘 / 树 / 桩。
6. 碰撞、挂点、落位沿用现场景，不要因换贴重摆。

---

## 预览（仅评审，不进工程）

- `hd2d/preview/farm_cabin_pond_tree_tex_preview.png` 总览 + 贴图岛
- `hd2d/preview/farm_cabin_pond_tree_tex_preview_size12.png` 远距
- `hd2d/preview/farm_cabin_pond_tree_tex_before_after.png` 白模对比

---

## 已知限制（不挡挂上）

- 屋顶上原模自带的长条构件仍在（未改几何），贴成木梁。
- 树 a/b/c 共用一张图，造型差异主要靠 mesh。
- 水面是静态贴图，没有 shader 波动。
