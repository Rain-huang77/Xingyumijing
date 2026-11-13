extends SceneTree
## farm.tscn 装饰清理：删除 Decor/PathCabin/Fences/LookPolish 四容器子树 +
## 田块下的 Visual/Debris 子树 + 未引用的 ext_resource。
## 用法：godot --headless --path <工程> -s res://tools/clean_farm_tscn.gd

const DECOR_TOPS := ["[node name=\"Decor\"", "[node name=\"PathCabin\"",
	"[node name=\"Fences\"", "[node name=\"LookPolish\""]

const DROP_PATTERNS := [
	"farm_tex_plot_bare_256", "farm_tex_plot_cleared_256", "farm_tex_plot_tilled_256",
	"farm_tex_plot_wet_256", "farm_tex_plot_sprout_256",
	"farm_tex_ground_albedo", "farm_tex_ground_backdrop", "farm_tex_road_albedo",
	"farm_tex_wood_albedo", "farm_tex_props_albedo", "farm_tex_stump_albedo",
	"farm_tex_tree_albedo", "farm_tex_cabin_albedo", "farm_tex_pond_albedo",
	"plot_xz.gdshader",
	"farm_mesh_ground_backdrop", "farm_mesh_path_cabin", "farm_mesh_fence_segment",
	"farm_mesh_tree_lod0", "farm_mesh_tree_lod1", "farm_mesh_stump",
	"farm_mesh_plot_lod0", "farm_mesh_debris",
	"farm_mesh_lilypad", "farm_mesh_reed", "farm_mesh_grasstuft",
	"farm_mesh_flower", "farm_mesh_rock", "farm_mesh_shrub",
]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var f := FileAccess.open("res://scenes/farm/farm.tscn", FileAccess.READ)
	if f == null:
		push_error("farm.tscn missing")
		quit(1)
		return
	var lines := f.get_as_text().split("\n")
	f.close()

	var out := PackedStringArray()
	var dec := false
	var pv := false
	var removed := 0
	for line in lines:
		# 瓦片上残留的旧刷贴 material_override（引用已删贴图）一律移除
		if line.begins_with("material_override = "):
			removed += 1
			continue
		if line.begins_with("[node"):
			var is_top := line.contains("parent=\".\"")
			if is_top:
				dec = false
				pv = false
			if dec or pv:
				removed += 1
				continue
			var is_decor_top := false
			for top in DECOR_TOPS:
				if line.begins_with(top):
					is_decor_top = true
					break
			if is_decor_top:
				dec = true
				removed += 1
				continue
			if line.begins_with("[node name=\"Visual\" parent=\"Plots/") \
					or line.begins_with("[node name=\"Debris\" parent=\"Plots/") \
					or line.begins_with("[node name=\"Pad\" parent=\"Plots/"):
				pv = true
				removed += 1
				continue
		else:
			if dec or pv:
				removed += 1
				continue
		out.append(line)

	# 过滤失去引用的 ext_resource
	var kept := PackedStringArray()
	for line in out:
		if line.begins_with("[ext_resource"):
			var drop := false
			for p in DROP_PATTERNS:
				if line.contains(p):
					drop = true
					break
			if drop:
				removed += 1
				continue
		kept.append(line)

	var fout := FileAccess.open("res://scenes/farm/farm.tscn", FileAccess.WRITE)
	fout.store_string("\n".join(kept))
	fout.close()
	print("[clean_farm] removed=%d final_lines=%d" % [removed, kept.size()])
	for p in ["LookPolish", "PathCabin", "Fences", "name=\"Decor\"", "plot_xz", "Visual\" parent=\"Plots"]:
		print("  残留 [%s]: %d" % [p, kept.size() - 1 if false else _count(kept, p)])
	quit(0)


func _count(arr: PackedStringArray, needle: String) -> int:
	var c := 0
	for line in arr:
		if line.contains(needle):
			c += 1
	return c
