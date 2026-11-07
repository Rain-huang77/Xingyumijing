# 动画来源（庭胥定流程）

1. GenerateVideo 短视频 → 2. ffmpeg 抽帧 → 3. 抠底/16倍数 PNG → SpriteFrames

## 砍树 tree_chop
- 视频: `video_src/tree_chop_anim.mp4`（6s）
- 关键帧选用: frame_01→01完整 / frame_04→02受损冲击 / frame_07→03倾倒 / frame_12→04树桩
- 尺寸: 64×96 RGBA；sheet `farm_prop_tree_chop_sheet.png`

## 农活 player_farmwork
- 视频: `video_src/player_farmwork_hoe.mp4`（4s）
- 关键帧: frame_01→idle_01 / frame_05→hoe_01 / frame_08→hoe_02（定稿动作帧）
- 尺寸: 48×64；sheet 含 idle+hoe_01+hoe_02

Godot: AnimatedSprite2D + SpriteFrames，按序播帧，Nearest，禁骨骼主方案。
