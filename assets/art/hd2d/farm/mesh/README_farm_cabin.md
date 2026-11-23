# 农场木屋

当前农场使用 `farm_mesh_cabin_tripo.glb`，来源是桌面
`秘境素材/建筑素材/农场木屋/tripo_convert_190a83b1-ba74-4839-9122-683fe7a7693b.fbx`。
桌面 FBX 和四张原始贴图均保留。

- 按 4.8 倍缩放导入，最终宽约 4.80m、高约 4.25m、深约 4.63m。
- 门面已从源模型的 +X 转到 Godot +Z，最低台阶位于 y=0。
- 完整连接颜色、法线、金属度和粗糙度贴图。
- `farm_cabin_collision.res` 是根据同一 GLB 生成的静态三角网格碰撞，替代旧木屋箱体。
- 场景保留 `Cabin/Mesh/glb`、门和床挂点以及 `farm_col_cabin`。
- 门挂点已校准到新门前；屋外 F 交互仍走原有回屋睡觉逻辑。
- 门边小灯通过 `Cabin/DoorLantern` 的暖色光照与局部玻璃发光接入昼夜变化，默认范围 3.2 米。
- `farm_cabin_lantern_glass.res` 只包含原灯罩的 8 个玻璃三角形；几何/UV 来源记录在同名 JSON，使用 `tools/build_cabin_lantern_glass.gd` 可重新生成。

重新生成时，先用 Blender 执行 `tools/import_farm_cabin.py -- <FBX绝对路径>`；
等待 Godot 导入完成后，以 headless 运行 `res://tools/build_farm_cabin_collision.gd`。
最后运行 `res://tools/verify_farm_cabin.gd`，添加 `-- --capture` 可保存实际游戏截图。
