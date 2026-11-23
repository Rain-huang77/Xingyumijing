# Farm ground grid

The island has a baked, integer-aligned world X/Z grid. Cell (x, z) always covers [x, x + 1] × [z, z + 1]; no rows or columns are staggered.

The bake examines the complete cell against the island terrain, atlas colors, slope, height variation and projected rock triangles. Beach, map edges, steep slopes, beige worn ground and rock-clearance cells stay non-tillable. At scene startup, cabin, trunk bases and fence collision footprints remove occupied cells from the tillable set.

The source is tools/bake_farm_ground_grid.py. Run it with the bundled Blender Python after changing the island GLB, then run tools/verify_farm_ground_grid.gd. The baked result is assets/art/hd2d/farm/mesh/farm_mesh_island_f757/farm_ground_grid.json.

FarmOpening/GroundGrid provides the interaction API for the future hoe:

- world_to_cell(world_position) returns the cell whose integer-aligned square contains the position.
- can_till_at(world_position) / is_cell_tillable(Vector2i(x, z)) classify a hit point or explicit cell.
- get_cell_info(cell) reports its reason, sampled terrain heights, slope and tilled state.
- till_at(world_position) / till_cell(cell) creates a 1×1 m conforming soil patch and emits cell_tilled(cell).
- untill_cell(cell) and get_save_data() / apply_save_data(data) support reset and farm persistence.
- refresh_occupied_cells() rebuilds prop exclusions after gameplay places or moves a building.

Tilled surfaces are batched in 8×8-cell chunks and follow the island mesh at 25 vertices per square. They do not add a second walkable collider. Farm scene data stores tillage alongside the existing weather state.
