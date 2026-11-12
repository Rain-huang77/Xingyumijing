# 星屿秘境 · 搜打撤占位剪影怪 v1（今日 Demo）

> 日期：2026-11-10（Asia/Shanghai）  
> 用途：入门图最小威胁灰盒（接触伤害，可避 / 可打死 / 可被打死）  
> 状态：第一版可挂，给 @程序 导入；未做四向，左右用镜像。

角色是 3D 场景上的 **像素 billboard**，不是 3D 怪。本套与已过审玩家 `phase1_hd/player`（画布 48×64、硬边透明 PNG、脚底贴地）同尺度、同导入口径。

---

## 两只分别给哪

| 代号 | 挂载建议 | 造型 | 画布 | 可视高（idle） | 对应身高（玩家 62px ≈ 1.6m） |
|------|----------|------|------|----------------|------------------------------|
| **threat_a** | **中环** | 偏小匍匐游猎（暗色狐狼剪影，月白细描边，金瞳） | **64×64** | 约 40–42 px | 约 1.0–1.1 m（蹲猎体态，不是幼体） |
| **threat_b** | **核心** | 略大压迫（阔肩俯身守灵，尘玫细描边，烬瞳，粗弯角） | **64×80** | 约 73–75 px | 约 1.85–1.9 m（略高过玩家，体量更大） |

不要把 B 再缩放成和玩家一样高：两只都用 **与玩家相同的 `pixel_size` / 同一套 billboard 缩放**。A 画布顶部是透明的，会自然显得矮；B 画布更高，会自然显得高。

---

## 文件清单

```
xingyu-art/hd2d/extract_threat/
  README.md
  gen_extract_threat.py          # 生成脚本（美术迭代用，不必进工程）
  frames/                        # 逐帧 PNG，优先用这个做 SpriteFrames
    extract_char_threat_a_idle_01.png … _04.png
    extract_char_threat_a_walk_01.png … _04.png
    extract_char_threat_a_death_01.png … _03.png
    extract_char_threat_b_idle_01.png … _04.png
    extract_char_threat_b_walk_01.png … _04.png
    extract_char_threat_b_death_01.png … _03.png
  sheets/                        # 可选，整表导入
    extract_char_threat_a_sheet.png      # 256×192，4 列×3 行，单帧 64×64
    extract_char_threat_b_sheet.png      # 256×240，4 列×3 行，单帧 64×80
    extract_char_threat_a_{idle,walk,death}_sheet.png
    extract_char_threat_b_{idle,walk,death}_sheet.png
  preview/
    preview_scale_vs_player.png   # 与玩家脚底对齐的尺度对照（4×Nearest）
    preview_states_contact.png    # 全状态接触表（3×Nearest）
    preview_a_idle.gif / preview_a_walk.gif / preview_a_death.gif
    preview_b_idle.gif / preview_b_walk.gif / preview_b_death.gif
```

工程建议路径：`res://assets/art/hd2d/extract_threat/`  
（与现有 `assets/art/hd2d/extract_ui/` 并列。本包不要改屋塘 / 田格 / UI，也不要改 Godot 工程，由 @程序 挂。）

---

## 帧规格

| 项 | threat_a | threat_b |
|----|----------|----------|
| 画布 | 64×64（16 的整数倍） | 64×80（16 的整数倍） |
| 格式 | 透明底 RGBA PNG，alpha 仅 0 / 255，硬边 | 同左 |
| 朝向 | 右侧 ¾（斜俯相机可读） | 同左 |
| 左朝向 | **水平镜像**（`flip_h` / `scale.x = -1`）即可，本包未再出左帧 | 同左 |
| 四向 | **未做**（今日 Demo 先左右） | 同左 |
| 脚底 sole_y | **63**（画布最底行），全帧 jitter = 0 | **79**，全帧 jitter = 0 |
| 锚点 | 画布 **底边中点** 贴地，与玩家同一套锚法。按画布底对齐，不要按可视包围盒再挪 | 同左 |
| 水平中心 | 约 x = 32 | 约 x = 32 |

建议 fps：

| 状态 | 帧 | 建议 fps | 循环 |
|------|----|----------|------|
| `idle` | 4（01–04） | **8** | 循环 |
| `walk` | 4（01–04） | **10**（8–12 都可） | 循环 |
| `death` | 3（01–03） | **8** | **不循环**，停在 03 |

---

## hurt / death 怎么切

本包把受击和死亡做在同一组 `death` 帧里，省一套受击：

- **受击（hurt）**：只播 `death_01`（后仰 / 抬臂定格一拍），然后回到 `idle` 或 `walk`。不要走到 02/03。
- **死亡（death）**：按序播 `death_01` → `death_02` → `death_03`，**停在 03**（倒地，角 / 耳仍可辨）。
- 死亡走既有结算即可；本包无技能特效、无攻击帧。玩家用现有攻击或工具挥击打掉。接触伤害由程序挂，美术不提供特效切片。

`death_01` 也可单独拷一份命名为 `extract_char_threat_*_hurt_01.png`，不是必须。

---

## 合图网格（若用 sheet）

两张总表都是 **4 列 × 3 行**，最后一行第 4 格为空。

```
行 0 = idle_01  idle_02  idle_03  idle_04
行 1 = walk_01  walk_02  walk_03  walk_04
行 2 = death_01 death_02 death_03 (空)
```

- A：单帧 64×64，整图 256×192  
- B：单帧 64×80，整图 256×240  

Godot 用 `SpriteFrames` 逐帧更省事，建议直接拖 `frames/`。

---

## 导入 / 挂载口径（给程序，请按此执行）

1. 拷入 `res://assets/art/hd2d/extract_threat/`（或工程内同等 hd2d 目录）。
2. 所有 PNG：**Filter = Nearest**，**Mipmaps = Off**，`detect_3d/compress_to = 0`（与 extract_ui / 玩家 billboard 相同）。项目默认 `default_texture_filter = Nearest` 若已开则更稳。
3. 节点：与玩家一样的 **Sprite3D / Billboard**，**始终面向相机**（`billboard = Y` 或项目现用的角色 billboard 模式）。不要当 3D mesh 用。
4. 缩放：与玩家 **同一 `pixel_size`**。原点放在地面，纹理底边中点对齐脚底。
5. 动画：`SpriteFrames`  
   - `idle` 循环 8 fps  
   - `walk` 循环 10 fps  
   - `death` 8 fps 不循环，末帧 hold  
   - hurt 复用 `death` 第 1 帧（见上）
6. 左右：资源朝右，向左时 `flip_h`。
7. 中环挂 A、核心挂 B。接触伤害、可避、打死 / 被打死走既有逻辑；被打死走既有死亡结算。
8. 不要用线性过滤、不要开 mip，否则硬边和细描边会糊。

---

## 气质（验收时看）

暗色剪影，不是纯黑糊团，也不是写实怪或炫彩。薄边缘光（A 月白钢色，B 尘玫）+ 单点瞳色，在灰盒暗地面上能把轮廓读出来。锐、简洁，清新农场项目里的「秘境威胁」。

对照预览：`preview/preview_scale_vs_player.png`。

---

## 未做（不挡今晚 Demo）

- 四向（上 / 下 / 斜）未出，只有右朝向 + 镜像左
- 无攻击 / 技能特效帧
- 无独立 hurt 文件夹（复用 death_01）
- 屋塘 / 田格 / UI 本包未改
- 未写入 Godot 工程（由 @程序 挂）
