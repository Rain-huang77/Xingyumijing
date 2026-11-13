extends Object
class_name Hd2d
## HD-2D 常量 — 对齐策划尺寸终表 v1（farm_opening_size_table.md）
## 1 Godot 单位 = 1 m；逻辑格边长 1.0 m。
## phase1_hd 精灵仅 billboard；勿用旧 16px 占位混缩放。
## P0 低模 GLB → assets/art/hd2d/farm/

const CELL := 1.0
const PX_PER_METER_TILE := 64.0 ## 64px 地块贴满 1 m 格
const CHAR_HEIGHT := 1.6 ## billboard 视觉高（脚底 y=0）
const CHAR_RADIUS := 0.3
const REACH_PLOT := 1.25
const REACH_PROP := 1.5

## 正交相机（终表锁死）
const CAM_PITCH_DEG := -50.0
const CAM_YAW_DEG := 45.0
const CAM_SIZE := 12.0
const CAM_NEAR := 0.05
const CAM_FAR := 80.0

static func px_to_world_tile(px_w: float, px_h: float) -> Vector2:
	return Vector2(px_w / PX_PER_METER_TILE, px_h / PX_PER_METER_TILE)


## 角色立绘：固定视觉高 CHAR_HEIGHT，按像素宽高比算宽。
static func char_billboard_size(px_w: float, px_h: float) -> Vector2:
	var aspect := px_w / maxf(px_h, 1.0)
	return Vector2(CHAR_HEIGHT * aspect, CHAR_HEIGHT)


const ART := "res://assets/art/phase1_hd"
const PATH_PLAYER_IDLE := ART + "/anims/player_walk/walk_down_01.png"
const PATH_PLAYER_HOE := ART + "/chars/farm_char_player_farmwork_hoe_01.png"
## 四向走帧（策划定稿）：left/right 1..5；up/down 1..6
const PATH_WALK_LEFT := ART + "/anims/player_walk/walk_left_%02d.png"
const PATH_WALK_RIGHT := ART + "/anims/player_walk/walk_right_%02d.png"
const PATH_WALK_UP := ART + "/anims/player_walk/walk_up_%02d.png"
const PATH_WALK_DOWN := ART + "/anims/player_walk/walk_down_%02d.png"
const PATH_FARMWORK_HOE := ART + "/anims/player_farmwork/farmwork_hoe_%02d.png"
const PATH_FARMWORK_WATER := ART + "/anims/player_farmwork/farmwork_water_%02d.png"
const PATH_FARMWORK_SOW := ART + "/anims/player_farmwork/farmwork_sow_%02d.png"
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
const PATH_TILE_TILLED := ART + "/tiles/farm_tile_soil_tilled_01.png"
const PATH_TILE_WET := ART + "/tiles/farm_tile_soil_wet_01.png"
const PATH_TILE_SEEDLING_LAYER := ART + "/tiles/farm_tile_soil_seedling_layer_01.png"
const PATH_WEED := ART + "/props/farm_prop_weed_01.png"
const PATH_RUBBLE := ART + "/props/farm_prop_rubble_01.png"
const PATH_CABIN := ART + "/props/farm_prop_cabin_01.png"
const PATH_POND := ART + "/props/farm_prop_pond_01.png"
const PATH_TREE := ART + "/trees/farm_prop_tree_chop_01.png"

## P0 低模（美术 farm_opening_p0）
const HD2D_FARM := "res://assets/art/hd2d/farm"
const MESH := HD2D_FARM + "/mesh"
const TEX := HD2D_FARM + "/tex"
## 田格五态贴图（含苗画在 sprout 贴图内，勿再叠 3D 苗）
const TEX_PLOT_BARE := TEX + "/farm_tex_plot_bare_256.png"
const TEX_PLOT_CLEARED := TEX + "/farm_tex_plot_cleared_256.png"
const TEX_PLOT_TILLED := TEX + "/farm_tex_plot_tilled_256.png"
const TEX_PLOT_WET := TEX + "/farm_tex_plot_wet_256.png"
const TEX_PLOT_SPROUT := TEX + "/farm_tex_plot_sprout_256.png"
const TEX_CABIN := TEX + "/farm_tex_cabin_albedo_1024.png"
const TEX_POND := TEX + "/farm_tex_pond_albedo_512.png"
const TEX_TREE := TEX + "/farm_tex_tree_albedo_512.png"
const TEX_STUMP := TEX + "/farm_tex_stump_albedo_256.png"
const TEX_GROUND := TEX + "/farm_tex_ground_albedo_1024.png"
const TEX_GROUND_BACKDROP := TEX + "/farm_tex_ground_backdrop_albedo_1024.png"
const TEX_ROAD := TEX + "/farm_tex_road_albedo_512.png"
const TEX_WOOD := TEX + "/farm_tex_wood_albedo_512.png"
const TEX_PROPS := TEX + "/farm_tex_props_albedo_512.png"
const MESH_GROUND_BACKDROP := MESH + "/farm_mesh_ground_backdrop_lod0_a.glb"
const MESH_PATH_CABIN := MESH + "/farm_mesh_path_cabin_lod0_a.glb"
const MESH_FENCE_A := MESH + "/farm_mesh_fence_segment_lod0_a.glb"
const MESH_FENCE_B := MESH + "/farm_mesh_fence_segment_lod0_b.glb"
const TEX_PLOT := {
	"bare": TEX_PLOT_BARE,
	"cleared": TEX_PLOT_CLEARED,
	"tilled": TEX_PLOT_TILLED,
	"wet": TEX_PLOT_WET,
	"sprout": TEX_PLOT_SPROUT,
}

const MESH_GROUND := MESH + "/farm_mesh_ground_lod0_a.glb"
const MESH_ROAD := MESH + "/farm_mesh_road_to_town_lod0_a.glb"
const MESH_CABIN := MESH + "/farm_mesh_cabin_lod0_a.glb"
const MESH_POND := MESH + "/farm_mesh_pond_lod0_a.glb"
const MESH_GATE := MESH + "/farm_mesh_gate_town_lod0_a.glb"
const MESH_STUMP := MESH + "/farm_mesh_stump_lod0_a.glb"
const MESH_TREE_A := MESH + "/farm_mesh_tree_lod0_a.glb"
const MESH_TREE_B := MESH + "/farm_mesh_tree_lod0_b.glb"
const MESH_TREE_C := MESH + "/farm_mesh_tree_lod0_c.glb"

const MESH_LILYPAD_A := MESH + "/farm_mesh_lilypad_lod0_a.glb"
const MESH_LILYPAD_B := MESH + "/farm_mesh_lilypad_lod0_b.glb"
const MESH_REED_A := MESH + "/farm_mesh_reed_lod0_a.glb"
const MESH_GRASSTUFT_A := MESH + "/farm_mesh_grasstuft_lod0_a.glb"
const MESH_GRASSTUFT_B := MESH + "/farm_mesh_grasstuft_lod0_b.glb"
const MESH_FLOWER_A := MESH + "/farm_mesh_flower_lod0_a.glb"
const MESH_FLOWER_B := MESH + "/farm_mesh_flower_lod0_b.glb"
const MESH_ROCK_A := MESH + "/farm_mesh_rock_lod0_a.glb"
const MESH_ROCK_B := MESH + "/farm_mesh_rock_lod0_b.glb"
const MESH_SHRUB_A := MESH + "/farm_mesh_shrub_lod0_a.glb"
const MESH_SHRUB_B := MESH + "/farm_mesh_shrub_lod0_b.glb"
const MESH_TREE_LOD1_A := MESH + "/farm_mesh_tree_lod1_a.glb"
const MESH_TREE_LOD1_B := MESH + "/farm_mesh_tree_lod1_b.glb"
const MESH_TREE_LOD1_C := MESH + "/farm_mesh_tree_lod1_c.glb"
const LAYOUT_OPENING := TEX + "/farm_opening_scene_layout.json"

const MESH_PLOT := {
	"bare": MESH + "/farm_mesh_plot_lod0_bare.glb",
	"cleared": MESH + "/farm_mesh_plot_lod0_cleared.glb",
	"tilled": MESH + "/farm_mesh_plot_lod0_tilled.glb",
	"wet": MESH + "/farm_mesh_plot_lod0_wet.glb",
	"sprout": MESH + "/farm_mesh_plot_lod0_sprout.glb",
}

const MESH_DEBRIS := [
	MESH + "/farm_mesh_debris_weed_lod0_a.glb",
	MESH + "/farm_mesh_debris_weed_lod0_b.glb",
	MESH + "/farm_mesh_debris_weed_lod0_c.glb",
	MESH + "/farm_mesh_debris_stone_lod0_a.glb",
	MESH + "/farm_mesh_debris_stone_lod0_b.glb",
	MESH + "/farm_mesh_debris_branch_lod0_a.glb",
	MESH + "/farm_mesh_debris_branch_lod0_b.glb",
]

## 地图瓦片（2026-11-13，秘境素材/地图素材）：0.85m 方块，中心原点，缩放到 1m 网格铺贴
const TILE_GRASS_GLB := "res://assets/art/tiles/tile_grass.glb"
const TILE_DIRT_GLB := "res://assets/art/tiles/tile_dirt.glb"
const TILE_RAW_SIZE := 0.85
const TILE_SCALE := 1.17647 ## 1 / 0.85 → 1m 间距，与田块网格对齐
const TILE_GROUND_Y := -0.10 ## 瓦片根下沉，草瓦顶面 ≈ y0（角色脚不陷入）


## 入门图镇外郊区第一批（2026-11-12）
const HD2D_EXTRACT := "res://assets/art/hd2d/extract_entry"
const EXTRACT_MESH := HD2D_EXTRACT + "/mesh"
const EXTRACT_TEX := HD2D_EXTRACT + "/tex"
const TEX_EXTRACT_GROUND_OUTER := EXTRACT_TEX + "/extract_tex_ground_outer_albedo_1024.png"
const TEX_EXTRACT_GROUND_MID := EXTRACT_TEX + "/extract_tex_ground_mid_albedo_1024.png"
const TEX_EXTRACT_GROUND_CORE := EXTRACT_TEX + "/extract_tex_ground_core_albedo_1024.png"
const TEX_EXTRACT_CRATE := EXTRACT_TEX + "/extract_tex_crate_albedo_512.png"
const TEX_EXTRACT_PAD := EXTRACT_TEX + "/extract_tex_pad_albedo_512.png"
const TEX_EXTRACT_PIN := EXTRACT_TEX + "/extract_tex_pin_albedo_256.png"
const TEX_EXTRACT_COVER := EXTRACT_TEX + "/extract_tex_cover_albedo_512.png"
const TEX_EXTRACT_PATH := EXTRACT_TEX + "/extract_tex_path_albedo_512.png"
const MESH_EXTRACT_CRATE := EXTRACT_MESH + "/extract_mesh_crate_lod0_a.glb"
const MESH_EXTRACT_PAD := EXTRACT_MESH + "/extract_mesh_pad_lod0_a.glb"
const MESH_EXTRACT_PIN := EXTRACT_MESH + "/extract_mesh_pin_lod0_a.glb"
const MESH_EXTRACT_ROCKPILE := EXTRACT_MESH + "/extract_mesh_rockpile_lod0_a.glb"
const MESH_EXTRACT_FENCE := EXTRACT_MESH + "/extract_mesh_fence_broken_lod0_a.glb"
const MESH_EXTRACT_SHED := EXTRACT_MESH + "/extract_mesh_shed_lod0_a.glb"
const MESH_EXTRACT_PATH := EXTRACT_MESH + "/extract_mesh_path_lod0_a.glb"
const EXTRACT_GROUND_TILE_M := 16.0
const EXTRACT_PAD_ART_SIDE_M := 5.0
const EXTRACT_PAD_LIVE_SIDE_M := 3.2
