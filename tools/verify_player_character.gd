extends SceneTree
## --headless --path <project> --script res://tools/verify_player_character.gd
## Omit --headless and append -- --capture to save rendered inspection images.

const WORLD_ASSET := "res://assets/art/characters/tripo_player/character_world.gltf"
const ARMS_ASSET := "res://assets/art/characters/tripo_player/character_fp_arms.gltf"
const OUTPUT_DIR := "res://.godot/qa/player_character"

var _failures: PackedStringArray = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures.append(message)
		push_error(message)


func _descendants(node: Node, type_name: String) -> Array[Node]:
	var matches: Array[Node] = []
	if node.is_class(type_name):
		matches.append(node)
	for child in node.get_children():
		matches.append_array(_descendants(child, type_name))
	return matches


func _clip(player: AnimationPlayer, short_name: String) -> StringName:
	for animation_name in player.get_animation_list():
		if String(animation_name).get_file() == short_name:
			return animation_name
	return &""


func _find_bone(skeleton: Skeleton3D, suffix: String) -> int:
	for bone in range(skeleton.get_bone_count()):
		if skeleton.get_bone_name(bone).to_lower().ends_with(suffix.to_lower()):
			return bone
	return -1


func _bone_world(skeleton: Skeleton3D, bone: int) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin


func _inspect_meshes(model: Node3D, mask: int, casts_shadow: bool) -> int:
	var meshes := _descendants(model, "MeshInstance3D")
	_check(not meshes.is_empty(), "%s must contain a mesh" % model.name)
	var vertices := 0
	var textured := false
	for node in meshes:
		var mesh := node as MeshInstance3D
		_check(mesh.layers == mask, "%s must use render layer mask %d" % [model.name, mask])
		_check(mesh.skin != null and mesh.get_node_or_null(mesh.skeleton) is Skeleton3D, "%s mesh must be bound to a skeleton" % model.name)
		_check((mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF) == casts_shadow, "%s shadow setting is incorrect" % model.name)
		for surface in range(mesh.mesh.get_surface_count()):
			var arrays := mesh.mesh.surface_get_arrays(surface)
			vertices += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			_check(not (arrays[Mesh.ARRAY_BONES] as PackedInt32Array).is_empty(), "%s must retain skin weights" % model.name)
			var material := mesh.get_active_material(surface) as BaseMaterial3D
			textured = textured or (material != null and material.albedo_texture != null)
	_check(textured, "%s must have its base-color texture" % model.name)
	return vertices


func _inspect_clips(animation_player: AnimationPlayer, skeleton: Skeleton3D, arms_only: bool) -> void:
	var animated_bones: Array[int] = []
	for bone in range(skeleton.get_bone_count()):
		var bone_name := skeleton.get_bone_name(bone).to_lower()
		if ("arm" in bone_name if arms_only else ("leg" in bone_name or "thigh" in bone_name or "calf" in bone_name)):
			animated_bones.append(bone)
	_check(not animated_bones.is_empty(), "Expected limb bones must exist")
	var hips := _find_bone(skeleton, "Hips")
	for short_name in ["Idle", "Walk", "Run", "Jump"]:
		var animation_name := _clip(animation_player, short_name)
		_check(not animation_name.is_empty(), "%s missing clip %s" % [animation_player.get_path(), short_name])
		if animation_name.is_empty():
			continue
		var animation := animation_player.get_animation(animation_name)
		_check(animation.length > 0.1, "%s animation must have a duration" % short_name)
		_check(animation.loop_mode == (Animation.LOOP_NONE if short_name == "Jump" else Animation.LOOP_LINEAR), "%s has the wrong looping setting" % short_name)
		animation_player.play(animation_name)
		animation_player.pause()
		var initial_rotations: Array[Quaternion] = []
		var first_hip := Vector3.ZERO
		var largest_angle := 0.0
		var largest_drift := 0.0
		for sample in [0.1, 0.35, 0.65, 0.9]:
			animation_player.seek(animation.length * sample, true)
			if initial_rotations.is_empty():
				for bone in animated_bones:
					initial_rotations.append(skeleton.get_bone_pose_rotation(bone))
				if hips >= 0:
					first_hip = _bone_world(skeleton, hips)
			else:
				for index in range(animated_bones.size()):
					largest_angle = maxf(largest_angle, initial_rotations[index].angle_to(skeleton.get_bone_pose_rotation(animated_bones[index])))
				if hips >= 0:
					var offset := _bone_world(skeleton, hips) - first_hip
					largest_drift = maxf(largest_drift, Vector2(offset.x, offset.z).length())
		if short_name != "Idle":
			_check(largest_angle > 0.04, "%s must visibly animate the %s bones" % [short_name, "arm" if arms_only else "leg"])
		if not arms_only and short_name in ["Walk", "Run"]:
			_check(hips >= 0 and largest_drift < 0.25, "%s must stay over the player collider (horizontal drift %.3f m)" % [short_name, largest_drift])
		print("CHARACTER_CLIP ", "arms" if arms_only else "body", " ", short_name, " length=", animation.length, " limb_angle=", largest_angle, " drift=", largest_drift)


func _capture(label: String) -> void:
	if not "--capture" in OS.get_cmdline_user_args():
		return
	for frame in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(OUTPUT_DIR)
	var result := root.get_texture().get_image().save_png(OUTPUT_DIR.path_join(label + ".png"))
	_check(result == OK, "Could not save screenshot " + label)


func _physics_frames(count: int) -> void:
	for frame in range(count):
		await physics_frame
	await process_frame


func _inspect_editor_pose() -> void:
	# Instantiate the imported model without the gameplay controller or animation.
	# This exercises the same serialized pose shown by the editor before F6.
	var model := (load(WORLD_ASSET) as PackedScene).instantiate() as Node3D
	root.add_child(model)
	var skeleton := _descendants(model, "Skeleton3D")[0] as Skeleton3D
	var animation := _descendants(model, "AnimationPlayer")[0] as AnimationPlayer
	var head := _find_bone(skeleton, "Head")
	var foot := _find_bone(skeleton, "LeftFoot")
	var vertical := _bone_world(skeleton, head) - _bone_world(skeleton, foot)
	_check(not animation.is_playing(), "Editor pose must stand without playing an animation")
	_check(vertical.y > 0.9 and vertical.y > Vector2(vertical.x, vertical.z).length() * 3.0, "Imported character must stand upright before gameplay starts")
	var positions: Array[Vector3] = []
	for bone in range(skeleton.get_bone_count()):
		positions.append(_bone_world(skeleton, bone))
	animation.play(_clip(animation, "Idle"))
	animation.advance(0.0)
	for bone in range(skeleton.get_bone_count()):
		_check(positions[bone].distance_to(_bone_world(skeleton, bone)) < 0.001, "Editor pose must match the first Idle frame")
	model.free()
	var editor_player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	_check(not editor_player.get_node("Head/FPCamera/FPView").visible, "FP-only arms must stay hidden before gameplay starts")
	editor_player.free()
	print("CHARACTER_EDITOR_POSE_OK vertical=", vertical)


func _run() -> void:
	if "--capture" in OS.get_cmdline_user_args():
		root.size = Vector2i(1280, 720)
	_check(ResourceLoader.exists(WORLD_ASSET) and ResourceLoader.exists(ARMS_ASSET), "New character resources must be imported first")
	if not _failures.is_empty():
		quit(1)
		return
	_inspect_editor_pose()
	var error := change_scene_to_file("res://scenes/farm/farm.tscn")
	_check(error == OK, "Farm scene must load")
	await process_frame
	await process_frame
	var farm := current_scene as Node3D
	var player := farm.get_node("Player") as CharacterBody3D
	# The interactive renderer can receive the user's real mouse or capture warp.
	# This test drives actions directly and verifies that strafing alone keeps yaw.
	player.set_process_unhandled_input(false)
	var world := player.get_node("WorldModel") as Node3D
	var arms := player.get_node("Head/FPCamera/FPView") as Node3D
	var fp_camera := player.get_node("Head/FPCamera") as Camera3D
	var overhead := farm.get_node("Camera3D") as Camera3D
	_check(world.scene_file_path == WORLD_ASSET and arms.scene_file_path == ARMS_ASSET, "Both views must use the new character")
	_check(fp_camera.cull_mask == 3 and overhead.cull_mask == 5, "View cameras must separate body and arms")
	var world_vertices := _inspect_meshes(world, 4, true)
	var arms_vertices := _inspect_meshes(arms, 2, false)
	_check(arms_vertices > 0 and arms_vertices < world_vertices, "FP asset must contain only part of the body")
	var world_players := _descendants(world, "AnimationPlayer")
	var arms_players := _descendants(arms, "AnimationPlayer")
	var world_skeletons := _descendants(world, "Skeleton3D")
	var arms_skeletons := _descendants(arms, "Skeleton3D")
	_check(world_players.size() == 1 and arms_players.size() == 1 and world_skeletons.size() == 1 and arms_skeletons.size() == 1, "Each view must have one animation player and one skeleton")
	if not _failures.is_empty():
		quit(1)
		return
	var world_animation := world_players[0] as AnimationPlayer
	var arms_animation := arms_players[0] as AnimationPlayer
	var world_skeleton := world_skeletons[0] as Skeleton3D
	player.set_physics_process(false)
	_inspect_clips(world_animation, world_skeleton, false)
	_inspect_clips(arms_animation, arms_skeletons[0] as Skeleton3D, true)
	# Restart gameplay animation after manually sampling the imported clips.
	player.set("_animation_state", "")
	player.set_physics_process(true)
	await _physics_frames(25)
	_check(String(world_animation.current_animation).get_file() == "Idle", "Standing player must play Idle")
	await _capture("farm_idle")
	var origin := player.global_position
	var direction: Vector3 = player.call("_move_dir", Vector2.RIGHT)
	Input.action_press("move_right")
	await _physics_frames(24)
	_check(String(world_animation.current_animation).get_file() == "Walk", "WASD movement must play Walk")
	_check(player.global_position.distance_to(origin) > 0.5, "Input must move the actual player")
	_check((-player.global_basis.z).dot(direction) > 0.95, "Player must face the movement direction")
	var walk_speed := Vector2(player.get_real_velocity().x, player.get_real_velocity().z).length()
	var leg := _find_bone(world_skeleton, "LeftLeg")
	var walking_leg := world_skeleton.get_bone_pose_rotation(leg) if leg >= 0 else Quaternion.IDENTITY
	await _physics_frames(7)
	_check(leg >= 0 and walking_leg.angle_to(world_skeleton.get_bone_pose_rotation(leg)) > 0.03, "Gameplay walking must keep updating leg poses")
	await _capture("farm_walk")
	_check(InputMap.has_action("sprint") and InputMap.has_action("jump"), "Sprint and jump controls must exist")
	Input.action_press("sprint")
	await _physics_frames(24)
	var run_speed := Vector2(player.get_real_velocity().x, player.get_real_velocity().z).length()
	_check(String(world_animation.current_animation).get_file() == "Run", "Sprint input must play Run")
	_check(run_speed > walk_speed * 1.3, "Sprint must increase actual movement speed (walk %.2f, run %.2f)" % [walk_speed, run_speed])
	await _capture("farm_run")
	Input.action_release("sprint")
	Input.action_release("move_right")
	for stop_frame in 24:
		await _physics_frames(1)
		if String(world_animation.current_animation).get_file() == "Idle":
			break
	_check(String(world_animation.current_animation).get_file() == "Idle", "Releasing movement must return to Idle")
	_check(player.is_on_floor(), "Jump check must start grounded")
	var ground_y := player.global_position.y
	var model_y := world.position.y
	var hips := _find_bone(world_skeleton, "Hips")
	var idle_hip_y := _bone_world(world_skeleton, hips).y - ground_y if hips >= 0 else 0.0
	var maximum_jump := 0.0
	var maximum_hip_lift := 0.0
	var left_floor := false
	Input.action_press("jump")
	for frame in range(90):
		await _physics_frames(1)
		if frame == 2:
			Input.action_release("jump")
		maximum_jump = maxf(maximum_jump, player.global_position.y - ground_y)
		if hips >= 0:
			maximum_hip_lift = maxf(maximum_hip_lift, _bone_world(world_skeleton, hips).y - player.global_position.y - idle_hip_y)
		_check(is_equal_approx(world.position.y, model_y), "Body container must not add lift on top of the physics jump")
		if not player.is_on_floor():
			left_floor = true
			_check(String(world_animation.current_animation).get_file() == "Jump", "Airborne player must keep the Jump animation")
		if frame == 15:
			await _capture("farm_jump")
	_check(left_floor and maximum_jump > 0.5, "Jump input must physically raise the player")
	_check(maximum_hip_lift < 0.35, "Animation must not duplicate airborne root lift (extra %.3f m)" % maximum_hip_lift)
	print("CHARACTER_LANDING ground_y=", ground_y, " final_y=", player.global_position.y, " grounded=", player.is_on_floor())
	_check(player.is_on_floor() and absf(player.global_position.y - ground_y) < 0.2, "Jump must land on the same ground")
	_check(String(world_animation.current_animation).get_file() == "Idle", "Landing animation must finish and return to Idle")
	print("CHARACTER_MOVEMENT walk=", walk_speed, " run=", run_speed, " jump_height=", maximum_jump, " extra_hip_lift=", maximum_hip_lift)
	# Toe direction detects a backwards mesh even when the controller yaw is correct.
	var toe_forward := Vector3.ZERO
	var foot_count := 0
	for side in ["Left", "Right"]:
		var toe := _find_bone(world_skeleton, side + "ToeBase")
		var foot := _find_bone(world_skeleton, side + "Foot")
		if toe >= 0 and foot >= 0:
			toe_forward += _bone_world(world_skeleton, toe) - _bone_world(world_skeleton, foot)
			foot_count += 1
	toe_forward.y = 0.0
	_check(foot_count == 2 and toe_forward.normalized().dot(-player.global_basis.z) > 0.5, "Rendered feet must face forward, not backward")
	if "--capture" in OS.get_cmdline_user_args():
		var closeup := Camera3D.new()
		farm.add_child(closeup)
		closeup.cull_mask = 5
		closeup.fov = 40.0
		closeup.global_position = player.global_position + player.global_basis * Vector3(1.5, 1.5, -3.0)
		closeup.look_at(player.global_position + Vector3.UP * 0.8)
		closeup.make_current()
		await _capture("character_closeup")
		closeup.queue_free()
	farm.call("_toggle_view")
	_check(root.get_camera_3d() == fp_camera and world.visible and arms.visible, "FP must show arms while retaining the complete body for shadows")
	await _capture("first_person_idle")
	var yaw_before := player.rotation.y
	Input.action_press("move_right")
	await _physics_frames(15)
	_check(is_equal_approx(player.rotation.y, yaw_before), "FP strafing must not rotate the camera")
	_check(String(arms_animation.current_animation).get_file() == "Walk", "FP locomotion must animate the replacement arms")
	await _capture("first_person_walk")
	Input.action_release("move_right")
	await _physics_frames(10)
	Input.action_press("jump")
	await _physics_frames(3)
	Input.action_release("jump")
	_check(not player.is_on_floor() and String(world_animation.current_animation).get_file() == "Jump", "FP jump must use the physics jump and full-body animation")
	_check(String(arms_animation.current_animation).get_file() == "Idle", "FP jumping must keep the arms relaxed")
	await _capture("first_person_jump")
	await _physics_frames(85)
	_check(player.is_on_floor() and String(world_animation.current_animation).get_file() == "Idle", "FP jump must land and restore Idle")
	farm.call("_toggle_view")
	_check(root.get_camera_3d() == overhead and not arms.visible and world.visible, "Returning to god view must hide FP arms and restore the overhead camera")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("PLAYER_CHARACTER_OK" if _failures.is_empty() else "PLAYER_CHARACTER_FAILED: " + str(_failures.size()))
	quit(0 if _failures.is_empty() else 1)
