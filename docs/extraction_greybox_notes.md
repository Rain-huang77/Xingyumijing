# 搜打撤灰盒 v3.2 · 操作说明（2026-11-06）

入门图一局最小闭环：农场 HD-2D P0 **未回退、未大改**。本灰盒只新增 `RaidSession`、入门图、鉴定 UI，并让原有秘境入口（农场 `I`）真正进图。

## 怎么验（F5）

1. 用工程主场景启动（boot）。点开始进农场。
2. 农场按 **I** 到秘境入口（出征面板显示当前装备价值 / 本图门槛 150）。
3. 入口按 **E** 进入门图（扣体力 −10；不足会提示并留下）。**R** 回农场。
4. 入门图：
   - **WASD** 走动。地面三色分区：绿=外围、橙=中环、红=核心。
   - 默认局内倒计时 **15:00**（顶栏正式倒计时条，按剩余比例裁宽）。
   - 走到棕色箱子旁按 **E**：打开 5×5 搜刮箱。物品先铺遮罩；点击未鉴定格开始鉴定。
   - 鉴定：正式放大镜 8 帧、**11 fps** 循环。圈数占位：**白1 / 绿2 / 蓝3 / 紫4 / 金5 / 红6**。完成后显现短名 + 品质色条 + 六档品质框，并闪色 / 打印「鉴定音效占位」。
   - **Q** 放入背包，**F** 放入保险箱（4 格 = 2×2 开态面板），点击背包格也可移入保险箱。**Esc** 关箱（鉴定中不可关）。
   - 走到绿色垫 + 红色撤离钉（常开）按 **E**：成功撤离，背包+装备+保险箱全保留，出结算屏。
5. 结算按 **R / Enter** 回农场。
6. 调试（不必真等 15 分钟）：
   - **F8** 剩余改为 10 秒（随后超时 = 仅保险箱，不跨日）
   - **F9** 立即死亡结算（仅保险箱，现世跨至次日 06:00）
   - **F10** 立即超时结算（仅保险箱，不跨日）

直接跑 `res://scenes/extraction/entry_map.tscn` 也会自动 `begin_run()`（有体力则 −10，否则 `force_begin`）。

## 操作键

| 场景 | 键 | 作用 |
|---|---|---|
| 农场 | I | 去秘境入口（原挂钩，未改玩法） |
| 入口 | E / R / Esc | 补交差价或进图（-10 体力）/ 回农场 / 取消留下 |
| 入口（调试） | F2 / F3 / F4 / F6 / F7 | 卸装 / 默认装 / 达标装 / 金币40 / 金币500 |
| 入门图 | WASD | 移动 |
| 入门图 | J / 空格 | 挥击打掉占位威胁 |
| 入门图 | E | 开箱或撤离 |
| 开箱 UI | 点击 / Q / F / Esc | 鉴定、进背包、进保险箱、关闭 |
| 入门图 | F8 / F9 / F10 | 剩余 10 秒 / 死亡结算 / 超时结算 |
| 结算 | R 或 Enter | 回农场 |

## 资源

正式 UI 在 `assets/art/hd2d/extract_ui/`（自 `种田\xingyu-art\hd2d\extract_ui\` 拷入）。导入：Filter=Nearest（节点 `TEXTURE_FILTER_NEAREST`）、Mipmaps Off、`detect_3d/compress_to=0`。缩放 2×。接口按该目录 README：开箱先铺 `mask_silhouette`，鉴定完叠短名 + 品质色条 + `extract_frame_quality_idle_*`，选中叠 `select_gold`，撤离钉与倒计时条用 optional 切片。

物品图标本批 UI 包未交，揭示态用短名 + 品质色条占位，框是正式六档边框。

## 关键文件

- `autoloads/raid_session.gd`（autoload `RaidSession`）
- `scripts/extract_ui.gd`
- `scenes/extraction/entry_map.tscn` + `.gd`
- `scenes/extraction/container_ui.gd`
- `scenes/dungeon/dungeon_gate.gd`（E 进图）
- `autoloads/scene_router.gd`（新增 `extraction`）
- `tools/capture_extraction_greybox.gd`

未改：农场场景玩法、田格贴图、HUD 金币/体力/快捷栏、角色走路/农作帧。

## 已知缺口

- 无战斗、无敌人、无 AI / Nav 精修
- 无多层 / 层深、无生活职业、无联机
- 无正式掉落数值表；箱内 7 件占位（白→红各档至少一件，另多一件白）
- 无物品图标、无鉴定音效文件（print + 闪色）
- 入场门槛已按占位表真检（默认装差 50G 可一次补交；金不够/空装不能进）
- 入门图中环/核心各有 1 个接触伤害占位敌（可绕开或挥击打掉；血尽走 F9 同款死亡结算）
- 撤离点常开，无条件开启逻辑
- 中途不能按 R 弃局回农场（需撤离或 F9/F10）
- 结算屏为程序拼的面板（美术包无结算切片）
- 装备占位：铁锄（绿）、布衣（白）

## 复验记录 · 2026-11-09

庭胥离线基建（真存档 / 农场烘焙进 farm.tscn / 固定全景相机 / 停用 godot_ai）之后复跑：

- boot.tscn：StartButton / ContinueButton 的 pressed → _on_start_pressed / _on_continue_pressed **仍在**（工作区曾出现编码损坏把中文与 Start 文案弄坏，已 git checkout 回 HEAD 干净版）。
- 脚本冒烟：	ools/capture_boot_flow.gd → boot→farm OK；	ools/capture_extraction_greybox.gd → 开箱/鉴定/结算分镜 OK；	ools/smoke_extraction_chain.gd → **boot→farm→dungeon→extraction→开箱→撤离结算** OK，无 SCRIPT ERROR。
- 操作仍：农场 **I** → 入口 **E** 进图（扣体力 10）；调试 F8/F9/F10 不变。
- 截图：种田\xingyu_runtime_shots\extraction_greybox\（含 extraction_smoke_chain_1109.png）；工程副本 docs/build/qa/extraction_greybox/。

已知缺口同上节，未新增阻塞。
