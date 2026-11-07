shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// Plot tiles: project albedo on local XZ (ground plane). Nearest, no mip sample.
// Sprout albedo already includes the seedling — do not extra-mesh a 3D sprout.

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform vec4 albedo_tint : source_color = vec4(1.0);
uniform vec2 plot_size = vec2(0.9);

varying vec2 xz_uv;

void vertex() {
	xz_uv = VERTEX.xz / max(plot_size, vec2(0.001)) + vec2(0.5);
}

void fragment() {
	vec4 c = texture(albedo_tex, xz_uv);
	ALBEDO = c.rgb * albedo_tint.rgb;
	ROUGHNESS = 0.95;
	SPECULAR = 0.05;
	ALPHA = 1.0;
}