// HD2D 像素角色法线贴图受光 shader
// 用法：Sprite3D / QuadMesh 面片挂 ShaderMaterial，
// albedo_tex 放原图，normal_tex 放法线图（Laigter 或距离场生成）。
// 两张贴图建议 Filter=Nearest、Mipmaps=Off（本 shader 的 uniform 提示已强制 Nearest）。
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled,
             diffuse_lambert, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_nearest;
uniform sampler2D normal_tex : filter_nearest;
uniform float normal_strength : hint_range(0.0, 3.0) = 1.0;
uniform float rim_power : hint_range(0.5, 8.0) = 3.0;
uniform float rim_amount : hint_range(0.0, 1.0) = 0.25;
uniform vec3 rim_color : source_color = vec3(1.0, 0.95, 0.85);

// 精灵面片的三根切线轴（世界空间），在顶点阶段取自模型朝向
varying vec3 tangent_x;
varying vec3 tangent_y;
varying vec3 tangent_z;

void vertex() {
	tangent_x = MODEL_NORMAL_MATRIX * vec3(1.0, 0.0, 0.0);
	tangent_y = MODEL_NORMAL_MATRIX * vec3(0.0, 1.0, 0.0);
	tangent_z = MODEL_NORMAL_MATRIX * vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec4 base = texture(albedo_tex, UV);
	if (base.a < 0.5) {
		discard; // 硬边裁剪，保持像素轮廓，同时让投影跟随剪影
	}
	ALBEDO = base.rgb;
	ALPHA = base.a;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;

	// 采样切线空间法线并增强
	vec3 n = texture(normal_tex, UV).xyz * 2.0 - 1.0;
	n.xy *= normal_strength;
	n = normalize(n);

	// 切线空间 → 世界 → 视空间，写入后即受所有 3D 灯光与阴影
	vec3 n_world = normalize(tangent_x * n.x + tangent_y * n.y + tangent_z * n.z);
	NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);

	// 边缘光：勾出轮廓、强化体积（rim_amount 调 0 可关）
	float rim = pow(clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0, 1.0), rim_power);
	EMISSION = rim_color * rim * rim_amount;
}
