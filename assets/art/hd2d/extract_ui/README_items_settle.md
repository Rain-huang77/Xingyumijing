# extract_ui · 物品图标 / 结算屏 / 鉴定音效

> 2026-11-09 Asia/Shanghai · 补灰盒缺口（farm P0 / 既有面板·转圈·品质框 **未改**）

## 导入规范

| 项 | 值 |
|---|---|
| 图标 / 面板 | 透明底 PNG · **Nearest** · **关 mip** · 硬边 |
| 图标尺寸 | **32×32**（程序叠 `quality/extract_frame_quality_*`） |
| 结算面板 | **512×320**（16 整数倍） |
| 回农场按钮 | **160×32** idle / hover |
| 音效 | PCM WAV · **22050 Hz** · mono · 16-bit · 每段 ≤0.6s |

## items/（9）

与 `raid_session` 占位 id 对齐：

| 文件 | 物品 | 品质色（仅造型倾向，无框） |
|---|---|---|
| `extract_icon_item_rags_idle.png` | 破布 | 白 |
| `extract_icon_item_rusty_nail_idle.png` | 锈钉 | 白 |
| `extract_icon_item_wild_herb_idle.png` | 野药 | 绿 |
| `extract_icon_item_copper_ring_idle.png` | 铜戒 | 蓝 |
| `extract_icon_item_void_shard_idle.png` | 虚空碎片 | 紫 |
| `extract_icon_item_sun_coin_idle.png` | 日轮古币 | 金 |
| `extract_icon_item_blood_gem_idle.png` | 血色宝石 | 红 |
| `extract_icon_item_iron_hoe_idle.png` | 铁锄（装备） | 绿 |
| `extract_icon_item_cloth_shirt_idle.png` | 布衣（装备） | 白 |

另：`extract_icon_items_sheet.png`（3×3）、`extract_icon_items_contact.png`。

## settle/

| 文件 | 说明 |
|---|---|
| `extract_panel_settle_success_idle.png` | 成功撤离底板（标题「成功撤离」） |
| `extract_panel_settle_fail_death_idle.png` | 死亡结算底板 |
| `extract_panel_settle_fail_timeout_idle.png` | 超时结算底板 |
| `extract_btn_settle_return_idle.png` | 「回农场」按钮 |
| `extract_btn_settle_return_hover.png` | hover |
| `extract_settle_preview.png` | 总览 |

正文区留空给程序叠字；底部有按钮停靠槽。

## sfx/

| 文件 | 时长倾向 |
|---|---|
| `extract_sfx_identify_white.wav` | 最短最闷 |
| `extract_sfx_identify_green.wav` | ↑ |
| `extract_sfx_identify_blue.wav` | ↑ |
| `extract_sfx_identify_purple.wav` | ↑ |
| `extract_sfx_identify_gold.wav` | 更亮 + 末尾微噪点 |
| `extract_sfx_identify_red.wav` | 最长最炸 |

采样率 **22050 Hz**；占位合成，正式音效可替换同名。

## 不动

`container/` `identify/` `quality/` `safebox/` `optional/` 既有文件未改；农场 HD-2D P0 未改。
