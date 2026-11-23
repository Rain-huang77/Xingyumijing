shader_type canvas_item;
render_mode unshaded;

uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec2 focus_center = vec2(0.5, 0.53);
uniform vec2 clear_radius = vec2(0.2875, 0.29);
uniform float edge_softness : hint_range(0.05, 0.6) = 0.30;
uniform float blur_amount : hint_range(0.0, 1.0) = 0.06;

void fragment() {
	float radius = length((SCREEN_UV - focus_center) / max(clear_radius, vec2(0.0001)));
	float falloff = smoothstep(1.0, 1.0 + edge_softness, radius);
	// Screen-copy mipmaps supply a smooth blur; retain the unblurred scene in
	// the entire inner ellipse and increase the blur gradually outside it.
	float resolution_scale = 1.0 / (SCREEN_PIXEL_SIZE.y * 900.0);
	float blur_pixels = blur_amount * 32.0 * resolution_scale * falloff;
	float lod = log2(max(blur_pixels, 1.0));
	COLOR = vec4(textureLod(scene_color, SCREEN_UV, lod).rgb, 1.0);
}
