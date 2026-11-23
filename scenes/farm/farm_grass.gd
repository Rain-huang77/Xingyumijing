@tool
extends Node3D
## Three grass silhouettes arranged in mixed, irregular meadow patches.

const ROOT_DATA := "res://assets/art/hd2d/farm/mesh/farm_mesh_island_f757/farm_grass_roots.json"
const GRASS_SHADER := preload("res://scenes/farm/farm_grass.gdshader")
const GRASS_SHAPES := preload("res://scenes/farm/farm_grass_shapes.gd")
const CHUNK_SIZE := 8.0
const STYLE_COUNT := 3

@export_range(0.0, 1.0, 0.05) var density := 1.0
@export_range(0.5, 1.8, 0.05) var height_scale := 1.0
@export_range(0.0, 0.08, 0.002) var wind_strength := 0.026
@export var preview_in_editor := true
@export var regenerate := false:
	set(value):
		if value and is_inside_tree():
			_build.call_deferred()
		regenerate = false

var _material: ShaderMaterial
var _tuft_meshes: Array[ArrayMesh] = []
var _variant_counts: Array[int] = [0, 0, 0]
var _chunks: Dictionary = {}
var _grid: Node
var _player: Node3D
var _exclusion_bins: Dictionary = {}
var _root_count := 0
var _roots_rejected := 0
var _cottage: Node3D
var _realm_gate: Node3D


func _ready() -> void:
	_grid = get_node_or_null("../GroundGrid")
	_player = get_node_or_null("../Player") as Node3D
	if not Engine.is_editor_hint() and _grid != null and _grid.has_signal("cell_tilled"):
		_grid.connect("cell_tilled", _on_cell_tilled)
	_build.call_deferred()


func _process(_delta: float) -> void:
	if _material != null and is_instance_valid(_player):
		_material.set_shader_parameter("player_position", _player.global_position)


func _build() -> void:
	for chunk in _chunks.values():
		if is_instance_valid(chunk.node):
			chunk.node.free()
	_chunks.clear()
	_root_count = 0
	_roots_rejected = 0
	_variant_counts = [0, 0, 0]
	if Engine.is_editor_hint() and not preview_in_editor:
		return
	var file := FileAccess.open(ROOT_DATA, FileAccess.READ)
	if file == null:
		push_error("Bake farm grass roots before loading the grass preview")
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		return
	_material = ShaderMaterial.new()
	_material.shader = GRASS_SHADER
	_material.set_shader_parameter("wind_strength", wind_strength)
	_tuft_meshes.clear()
	for style in STYLE_COUNT:
		_tuft_meshes.append(GRASS_SHAPES.build_variant(style))
	_collect_exclusions()
	var grouped: Dictionary = {}
	for row in parsed.get("roots", []):
		var point := Vector3(float(row[0]), float(row[1]), float(row[2]))
		if float(row[6]) > density or _is_excluded(point):
			_roots_rejected += 1
			continue
		var style := clampi(int(row[7]), 0, STYLE_COUNT - 1)
		var key := Vector3i(floori(point.x / CHUNK_SIZE), floori(point.z / CHUNK_SIZE), style)
		if not grouped.has(key):
			grouped[key] = []
		grouped[key].append(row)
	for key in grouped:
		_create_chunk(key, grouped[key])
	if not Engine.is_editor_hint():
		print("FARM_GRASS_READY tufts=", _root_count, " batches=", _chunks.size())


func _collect_exclusions() -> void:
	_exclusion_bins.clear()
	_cottage = get_node_or_null("../Cabin") as Node3D
	_realm_gate = get_node_or_null("../RealmGate") as Node3D
	for fence in get_tree().get_nodes_in_group("farm_fence"):
		var body: Node = fence.get_node_or_null("CollisionBody")
		if body != null:
			for node in body.get_children():
				_add_shape_exclusion(node as CollisionShape3D, 0.10)
	for tree in get_tree().get_nodes_in_group("farm_tree"):
		var scale: Vector3 = tree.global_basis.get_scale().abs()
		var radius := maxf(scale.x, scale.z) * 0.13 + 0.08
		_add_exclusion(Rect2(Vector2(tree.global_position.x, tree.global_position.z) - Vector2.ONE * radius, Vector2.ONE * radius * 2.0))
	# Keep the path between the front fence opening and porch visually legible.
	var door := get_node_or_null("../Cabin/farm_socket_cabin_door") as Node3D
	if door != null:
		var center := Vector2(door.global_position.x, door.global_position.z)
		_add_exclusion(Rect2(center - Vector2(0.6, 0.2), Vector2(1.2, 3.6)))


func _add_shape_exclusion(collision: CollisionShape3D, margin: float) -> void:
	if collision == null or collision.shape == null:
		return
	var bounds: AABB = collision.global_transform * collision.shape.get_debug_mesh().get_aabb()
	_add_exclusion(Rect2(Vector2(bounds.position.x, bounds.position.z), Vector2(bounds.size.x, bounds.size.z)).grow(margin))


func _add_exclusion(rect: Rect2) -> void:
	for z in range(floori(rect.position.y), ceili(rect.end.y) + 1):
		for x in range(floori(rect.position.x), ceili(rect.end.x) + 1):
			var cell := Vector2i(x, z)
			if not _exclusion_bins.has(cell):
				_exclusion_bins[cell] = []
			_exclusion_bins[cell].append(rect)


func _is_excluded(point: Vector3) -> bool:
	if is_instance_valid(_realm_gate):
		var gate_local := _realm_gate.to_local(point)
		if Rect2(-2.05, -1.35, 4.10, 2.7).has_point(Vector2(gate_local.x, gate_local.z)):
			return true
	# Use the authored footprint rather than a collision-node name that can change.
	# Local coordinates also keep the clearing aligned when the cottage is rotated.
	if is_instance_valid(_cottage):
		var local := _cottage.to_local(point)
		var xz := Vector2(local.x, local.z)
		if Rect2(-2.45, -1.85, 4.9, 4.75).has_point(xz) or Rect2(-1.35, 2.55, 1.9, 1.0).has_point(xz):
			return true
	var cell := Vector2i(floori(point.x), floori(point.z))
	for rect in _exclusion_bins.get(cell, []):
		if (rect as Rect2).has_point(Vector2(point.x, point.z)):
			return true
	if not Engine.is_editor_hint() and _grid != null:
		var info: Dictionary = _grid.call("get_cell_info", cell)
		if bool(info.get("tilled", false)):
			return true
	return false


func _create_chunk(key: Vector3i, rows: Array) -> void:
	var node := MultiMeshInstance3D.new()
	node.name = "Grass_%d_%d_%d" % [key.x, key.y, key.z]
	# Solid procedural blades should contribute soft silhouettes to the terrain.
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	node.material_override = _material
	node.extra_cull_margin = 0.6
	node.visibility_range_end = 120.0
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = _tuft_meshes[key.z]
	multimesh.instance_count = rows.size()
	node.multimesh = multimesh
	add_child(node)
	var offset := Vector3(key.x * CHUNK_SIZE, 0.0, key.y * CHUNK_SIZE)
	node.position = offset
	var cells: Array[Vector2i] = []
	var transforms: Array[Transform3D] = []
	for index in rows.size():
		var row: Array = rows[index]
		var scale := Vector3(float(row[5]), float(row[4]) * height_scale, float(row[5]))
		var basis := Basis(Vector3.UP, float(row[3])).scaled_local(scale)
		var point := Vector3(float(row[0]), float(row[1]), float(row[2]))
		var transform := Transform3D(basis, point - offset)
		multimesh.set_instance_transform(index, transform)
		transforms.append(transform)
		multimesh.set_instance_custom_data(index, Color(float(row[6]), float(key.z) / 2.0, float(row[8]), 1.0))
		cells.append(Vector2i(floori(point.x), floori(point.z)))
	_root_count += rows.size()
	_variant_counts[key.z] += rows.size()
	_chunks[key] = {"node": node, "cells": cells, "transforms": transforms, "style": key.z}


func _on_cell_tilled(cell: Vector2i) -> void:
	for style in STYLE_COUNT:
		var key := Vector3i(floori(float(cell.x) / CHUNK_SIZE), floori(float(cell.y) / CHUNK_SIZE), style)
		if not _chunks.has(key):
			continue
		var chunk: Dictionary = _chunks[key]
		var multimesh := (chunk.node as MultiMeshInstance3D).multimesh
		for index in chunk.cells.size():
			if chunk.cells[index] == cell:
				var transform: Transform3D = chunk.transforms[index]
				transform.origin.y = -1000.0
				chunk.transforms[index] = transform
				multimesh.set_instance_transform(index, transform)


func get_grass_summary() -> Dictionary:
	var triangles: Array[int] = []
	var heights: Array[float] = []
	for mesh in _tuft_meshes:
		triangles.append(mesh.surface_get_array_index_len(0) / 3)
		heights.append(mesh.get_aabb().size.y)
	return {"tufts": _root_count, "batches": _chunks.size(), "filtered_by_props": _roots_rejected,
		"variant_counts": _variant_counts.duplicate(), "triangles_by_variant": triangles,
		"heights_by_variant": heights}
