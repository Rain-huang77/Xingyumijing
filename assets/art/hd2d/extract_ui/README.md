# extract_ui · 搜打撤 P0 UI 切片

> 2026-11-06 Asia/Shanghai · 对齐 v3.2 / 短案 §容器·鉴定·保险箱  
> 风格对齐 `phase1_hd/ui` 农场 HUD：清新治愈像素、硬边、金描边 + 深褐底

## 导入规范（强制）

| 项 | 值 |
|---|---|
| 格式 | 透明底 PNG |
| Filter | **Nearest** |
| Mipmaps | **Off** |
| 尺寸 | 16 整数倍（格边长 **32px**） |
| 缩放 | 引擎内整数倍（2×/3×），禁止双线性软边 |

## 程序接口要点

| 项 | 约定 |
|---|---|
| 格像素边长 | **32×32**（`extract_slot_cell_*`） |
| 面板内边框 | 每边 **8px**；标题条高 **16px** |
| 组面板公式 | `W = 16 + cols*32`，`H = 16 + 16 + rows*32`（含 title）；无 title 时 `H = 16 + rows*32` |
| 现成整图 | `5×5`→176×192；`4×6`→144×224；`3×3`→112×128 |
| 也可运行时拼 | 用 `extract_panel_frame_idle_ring.png`（48×48，中心透明）+ 重复贴 `extract_slot_cell_*` |
| 遮罩态 | 开容器先铺 `mask_silhouette`，鉴定完成再换物品图标 + 品质框 |
| 选中 | `select_gold` 叠在格上（透明中心） |
| 鉴定转圈 | 8 帧 `identify/extract_anim_magnifier_spin_f01..f08.png` 或 `*_sheet.png`（左→右 f1..f8） |
| 建议帧率 | **10–12 fps** 循环；品质越高多转几圈（程序控时长/圈数，美术只交共用帧） |
| 品质六档 | `white/green/blue/purple/gold/red` 边框 32×32 透明心，叠在 1×1 槽；另有 16×4 色条 |
| 保险箱 | 开局 **4 格 = 2×2**；`open` / `closed` 两态；格尺寸与容器格同为 32 |
| 撤离钉 | `optional/extract_icon_evacpin_idle_32.png` 地图标记 |
| 倒计时条 | `extract_bar_timer_idle_bg.png` 256×16 + `*_fill.png` 256×10（按剩余比例裁宽） |

## 目录

```
extract_ui/
  container/   面板 + 单格（空/遮罩/选中）+ 框环
  identify/    放大镜转圈 8 帧 + spritesheet
  quality/     六档边框 + 色条 + sheet
  safebox/     4 格 open/closed
  optional/    撤离钉、倒计时条
  preview/     contact / assets sheet
  README.md
```

## 命名

`区域_类型_名称_状态_变体`，区域前缀 **`extract_`**（与 mystic 同义可用；本批统一 extract）。

## 不动

开局农场 HD-2D P0 / `phase1_hd/ui` 资产未改。
