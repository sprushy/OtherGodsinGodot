shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Shared VAT material. A MultiMesh custom vec4 describes each independent strike:
// age in seconds, board-plane distance, scale, and endpoint height delta.
uniform sampler2D position_vat : filter_nearest, repeat_disable;
uniform sampler2D normal_vat : filter_nearest, repeat_disable;
varying float dissolve_amount;

void vertex() {
	float age = INSTANCE_CUSTOM.x;
	float strike_distance = INSTANCE_CUSTOM.y;
	float card_scale = INSTANCE_CUSTOM.z;
	float height_difference = INSTANCE_CUSTOM.w;
	// Continue moving through the settling frames at a slower rate.
	float pose = age < 1.2 ? age * 40.0 : 48.0 + (age - 1.2) * 16.0;
	int frame_index = int(clamp(floor(pose), 0.0, 75.0));
	float anchor_progress = smoothstep(2.0, 23.0, float(frame_index));
	dissolve_amount = smoothstep(2.9, 3.8, age);
	ivec2 pixel = ivec2(floor(UV * vec2(2048.0,380.0)));
	pixel.y += frame_index * 5;
	vec3 p = texelFetch(position_vat, pixel, 0).rgb;
	vec3 n = texelFetch(normal_vat, pixel, 0).rgb * 2.0 - 1.0;
	float baked_anchor = -1.65 + 3.3 * anchor_progress;
	VERTEX = vec3(
		(p.x - baked_anchor) * card_scale + strike_distance * anchor_progress,
		(p.y - 0.19) * card_scale + height_difference * anchor_progress,
		p.z * card_scale
	);
	NORMAL = normalize(n);
	// Prewarm one collapsed instance when the board is mounted, with no visible effect.
	if (age < 0.0) {
		VERTEX = vec3(0.0);
		dissolve_amount = 1.0;
	}
}

void fragment() {
	float noise = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	if (noise < dissolve_amount) {
		discard;
	}
	ALBEDO = vec3(0.005, 0.095, 0.011);
	ROUGHNESS = 0.18;
	SPECULAR = 0.52;
	METALLIC = 0.0;
	EMISSION = ALBEDO * 0.12;
}
