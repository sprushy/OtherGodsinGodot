shader_type spatial;
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_front, shadows_disabled;

#include "res://assets/forest_card_test/duel/other_gods_card/stealth/fog_cursor_brush.gdshaderinc"

uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D smoke_texture : filter_linear, repeat_disable;
uniform sampler2D cloud_texture : filter_linear, repeat_enable;
uniform vec3 half_box;
uniform vec2 card_size;
uniform float box_height;
uniform float amount = 0.0;
uniform float motion = 0.0;
uniform float silver_magic = 0.0;

varying vec3 local_exit;
varying flat mat4 view_to_box;

void vertex() {
	local_exit = VERTEX;
	view_to_box = inverse(MODELVIEW_MATRIX);
}

vec3 point_in_box(vec2 uv, float depth, mat4 inv_projection) {
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv, depth) * 2.0 - 1.0;
	#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, depth);
	#endif
	vec4 point = view_to_box * inv_projection * vec4(ndc, 1.0);
	return point.xyz / point.w;
}

float smoke_density(vec3 p, vec2 half_card) {
	if (p.z <= -0.15 || p.z >= 0.56) {
		return 0.0;
	}
	vec2 corner = abs(p.xy) - half_card + vec2(0.060);
	float edge = length(max(corner, vec2(0.0))) + min(max(corner.x, corner.y), 0.0) - 0.060;
	if (edge < -0.25 || edge > 0.30) {
		return 0.0;
	}
	float along = atan(p.y / half_card.y, p.x / half_card.x);
	float height = p.z;
	float turn = along * 4.0 - motion * 1.20 + height * 11.0;

	// A shallow bank hugs the rectangular perimeter. Higher wisps roll out
	// from that bank as they rise, varying around the sides and corners.
	float bank_center = 0.040 + 0.025 * sin(along * 5.0 + motion * 0.74);
	float bank_distance = (edge - bank_center) / 0.078;
	float ground = exp(-bank_distance * bank_distance)
		* smoothstep(-0.15, -0.035, height) * (1.0 - smoothstep(0.065, 0.19, height));
	float crest_center = 0.014 + 0.23 * max(height, 0.0) + 0.075 * sin(turn);
	float crest_distance = (edge - crest_center) / 0.061;
	float crest = exp(-crest_distance * crest_distance)
		* smoothstep(-0.025, 0.17, height) * (1.0 - smoothstep(0.30, 0.56, height));
	float gaps = smoothstep(-0.76, 0.64, sin(along * 5.0 + height * 4.8 - motion * 1.03));

	vec2 smoke_uv = vec2(fract(along * 0.4775 + motion * 0.028 + 0.06 * sin(turn)),
		0.87 - height * 1.43 + edge * 0.48);
	float smoke = textureLod(smoke_texture, smoke_uv, 0.0).a;
	float cloud = textureLod(cloud_texture, p.xy * 1.46 + vec2(height * 0.9, motion * 0.052), 0.0).r;
	float density = ground * (0.22 + 0.56 * cloud + 0.16 * smoke)
		+ crest * gaps * (0.37 + 1.14 * smoke + 0.36 * cloud);
	return density * (1.0 - smoothstep(0.24, 0.30, edge));
}

void fragment() {
	if (amount <= 0.001) {
		discard;
	}
	vec3 start = point_in_box(SCREEN_UV, 1.0, INV_PROJECTION_MATRIX);
	vec3 to_exit = local_exit - start;
	float exit_distance = length(to_exit);
	vec3 ray = to_exit / max(exit_distance, 0.00001);
	vec3 safe_ray = ray + vec3(0.000001);
	vec3 bounds = max((-half_box - start) / safe_ray, (half_box - start) / safe_ray);
	vec3 near_bounds = min((-half_box - start) / safe_ray, (half_box - start) / safe_ray);
	float enter = max(0.0, max(near_bounds.x, max(near_bounds.y, near_bounds.z)));
	float leave = min(exit_distance, min(bounds.x, min(bounds.y, bounds.z)));
	float depth = textureLod(scene_depth, SCREEN_UV, 0.0).r;
	if (depth > 0.000001) {
		vec3 surface = point_in_box(SCREEN_UV, depth, INV_PROJECTION_MATRIX);
		leave = min(leave, dot(surface - start, ray));
	}
	if (leave <= enter) {
		discard;
	}

	vec3 brush = fog_cursor_brush(SCREEN_UV);
	float transmission = 1.0 - smoothstep(0.0, 0.92, brush.z);
	if (transmission <= 0.001) {
		discard;
	}
	vec2 displacement = brush.xy * 0.28 / brush_screen_scale;
	vec3 pushed = vec3(0.0);
	if (dot(displacement, displacement) > 0.0000000001) {
		pushed = point_in_box(SCREEN_UV - displacement, FRAGCOORD.z, INV_PROJECTION_MATRIX)
			- point_in_box(SCREEN_UV, FRAGCOORD.z, INV_PROJECTION_MATRIX);
	}
	const int STEPS = 22;
	float inverse_width = 1.0 / card_size.x;
	float step_size = (leave - enter) * inverse_width / float(STEPS);
	vec3 step_vector = ray * step_size;
	vec3 sample_position = (start + ray * enter + vec3(0.0, 0.0, box_height)) * inverse_width + step_vector * 0.5;
	vec3 sample_offset = pushed * inverse_width;
	vec2 half_card = card_size * (0.5 * inverse_width);
	float column = 0.0;
	float upper_column = 0.0;
	for (int i = 0; i < STEPS; i++) {
		float density = smoke_density(sample_position + sample_offset, half_card);
		column += density;
		upper_column += density * clamp(sample_position.z * 2.0, 0.0, 1.0);
		sample_position += step_vector;
	}
	float light = upper_column / max(column, 0.0001 / transmission);
	ALBEDO = mix(vec3(0.39, 0.46, 0.54), vec3(0.73, 0.81, 0.87), light);
	ALBEDO = mix(ALBEDO, mix(vec3(0.65, 0.72, 0.80), vec3(0.96, 0.98, 1.0), light), silver_magic);
	ALPHA = 1.0 - exp(-column * step_size * transmission * 5.3 * amount);
}
