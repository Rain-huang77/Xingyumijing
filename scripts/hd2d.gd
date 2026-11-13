extends Object
class_name Hd2d
## 尺寸与资产路径常量 — 1 Godot 单位 = 1 m；逻辑格边长 1.0 m。
## 2026-11-13 瓦片地面换代：旧程序化贴图/装饰模型引用已全部清除。

const CELL := 1.0
const CHAR_HEIGHT := 1.6 ## 角色视觉高（脚底 y=0）
const CHAR_RADIUS := 0.3
const REACH_PLOT := 1.25
const REACH_PROP := 1.5

## 正交相机（上帝视角）
const CAM_PITCH_DEG := -50.0
const CAM_YAW_DEG := 45.0
const CAM_SIZE := 12.0
const CAM_NEAR := 0.05
const CAM_FAR := 80.0

## HUD 贴图
const ART := "res://assets/art/phase1_hd"
const PATH_UI_COIN := ART + "/ui/coin.png"
const PATH_UI_STAMINA_LEAF := ART + "/ui/stamina_leaf.png"
const PATH_UI_BAR_BG := ART + "/ui/bar_bg.png"
const PATH_UI_BAR_FILL := ART + "/ui/bar_fill.png"
const PATH_UI_HOTBAR_SLOT := ART + "/ui/hotbar_slot.png"
const PATH_UI_HOTBAR_SELECT := ART + "/ui/hotbar_select.png"
const PATH_UI_ICON_HOE := ART + "/ui/ui_icon_hoe.png"
const PATH_UI_ICON_WATERCAN := ART + "/ui/ui_icon_watercan.png"
const PATH_UI_ICON_SEED := ART + "/ui/ui_icon_seed.png"
const PATH_UI_ICON_AXE := ART + "/ui/ui_icon_axe.png"
const PATH_UI_ICON_PICKAXE := ART + "/ui/ui_icon_pickaxe.png"
const PATH_UI_ICON_SICKLE := ART + "/ui/ui_icon_sickle.png"

## 场景结构 GLB（玩法挂点：路 / 木屋 / 镇门）
const HD2D_FARM := "res://assets/art/hd2d/farm"
const MESH := HD2D_FARM + "/mesh"
const MESH_ROAD := MESH + "/farm_mesh_road_to_town_lod0_a.glb"
const MESH_CABIN := MESH + "/farm_mesh_cabin_lod0_a.glb"
const MESH_GATE := MESH + "/farm_mesh_gate_town_lod0_a.glb"

## 地图瓦片（2026-11-13，秘境素材/地图素材）：0.85m 方块，中心原点，缩放到 1m 网格铺贴
const TILE_GRASS_GLB := "res://assets/art/tiles/tile_grass.glb"
const TILE_DIRT_GLB := "res://assets/art/tiles/tile_dirt.glb"
const TILE_RAW_SIZE := 0.85
const TILE_SCALE := 1.17647 ## 1 / 0.85 → 1m 间距，与田块网格对齐
const TILE_GROUND_Y := -0.10 ## 瓦片根下沉，草瓦顶面 ≈ y0（角色脚不陷入）

## 瓦片 PBR 贴图（用户 2026-11-13 配置固化：albedo + metallic/roughness 双通道 + normal）
const TEX_TILE_GRASS_ALBEDO := "res://assets/art/tiles/tile_grass_texture_pbr_20250901.png"
const TEX_TILE_GRASS_MR := "res://assets/art/tiles/tile_grass_texture_pbr_20250901_metallic-texture_pbr_20250901_roughness.png"
const TEX_TILE_GRASS_NORMAL := "res://assets/art/tiles/tile_grass_texture_pbr_20250901_normal.png"
const TEX_TILE_DIRT_ALBEDO := "res://assets/art/tiles/tile_dirt_texture_pbr_20250901.png"
const TEX_TILE_DIRT_MR := "res://assets/art/tiles/tile_dirt_texture_pbr_20250901_metallic-texture_pbr_20250901_roughness.png"
const TEX_TILE_DIRT_NORMAL := "res://assets/art/tiles/tile_dirt_texture_pbr_20250901_normal.png"
