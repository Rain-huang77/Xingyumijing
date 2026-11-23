# 农场程序化草丛

`farm.tscn` 中的 `Grass` 节点生成三种草丛：约 10 厘米的外展短草、约 30 厘米的饱满中草、约半米的细长高草。三种草使用不同叶形和根群，并各自随机旋转、缩放。短草最多，中草穿插，高草少量集中在茂密区。

落点使用连续噪声形成有留白的草丛片区，随机偏移避免排成行；装饰草不沿耕作网格分布。颜色按片区缓慢变化。

- 避开沙滩、岩石、悬崖、房屋、栅栏和树干，门前保留通道。
- 草叶轻微随风摆动，角色经过时向外弯曲；草丛不添加碰撞体。
- `GroundGrid.cell_tilled` 会清掉对应 1×1 米格子的草。加载已耕作状态后重新生成，也会保留空格。
- 编辑器可预览。选中 `Grass` 调整 `density`、`height_scale`、`wind_strength` 后，勾一下 `regenerate` 刷新；`preview_in_editor` 控制编辑器预览。
- 三种草的形状在 `farm_grass_shapes.gd` 中生成，`farm_grass.gd` 负责分块和耕作联动，颜色和风在 `farm_grass.gdshader` 中调整；不依赖额外模型或贴图。

岛屿地形或贴图改变后，使用带 NumPy、Pillow 的 Python 运行 `tools/bake_farm_grass.py` 重新生成 `farm_grass_roots.json`。修改房屋、树木或栅栏的位置后刷新草丛即可，它们的排除范围在生成时重新读取。

验证：`tools/verify_farm_grass.gd` 检查三种高度、草根贴地、场景障碍物、同格混合草丛的耕作清除和恢复。添加 `-- --capture` 可输出游戏两种视角与近景截图至 `.godot/qa/farm_grass_varied/`。
