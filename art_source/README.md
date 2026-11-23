# 美术可编辑源文件

这里保留项目内已有的最终 Blender 源文件，使用 Git LFS 管理。`.gdignore` 阻止 Godot 将制作源文件重复导入游戏；运行时资源仍使用 `assets/art/` 中的导出文件。

| 文件 | 用途 | 复制来源 |
| --- | --- | --- |
| `cottage/cottage_exterior_v2.blend` | 当前木屋 V2 外壳与室内源文件，贴图已打包 | `output/cottage_rebuild_v2_20261120/小屋_v2_原图重建.blend` |
| `cottage/cottage_modular_library.blend` | 可复用旧版木屋模块库 | `output/cottage_blender_20261120/小屋_模块拼装_可进入.blend` |
| `cottage/cottage_interior.blend` | 基础室内装修源文件 | `output/cottage_interior_20261120/小屋_基础装修_可扩展.blend` |
| `realm_gate/realm_gate.blend` | 封闭底部后的石质秘境入口，贴图已打包 | `output/realm_gate_refine_20261121/秘境入口_底部封口微调.blend` |

对应目录中的 `scripts/` 和说明文件保留相关制作过程。原始 `output/` 文件不删除，但重复导出、交付 ZIP、截图、日志和阶段备份不上传。其他仅存在于桌面素材目录的源文件不属于本次工程快照。

修改模型后，请从 Blender 导出更新到 `assets/art/` 的对应模型，并将源文件与游戏导出文件一起提交。
