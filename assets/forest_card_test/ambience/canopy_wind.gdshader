shader_type spatial;
render_mode world_vertex_coords, cull_disabled, depth_prepass_alpha;

uniform sampler2D foliage : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
uniform float sway_distance = 0.0028;
uniform float ground_height = 0.0;

void vertex() {
	float weight = smoothstep(0.035, 0.14, VERTEX.y - ground_height);
	vec2 p = VERTEX.xz;
	float gust = sin(TIME * 1.14 + dot(p, vec2(6.7, -9.1)));
	float flutter = sin(TIME * 2.37 + dot(p, vec2(-26.0, 17.0)));
	float crosswind = sin(TIME * 0.87 + dot(p, vec2(5.2, 8.0)));
	VERTEX.xz += weight * sway_distance * (
		vec2(0.88, 0.42) * (gust + flutter * 0.19) + vec2(-0.2, 0.53) * crosswind
	);
}

void fragment() {
	vec4 texel = texture(foliage, UV);
	ALBEDO = texel.rgb * tint.rgb;
	ROUGHNESS = 0.86;
	SPECULAR = 0.22;
	ALPHA = texel.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
