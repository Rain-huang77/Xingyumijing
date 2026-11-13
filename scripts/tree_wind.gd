extends Node3D
## 树叶风效 — 运行时为子孙中名为 树叶* 的 MeshInstance3D 附加顶点风着色器
## 树干不动；各树叶块相位错开，模拟风浪摇曳
## 用法：挂到包含若干 glb 树实例的父节点（如 farm 的 Trees）上即可

const SHADER_PATH := "res://shaders/tree_wind.gdshader"

@export var wind_strength := 0.035 ## 摆动幅度系数（顶点位移 = d² × 该值，d 为到附着点距离）
@export var wind_speed := 1.4 ## 风频
@export var apply_on_ready := true

var _applied := false


func _ready() -> void:
	if apply_on_ready:
		apply_wind()


func apply_wind() -> void:
	if _applied:
		return
	var shader: Shader = load(SHADER_PATH)
	if shader == null:
		push_warning("tree_wind: 找不到着色器 %s" % SHADER_PATH)
		return
	var leaves := _find_leaf_meshes(self)
	for i in leaves.size():
		var mi: MeshInstance3D = leaves[i]
		var mat := ShaderMaterial.new()
		mat.shader = shader
		_copy_textures(mi, mat)
		# 相位小幅错开：块间相对摆动温和，避免接缝张裂
		mat.set_shader_parameter("phase", float(i) * 0.35)
		mat.set_shader_parameter("wind_strength", wind_strength)
		mat.set_shader_parameter("wind_speed", wind_speed)
		mi.material_override = mat
	_applied = true


func _find_leaf_meshes(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for child in root.get_children():
		if child is MeshInstance3D and String(child.name).begins_with("树叶"):
			out.append(child)
		out.append_array(_find_leaf_meshes(child))
	return out


func _copy_textures(mi: MeshInstance3D, mat: ShaderMaterial) -> void:
	if mi.mesh == null or mi.mesh.get_surface_count() == 0:
		return
	var src := mi.get_active_material(0)
	if src is BaseMaterial3D:
		var bm := src as BaseMaterial3D
		if bm.albedo_texture:
			mat.set_shader_parameter("albedo_tex", bm.albedo_texture)
		if bm.normal_enabled and bm.normal_texture:
			mat.set_shader_parameter("normal_tex", bm.normal_texture)
			mat.set_shader_parameter("use_normal", 1.0)
		if bm.orm_texture:
			mat.set_shader_parameter("orm_tex", bm.orm_texture)
			mat.set_shader_parameter("use_orm", 1.0)
