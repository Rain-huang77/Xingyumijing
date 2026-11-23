@tool
extends EditorScenePostImport
## Store Idle's first pose in the imported scene, preserving rest/bind matrices.
## Runtime animation remains controlled by player.gd.

func _post_import(scene: Node) -> Object:
	for node in scene.find_children("*", "AnimationPlayer", true, false):
		var player := node as AnimationPlayer
		var animation: Animation
		for clip in player.get_animation_list():
			if String(clip).get_file() == "Idle":
				animation = player.get_animation(clip)
				break
		if animation == null:
			continue
		var animation_root := player.get_node(player.root_node)
		for track in range(animation.get_track_count()):
			if not animation.track_is_enabled(track):
				continue
			var path := animation.track_get_path(track)
			if path.get_subname_count() != 1:
				continue
			var skeleton := animation_root.get_node_or_null(NodePath(path.get_concatenated_names())) as Skeleton3D
			if skeleton == null:
				continue
			var bone := skeleton.find_bone(path.get_subname(0))
			if bone < 0:
				continue
			match animation.track_get_type(track):
				Animation.TYPE_POSITION_3D:
					skeleton.set_bone_pose_position(bone, animation.position_track_interpolate(track, 0.0))
				Animation.TYPE_ROTATION_3D:
					skeleton.set_bone_pose_rotation(bone, animation.rotation_track_interpolate(track, 0.0))
				Animation.TYPE_SCALE_3D:
					skeleton.set_bone_pose_scale(bone, animation.scale_track_interpolate(track, 0.0))
	return scene
