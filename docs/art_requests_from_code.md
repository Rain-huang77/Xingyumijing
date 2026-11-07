# 程序 → 美术需求清单（2026-11-05）

工程已干净重建，正式吃 `assets/art/phase1_hd`。下列按下一阶段会上屏的优先级。

## 尺寸终表（已锁 v1）
详见 `docs/hd2d/farm_opening_size_table.md`：1格=1m、6×3、正交−50°/yaw45°/size12、角色高1.6m。低模按此开。

## 统一规范
- 透明 PNG；硬边；Filter=Nearest；Mipmaps Off
- 逻辑 16 整数倍；HD 画布 **64px 级**（与 phase1_hd 一致）
- 命名：`区域_类型_名称_状态_变体`
- 动画：先视频 → 截关键帧 → SpriteFrames
- 落点：`assets/art/phase1_hd/`（或 phase2）；勿回旧 sprites 目录

## P0
1. **玩家四向走**（每向≥4 帧，约 48×64）— 现仅 idle/hoe
2. **农活帧**：浇/播/镰/斧/镐（锄已有）
3. **叶菜成熟帧**（幼苗层已有）
4. **城镇六店门面**占位图（96~128 宽）
5. **12NPC 地图体 idle**（现仅韩铸铁）
6. **UI**：体力槽/金币/工具栏框（工具图标可用现成 tools/）
7. **秘境门/星门** 2~4 帧特效

## P1
- 郊区：河岸、林地入口、矿洞口
- 城镇地砖 tile 64
- 可选法线贴图（无则保持无 normal 的 StandardMaterial）

## 已有可先用（phase1_hd）
tools 五件、tiles 耕/湿/苗、trees 砍树帧、player farmwork idle/hoe、cabin/pond/weed/rubble、韩铸铁 idle

## 建模预研（另档 · 不阻塞）
本阶段程序用 Box/地面 + billboard。请另开低模白盒预研（不必本周交 .glb）：
- A：浮空岛地形、六店 exterior 白盒
- B：矿洞口/桥/篱笆、秘境门框架
- C：角色碰撞胶囊（外观仍 2D）

**结论**：2D HD 精灵为主交付；3D 只定尺度与白盒，雕刻另排期。
