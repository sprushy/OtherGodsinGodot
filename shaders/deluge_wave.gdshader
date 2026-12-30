shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Mantaflow FLIP sim baked to a 56-frame VAT (2048x784, 14 rows per frame).
// Each pose maps the simulated surge across the physical Forest board.
uniform sampler2D position_vat : filter_nearest, repeat_disable;
uniform sampler2D normal_vat : filter_nearest, repeat_disable;
uniform int frame_index = 0;
uniform float travel_start_x = 0.27;
uniform float travel_end_x = -0.27;
uniform float sim_front_start = -2.166;
uniform float sim_front_end = 4.152;
uniform float depth_scale = 0.165;
uniform float height_scale = 0.15;
uniform float dissolve = 0.0;
uniform float time = 0.0;

varying vec3 v_local;
varying float v_foam;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void vertex() {
	ivec2 pixel = ivec2(floor(UV * vec2(2048.0, 784.0)));
	pixel.y += frame_index * 14;
	vec3 p = texelFetch(position_vat, pixel, 0).rgb;
	vec3 n = texelFetch(normal_vat, pixel, 0).rgb * 2.0 - 1.0;
	float t = (p.x - sim_front_start) / (sim_front_end - sim_front_start);
	vec3 local = vec3(
		mix(travel_start_x, travel_end_x, t),
		p.y * height_scale,
		p.z * depth_scale
	);
	VERTEX = local;
	// Non-uniform scale (and the X mirror) transforms normals by the inverse scale.
	float scale_x = (travel_end_x - travel_start_x) / (sim_front_end - sim_front_start);
	vec3 mapped_n = vec3(n.x / scale_x, n.y / height_scale, n.z / depth_scale);
	NORMAL = normalize(mapped_n);
	v_local = local;
	float crest = clamp((p.y * height_scale) / 0.24, 0.0, 1.0);
	float slope = 1.0 - clamp(n.y, 0.0, 1.0);
	v_foam = crest * (0.25 + 0.75 * slope);
}

void fragment() {
	// Dither fade so the wet surface keeps proper depth ordering and dissolves
	// cleanly back to the board without enabling blended transparency.
	float dither = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	if (dither < dissolve) {
		discard;
	}
	vec3 deep = vec3(0.006, 0.040, 0.056);
	vec3 water_mid = vec3(0.018, 0.105, 0.130);
	vec3 crest_tint = vec3(0.105, 0.380, 0.420);
	vec3 foam_col = vec3(0.82, 0.94, 0.96);

	vec2 flow_uv = vec2(v_local.x * 34.0 - time * 1.35, v_local.z * 27.0 + time * 0.22);
	float n1 = value_noise(flow_uv);
	float n2 = value_noise(flow_uv * 2.25 + vec2(3.1, time * 0.55));
	float streak = value_noise(vec2(v_local.x * 17.0 - time * 2.3, v_local.z * 58.0));
	float height_fill = clamp(v_local.y * 5.4, 0.0, 1.0);
	vec3 water = mix(deep, water_mid, smoothstep(0.02, 0.16, v_local.y));
	water = mix(water, crest_tint, smoothstep(0.10, 0.24, v_local.y) * 0.72);

	float foam_mix = n1 * 0.48 + n2 * 0.28 + streak * 0.24;
	float crest_foam = smoothstep(0.50, 0.78, foam_mix + height_fill * 0.32 + v_foam * 0.22);
	float streak_foam = smoothstep(0.78, 0.94, streak + height_fill * 0.22) * smoothstep(0.04, 0.14, v_local.y);
	float foam = clamp(crest_foam * 0.9 + streak_foam * 0.75 + v_foam * smoothstep(0.62, 0.86, n2), 0.0, 1.0);

	ALBEDO = mix(water, foam_col, foam * 0.92);
	ROUGHNESS = mix(0.15, 0.56, foam);
	SPECULAR = 0.62;
	METALLIC = 0.0;
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.6);
	EMISSION = mix(water * 0.52, foam_col * 0.34, foam);
	EMISSION += vec3(0.045, 0.20, 0.22) * rim * (1.0 - foam * 0.55);
}
