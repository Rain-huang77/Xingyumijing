# Godot AI（MCP）接入说明

> 状态：**已打通并实测可用**（2026-10-26）。
> DSH 里的我可以通过 MCP 直接驱动活着的 Godot 编辑器，也能经编辑器读写项目里的任意文本文件。
> 实测：`editor_state` 返回「星屿秘境 / Godot 4.7.2 / 当前场景 farm.tscn」；
> `scene_get_hierarchy` 读到 105 个节点；`filesystem_manage(read_text)` 直接读出 `docs/Godot入门手册.md`。

## 组件与位置

| 组件 | 位置 | 说明 |
|---|---|---|
| 编辑器插件 | `addons/godot_ai/`（4.3.1） | 已在 `project.godot` 的 `[editor_plugins]` 启用；另注册了 `_mcp_game_helper` autoload |
| uv（插件用） | `%LOCALAPPDATA%\Programs\uv\` | 插件按标准目录查找 uvx，用它自行拉起后端 |
| uv（DSH 用） | `C:\godot-ai-mcp\`（uvx.exe + cache + runtime + attach.log） | 刻意放在**纯 ASCII 路径**，避免中文路径在编码/转义上出问题 |
| DSH 配置 | `~\.dsh\profiles\desktop\cordis.patch.yml` | 注册 MCP server `godot-ai`（entry `mcp-godot-ai`，stdio，`uvx --from godot-ai==4.3.1 godot-ai attach --port 8000 --ws-port 9500`） |

架构：`DSH mcp-client → godot-ai attach（stdio）→ 后端 HTTP 8000 → 编辑器 WebSocket 9500`。

> 注意：DSH 桌面版启动时**不读取**用户级 `~\.dsh\cordis.patch.yml`，而是读 `profiles\desktop\cordis.patch.yml` 这个 profile 补丁层。改完这个文件后 DSH 会热加载，不用重启。

## 能做什么（47 个 MCP 工具）

- **读/写文件**：`filesystem_manage` 的 `read_text` / `write_text` / `search` / `move` / `remove`（任意 `res://` 文本文件，不再只限 `.gd`）；
- **场景**：`scene_get_hierarchy`、`scene_open`、`scene_save`、`scene_manage`（新建/另存）；
- **节点**：`node_create`、`node_manage`（删/复制/改名/换父级/分组）、`node_get_properties`、`node_set_property`、`node_find`；
- **脚本**：`script_manage(read/find_symbols)`、`script_create`（保存前做 parse 校验）、`script_patch`（锚点替换）、`script_attach`；
- **工程/运行**：`project_run`、`project_manage(stop / settings_get / set_main_scene)`、`autoload_manage`；
- **运行时**：`game_manage`（运行中场景树/节点、按键鼠标手柄输入、逐帧）、`logs_read`（编辑器/游戏/插件日志）、`editor_screenshot`、`test_run`；
- 其余：材质/Shader、UI、TileMap/GridMap、动画、粒子、相机、主题、信号、输入映射、资源/导航、API 文档查询等。

## 使用

1. **保持 Godot 编辑器开着**（星屿秘境）。编辑器关掉后，场景/节点类工具会失败。
2. 在 DSH 里直接说需求，例如：
   - 「读一下 docs/星屿秘境_策划案_v3.1.md，总结数值体系」；
   - 「在 Farm 下加一个 Node3D 叫 Canopy，把 Cabin 的 RoofS 换材质」；
   - 「跑一下游戏，截个图看看」。
3. 读/改普通文件本来就不依赖插件，我会直接用文件工具；涉及场景、运行、截图时才走 MCP。

## 验证 / 排障

- 端口：`Test-NetConnection 127.0.0.1 -Port 8000`、`-Port 9500` 应为 True。
- 进程：应有 `godot-ai`、`python`、`pythonw`、`uvx` 若干。
- 连接日志：`C:\godot-ai-mcp\attach.log`（attach 桥的 stderr，失败原因写在这里）。
- **disconnected**：编辑器/后端没起 → 先开编辑器，等 8000/9500 监听；DSH 会按 reconnect 策略重试，必要时重启 DSH。
- **端口被占**：同时开多个 Godot 实例会抢 8000/9500，只保留一个。
- **不要用 PowerShell 的 here-string/Out-File 去写这个 YAML**：中文路径会被写成乱码（之前就踩了这个坑）。配置请用 UTF-8 工具写，或直接在 Godot AI 面板里 Configure。

## 关于 Golem-AI（已卸载）

- `addons/ai_assistant_plugin/`、`project.godot` 里的启用项、用户数据（聊天记录/加密 Key/索引）、
  `docs/Golem-AI_使用说明.md`、根目录 `.aiignore` 均已删除；项目里的 `.tools/` 也已清理。

## 卸载

1. 项目设置 → 插件，取消勾选 Godot AI；
2. 删除 `addons/godot_ai/`；
3. 从 `project.godot` 删除 `_mcp_game_helper` autoload 与 `[editor_plugins]` 里的 godot_ai 项；
4. 删除 `~\.dsh\profiles\desktop\cordis.patch.yml` 里的 `mcp-godot-ai` insert 行（保留其它用户配置）；
5. 可选：删除 `C:\godot-ai-mcp`、`%LOCALAPPDATA%\Programs\uv`。

---

> ⚠️ **2026-11-07 状态：插件已停用**
>
> 原因：插件的 `_mcp_game_helper` autoload 在编辑器调试器（F5）下握手后会卡死游戏主循环的输入处理——画面正常渲染但按钮点击无效，导致"开始游戏"无法开局。且插件每次启用会自动把该 autoload 写回 project.godot（`_ensure_game_helper_autoload()`），仅删 autoload 行无效，必须停用插件本身（`项目设置 → 插件` 取消勾选）。
>
> 无调试器的独立运行不受影响（这就是问题长期"我这边测是好的、用户那边是坏的"的原因）。
>
> 恢复方法：先将插件更新到 v4.4.1 以上（当前安装 v4.3.1），配置好 MCP 客户端后再启用插件；若 F5 输入冻结复现，再次停用。
