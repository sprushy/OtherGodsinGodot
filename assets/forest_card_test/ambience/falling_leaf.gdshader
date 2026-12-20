shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, shadows_disabled;

uniform sampler2D leaf_atlas : source_color, filter_linear_mipmap, repeat_disable;
varying vec2 atlas_cell;
varying float flutter_light;

void vertex() {
	float seed = INSTANCE_CUSTOM.z;
	float turn = INSTANCE_CUSTOM.y * 17.0 + seed * 12.0;
	vec2 point = VERTEX.xy;
	// Rotate the silhouette out of plane so it alternately catches light and turns edge-on.
	VERTEX = vec3(point.x, point.y * sin(turn), point.y * cos(turn));
	float cell = min(floor(seed * 4.0), 3.0);
	atlas_cell = vec2(mod(cell, 2.0), floor(cell * 0.5));
	flutter_light = 0.73 + 0.27 * abs(cos(turn));
}

void fragment() {
	vec4 texel = texture(leaf_atlas, (UV + atlas_cell) * 0.5);
	ALBEDO = texel.rgb * COLOR.rgb * flutter_light;
	EMISSION = ALBEDO * 0.15;
	ROUGHNESS = 0.9;
	SPECULAR = 0.13;
	ALPHA = texel.a * COLOR.a;
	ALPHA_SCISSOR_THRESHOLD = 0.22;
}
