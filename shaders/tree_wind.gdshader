shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

// 树叶顶点风 — 配合 scripts/tree_wind.gd 运行时附加到 树叶_* 网格
// 摆动幅度随顶点到附着原点的距离二次增长，各分块相位错开形成风浪感

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap;
uniform float phase = 0.0;
uniform float wind_strength = 0.045;
uniform float wind_speed = 1.4;
uniform float use_normal = 0.0;
uniform float use_orm = 0.0;

void vertex() {
	float d = length(VERTEX);
	float k = d * d * wind_strength;
	float t = TIME * wind_speed + phase;
	VERTEX.x += sin(t + d * 2.5) * k;
	VERTEX.z += cos(t * 0.77 + d * 1.7) * k * 0.6;
	VERTEX.y += sin(t * 1.31 + d) * k * 0.35;
}

void fragment() {
	vec4 alb = texture(albedo_tex, UV);
	ALBEDO = alb.rgb;
	if (use_normal > 0.5) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = 1.0;
	}
	vec3 orm = texture(orm_tex, UV).rgb;
	ROUGHNESS = mix(0.85, clamp(orm.g, 0.3, 1.0), use_orm);
	METALLIC = mix(0.0, orm.b, use_orm);
}
