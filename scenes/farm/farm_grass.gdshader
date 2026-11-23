shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform vec4 root_color : source_color = vec4(0.35, 0.46, 0.17, 1.0);
uniform vec4 tip_color : source_color = vec4(0.50, 0.62, 0.25, 1.0);
uniform vec4 young_color : source_color = vec4(0.40, 0.53, 0.21, 1.0);
uniform float wind_strength : hint_range(0.0, 0.10) = 0.026;
uniform float wind_speed : hint_range(0.0, 3.0) = 1.0;
uniform vec3 player_position = vec3(0.0, -100.0, 0.0);
varying float blade_height;
varying float blade_variation;
varying vec3 tuft_variation;

void vertex() {
    blade_height = UV.y;
    blade_variation = COLOR.r;
    tuft_variation = INSTANCE_CUSTOM.xyz;
    vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    float phase = world.x * 1.15 + world.z * 0.67 + INSTANCE_CUSTOM.x * 6.283185;
    float time = TIME * wind_speed;
    float broad = sin(world.x * 0.22 + world.z * 0.30 + time * 0.85);
    float sway = sin(phase + time * 1.8) * 0.55 + broad * 0.45;
    float flex = UV.y * UV.y;
    vec2 offset = vec2(sway, sin(phase * 0.8 + time * 1.3) * 0.30) * wind_strength * flex;
    vec2 away = world.xz - player_position.xz;
    float distance_to_player = length(away);
    float press = (1.0 - smoothstep(0.15, 0.70, distance_to_player)) * flex;
    vec2 interaction = away / max(distance_to_player, 0.01) * press * 0.15;
    // Convert the world offset to the rotated/scaled tuft's local coordinate frame.
    VERTEX += (inverse(mat3(MODEL_MATRIX)) * vec3(offset.x + interaction.x, -press * 0.035, offset.y + interaction.y));
    NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.60));
}

void fragment() {
    float gradient = smoothstep(-0.20, 0.94, blade_height);
    vec3 blade = mix(root_color.rgb, tip_color.rgb, gradient);
    blade = mix(blade, young_color.rgb, smoothstep(0.15, 0.95, tuft_variation.z) * 0.40);
    blade *= mix(vec3(1.02, 1.0, 0.96), vec3(0.93, 0.98, 1.04), tuft_variation.y);
    blade *= mix(0.95, 1.04, tuft_variation.z) * mix(0.97, 1.03, blade_variation);
    ALBEDO = blade;
    ROUGHNESS = 0.94;
    BACKLIGHT = blade * 0.18 * gradient;
}
