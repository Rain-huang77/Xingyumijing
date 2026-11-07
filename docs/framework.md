# 《星屿秘境》程序框架（2026-11-05 · 干净重建）

## 定案
- **HD-2D**：3D 底盘 + billboard（`phase1_hd` 过渡）；正式 GLB → `assets/art/hd2d/`（建模另档）。
- **尺寸终表 v1**（`docs/hd2d/farm_opening_size_table.md` 同步自桌面）：
  - 1 格 = **1 m**；18 格 **6×3**；田区 `x∈[0,6]` `z∈[0,3]`，格心 `(0.5+col, 0, 0.5+row)`
  - 正交相机 **pitch −50° / yaw 45° / size 12**（农场相机已改 **fixed 全景固定机位 size 26**，follow 保留为可切换项，2026-11-07）
  - 角色 billboard 高 **1.6 m**，胶囊 r=0.3
  - 交互：对格 ≤1.25 m；取水/门 ≤1.5 m
- 庭胥：告诉团队前的测试内容已删除，工程从本框架起算。
- **移动输入（2026-11-07）**：相机相对（屏幕方向投影到 XZ 平面）——斜俯视下 WASD 按屏幕直觉直线移动。

## 场景流
```
boot → 开始 → farm（FarmOpening）
         ├─ farm_socket_gate_town / T → town
         ├─ U → suburb
         └─ I → dungeon
占位区 R → farm
```

## 农场挂点
| 节点 | 用途 |
|---|---|
| `farm_socket_cabin_bed` | 睡觉存档 |
| `farm_socket_cabin_door` | 进出 |
| `farm_socket_pond_water` | 取水 |
| `farm_socket_gate_town` | 进镇 |
| `farm_socket_plot_00`…`_17` | 18 格（运行时生成） |
| `farm_nav_region` | 导航占位 |
| `farm_socket_player_hand` | 工具挂点（角色） |

## Autoload
GameClock · PlayerData · GameState · SaveSystem · SceneRouter · EventBus · _mcp_game_helper

## 一帧农活
选格 → 锄(tilled) → 浇(wet，需先取水) → 种(sprout)；体力各 1 点打桩。

## 已知占位
城镇 NPC/店、郊区三点、秘境局内、作物过夜、Navigation 烘焙。（真存档已于 2026-11-07 实现：SaveSystem JSON 落盘 + save_providers 场景协议，睡觉/昏迷均存档。）

## P0 GLB（已接入）
- 路径：`assets/art/hd2d/farm/`（mesh/*.glb + tex/）
- 开局农场 `scenes/farm/farm.tscn` 运行时实例化：ground / road / cabin / pond / gate / trees / stump / plot 五态 + bare 叠 debris
- 挂点仍按尺寸终表；木屋进深/水塘略大先接；`phase1_hd` 角色 billboard 保留
