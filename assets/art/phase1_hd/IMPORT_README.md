# 星屿秘境 · Phase1 Godot 可导入套 · **HD（美术定稿候选）**

> 与 `../godot_import/`（管线验证 / 极简占位）**并列**，本目录不覆盖旧包。  
> 策划抽检：旧包技术过关、观感不过 → 本套按过审切片像素语言重做。

## 与旧 `godot_import` 的区别
| | 旧 godot_import | **本套 godot_import_hd** |
|--|--|--|
| 用途 | 管线验证（透明/Nearest/命名） | **美术定稿候选** |
| 密度 | 极简色块 | 分层色块、结构线、可读剪影 |
| 工具 | 易糊成锤子 | 锄/壶/斧/镐/镰剪影可辨 |
| 画布 | 多 16×16 | **16 整数倍放大画布**（见下表）以保住过审细节 |


## 动画流程（庭胥定案 · 本套已落实）
1. **GenerateVideo** 出短视频（见 `video_src/*.mp4`）
2. ffmpeg 抽帧 → 选关键帧/重要帧
3. 抠底成 **帧序列透明 PNG** → Godot **SpriteFrames**
4. **不要**对同一动作逐帧单独 GenerateImage（角色一致性差）

砍树关键帧：完整→受损冲击→倾倒→树桩（`anims/tree_chop/`）。  
农活：idle→hoe_01→hoe_02（`anims/player_farmwork/`）。详见 `anims/ANIM_FROM_VIDEO.md`。

## 目录
```
godot_import_hd/
  tools/ tiles/ trees/ chars/ props/
  anims/tree_chop/  anims/player_farmwork/
  preview/          # 过审 JPG 对照
  gen_src/          # 生成母图（非导入）
  IMPORT_README.md
```

## 像素尺寸 & 逻辑格（本套）
| 资源 | 像素 | 建议逻辑 |
|------|------|----------|
| 五工具 / tools_atlas 单格 | **64×64** | 道具栏一格；可缩放到 UI |
| tools_atlas 整图 | 320×64 | 5×64 |
| 地块 tilled/wet/seedling(+layer) | **64×64** | 建议 TileMap cell=64，或 1 农场格=64px |
| 角色地图体（玩家/韩铸铁） | **48×64** | 约 0.75×1 cell@64 |
| 砍树帧 | **64×96** | SpriteFrames 逐帧 |
| 砍树 sheet | 256×96 | 4×64 |
| 木屋 | **96×96** | 非占位名：`farm_prop_cabin_01` |
| 水塘 | **80×80** | `farm_prop_pond_01` |
| 杂草/碎石 | **48×48** | |

逻辑世界仍以 **16 为基准倍数**；HD 为装下过审细节抬高了单 sprite 画布。

## Godot 导入（必做）
1. 拷入如 `res://art/phase1_hd/`
2. PNG Import：**Filter = Nearest**，**Mipmaps = Off**
3. 项目：`default_texture_filter = Nearest`
4. 动画：**SpriteFrames 逐帧**（勿骨骼/补间作主方案）
   - `tree_chop` ← `anims/tree_chop/…_01`…`04`
   - `player_farmwork` ← idle / hoe

## 地块
- `wet` 为已浇；`seedling` 为湿土+苗合成；`seedling_layer` 为仅苗层，**默认叠在 wet 上**。

## 命名
`区域_类型_名称_状态_变体`（已落实）。

## 来源
母图对齐 `rev1/`、`batch2/` 过审硬边语言；Pillow 抠热粉底 → BOX 降采样 → 16 倍数 RGBA。`preview/*_approved.jpg` 为过审对照，勿当终纹理。

## 交付状态（续做完成）
- 状态：**待策划抽检（美术定稿候选）**
- 本轮补：`farm_tile_soil_seedling_layer_01` 改为**仅苗透明层**（无土块），`seedling_01` = wet + layer 合成。
- 动画已按「GenerateVideo → 抽关键帧 → SpriteFrames」交付（见 `anims/ANIM_FROM_VIDEO.md`、`video_src/*.mp4`）。
- 导入目录以 PNG 为准；`preview/`、`gen_src/`、`video_src/` 为对照/源，非 TileMap 终纹理。

## 本机工程落点（续做）
- 共享归档：`Desktop\grokbot工作目录\xingyu-art\phase1\godot_import_hd\`
- Godot 4.7 工程同步副本：`E:\godot\星屿秘境\assets\art\phase1_hd\`（新建目录，未覆盖 `assets\sprites` 占位图）
- 导入后请统一 Filter=Nearest、Mipmaps=Off
