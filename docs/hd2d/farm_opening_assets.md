# 开局农场 · HD-2D P0 资产清单

> 工程：`E:/godot/星屿秘境` · 资源根：`assets/art/hd2d/`  
> 精灵过渡：`assets/art/phase1_hd/`（billboard / 工具挂点）  
> 尺寸表：策划稍后丢桌面；下列尺度为 **占位**（建议 1 逻辑格 = 1.0 m），表到后统一校准。  
> 日期：2026-11-05（Asia/Shanghai）

> **工程重置**：工程内原测试内容将删除重做，不沿用。本表资产均为新建；`phase1_hd` 仅 billboard 过渡参考，勿依赖用户测试资源。尺寸表以策划稍后桌面终表为准。


## 最小可玩骨架（必须先满足）

| # | 需求 | 美术交付要点 | 程序接口 |
|---|---|---|---|
| 1 | 可走农场地块 + 通往镇口一条路 | 地面材质 + 路 mesh/贴花；边界可读 | NavigationRegion；镇口触发区 |
| 2 | 18 格可耕网格（荒/清/耕/湿/苗） | 可实例化田块 5 态；苗建议默认叠「已浇」底 | 格索引 0..17；状态枚举；锄浇种一帧流程 |
| 3 | 小木屋可交互 + 水塘取水 | 木屋碰撞+门/床挂点；水塘岸碰撞+取水挂点 | `socket_bed` 存档；`socket_water` 取水 |
| 4 | 固定斜俯 HD-2D 相机；角色 billboard | 场景按正交斜俯构图；不交角色高模 | Camera3D 参数锁定；角色用 phase1_hd |
| 5 | 锄→浇→种一帧可完成 | 反馈挂点/短特效位即可 | 体力接口打桩 |

## P0 资产表

| 资产 | 命名示例 | LOD | 三角面粗估 | 贴图尺寸 | 备注 |
|---|---|---|---|---|---|
| 小木屋（外观） | `farm_mesh_cabin_lod0_a` | lod0 | 800～1500 tris | Albedo 1024（可选 Normal 1024） | 门/窗/烟囱可读；`farm_socket_cabin_door` / `farm_socket_cabin_bed`；室内可先简盒或同模切视 |
| 可耕田块（实例×18） | `farm_mesh_plot_lod0_{bare,cleared,tilled,wet,sprout}` | lod0 | 20～80 tris/格 | 256～512 atlas 或每态 256 | **可实例化**；状态切换换 mesh 或换材质/贴花；苗态叠 wet |
| 地面（可走农场） | `farm_mesh_ground_lod0_a` | lod0 | 200～600 | Albedo 1024 | 含路缘/草皮分区；与 18 格对齐 |
| 通往镇口路 | `farm_mesh_road_to_town_lod0_a` | lod0 | 100～300 | 512 | 必须导航连通；尽头 `farm_socket_gate_town` |
| 水塘 | `farm_mesh_pond_lod0_a` | lod0 | 300～700 | 512～1024 | 水面可用平面+shader；`farm_socket_pond_water` |
| 树 ×6～8 | `farm_mesh_tree_lod0_{a,b,c}` + `lod1_*` | lod0/1 | lod0 400～900；lod1 150～300 | 512 | 砍伐阶段可先 billboard/隐藏换桩；桩 `farm_mesh_stump_lod0_a` |
| 杂草覆盖 | `farm_mesh_debris_weed_lod0_{a,b,c}` | lod0 | 30～80 | 256 | 叠在荒格；清除后隐藏 |
| 碎石覆盖 | `farm_mesh_debris_stone_lod0_{a,b}` | lod0 | 40～100 | 256 | 镐清除 |
| 枯枝覆盖 | `farm_mesh_debris_branch_lod0_{a,b}` | lod0 | 40～100 | 256 | 斧/镰清除 |
| 基础工具 | 暂用 `phase1_hd` 精灵 | — | — | 既有 PNG | 挂 `farm_socket_player_hand`；3D 工具后置 |
| 地面材质（草/土/路） | `farm_mat_ground_*` / `farm_tex_ground_*` | — | — | 512～1024 | 与格状态色板统一 |

### 状态机（田块）

| 状态 | 英文后缀 | 视觉 |
|---|---|---|
| 荒 | `bare` | 干裂/脏土，可叠杂草碎石枯枝 |
| 清 | `cleared` | 干净空土 |
| 耕 | `tilled` | 沟垄 |
| 湿 | `wet` | 湿土加深 |
| 苗 | `sprout` | 小苗；**默认叠在已浇（wet）底上** |

## 接口挂点一览（给 @程序）

| 节点名 | 类型建议 | 用途 |
|---|---|---|
| `farm_socket_cabin_bed` | Marker3D | 睡觉 / 存档占位 |
| `farm_socket_cabin_door` | Marker3D | 进出交互 |
| `farm_socket_pond_water` | Marker3D | 取水占位 |
| `farm_socket_gate_town` | Marker3D / Area3D | 通往镇上 |
| `farm_socket_plot_00` … `_17` | Marker3D | 18 格格心（或由网格自动生成） |
| `farm_col_*` | StaticBody3D | 建筑/树/水岸碰撞 |
| `farm_nav_region` | NavigationRegion3D | 可走农场 + 镇口路 |
| `farm_socket_player_hand` | Marker3D | 工具 billboard 挂点（角色侧） |

### 玩法一帧流程（美术不挡）

```
选格 → 锄(tilled) → 浇(wet) → 种(sprout)   // 可在同一操作循环内完成；体力由程序打桩
```

## 目录建议

```
E:/godot/星屿秘境/assets/art/
  phase1_hd/          # 精灵过渡（已有）
  hd2d/
    farm/
      mesh/           # *.glb
      tex/            # 2 的幂贴图
      mat/            # 可选 .tres 说明
    preview/          # 仅评审概念图，可不进版控正式包
```

桌面同步：`grokbot工作目录\xingyu-art\hd2d\`（本 md + preview）。

## 非本批（明确后置）

- 角色高模 / 骨骼农活动画（先 billboard）
- 木屋精装室内全套
- 树砍伐物理断裂（先状态替换）
- 城镇 HD-2D 建筑（Phase2）

## 修订记录

| 日期 | 说明 |
|---|---|
| 2026-11-05 | 首版；写入策划最小骨架 5 条；尺寸表待策划桌面终表 |
| 2026-11-05 | 补充：不沿用工程测试件；新建资产为准 |
