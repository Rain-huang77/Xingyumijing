extends SceneTree
## Run headless for physics, or with -- --capture for rendered inspections.

const DIR := "res://assets/art/hd2d/farm/mesh/farm_mesh_island_f757/"
const OUTPUT := "res://.godot/qa/farm_island"
var failures: PackedStringArray = []

func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)


func _frames(count: int) -> void:
	for i in range(count):
		await physics_frame
	await process_frame


func _capture(label: String) -> void:
	if not "--capture" in OS.get_cmdline_user_args():
		return
	for i in range(12):
		await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	_check(root.get_texture().get_image().save_png(OUTPUT.path_join(label + ".png")) == OK, "Screenshot " + label)


func _ground(farm: Node3D, x: float, z: float) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(Vector3(x, 20, z), Vector3(x, -10, z))
	query.exclude = [(farm.get_node("Player") as CollisionObject3D).get_rid()]
	return farm.get_world_3d().direct_space_state.intersect_ray(query)


func _run() -> void:
	root.size = Vector2i(1440, 900)
	root.get_node("GameClock").set("paused", true)
	root.get_node("GameClock").set("minute", 540.0)
	_check(change_scene_to_file("res://scenes/farm/farm.tscn") == OK, "Farm loads")
	await process_frame
	await _frames(45)
	var farm := current_scene as Node3D
	var player := farm.get_node("Player") as CharacterBody3D
	player.set_process_unhandled_input(false)
	var spawn := player.global_position
	_check(player.is_on_floor(), "Player starts grounded on the island")
	var terrain := farm.get_node("Ground/Terrain") as Node3D
	_check(terrain.get_node("IslandCollision/CollisionShape3D").shape.backface_collision, "Open beach faces have double-sided collision")
	_check(terrain.scene_file_path == "res://scenes/farm/farm_island.tscn", "New island replaces the old ground")
	var bounds := AABB()
	var first := true
	for node in terrain.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var aabb := mesh.global_transform * mesh.get_aabb()
		bounds = aabb if first else bounds.merge(aabb)
		first = false
		var material := mesh.get_active_material(0) as StandardMaterial3D
		_check(material != null and material.albedo_texture != null, "Island has its PBR base color")
		_check(material != null and material.normal_enabled and material.normal_texture != null, "Island has a normal map")
		_check(material != null and material.roughness_texture != null and material.metallic == 0.0, "Island is rough and nonmetal")
	_check(bounds.size.x > 58 and bounds.size.x < 61 and bounds.size.z > 63 and bounds.size.z < 65, "Island meter scale is correct")
	var camera := farm.get_node("Camera3D") as Camera3D
	var map_bounds: Rect2 = camera.get("_bounds")
	_check(map_bounds.size.x < 70 and map_bounds.size.y < 70, "Sea does not enlarge camera bounds")
	_check(not terrain.is_ancestor_of(farm.get_node("Ocean")), "Sea is separate from terrain bounds")
	print("ISLAND_BOUNDS ", bounds, " CAMERA_BOUNDS ", map_bounds)
	for point in [Vector2(-8,2), Vector2(8,2), Vector2(0,14), Vector2(-15,-8), Vector2(0,24), Vector2(0,26), Vector2(-28,0), Vector2(-20,-24), Vector2(22,20)]:
		var hit := _ground(farm, point.x, point.y)
		_check(not hit.is_empty(), "Ground collision at " + str(point))
		if hit.is_empty(): continue
		_check(hit.collider == terrain.get_node("IslandCollision"), "Sample hits the new island collision")
		player.global_position = hit.position + Vector3.UP * 0.6
		player.velocity = Vector3.ZERO
		await _frames(40)
		_check(player.is_on_floor() and player.global_position.y > -6, "Player lands on island at " + str(point))
		print("ISLAND_LANDING ", point, " at=", player.global_position, " grounded=", player.is_on_floor())
	player.global_position = spawn + Vector3.UP * 0.1
	player.velocity = Vector3.ZERO
	await _frames(20)
	var start := player.global_position
	Input.action_press("move_right")
	await _frames(60)
	Input.action_release("move_right")
	await _frames(5)
	_check(player.global_position.distance_to(start) > 2.5 and player.is_on_floor(), "Overhead movement works on new slopes")
	# Camera follows in idle processing after the physics frame resumes. Give it
	# one complete idle tick before measuring the projected player position.
	await process_frame
	var screen := camera.unproject_position(player.global_position + Vector3.UP * 0.8)
	_check(screen.distance_to(root.get_visible_rect().size * 0.5) < 1.0, "Overhead camera still centers interior player")
	await _capture("farm_overhead")
	farm.call("_toggle_view")
	player.rotation = Vector3.ZERO
	player.get_node("Head").rotation = Vector3.ZERO
	start = player.global_position
	Input.action_press("move_down")
	Input.action_press("sprint")
	# Scheme 1 accelerates from rest, so hold the input long enough to reach
	# the run speed before checking travel distance.
	await _frames(50)
	Input.action_release("move_down")
	Input.action_release("sprint")
	_check(player.global_position.distance_to(start) > 3.0 and player.is_on_floor(), "First person running works on the island")
	var jump_start := player.global_position.y
	Input.action_press("jump")
	await _frames(1)
	Input.action_release("jump")
	await _frames(12)
	_check(player.global_position.y > jump_start + 0.35, "Jump rises above new terrain")
	await _frames(55)
	_check(player.is_on_floor(), "Jump lands on new terrain")
	player.look_at(Vector3(-4,player.global_position.y,-6))
	player.get_node("Head").rotation.x = -0.15
	await _capture("first_person")
	farm.call("_toggle_view")
	# Gameplay and view changes must not recreate the removed field or town entrance.
	for removed in ["Plots", "PlotSelector", "PathToTown", "farm_socket_gate_town"]:
		_check(not farm.has_node(removed), "Removed farm content stays absent: " + removed)
	_check(farm.find_children("farm_socket_plot_*", "", true, false).is_empty(), "No field sockets are regenerated")
	if "--capture" in OS.get_cmdline_user_args():
		farm.get_node("HUD").set("visible", false)
		var overview := Camera3D.new()
		farm.add_child(overview)
		overview.cull_mask = 5
		overview.projection = Camera3D.PROJECTION_ORTHOGONAL
		overview.size = 58.0
		overview.far = 400.0
		overview.global_position = Vector3(60,62,68)
		overview.look_at(Vector3(0,-1,0))
		overview.make_current()
		farm.get_node("WorldEnvironment").environment.fog_enabled = false
		await _capture("island_overview")
		overview.projection = Camera3D.PROJECTION_PERSPECTIVE
		overview.fov = 60
		overview.global_position = Vector3(23,3,29)
		overview.look_at(Vector3(0,-2,19))
		await _capture("shore_materials")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("FARM_ISLAND_OK" if failures.is_empty() else "FARM_ISLAND_FAILED: " + str(failures.size()))
	quit(0 if failures.is_empty() else 1)
