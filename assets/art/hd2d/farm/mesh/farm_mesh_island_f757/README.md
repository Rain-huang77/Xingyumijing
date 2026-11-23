# Farm island

Source: `桌面/秘境素材/地图素材/tripo_convert_f7570568-bdd7-474b-bd30-479345a08812/`.
The original FBX and 8K color atlas are preserved there. The editable, packed
Blender project is `农场岛屿_PBR.blend` in the same source folder.

## Material

`farm_island_pbr.tres` is shared by the grass, sand, and rock meshes. It uses:

- 4096² color atlas, adjusted slightly toward fresh green grass and warm sand.
- 4096² subtle OpenGL tangent normal, inferred from high-frequency color detail.
  This is an artistic detail map, not a geometry bake or scanned PBR surface.
- 4096² metallic/roughness: green contains roughness (roughly 0.86–0.96), blue
  contains zero metal. All surfaces are dielectric and matte.
- Mipmaps, anisotropic filtering, GPU texture compression, and padded UV edges.

The GLB preserves the input geometry and UV topology, bakes object transforms,
and uses 64× meter scaling. Godot applies the external material via
`tools/import_farm_island.gd`. Dimensions are about 59.31 × 64 m, with the
central grass near Y=0. `farm_island_collision.res` matches all three meshes.
Material culling and static collision are double-sided because the supplied
open beach skirt includes downward-facing faces; geometry/UVs are preserved.

`scenes/farm/farm_island.tscn` replaces the former ground. The ocean is a
separate sibling to keep it out of the overhead camera's automatic bounds.
The water height is -4.80 m. Its 512² distance field follows the island's
silhouette to color shallow water and foam; it adds no swimming mechanics.

## Rebuild / verify

1. Blender: `--background --python tools/import_farm_island.py`.
2. Blender: `--background --python tools/bake_farm_island_shore.py`.
3. Godot: `--headless --editor --import`.
4. Godot: `--headless --script res://tools/build_farm_island.gd`.
5. Godot: `--headless --script res://tools/verify_farm_island.gd`.
   Omit `--headless` and add `-- --capture` to render inspection images into
   `.godot/qa/farm_island/`.

`farm_island_layout.json` records sampled ground heights for the existing
cabin, spawn, trees, town gate, and 18 logical plots. Rebuild it after changing
the island scale or topology. The previous terrain resource remains available
for rollback, but is no longer instantiated in the farm scene.
