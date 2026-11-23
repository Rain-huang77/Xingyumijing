shader_type sky;
render_mode use_half_res_pass;

uniform sampler3D cloud_noise : repeat_enable, filter_linear;
uniform vec3 sky_top : source_color = vec3(0.14, 0.43, 0.76);
uniform vec3 sky_horizon : source_color = vec3(0.67, 0.83, 0.88);
uniform vec3 cloud_light : source_color = vec3(1.0, 0.97, 0.89);
uniform vec3 cloud_shade : source_color = vec3(0.48, 0.62, 0.72);
uniform vec3 sun_color : source_color = vec3(1.0, 0.82, 0.53);
uniform vec3 sun_direction = vec3(-0.4, 0.6, -0.6);
uniform float sun_angular_radius : hint_range(0.003, 0.03, 0.0005) = 0.010;
uniform float cloud_rim_strength : hint_range(0.0, 3.0, 0.05) = 1.0;
uniform float daylight = 1.0;
uniform float twilight = 0.0;
uniform float fire_amount = 0.0;
uniform float sunrise_amount = 0.0;
uniform float cloud_cover = 0.46;
uniform float overcast = 0.0;
uniform vec2 wind_offset = vec2(0.0);

float cloud_hash(float p) {
	return fract(sin(p * 127.1 + 311.7) * 43758.5453);
}

float soft_union(float a, float b, float k) {
	float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
	return mix(b, a, h) - k * h * (1.0 - h);
}

float ellipse(vec2 p, vec2 center, vec2 radius) {
	return (length((p - center) / radius) - 1.0) * min(radius.x, radius.y);
}

float cloud_shape(vec2 p, float seed) {
	float d = ellipse(p, vec2(-0.64, -0.18), vec2(0.46, 0.28));
	d = soft_union(d, ellipse(p, vec2(-0.40, 0.01 + seed * 0.12), vec2(0.29, 0.36)), 0.05);
	d = soft_union(d, ellipse(p, vec2(-0.14, 0.26), vec2(0.28, 0.43 + seed * 0.12)), 0.06);
	d = soft_union(d, ellipse(p, vec2(0.14, 0.16 - seed * 0.15), vec2(0.30, 0.43)), 0.05);
	d = soft_union(d, ellipse(p, vec2(0.43, -0.01), vec2(0.30, 0.32 + seed * 0.10)), 0.04);
	d = soft_union(d, ellipse(p, vec2(0.76, -0.18), vec2(0.30, 0.23)), 0.04);
	d = soft_union(d, ellipse(p, vec2(0.0, -0.22), vec2(0.85, 0.21)), 0.05);
	return d;
}

vec3 puff_surface(vec2 p, vec2 center, vec2 radius, float depth) {
	vec2 q = (p - center) / radius;
	float inside = max(1.0 - dot(q, q), 0.0);
	float z = sqrt(inside) * depth;
	vec2 slope = -q / radius * depth / sqrt(max(inside, 0.07));
	return vec3(slope, z);
}

vec3 cloud_surface(vec2 p, float seed) {
	vec3 surface = vec3(0.0);
	float weight_sum = 0.0;
	for (int j = 0; j < 6; j++) {
		float x = -0.70 + float(j) * 0.28;
		float variation = cloud_hash(float(j) + seed * 11.0);
		vec3 puff = puff_surface(p, vec2(x, -0.12 + sin(float(j) * 0.62) * 0.17),
			vec2(0.36, 0.31 + variation * 0.24), 0.24 + variation * 0.12);
		float weight = pow(max(puff.z, 0.0), 4.0);
		surface += puff * weight;
		weight_sum += weight;
	}
	return surface / max(weight_sum, 0.00001);
}

vec4 clouds(vec3 ray) {
	if (ray.y < 0.0) { return vec4(0.0); }
	float azimuth = atan(ray.z, ray.x);
	float elevation = asin(clamp(ray.y, 0.0, 1.0));
	vec3 sum = vec3(0.0);
	float alpha = 0.0;
	// Broad, soft cumulus silhouettes. Two distant layers avoid low geometry
	// crossing the player camera, and preserve a readable stylized outline.
	for (int i = 0; i < 15; i++) {
		float seed = cloud_hash(float(i) + 1.0);
		bool high_layer = i >= 9;
		float angle = float(i) * 2.39996 + wind_offset.x * 12.0;
		float center_height = high_layer ? 0.34 + seed * 0.24 : 0.07 + seed * 0.065;
		float dx = mod(azimuth - angle + PI, TAU) - PI;
		vec2 size = high_layer ? vec2(0.17, 0.10) : vec2(0.17 + seed * 0.12, 0.14 + seed * 0.07);
		vec2 p = vec2(dx, elevation - center_height) / size;
		float mirror = seed > 0.5 ? -1.0 : 1.0;
		p.x *= mirror;
		if (abs(p.x) > 1.35 || abs(p.y) > 1.2) { continue; }
		float presence = smoothstep(seed * 0.46, seed * 0.46 + 0.12, cloud_cover - (high_layer ? 0.21 : 0.04));
		if (high_layer) { presence = smoothstep(0.3, 0.7, cloud_cover) * (0.65 + seed * 0.35); }
		// Keep scattered opaque clouds at dawn, so they can occlude the sun and
		// receive warm edges. Fading the whole layer used to erase all lighting.
		float sun_azimuth = atan(sun_direction.z, sun_direction.x);
		float sun_gap = abs(mod(angle - sun_azimuth + PI, TAU) - PI);
		float dawn_presence = step(high_layer ? 0.68 : 0.30, seed);
		// Leave an opening around the sunrise. Remove selected clusters rather
		// than making their entire body transparent in front of the solar disc.
		dawn_presence *= high_layer ? smoothstep(0.14, 0.26, sun_gap) : smoothstep(0.34, 0.50, sun_gap);
		presence *= mix(1.0, dawn_presence, sunrise_amount * (1.0 - overcast));
		float d = cloud_shape(p, seed);
		float detail = textureLod(cloud_noise, vec3(p * 0.85, seed), 0.0).r;
		float fine = textureLod(cloud_noise, vec3(p * 2.6, seed + 0.37), 0.0).r;
		d += (detail - 0.5) * 0.15 + (fine - 0.5) * 0.045;
		float a = (1.0 - smoothstep(-0.025, 0.035, d)) * presence;
		vec3 surface = cloud_surface(p, seed);
		vec3 normal = normalize(vec3(-surface.xy, 1.0));
		vec3 center_ray = vec3(cos(angle) * cos(center_height), sin(center_height), sin(angle) * cos(center_height));
		vec3 tangent_right = vec3(-sin(angle), 0.0, cos(angle));
		vec3 tangent_up = vec3(-cos(angle) * sin(center_height), cos(center_height), -sin(angle) * sin(center_height));
		vec3 local_sun = normalize(vec3(dot(sun_direction, tangent_right) * mirror,
			dot(sun_direction, tangent_up), -dot(sun_direction, center_ray)));
		vec2 light_across = local_sun.xy;
		float projected_light = length(light_across);
		vec2 light_direction = light_across / max(projected_light, 0.0001);
		// The surface normal gives broad shading. The outline normal determines
		// which side of a lobe receives grazing sunlight, including mirrored clouds.
		float epsilon = 0.015;
		vec2 edge_gradient = vec2(
			cloud_shape(p + vec2(epsilon, 0.0), seed) - cloud_shape(p - vec2(epsilon, 0.0), seed),
			cloud_shape(p + vec2(0.0, epsilon), seed) - cloud_shape(p - vec2(0.0, epsilon), seed));
		vec2 edge_normal = normalize(edge_gradient + vec2(0.00001));
		float edge_facing = dot(edge_normal, light_direction);
		float optical_depth = (0.75 + seed * 0.6) * (0.7 + detail * 0.6);
		float sunward_density = max(-cloud_shape(p + light_direction * 0.18, seed), 0.0)
			+ max(-cloud_shape(p + light_direction * 0.42, seed), 0.0) * 0.45;
		float self_shadow = exp(-sunward_density * optical_depth * 2.8);
		float direct = max(dot(normal, local_sun), 0.0) * self_shadow;
		float sun_visible = smoothstep(-0.03, 0.045, sun_direction.y);
		float lighting = max(daylight, twilight * sun_visible) * (1.0 - overcast * 0.82);
		float top_fill = smoothstep(-0.42, 0.60, p.y) * 0.13;
		float body_light = clamp(0.11 + top_fill + direct * lighting * 0.7 + detail * 0.1, 0.0, 1.0);
		vec3 tint = mix(cloud_shade, cloud_light, body_light);
		// Keep the rim just inside the silhouette. An outside plateau and a
		// minimum edge brightness previously made every contour glow uniformly.
		float outline = exp(-abs(d + 0.012) * (48.0 + optical_depth * 16.0));
		float edge_light = pow(smoothstep(-0.05, 0.85, edge_facing), 1.5);
		float angular_sun_separation = length(ray - sun_direction);
		float forward_scatter = exp(-angular_sun_separation * angular_sun_separation * 6.0);
		float thin_transmission = exp(-max(-d, 0.0) * optical_depth * 12.0)
			* exp(-optical_depth * 0.45);
		// These are virtual atmospheric distances, not distance to the sun. Cloud
		// depth and haze weaken distant rims; sunlight remains a parallel source.
		float virtual_distance = high_layer ? 1900.0 + seed * 1400.0 : 650.0 + seed * 900.0;
		float atmosphere = exp(-virtual_distance * 0.00012);
		float rim = outline * edge_light * (0.12 + forward_scatter * 1.25)
			* thin_transmission * (0.4 + fine * 0.7) * atmosphere;
		tint += sun_color * rim * cloud_rim_strength * lighting * (0.9 + twilight * 0.4 + fire_amount * 0.15);
		float distance_haze = (1.0 - atmosphere) * 0.35;
		tint = mix(tint, mix(sky_horizon, sky_top, clamp(center_height, 0.0, 1.0)), distance_haze);
		sum = sum * (1.0 - a) + tint * a;
		alpha = alpha + (1.0 - alpha) * a;
	}
	// A continuous high ceiling builds gradually as the weather turns overcast.
	float ceiling_noise = textureLod(cloud_noise, ray * 1.8 + vec3(wind_offset, 0.0), 0.0).r;
	float ceiling = overcast * smoothstep(0.0, 0.10, ray.y) * 0.98;
	vec3 storm = mix(cloud_shade, cloud_light, 0.28 + ceiling_noise * 0.3);
	sum = sum * (1.0 - ceiling) + storm * ceiling;
	alpha = alpha + (1.0 - alpha) * ceiling;
	return vec4(sum, alpha);
}

vec3 sunrise_gradient(vec3 ray) {
	float facing = pow(max(dot(normalize(ray.xz + vec2(0.00001)), normalize(sun_direction.xz)), 0.0), 3.0);
	vec3 low = mix(vec3(0.025, 0.055, 0.075), vec3(0.60, 0.14, 0.018), 0.3 + facing * 0.7);
	vec3 middle = mix(vec3(0.035, 0.065, 0.085), vec3(0.12, 0.16, 0.15), facing);
	vec3 color = mix(low, middle, smoothstep(0.0, 0.16, max(ray.y, 0.0)));
	color = mix(color, vec3(0.009, 0.038, 0.068), smoothstep(0.07, 0.43, max(ray.y, 0.0)));
	float sun_azimuth = acos(clamp(dot(normalize(ray.xz + vec2(0.00001)), normalize(sun_direction.xz)), -1.0, 1.0));
	float gold = exp(-sun_azimuth * sun_azimuth / 0.025) * exp(-pow((ray.y - 0.025) / 0.085, 2.0));
	color += vec3(0.55, 0.20, 0.015) * gold;
	return color;
}

float star_hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

void sky() {
	vec3 ray = normalize(EYEDIR);
	if (AT_HALF_RES_PASS) {
		vec4 cloud = clouds(ray);
		COLOR = cloud.rgb;
		ALPHA = cloud.a;
	} else {
		float elevation = pow(clamp(ray.y, 0.0, 1.0), 0.48);
		vec3 color = mix(sky_horizon, sky_top, elevation);
		color = mix(color, sky_horizon * 0.68, smoothstep(0.0, 0.65, -ray.y));
		color = mix(color, sunrise_gradient(ray), sunrise_amount);
		float alignment = max(dot(ray, sun_direction), 0.0);
		float glow = pow(alignment, 14.0) * 0.17 + pow(alignment, 80.0) * 0.12;
		float sun_visibility = smoothstep(-0.014, 0.004, sun_direction.y) * (1.0 - overcast);
		float angular_distance = length(ray - sun_direction);
		float disk = 1.0 - smoothstep(sun_angular_radius * 0.95, sun_angular_radius * 1.05, angular_distance);
		float halo = exp(-angular_distance * 55.0) * 2.5 + exp(-angular_distance * 180.0) * 10.0;
		color += sun_color * glow * daylight * (1.0 - sunrise_amount) * (1.0 - overcast * 0.9);
		color += vec3(1.0, 0.35, 0.025) * halo * sunrise_amount * sun_visibility;
		color += mix(sun_color * 5.0, vec3(16.0, 10.0, 3.0), sunrise_amount) * disk * sun_visibility;
		// Small stable stars and a softly lit moon; neither appears in daytime.
		vec3 cell = floor(ray * 430.0);
		float star = smoothstep(0.9984, 0.9998, star_hash(cell));
		float star_shape = pow(max(0.0, 1.0 - length(fract(ray * 430.0) - 0.5) * 2.0), 3.0);
		color += vec3(0.68, 0.78, 1.0) * star * star_shape * (1.0 - daylight) * (1.0 - sunrise_amount) * smoothstep(0.02, 0.2, ray.y);
		vec3 moon_direction = normalize(vec3(0.35, 0.48, 0.55));
		float moon = smoothstep(0.99947, 0.99965, dot(ray, moon_direction));
		float moon_glow = pow(max(dot(ray, moon_direction), 0.0), 160.0) * 0.045;
		color += vec3(0.65, 0.77, 0.94) * (moon + moon_glow) * (1.0 - daylight) * (1.0 - sunrise_amount) * (1.0 - overcast * 0.8);
		vec4 cloud;
		if (AT_CUBEMAP_PASS) {
			float reflected_cover = cloud_cover * 0.28;
			cloud = vec4(mix(cloud_shade, cloud_light, elevation) * reflected_cover, reflected_cover);
		} else {
			cloud = HALF_RES_COLOR;
		}
		COLOR = color * (1.0 - cloud.a) + cloud.rgb;
	}
}
