# 星屿秘境 · 入门秘境图「镇外郊区」第一批可挂资产

> 日期：2026-11-12（Asia/Shanghai）  
> 用途：给现有灰盒入门图换上能看见的 HD-2D 白模贴图。郊区氛围 + 地面、掩体、容器外观。  
> 状态：第一批可挂。不改玩法闭环，不搬动已定挂点，城镇店面后置。

气质锁：对齐已过审农场（3D 低模 + 切面感 albedo，参考 `farm_tex_ground_albedo_1024.png` / `farm_tex_wood_albedo_512.png` / `farm_tex_road_albedo_512.png`）。不是纯 2D 像素，也不是写实。氛围参考 `concept_refs/ingame_mockups_20261110/03_extract_entry_ingame.jpg`（废屋、泥路、箱、乱石），但**布局以现有灰盒菱形三区为准**，不要照搬那张的房子和角色。

郊区比农场更荒草、更废弃：杂草、干土、破栏、仓棚，少一点田园感。三区仍是**同一片镇外郊区**，只用荒芜程度拉风险梯度——

- 外围：荒草废弃田（仍是草色，略发灰发黄，带干土斑）
- 中环：更松碎的干土，草色只剩斑块
- 核心：更贫瘠开裂，仍是干田土，**绝不是正红 / 正橙色块，也不是另一套生态**

盒上没有 `entry_map.tscn`。本批按灰盒截图工作，预览里的尺寸是按截图比例重建的示意，**以现场 CSG 的实际尺寸和坐标为准**。

---

## 禁止搬动的挂点

| 挂点 | 说明 |
|---|---|
| 三区地面 | 形状、嵌套关系、位置一律不动。只换纯色 CSG 的材质 / albedo。 |
| 搜刮箱 | 位置不动。用本批木箱 GLB 替换棕色 CSG，或只给 CSG 换木质 albedo。体量保持约 0.8–1.2 m，别挡走位。 |
| 撤离垫 + 钉 | 位置不动。换垫子 albedo（或换本批薄片垫 mesh 并缩放到现有垫子大小）。钉可换成木/铁撤离标志，仍要远距能读出「撤离点」。 |

掩体、仓棚、进门小径是**可选装饰挂点**：不进碰撞、不进导航、不挡箱子交互、不挡撤离按 E、不改出生点。

---

## 目录（解压后）

打包：`/workspace/extract_entry_suburb_v1.zip`。请解压到 `种田\\xingyu-art\\hd2d\\`，应对齐：

```
种田\\xingyu-art\\hd2d\\tex\\extract_entry\\
种田\\xingyu-art\\hd2d\\mesh\\extract_entry\\
种田\\xingyu-art\\hd2d\\preview\\extract_entry\\
```

工程目标：`res://assets/art/hd2d/extract_entry/`（或按现有农场惯例挂到 `res://assets/art/hd2d/` 下的 `tex/extract_entry` 与 `mesh/extract_entry`）。不要覆盖农场文件。

---

## 导入口径（给 @程序）

1. 贴图：**Filter = Nearest**，**Mipmaps = Off**。sRGB BaseColor，2 的幂 PNG。不要开线性过滤，也不要开 mip，否则切面硬边会糊。
2. **材质不要乘顶点色**（关掉 vertex color / albedo 混合）。本批新 GLB 不写顶点色。
3. 不强制 Normal；轻 AO / 磨损已画进 albedo。
4. 单位：1 单位 = 1 m。GLB 原点在脚底（箱、钉、篱笆、仓棚、石堆）或地面中心（垫）。篱笆沿本地 **+X** 延伸；小径沿本地 **+Z** 延伸。世界朝向用 `yaw_deg`（与农场 `g.trs` 相同：yaw=0 朝 +X，yaw=−90 朝 +Z）。
5. 不要改三区形状、箱和垫的世界坐标；不要把可选掩体做成 StaticBody / Navigation 障碍。

### 怎么换掉纯色 CSG 地面

三张地面是**可平铺**切面 albedo，不是农场那种按整块地坪展开的唯一 UV。

- `extract_tex_ground_outer_albedo_1024.png` → 外围绿区 CSG
- `extract_tex_ground_mid_albedo_1024.png` → 中环橙区 CSG
- `extract_tex_ground_core_albedo_1024.png` → 核心红区 CSG

建议世界重复周期 **16 m**（切面边长约 0.75 m，和已过审农场地面接近）：

- 若 Godot CSGBox / CSGMesh 的 UV 是按米走的（1 UV = 1 m），设 `uv1_scale = (1/16, 1, 1/16)`（或三轴都 1/16，按你们 CSG 的 UV 轴向微调）。
- 若 UV 是整面 0–1，则 `uv1_scale.x = 边长(m) / 16`，`uv1_scale.z` 同理。
- 三区用**同一套世界 UV 原点**（不要各自从自己的局部 0 重新铺），交界处的纹路方向才会接上；颜色本来就该在交界处换，这是风险梯度，不要再做软混合把三区抹平。
- 顶面换贴即可。若 CSG 侧面露出纯色，侧面也可挂对应地面贴，或把侧面压到草里。不要把中环/核心改成正橙/正红来「保留灰盒说明色」——风险色留给 UI / 小地图，地表面要是同一片废弃田。

### 搜刮箱

优先挂已展 UV 的 `extract_mesh_crate_lod0_a.glb` + `extract_tex_crate_albedo_512.png`，放到现有棕色 CSG **同一世界坐标**，然后隐藏或删掉 CSG。

- 体量：宽 1.00 m × 高 0.70 m × 深 0.72 m，原点在底面中心。需要贴合原 CSG 时只允许轻微统一缩放，保持在 0.8–1.2 m 级，别挡走位、别挡住按 E 的交互范围。
- 若暂时只换贴、不换 mesh：把 `extract_tex_crate_albedo_512.png` 挂到原 CSG 上也能看，但 UV 对不上（这张是箱体图集：盖 / 正面 / 侧面 / 底），正式请用本批 GLB。

### 撤离垫 + 钉

- 垫：`extract_tex_pad_albedo_512.png` 直接换到现有青绿 CSG 垫上（石板 + 踩实泥地，中间有一圈浅痕，远距仍能看出这是一块垫，不是塑胶）.
  - 若现有垫是正方形/菱形平面、UV 0–1 铺满顶面，直接挂即可，不必平铺。
  - 也可用 `extract_mesh_pad_lod0_a.glb`（约 5.0 m 对边、切角薄片，厚 0.07 m，原点在地面中心）替换 CSG，**缩放到现场垫子的实际边长**，位置不挪。
- 钉（可选）：`extract_mesh_pin_lod0_a.glb` + `extract_tex_pin_albedo_256.png`，放到现有红钉位置。约 1.64 m 高，木柱 + 铁帽/铁环 + 褪色红布，远距靠竖向剪影和红布识别，不要再叠一个 UI 地图钉。若红钉是 2D 广告牌，可先留着做备份，对完位置再关。

### 可选掩体（不改动线，不进碰撞）

建议落在**三区边缘或小径路侧**，作目视掩体。不要放进箱子周围约 2 m、不要压到撤离垫、不要挡垫上按 E 的站位。

| 文件 | 体量 / 原点 | 建议落位 |
|---|---|---|
| `extract_mesh_rockpile_lod0_a.glb` + `extract_tex_cover_albedo_512.png` | 散开约 1.3 m，高约 0.45 m，半埋，原点在地面中心 | 中环/外围交界、核心外沿、路侧。可多实例，轻微旋转缩放，不要镜像拼出成对的「假对称」。 |
| `extract_mesh_fence_broken_lod0_a.glb` + 同一张 cover | 长 1.50 m，高约 1.0 m；原点在首柱脚底，沿本地 **+X** 延伸（远柱是斜的，不要再转到另一侧当「对称段」） | 外围/中环边线外侧，断口朝路，不要围死走位，不要拦在箱与垫之间。 |
| `extract_mesh_shed_lod0_a.glb` + 同一张 cover | 约 2.4 × 1.85 × 2.05 m（宽×深×脊高），原点在地面中心，门洞朝本地 +Z | 中环外侧或外围角落一处即可。预览里放在远离箱和垫的一侧（约地图 +X +Z）。门前留走动空位。不进碰撞。 |

cover 图集分区（512）：左上竖向旧木、右上横向旧木、左下旧木瓦、右下乱石。

### 进门小径（装饰，不进导航，不改出生点）

- 贴图：`extract_tex_path_albedo_512.png`（U 为路宽，V 沿路可平铺；两边是干草，中间两道车辙）。
- mesh：`extract_mesh_path_lod0_a.glb`，约 11 m 长、宽约 1.2–1.4 m、抬高约 2 cm。原点在起点，沿本地 **+Z** 延伸，略有弯曲。
- 建议从外围靠近镜头的一侧（灰盒画面下方/进门方向）铺向中环，**绕开撤离垫**，不要切过箱子。只是地贴装饰，不要写入 NavigationRegion，也不要因此改出生点。

---

## 文件清单

### 贴图 `tex/extract_entry/`

| 文件 | 尺寸 | 用途 |
|---|---|---|
| `extract_tex_ground_outer_albedo_1024.png` | 1024 | 外围废弃草田，可平铺 |
| `extract_tex_ground_mid_albedo_1024.png` | 1024 | 中环松碎干土，可平铺 |
| `extract_tex_ground_core_albedo_1024.png` | 1024 | 核心贫瘠开裂干田，可平铺 |
| `extract_tex_crate_albedo_512.png` | 512 | 木质搜刮箱图集（盖/正面/侧面/底） |
| `extract_tex_pad_albedo_512.png` | 512 | 撤离垫（石板+踩实泥，不要青绿塑胶） |
| `extract_tex_pin_albedo_256.png` | 256 | 撤离钉（木/铁/褪色红布） |
| `extract_tex_cover_albedo_512.png` | 512 | 掩体共用（旧木、木瓦、乱石） |
| `extract_tex_path_albedo_512.png` | 512 | 进门泥路，V 向可平铺 |
| `README.md` | — | 本说明 |

### mesh `mesh/extract_entry/`

| 文件 | 用途 |
|---|---|
| `extract_mesh_crate_lod0_a.glb` | 已展 UV 的搜刮箱，替换棕色 CSG |
| `extract_mesh_pad_lod0_a.glb` | 切角石板垫薄片，需缩放到现场垫子大小 |
| `extract_mesh_pin_lod0_a.glb` | 木/铁撤离标志 |
| `extract_mesh_rockpile_lod0_a.glb` | 半埋乱石堆（可选掩体） |
| `extract_mesh_fence_broken_lod0_a.glb` | 破木栏一段（可选掩体） |
| `extract_mesh_shed_lod0_a.glb` | 失修小仓棚（可选掩体） |
| `extract_mesh_path_lod0_a.glb` | 进门泥路薄片（装饰） |

### 预览 `preview/extract_entry/`（仅评审，不进工程）

- `extract_entry_suburb_preview.png` — 官方相机 ortho pitch −50° / yaw 45°。保留菱形三区 + 箱 + 撤离垫的相对位置，三区不再是纯色块，能看出镇外郊区氛围。预览尺寸按截图比例重建，**不是**要程序按这张图改现场坐标。

---

## 已知限制

- 盒上无 `entry_map.tscn`，预览三区边长按截图重建为约 40 / 24 / 12 m，垫约 5 m；现场以 CSG 为准，只换贴、必要时对垫/箱做统一缩放。
- 地面是平铺切面，不是按每块菱形定制的唯一 UV；交界处会有纹素切边，这是平铺方案的代价。
- 仓棚、破栏、石堆、小径都是低模装饰，近看转折仍比手绘概念少。
- 撤离钉是场景道具，不是 UI 地图钉切片；远距可读，但不替代 optional UI 钉。
- CPU 正交预览不是引擎帧，接进 Godot 后以最近邻材质 + 场景光为准。
