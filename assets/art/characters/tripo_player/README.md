# 新玩家角色

来源：桌面 `秘境素材/角色素材/tripo_convert_1d87dfb7-2180-452d-8ef4-44ee0042e33c`。
使用动画 FBX 内已绑定的同一个模型；原始桌面文件未修改。

- `character_world.gltf` / `.bin`：完整角色，65 根骨骼，站立高度约 1.6 米，面向 Godot -Z。
- `character_fp_arms.gltf` / `.bin`：从新模型按蒙皮权重提取的衣袖、手臂和手，沿用玩家场景里手动调整的第一人称位置。
- `textures/`：两套模型共用的颜色、法线、金属度/粗糙度贴图。

| 游戏动画 | 源文件 | 播放方式 |
| --- | --- | --- |
| Idle | Happy Idle.fbx | 循环 |
| Walk | Standard Walk (1).fbx | 循环，WASD 移动 |
| Run | Running.fbx | 循环，Ctrl + 移动 |
| Jump | Jumping.fbx | 单次，空格跳跃 |

Shift 继续切换视角。跳跃由 CharacterBody3D 控制碰撞和轨迹，模型移除了源动作额外腾空的位移；起跳直接进入离地姿态，碰到地面后播放落地段。第一人称跳跃保留放松的手臂姿态，避免全身动作中的举手挡住镜头。

完整身体使用渲染层掩码 4，第一人称手臂使用 2；第一人称相机掩码 3，上帝视角相机掩码 5。第一人称保留完整身体投影，手臂不单独投影。相机节点、碰撞体、农活接口和手部工具挂点继续由 `scenes/player/player.tscn` 管理。

重新生成（Blender 5.2）：

```powershell
& 'E:/blender-5.2.2-windows-x64/blender.exe' --background --factory-startup --python 'tools/import_tripo_character.py' -- '<源文件夹绝对路径>'
```

导入后运行 `tools/verify_player_character.gd`；添加 `-- --capture` 可保存游戏实际渲染截图到 `.godot/qa/player_character/`。

导入后处理脚本 `tools/import_character_preview.gd` 将 Idle 第一帧保存为编辑器默认骨骼姿态，避免未运行游戏时模型横躺。它不修改骨骼 rest、蒙皮绑定或动画；第一人称专用手臂在玩家场景中默认隐藏，进入第一人称时再由控制脚本显示。
