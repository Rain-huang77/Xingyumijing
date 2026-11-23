shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, fog_disabled;

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D shore_distance : repeat_disable, filter_linear;
uniform vec3 deep_color : source_color = vec3(0.055, 0.34, 0.43);
uniform vec3 shallow_color : source_color = vec3(0.19, 0.64, 0.59);
uniform vec3 foam_color : source_color = vec3(0.78, 0.91, 0.85);
uniform vec3 horizon_color : source_color = vec3(0.68, 0.81, 0.86);
uniform float storm_amount = 0.0;
uniform float sunset_amount = 0.0;
uniform float sunrise_amount = 0.0;
uniform vec3 sun_direction = vec3(-0.96, 0.025, -0.25);
uniform float sun_angular_radius = 0.010;
uniform vec3 sun_reflection_color : source_color = vec3(1.0, 0.7, 0.3);
uniform float sun_reflection_strength = 0.0;
uniform float wave_strength : hint_range(0.0, 2.0) = 1.0;
uniform float ocean_time = 0.0;
varying vec3 world_position;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0,0.0)), f.x),
		mix(hash(i + vec2(0.0,1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

vec3 wave_component(vec2 p, vec2 direction, float wavelength, float amplitude, float phase) {
	float k = TAU / wavelength;
	float angle = dot(p, direction) * k - sqrt(9.8 * k) * ocean_time + phase;
	float slope = cos(angle) * amplitude * k;
	return vec3(sin(angle) * amplitude, direction * slope);
}

vec3 ocean_waves(vec2 p) {
	vec3 waves = wave_component(p, normalize(vec2(0.9, 0.4)), 18.0, 0.16, 0.3);
	waves += wave_component(p, normalize(vec2(-0.4, 0.9)), 10.5, 0.09, 1.8);
	waves += wave_component(p, normalize(vec2(0.65, -0.76)), 6.0, 0.045, 3.1);
	waves += wave_component(p, normalize(vec2(0.2, 0.98)), 31.0, 0.07, 0.7);
	return waves * wave_strength * (1.0 + storm_amount * 0.55);
}

void vertex() {
	vec3 base = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 waves = ocean_waves(base.xz);
	float shore = textureLod(shore_distance, (base.xz + vec2(36.0)) / 72.0, 0.0).r * 8.0;
	shore += length(base.xz - clamp(base.xz, vec2(-36.0), vec2(36.0)));
	// Calm at the sand, gradual falloff before the distant mesh becomes coarse.
	waves *= smoothstep(0.35, 3.5, shore) * (1.0 - smoothstep(100.0, 190.0, length(base.xz)));
	VERTEX.y += waves.x;
	NORMAL = normalize(vec3(-waves.y, 1.0, -waves.z));
	TANGENT = normalize(vec3(1.0, waves.y, 0.0));
	BINORMAL = normalize(vec3(0.0, waves.z, 1.0));
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float depth = textureLod(depth_texture, SCREEN_UV, 0.0).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	behind.xyz /= behind.w;
	float thickness = max(-behind.z + VERTEX.z, 0.0);
	vec2 p = world_position.xz;
	float shore = texture(shore_distance, (p + vec2(36.0)) / 72.0).r * 8.0;
	shore += length(p - clamp(p, vec2(-36.0), vec2(36.0)));
	float n = noise(p * 0.18 + ocean_time * vec2(0.015, -0.01));
	float wave = sin(p.x * 1.1 + p.y * 0.65 + n * 9.0 + ocean_time * 0.55);
	float ripple = smoothstep(0.96, 1.0, wave) * noise(p * 0.7) * 0.035 * (1.0 - sunrise_amount * 0.95);
	float foam = smoothstep(0.02, 0.08, shore) * (1.0 - smoothstep(0.12, 0.45, shore))
		* (0.5 + noise(p * 2.0 + ocean_time * 0.12) * 0.25);
	float shallow = min(smoothstep(0.2, 6.5, shore), smoothstep(0.0, 5.0, thickness));
	vec3 water = mix(shallow_color, deep_color, shallow);
	water *= 0.95 + 0.10 * n;
	water = mix(water, water * vec3(0.65, 0.78, 0.87), storm_amount * 0.6);
	water = mix(water, water * vec3(1.2, 0.84, 0.85), sunset_amount * 0.4);
	water = mix(water, mix(vec3(0.012, 0.025, 0.034), vec3(0.06, 0.11, 0.09), 1.0 - shallow), sunrise_amount);
	ALBEDO = mix(water + vec3(ripple), foam_color, clamp(foam, 0.0, 0.8));
	float distance_to_eye = length(world_position.xz - CAMERA_POSITION_WORLD.xz);
	float horizon_blend = smoothstep(110.0, 1050.0, distance_to_eye);
	// Far water joins the sky without lighting the nearby island with white haze.
	ALBEDO *= 1.0 - horizon_blend;
	EMISSION = horizon_color * horizon_blend;
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - world_position);
	vec2 to_sea = normalize(world_position.xz - CAMERA_POSITION_WORLD.xz + vec2(0.00001));
	vec2 sun_horizontal = normalize(sun_direction.xz);
	float facing = pow(max(dot(to_sea, sun_horizontal), 0.0), 3.0);
	float view_height = max(to_eye.y, 0.0);
	vec3 dawn_low = mix(vec3(0.016, 0.035, 0.045), vec3(0.25, 0.068, 0.01), 0.15 + facing * 0.85);
	float fresnel = pow(1.0 - clamp(view_height, 0.0, 1.0), 5.0);
	// Retain smooth offshore normals after geometric waves become sub-pixel.
	// Otherwise the dense mesh would appear as a square of rough water on a flat sea.
	vec3 wave_surface = ocean_waves(p) * smoothstep(0.35, 3.5, shore);
	wave_surface.yz *= 1.0 - smoothstep(160.0, 650.0, distance_to_eye);
	vec3 surface_normal = normalize(vec3(-wave_surface.y, 1.0, -wave_surface.z));
	NORMAL = normalize((VIEW_MATRIX * vec4(surface_normal, 0.0)).xyz);
	TANGENT = normalize((VIEW_MATRIX * vec4(1.0, wave_surface.y, 0.0, 0.0)).xyz);
	BINORMAL = normalize((VIEW_MATRIX * vec4(0.0, wave_surface.z, 1.0, 0.0)).xyz);
	vec3 reflected_ray = reflect(-to_eye, surface_normal);
	float crest_light = clamp(0.88 + wave_surface.x * 0.4 + dot(surface_normal, sun_direction) * 0.22, 0.65, 1.3);
	float reflected_warmth = 1.0 - smoothstep(0.0, 0.25, max(reflected_ray.y, 0.0));
	vec3 dawn_reflection = mix(vec3(0.006, 0.014, 0.019), dawn_low, reflected_warmth);
	// The sun's path follows world direction and the viewer, with broken wave glints.
	vec2 across_sun = vec2(-sun_horizontal.y, sun_horizontal.x);
	vec2 wave_uv = vec2(dot(p, across_sun), dot(p, sun_horizontal));
	float fine_wave = noise(wave_uv * vec2(0.8, 8.0) + ocean_time * vec2(0.0, -0.5));
	float detail_fade = 1.0 - smoothstep(30.0, 100.0, distance_to_eye);
	EMISSION = mix(EMISSION, dawn_reflection * fresnel * mix(1.0, 0.94 + fine_wave * 0.12, detail_fade) * crest_light, sunrise_amount);
	float glint_noise = noise(wave_uv * vec2(0.3, 1.6) + ocean_time * vec2(0.15, -0.6));
	float angle = atan(to_sea.x * sun_horizontal.y - to_sea.y * sun_horizontal.x, dot(to_sea, sun_horizontal));
	angle += (glint_noise - 0.5) * 0.012;
	angle += dot(surface_normal.xz, across_sun) * 0.15;
	// A rough sea reflects a spread of facet angles. Keep a broad golden path
	// beneath the finite sun disc, widening toward the viewer.
	float width = sun_angular_radius * 1.5 + 0.012 + view_height * 0.115;
	float path = exp(-pow(angle / width, 2.0));
	float reflected_height = max(reflected_ray.y, 0.0);
	float facet_spread = 0.08 + view_height * 0.32;
	float facet_alignment = exp(-pow((reflected_height - sun_direction.y) / facet_spread, 2.0));
	float near_reach = exp(-max(view_height - sun_direction.y, 0.0) * 2.4);
	float vertical = max(facet_alignment, near_reach * 0.68);
	float bands = noise(wave_uv * vec2(0.6, 14.0) + ocean_time * vec2(0.1, -0.8));
	// Keep a dim continuous path underneath moving bright fragments, instead
	// of two threshold masks erasing almost all of the low-sun reflection.
	float glitter = (0.3 + smoothstep(0.2, 0.8, glint_noise) * 0.7)
		* (0.22 + smoothstep(0.18, 0.72, bands) * 0.78);
	float core = exp(-pow(angle / (width * 0.36), 2.0))
		* max(facet_alignment, near_reach * 0.35);
	float warm_sheen = exp(-pow(angle / 0.18, 2.0)) * exp(-view_height * 11.0);
	EMISSION += sun_reflection_strength * (sun_reflection_color * (path * vertical * (0.18 + glitter * 0.82) * 2.8 + warm_sheen * 0.3)
		+ vec3(5.0, 3.5, 1.0) * core * glitter * 1.25);
	vec2 flow = p * 0.9 + ocean_time * vec2(0.06, -0.04);
	float nx = noise(flow + vec2(0.12,0.0)) - noise(flow - vec2(0.12,0.0));
	float ny = noise(flow + vec2(0.0,0.12)) - noise(flow - vec2(0.0,0.12));
	NORMAL_MAP = normalize(vec3(nx * 0.4, ny * 0.4, 1.0)) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = mix(0.35, 0.15, sunrise_amount);
	ROUGHNESS = mix(mix(0.48, 0.55, sunrise_amount), 0.7, storm_amount);
	METALLIC = 0.0;
	SPECULAR = 0.25 * (1.0 - smoothstep(0.0, 0.2, sunrise_amount));
	// Writing ALPHA keeps the depth-reading transparent pass. Full opacity prevents
	// the orange sky below the horizon from leaking into cold foreground water.
	ALPHA = 1.0;
}
