shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://assets/forest_card_test/duel/other_gods_card/speed_socket_spill.gdshaderinc"

uniform float speed_spill_card_width = 0.054;
varying vec2 speed_spill_position;

void vertex() {
	speed_spill_position = VERTEX.xy / max(speed_spill_card_width, 0.00001);
}

// Gilded rim and bevels of the Other Gods 3D card.
// UV.x runs along the perimeter (0..1); UV.y runs across the edge profile from
// the front face (0.0), across the side wall, to the back face (1.0).

uniform vec3 accent : source_color = vec3(0.86, 0.63, 0.34);
uniform float roughness : hint_range(0.0, 1.0) = 0.32;
uniform float metallic : hint_range(0.0, 1.0) = 0.82;
uniform float emission_energy : hint_range(0.0, 1.0) = 0.26;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform bool cutout_hidden = false;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 345.45));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

void fragment() {
	if (cutout_hidden) {
		discard;
	}
	// Brushed-metal streaks along the edge.
	float streak = hash21(vec2(floor(UV.x * 72.0), floor(UV.y * 140.0)));
	float profile = 1.0 - abs(UV.y * 2.0 - 1.0);
	float chamfer = smoothstep(0.10, 0.24, profile);
	vec3 rim = accent * (0.66 + 0.26 * streak) * mix(1.08, 0.86, chamfer);
	// Dark seam at the middle of the side wall.
	rim *= 1.0 - 0.18 * smoothstep(0.46, 0.5, profile);

	float rr = abs(UV.x - 0.5) * 2.0;
	float breakup = hash21(floor(UV * vec2(180.0, 14.0))) * 0.65 + rr * 0.43;
	float rim_glow = smoothstep(dissolve, dissolve + 0.095, breakup) - smoothstep(dissolve + 0.09, dissolve + 0.19, breakup);
	vec3 dissolve_glow = vec3(0.51, 0.89, 0.76) * rim_glow * smoothstep(0.01, 0.08, dissolve);

	ALBEDO = rim + dissolve_glow;
	EMISSION = rim * emission_energy + dissolve_glow * 1.5;
	// Light reaches the left bevel and shoulder, falling off before the back.
	if (speed_spill_rank > 0 && dissolve <= 0.0) {
		float bounce = speed_socket_spill(speed_spill_position) * (1.0 - smoothstep(0.35, 0.85, UV.y));
		EMISSION += speed_spill_tint.rgb * bounce * (0.38 + rim * 0.36);
	}
	ROUGHNESS = roughness + 0.12 * (streak - 0.5);
	METALLIC = metallic;

	if (dissolve > 0.0 && breakup < dissolve) {
		discard;
	}
}
