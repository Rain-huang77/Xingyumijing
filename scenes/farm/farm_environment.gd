@tool
extends Node3D
## 农场环境统一入口：天空、太阳/月光、距离雾、海面和局部降雨。
## 自动天气由存档中的种子决定；编辑器可独立预览，不推进游戏时间。

enum Weather { AUTO, SUNNY, CLOUDY, OVERCAST, RAIN }
enum Sunset { AUTO, NONE, SOFT, FIRE }

@export_group("时间和预览")
@export var use_game_time := true
@export_range(0.0, 26.0, 0.05) var preview_hour := 6.0
@export var weather: Weather = Weather.AUTO
@export var sunset: Sunset = Sunset.AUTO
@export_group("海边日出")
## 清晨保留冷蓝天空，只在太阳方向形成橙金色低空光带。
@export_range(0.0, 1.0, 0.01) var sunrise_strength := 1.0
@export_range(0.0, 3.0, 0.05) var sun_reflection_strength := 1.4
@export_group("太阳和云光")
## 太阳的视半径，单位弧度；0.01 约为原太阳直径的 1.67 倍。
@export_range(0.003, 0.03, 0.0005) var sun_angular_radius := 0.010
@export_range(0.0, 3.0, 0.05) var cloud_rim_strength := 1.0
@export_group("海浪")
@export_range(0.0, 2.0, 0.05) var wave_strength := 1.0
@export_group("自动天气")
@export_range(1.0, 120.0, 1.0) var transition_seconds := 24.0
@export_range(0.5, 12.0, 0.5) var day_night_transition_seconds := 3.5
@export_range(0.0, 1.0, 0.01) var special_sunset_chance := 0.55
@export_range(0.0, 1.0, 0.01) var fiery_sunset_chance := 0.25
@export_group("场景连接")
@export_node_path("WorldEnvironment") var environment_path := NodePath("../WorldEnvironment")
@export_node_path("DirectionalLight3D") var sun_path := NodePath("../Sun")
@export_node_path("MeshInstance3D") var ocean_path := NodePath("../Ocean")
@export_node_path("Node3D") var player_path := NodePath("../Player")
@export_node_path("Node3D") var cabin_lantern_path := NodePath("../Cabin/DoorLantern")

var weather_seed := 0
var _state := Vector3(0.46, 0.0, 0.0) # 云量、阴天、降雨
var _target_state := Vector3(0.46, 0.0, 0.0)
var _wind := Vector2.ZERO
var _ocean_time := 0.0
var _first_person := false
var _elapsed := 0.0
var _forecast_key := ""
var _forecast := Weather.SUNNY
var _visual_hour := 6.0
var _target_hour := 6.0
var _env: Environment
var _sky: ShaderMaterial
var _sun: DirectionalLight3D
var _ocean: ShaderMaterial
var _rain: GPUParticles3D
var _rain_material: StandardMaterial3D
var _moon: DirectionalLight3D
var _player: Node3D
var _cabin_lantern: Node3D


func _ready() -> void:
	var world := get_node_or_null(environment_path) as WorldEnvironment
	_sun = get_node_or_null(sun_path) as DirectionalLight3D
	_player = get_node_or_null(player_path) as Node3D
	_cabin_lantern = get_node_or_null(cabin_lantern_path) as Node3D
	_rain = get_node_or_null("Rain") as GPUParticles3D
	_moon = get_node_or_null("Moon") as DirectionalLight3D
	if _rain != null and _rain.draw_pass_1 != null:
		_rain.draw_pass_1 = _rain.draw_pass_1.duplicate() as Mesh
		_rain_material = _rain.draw_pass_1.material.duplicate() as StandardMaterial3D
		_rain.draw_pass_1.material = _rain_material
	if world == null or world.environment == null:
		return
	# Each farm instance owns its parameters; preview changes cannot tint other scenes.
	_env = world.environment.duplicate() as Environment
	_env.sky = world.environment.sky.duplicate() as Sky
	_sky = world.environment.sky.sky_material.duplicate() as ShaderMaterial
	_env.sky.sky_material = _sky
	world.environment = _env
	var ocean := get_node_or_null(ocean_path) as MeshInstance3D
	if ocean != null:
		_ocean = ocean.get_active_material(0).duplicate() as ShaderMaterial
		ocean.material_override = _ocean
	if not Engine.is_editor_hint():
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		weather_seed = rng.randi_range(1, 2000000000)
	_resolve_forecast()
	_state = _target_state
	_visual_hour = _hour()
	_target_hour = _visual_hour
	refresh_environment()


func _process(delta: float) -> void:
	if _env == null:
		return
	var clock := get_node_or_null("/root/GameClock")
	var stopped := not Engine.is_editor_hint() and clock != null and bool(clock.get("paused"))
	# A test-time edit can happen while the clock is paused. Keep the visual
	# clock moving toward the edited hour while leaving weather and wave time frozen.
	_target_hour = _hour()
	if not stopped:
		_resolve_forecast()
		_state = _target_state if Engine.is_editor_hint() else _state.move_toward(_target_state, delta / maxf(transition_seconds, 1.0))
	if Engine.is_editor_hint():
		_visual_hour = _target_hour
	else:
		_visual_hour = _smooth_hour(_visual_hour, _target_hour, delta)
		_wind += Vector2(0.0007, -0.00024) * delta
		_ocean_time += delta
	if _ocean != null:
		_ocean.set_shader_parameter("ocean_time", _ocean_time)
	_elapsed += delta
	if _elapsed >= 0.16:
		_elapsed = 0.0
		refresh_environment()
	if is_instance_valid(_rain) and is_instance_valid(_player) and _player.is_inside_tree():
		_rain.global_position = _player.global_position + Vector3.UP * 9.0


func _hour() -> float:
	var clock := get_node_or_null("/root/GameClock")
	if use_game_time and not Engine.is_editor_hint() and clock != null:
		return fposmod(float(clock.get("minute")) / 60.0, 24.0)
	return fposmod(preview_hour, 24.0)


func _smooth_hour(current: float, target: float, delta: float) -> float:
	# Move across midnight using the shortest path, so every dependent light and
	# sky parameter changes together instead of jumping when the clock is edited.
	var difference := fposmod(target - current + 12.0, 24.0) - 12.0
	return fposmod(current + difference * clampf(delta / maxf(day_night_transition_seconds, 0.1), 0.0, 1.0), 24.0)


func _date() -> Vector2i:
	var clock := get_node_or_null("/root/GameClock")
	if not Engine.is_editor_hint() and clock != null:
		return Vector2i(int(clock.get("day")), int(clock.get("season")))
	return Vector2i(1, 0)


func forecast_for(day: int, season: int, period: int) -> int:
	# The opening morning is clear. Later forecasts stay stable across reloads.
	if day == 1 and season == 0 and period == 0:
		return Weather.SUNNY
	var rng := RandomNumberGenerator.new()
	rng.seed = weather_seed + day * 7919 + season * 104729 + period * 15485863
	var roll := rng.randf()
	var rain_chance := [0.18, 0.12, 0.22, 0.14][clampi(season, 0, 3)] as float
	if roll < rain_chance:
		return Weather.RAIN
	if roll < rain_chance + 0.18:
		return Weather.OVERCAST
	if roll < rain_chance + 0.46:
		return Weather.CLOUDY
	return Weather.SUNNY


func sunset_for(day: int, season: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = weather_seed + day * 524287 + season * 8191
	var roll := rng.randf()
	if roll < minf(fiery_sunset_chance, special_sunset_chance):
		return Sunset.FIRE
	if roll < special_sunset_chance:
		return Sunset.SOFT
	return Sunset.NONE


func _weather_state(kind: int) -> Vector3:
	match kind:
		Weather.CLOUDY: return Vector3(0.64, 0.18, 0.0)
		Weather.OVERCAST: return Vector3(0.92, 0.85, 0.0)
		Weather.RAIN: return Vector3(1.0, 1.0, 1.0)
	return Vector3(0.46, 0.0, 0.0)


func _resolve_forecast() -> void:
	var date := _date()
	# Two forecasts per game day, with the afternoon retained after midnight.
	var h := _hour()
	var period := 0 if h >= 6.0 and h < 14.0 else 1
	var key := "%d:%d:%d:%d" % [date.x, date.y, period, weather]
	if key == _forecast_key:
		return
	_forecast_key = key
	_forecast = forecast_for(date.x, date.y, period) if weather == Weather.AUTO else weather
	_target_state = _weather_state(_forecast)


func set_first_person(enabled: bool) -> void:
	_first_person = enabled
	refresh_environment()


func snap_preview() -> void:
	# Also used by visual QA: no game-clock jumps or save writes.
	_forecast_key = ""
	_resolve_forecast()
	_state = _target_state
	_visual_hour = _hour()
	_target_hour = _visual_hour
	refresh_environment()


func refresh_environment() -> void:
	if _env == null or _sky == null or not is_instance_valid(_sun):
		return
	var h := _visual_hour
	var day := smoothstep(5.5, 7.5, h) * (1.0 - smoothstep(18.3, 20.2, h))
	var dusk := smoothstep(16.5, 18.2, h) * (1.0 - smoothstep(19.1, 20.3, h))
	var dawn := smoothstep(5.1, 5.75, h) * (1.0 - smoothstep(6.25, 7.7, h))
	var sunrise := dawn * sunrise_strength * (1.0 - _state.y * 0.95)
	var twilight := maxf(dusk, dawn)
	var date := _date()
	var sunset_kind := sunset_for(date.x, date.y) if sunset == Sunset.AUTO else sunset
	var special := 1.0 if sunset_kind != Sunset.NONE else 0.35
	var fire := dusk * (1.0 if sunset_kind == Sunset.FIRE else 0.0) * (1.0 - _state.y)
	var warm := dusk * special * (1.0 - _state.y * 0.88)
	var top := Color("245fa3").lerp(Color("111c39"), 1.0 - day)
	var horizon := Color("aecedb").lerp(Color("293954"), 1.0 - day)
	top = top.lerp(Color("60527f"), warm * 0.65)
	horizon = horizon.lerp(Color("e6a079"), warm * 0.78)
	horizon = horizon.lerp(Color("ef815a"), fire * 0.62)
	top = top.lerp(Color("546574").lerp(Color("151e30"), 1.0 - day), _state.y * 0.85)
	horizon = horizon.lerp(Color("8f9eaa").lerp(Color("2b384d"), 1.0 - day), _state.y * 0.85)
	var cloud_lit := Color("fff5e3").lerp(Color("536581"), 1.0 - day)
	var cloud_dark := Color("829eb5").lerp(Color("1b2942"), 1.0 - day)
	cloud_lit = cloud_lit.lerp(Color("ffd3a4"), warm).lerp(Color("ff9a60"), fire * 0.82)
	cloud_dark = cloud_dark.lerp(Color("a77791"), warm).lerp(Color("b65b79"), fire * 0.65)
	cloud_lit = cloud_lit.lerp(Color("d6b08a"), sunrise)
	cloud_dark = cloud_dark.lerp(Color("3b5263"), sunrise)
	cloud_lit = cloud_lit.lerp(Color("99a7b3").lerp(Color("394960"), 1.0 - day), _state.y * 0.9)
	cloud_dark = cloud_dark.lerp(Color("596d80").lerp(Color("17263b"), 1.0 - day), _state.y)
	var sun_color := Color("fff0d6").lerp(Color("ffac75"), twilight).lerp(Color("ffb44b"), sunrise)
	# At the 06:00 game start the sun has just cleared the sea horizon.
	var elevation := sin((h - 5.85) / 13.65 * PI) * 62.0
	_sun.rotation_degrees = Vector3(-elevation, lerpf(-105.0, 80.0, clampf((h - 6.0) / 14.0, 0.0, 1.0)), 0.0)
	_sun.light_color = sun_color
	_sun.light_energy = day * smoothstep(-1.0, 8.0, elevation) * 1.18 * (1.0 - _state.y * 0.78)
	_sun.shadow_opacity = 1.0 - _state.y * 0.72
	if is_instance_valid(_moon):
		_moon.light_energy = (1.0 - day) * 0.22 * (1.0 - _state.y * 0.5)
	# Ease the porch lantern on as the sun sets, and off through early dawn.
	# _hour() wraps the game's 24–26h period, so midnight stays illuminated.
	if is_instance_valid(_cabin_lantern):
		var night := maxf(1.0 - smoothstep(5.6, 6.5, h), smoothstep(18.9, 19.7, h))
		_cabin_lantern.call("set_night_amount", night)
	_env.background_energy_multiplier = 1.0
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("b7cbdc").lerp(Color("7f9acb"), 1.0 - day).lerp(Color("b2bac5"), _state.y * 0.5)
	_env.ambient_light_energy = lerpf(0.24, 0.60, day) * (1.0 - _state.y * 0.18)
	_env.ambient_light_color = _env.ambient_light_color.lerp(Color("8cabc0"), sunrise * 0.7)
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.glow_enabled = false
	# Depth fog begins beyond the playable island; it never washes out nearby plots.
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_light_color = horizon.lerp(Color("657e87"), sunrise)
	_env.fog_light_energy = 1.0
	_env.fog_density = 0.65
	_env.fog_depth_begin = lerpf(65.0, 42.0, _state.z) if _first_person else 95.0
	_env.fog_depth_end = lerpf(900.0, 260.0, _state.y)
	_env.fog_depth_curve = 1.5
	_env.fog_sky_affect = 0.0
	_env.fog_aerial_perspective = 0.0
	_env.fog_sun_scatter = 0.0
	_sky.set_shader_parameter("sky_top", top)
	_sky.set_shader_parameter("sky_horizon", horizon)
	_sky.set_shader_parameter("cloud_light", cloud_lit)
	_sky.set_shader_parameter("cloud_shade", cloud_dark)
	_sky.set_shader_parameter("sun_color", sun_color)
	_sky.set_shader_parameter("sun_direction", _sun.global_basis.z)
	_sky.set_shader_parameter("sun_angular_radius", sun_angular_radius)
	_sky.set_shader_parameter("cloud_rim_strength", cloud_rim_strength)
	_sky.set_shader_parameter("daylight", day)
	_sky.set_shader_parameter("twilight", twilight)
	_sky.set_shader_parameter("fire_amount", fire)
	_sky.set_shader_parameter("cloud_cover", _state.x)
	_sky.set_shader_parameter("overcast", _state.y)
	_sky.set_shader_parameter("wind_offset", _wind)
	_sky.set_shader_parameter("sunrise_amount", sunrise)
	if _ocean != null:
		_ocean.set_shader_parameter("wave_strength", wave_strength)
		_ocean.set_shader_parameter("ocean_time", _ocean_time)
		_ocean.set_shader_parameter("horizon_color", horizon)
		_ocean.set_shader_parameter("storm_amount", _state.y)
		_ocean.set_shader_parameter("sunset_amount", warm)
		_ocean.set_shader_parameter("sunrise_amount", sunrise)
		_ocean.set_shader_parameter("sun_direction", _sun.global_basis.z)
		_ocean.set_shader_parameter("sun_angular_radius", sun_angular_radius)
		_ocean.set_shader_parameter("sun_reflection_color", sun_color)
		var morning_reflection := sunrise * (1.0 - smoothstep(0.06, 0.24, _sun.global_basis.z.y) * 0.8)
		_ocean.set_shader_parameter("sun_reflection_strength", sun_reflection_strength * maxf(morning_reflection, warm * 0.65)
			* smoothstep(-0.01, 0.025, _sun.global_basis.z.y) * (1.0 - _state.y))
	if is_instance_valid(_rain):
		_rain.amount_ratio = maxf(_state.z, 0.001)
		_rain.emitting = _state.z > 0.01 and not Engine.is_editor_hint()
		_rain.visible = _state.z > 0.01
		if _rain_material != null:
			_rain_material.albedo_color = Color(0.64, 0.76, 0.85, 0.32).lerp(Color(0.23, 0.32, 0.48, 0.25), 1.0 - day)


func get_save_data() -> Dictionary:
	return {"seed": weather_seed, "cloud": _state.x, "overcast": _state.y,
		"rain": _state.z, "wind_x": _wind.x, "wind_y": _wind.y, "ocean_time": _ocean_time}


func apply_save_data(data: Dictionary) -> void:
	if data.is_empty():
		return
	weather_seed = int(data.get("seed", weather_seed))
	_state = Vector3(clampf(float(data.get("cloud", 0.46)), 0.0, 1.0),
		clampf(float(data.get("overcast", 0.0)), 0.0, 1.0), clampf(float(data.get("rain", 0.0)), 0.0, 1.0))
	_wind = Vector2(float(data.get("wind_x", 0.0)), float(data.get("wind_y", 0.0)))
	_ocean_time = maxf(float(data.get("ocean_time", 0.0)), 0.0)
	_forecast_key = ""
	_resolve_forecast()
	refresh_environment()
