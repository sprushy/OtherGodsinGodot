shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://assets/forest_card_test/duel/other_gods_card/stealth/living_stealth.gdshaderinc"
#include "res://assets/forest_card_test/duel/other_gods_card/mummu_art_motion.gdshaderinc"
#include "res://assets/forest_card_test/duel/other_gods_card/mummu_cutout.gdshaderinc"
#include "res://assets/forest_card_test/duel/other_gods_card/speed_socket_spill.gdshaderinc"

// Front face of the Other Gods 3D card.
// - `face` is the SubViewport composite rendered by other_gods_card_face.gd.
// - Lit PBR response with an analytic relief normal: embossed plaques, border
//   trim, framed art recess and luminance emboss of the composite artwork.
// - Matte printed art window (no specular veil) so the illustration stays
//   vibrant when the card lies flat and faces the camera.
// - No foil: the rainbow foil layer was removed; the card is plain lit stock.
// - Keeps the crack / dissolve uniforms of duel_card_surface.gdshader so the
//   duel's glass destruction and fracture effects still drive this material.

uniform sampler2D face : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// Optional premultiplied detail overlay used by the speed comparison viewer.
uniform sampler2D speed_preview_panel_texture : source_color, filter_linear, repeat_disable;
uniform bool speed_preview_panels_enabled = false;
uniform vec4 speed_preview_panel_uv_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float speed_preview_panel_level_height = 0.0;
uniform sampler2D printed_artwork : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D cutout_mask : filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool cutout_enabled = false;
uniform vec4 printed_uv_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 printed_ink : source_color = vec4(0.03, 0.04, 0.05, 1.0);
uniform bool flat_face = false;
uniform bool printed_bevel = false;
uniform float card_corner_ratio = 0.06;
uniform bool has_printed_artwork = false;
uniform bool high_resolution_preview = false;
uniform float roughness : hint_range(0.0, 1.0) = 0.55;
uniform float metallic : hint_range(0.0, 1.0) = 0.05;
uniform float emission_energy : hint_range(0.0, 2.0) = 0.62;
uniform float relief_strength : hint_range(0.0, 12.0) = 6.0;
uniform float emboss_amount : hint_range(0.0, 0.6) = 0.22;
uniform float crack : hint_range(0.0, 1.0) = 0.0;
uniform bool crack_to_edges = false;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
// Full-art illustration with no built-in plaques or trim.
uniform bool art_only = false;

// Composite layout, mirrored from other_gods_card_face.gd (512 x 828 canvas).
const vec2 CANVAS = vec2(512.0, 828.0);
const float CARD_ASPECT = 1.61803398875;
const vec2 FACE_SCALE = vec2(0.84, 1.2);
const vec2 IMPACT_POINT = vec2(0.467, 0.443);

// The main fractures run from the impact past the edges of the card face.
const vec2 JOINTS[39] = vec2[](
	IMPACT_POINT,
	vec2(0.415, 0.343), vec2(0.329, 0.251), vec2(0.167, 0.145), vec2(-0.045, 0.089),
	vec2(0.482, 0.310), vec2(0.531, 0.194), vec2(0.489, 0.087), vec2(0.500, -0.035),
	vec2(0.554, 0.384), vec2(0.647, 0.371), vec2(0.767, 0.272), vec2(0.932, 0.229), vec2(1.035, 0.243),
	vec2(0.590, 0.503), vec2(0.713, 0.542), vec2(0.798, 0.654), vec2(1.035, 0.710),
	vec2(0.525, 0.561), vec2(0.558, 0.711), vec2(0.518, 0.819), vec2(0.552, 1.035),
	vec2(0.395, 0.551), vec2(0.331, 0.664), vec2(0.196, 0.766), vec2(0.012, 0.812), vec2(-0.033, 0.869),
	vec2(0.350, 0.462), vec2(0.218, 0.411), vec2(0.115, 0.449), vec2(-0.030, 0.462),
	vec2(0.444, 0.405), vec2(0.514, 0.425), vec2(0.499, 0.506), vec2(0.422, 0.484),
	vec2(0.245, 0.332), vec2(0.410, 0.690), vec2(0.650, 0.834), vec2(0.715, 0.412)
);
const ivec2 FRACTURES[56] = ivec2[](
	ivec2(0, 1), ivec2(1, 2), ivec2(2, 3), ivec2(3, 4),
	ivec2(0, 5), ivec2(5, 6), ivec2(6, 7), ivec2(7, 8),
	ivec2(0, 9), ivec2(9, 10), ivec2(10, 11), ivec2(11, 12), ivec2(12, 13),
	ivec2(0, 14), ivec2(14, 15), ivec2(15, 16), ivec2(16, 17),
	ivec2(0, 18), ivec2(18, 19), ivec2(19, 20), ivec2(20, 21),
	ivec2(0, 22), ivec2(22, 23), ivec2(23, 24), ivec2(24, 25), ivec2(25, 26),
	ivec2(0, 27), ivec2(27, 28), ivec2(28, 29), ivec2(29, 30),
	// Cross fractures and short splinters split the main sections into irregular shards.
	ivec2(31, 5), ivec2(31, 27), ivec2(32, 5), ivec2(32, 14),
	ivec2(33, 14), ivec2(33, 22), ivec2(34, 18), ivec2(34, 27),
	ivec2(1, 6), ivec2(2, 35), ivec2(35, 28), ivec2(28, 23),
	ivec2(27, 23), ivec2(23, 36), ivec2(36, 19), ivec2(19, 15),
	ivec2(6, 11), ivec2(10, 38), ivec2(38, 15), ivec2(38, 11),
	ivec2(7, 3), ivec2(24, 20), ivec2(20, 37), ivec2(37, 16),
	ivec2(36, 20), ivec2(3, 29)
);

float sd_round_rect(vec2 p, vec2 center, vec2 half_size, float radius) {
	vec2 q = abs(p - center) - (half_size - vec2(radius));
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
}

float sd_rect(vec2 p, vec2 center, vec2 half_size) {
	vec2 q = abs(p - center) - half_size;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
}

float plate(float sdf) {
	return 1.0 - smoothstep(-1.4, 1.4, sdf);
}

float ridge(float sdf, float width) {
	return 1.0 - smoothstep(width * 0.5, width * 0.5 + 1.6, abs(sdf));
}

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
vec3 face_srgb_to_linear(vec3 srgb) {
	return mix(srgb / 12.92, pow((srgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), srgb));
}

vec3 face_linear_to_srgb(vec3 linear_color) {
	return mix(linear_color * 12.92, 1.055 * pow(linear_color, vec3(1.0 / 2.4)) - 0.055,
		step(vec3(0.0031308), linear_color));
}
#endif

float sdf_title(vec2 px) {
	return sd_round_rect(px, vec2(256.0, 70.0), vec2(216.0, 44.0), 16.0);
}

float sdf_stats(vec2 px) {
	return sd_round_rect(px, vec2(256.0, 767.5), vec2(216.0, 34.5), 16.0);
}

float sdf_art_frame(vec2 px) {
	return sd_round_rect(px, vec2(256.0, 423.0), vec2(223.0, 304.0), 16.0);
}

float sdf_art_window(vec2 px) {
	return sd_rect(px, vec2(256.0, 423.0), vec2(216.0, 297.0));
}

float sdf_outer_outer(vec2 px) {
	return sd_round_rect(px, vec2(256.0, 414.0), vec2(244.0, 402.0), 30.0);
}

float sdf_outer_inner(vec2 px) {
	return sd_round_rect(px, vec2(256.0, 414.0), vec2(237.0, 395.0), 24.0);
}

// Height field (in arbitrary relief units) sampled around the fragment to build
// the tangent-space normal. Plaques and trim come from the composite layout;
// luminance emboss adds raised artwork, lettering and medallion relief.
float relief_height(vec2 uv, float emboss) {
	// Full-art prints have artwork relief across the face. The inset trim belongs to framed cards.
	float lum = dot(textureLod(face, uv, 2.5).rgb, vec3(0.299, 0.587, 0.114));
	if (art_only) {
		return emboss * lum;
	}
	vec2 px = uv * CANVAS;
	float outer_band = clamp(plate(sdf_outer_outer(px)) - plate(sdf_outer_inner(px)), 0.0, 1.0);
	float art_frame = clamp(plate(sdf_art_frame(px)) * (1.0 - plate(sdf_art_window(px))), 0.0, 1.0);
	float title_plate = plate(sdf_title(px)) + 0.45 * ridge(sdf_title(px) + 5.0, 1.2);
	float stats_plate = plate(sdf_stats(px)) + 0.45 * ridge(sdf_stats(px) + 5.0, 1.2);
	return 0.35 * outer_band + 0.5 * art_frame + 0.5 * title_plate + 0.5 * stats_plate + emboss * lum;
}

mat3 cotangent_frame(vec3 normal, vec3 position, vec2 uv) {
	vec3 dp1 = dFdx(position);
	vec3 dp2 = dFdy(position);
	vec2 duv1 = dFdx(uv);
	vec2 duv2 = dFdy(uv);
	vec3 dp2perp = cross(dp2, normal);
	vec3 dp1perp = cross(normal, dp1);
	vec3 tangent = dp2perp * duv1.x + dp1perp * duv2.x;
	vec3 bitangent = dp2perp * duv1.y + dp1perp * duv2.y;
	float invmax = inversesqrt(max(dot(tangent, tangent), dot(bitangent, bitangent)));
	return mat3(tangent * invmax, bitangent * invmax, normal);
}

float cell_hash(vec2 seed) {
	return fract(sin(dot(seed, vec2(73.31, 159.17))) * 17819.43);
}

vec2 nearest_fracture(vec2 point) {
	vec2 closest = vec2(2.0);
	float distance_squared = dot(closest, closest);
	for (int index = 0; index < FRACTURES.length(); index++) {
		ivec2 ends = FRACTURES[index];
		vec2 start = JOINTS[ends.x] * FACE_SCALE;
		vec2 segment = JOINTS[ends.y] * FACE_SCALE - start;
		vec2 offset = point - start;
		vec2 delta = offset - segment * clamp(dot(offset, segment) / dot(segment, segment), 0.0, 1.0);
		float candidate_squared = dot(delta, delta);
		if (candidate_squared < distance_squared) {
			distance_squared = candidate_squared;
			closest = delta;
		}
	}
	return closest;
}

void fragment() {
	bool animate_art = mummu_motion_enabled && stealth_amount < 1.0;
	vec2 art_uv = printed_uv_rect.xy + UV * printed_uv_rect.zw;
	vec2 face_uv = UV;
	if (animate_art) {
		art_uv = mummu_animated_uv(art_uv);
		face_uv = (art_uv - printed_uv_rect.xy) / printed_uv_rect.zw;
	}
	float cutout = 1.0;
	vec3 matte_color = vec3(0.0);
	vec3 color;
	if (has_printed_artwork && (flat_face || printed_bevel || high_resolution_preview || cutout_enabled)) {
		vec2 dx = dFdx(art_uv);
		vec2 dy = dFdy(art_uv);
		vec4 art = texture(printed_artwork, art_uv, -0.8);
		matte_color = art.rgb;
		vec3 neighbors = (texture(printed_artwork, art_uv + dx).rgb + texture(printed_artwork, art_uv - dx).rgb
			+ texture(printed_artwork, art_uv + dy).rgb + texture(printed_artwork, art_uv - dy).rgb) * 0.25;
		vec3 detail = clamp(art.rgb - neighbors, vec3(-0.15), vec3(0.15));
		color = mix(printed_ink.rgb, clamp(art.rgb + detail * 0.62, 0.0, 1.0), art.a);
	} else {
		color = texture(face, face_uv).rgb;
	}
	if (animate_art) {
		vec3 animated_color = mummu_composite_tendrils(printed_artwork, art_uv, color);
		matte_color += animated_color - color;
		color = animated_color;
	}
	if (cutout_enabled) {
		float solid_matte = texture(cutout_mask, art_uv).a;
		vec4 cutout_color = mummu_cutout_foreground(printed_artwork, art_uv, matte_color, color, solid_matte);
		cutout = cutout_color.a;
		color = cutout_color.rgb;
	}
	if (animate_art) {
		color = mummu_animated_light(art_uv, color);
	}
	if (stealth_amount > 0.0) {
		color = mix(color, living_stealth_color(UV), stealth_amount);
	}

	// --- Fracture overlay (matches duel_card_surface.gdshader) ---
	vec2 point = UV * FACE_SCALE;
	if (crack > 0.0) {
		float pixel_size = max(length(dFdx(point)), length(dFdy(point)));
		float radius = length(point - IMPACT_POINT * FACE_SCALE);
		float reach = crack * (crack_to_edges ? 0.84 : 0.385);
		float spread = 1.0 - smoothstep(reach - 0.035, reach + 0.025, radius);
		if (!crack_to_edges) {
			vec2 edge_margin = min(UV, vec2(1.0) - UV);
			spread *= smoothstep(0.023, 0.09, min(edge_margin.x, edge_margin.y));
		}
		if (spread > 0.0) {
			vec2 delta = nearest_fracture(point);
			float distance_to_crack = length(delta);
			float width = max(mix(0.0040, 0.0025, smoothstep(0.04, 0.42, radius)), pixel_size * 0.38);
			float line_antialias = max(pixel_size * 0.52, 0.001);
			float line = 1.0 - smoothstep(width * 0.32, width + line_antialias, distance_to_crack);
			float bevel = 1.0 - smoothstep(width * 0.85, width * 1.8 + line_antialias, distance_to_crack);
			float lit_side = smoothstep(-0.4, 0.5, dot(delta, vec2(-0.6, -0.8)) / max(distance_to_crack, 0.0001));
			float visibility = spread * smoothstep(0.0, 0.08, crack);
			color = mix(color, vec3(0.10, 0.17, 0.20), bevel * (1.0 - lit_side) * visibility * 0.72);
			color = mix(color, vec3(0.84, 0.95, 1.0), max(line * 0.68, bevel * lit_side * 0.82) * visibility);
		}
	}

	// --- Dissolve field (matches duel_card_surface.gdshader) ---
	float r = length((UV - vec2(0.52, 0.49)) * FACE_SCALE);
	float breakup = cell_hash(floor(UV * vec2(66.0, 99.0))) * 0.65 + r * 0.43;
	float rim = smoothstep(dissolve, dissolve + 0.095, breakup) - smoothstep(dissolve + 0.09, dissolve + 0.19, breakup);
	vec3 dissolve_glow = vec3(0.51, 0.89, 0.76) * rim * smoothstep(0.01, 0.08, dissolve);

	if (flat_face) {
		// Treat the front as printed 2D color while the opaque mesh still casts shadows.
		ALBEDO = vec3(0.0);
		EMISSION = color + dissolve_glow * 1.35;
		ROUGHNESS = 1.0;
		METALLIC = 0.0;
		SPECULAR = 0.0;
	} else {
		float printed_art = 1.0;
		if (!art_only) {
			vec2 px = UV * CANVAS;
			float art_mask = plate(sdf_art_window(px));
			float art_frame_mask = clamp(plate(sdf_art_frame(px)) * (1.0 - art_mask), 0.0, 1.0);
			float outer_band = clamp(plate(sdf_outer_outer(px)) - plate(sdf_outer_inner(px)), 0.0, 1.0);
			float trim_mask = clamp(art_frame_mask + plate(sdf_title(px)) + plate(sdf_stats(px)) + outer_band, 0.0, 1.0);
			printed_art = clamp(art_mask * (1.0 - trim_mask), 0.0, 1.0);
		}

		vec2 step_uv = 1.5 / CANVAS;
		float h_xp = relief_height(face_uv + vec2(step_uv.x, 0.0), emboss_amount);
		float h_xm = relief_height(face_uv - vec2(step_uv.x, 0.0), emboss_amount);
		float h_yp = relief_height(face_uv + vec2(0.0, step_uv.y), emboss_amount);
		float h_ym = relief_height(face_uv - vec2(0.0, step_uv.y), emboss_amount);
		vec2 gradient = vec2(h_xp - h_xm, h_yp - h_ym) / 3.0;
		mat3 tbn = cotangent_frame(normalize(NORMAL), VERTEX, UV);
		vec3 tangent_normal = normalize(vec3(-gradient * relief_strength, 1.0));
		NORMAL = normalize(tbn * tangent_normal);

		// Blend into the 2D print at the rounded edge where the face meets the mesh bevel.
		float edge_print = 0.0;
		if (printed_bevel) {
			vec2 card_position = (UV - vec2(0.5)) * vec2(1.0, CARD_ASPECT);
			float edge_depth = -sd_round_rect(card_position, vec2(0.0), vec2(0.5, CARD_ASPECT * 0.5), card_corner_ratio);
			edge_print = 1.0 - smoothstep(0.010, 0.029, edge_depth);
		}
		vec3 flat_edge_color = color;

		// Matte artwork preserves contrast. The frame and plaques retain their sheen.
		float art_luma = dot(color, vec3(0.299, 0.587, 0.114));
		color = mix(color, mix(vec3(art_luma), color, 1.16), printed_art);
		vec3 lit_albedo = color * 0.84 + dissolve_glow;
		vec3 lit_emission = color * emission_energy + dissolve_glow * 1.35;
		vec3 edge_emission = flat_edge_color + dissolve_glow * 1.35;
		ALBEDO = lit_albedo * (1.0 - edge_print);
		EMISSION = mix(lit_emission, edge_emission, edge_print);
		#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		if (edge_print > 0.0 && edge_print < 1.0) {
			// Interpolate the light in linear space to avoid a dark line inside the bevel.
			ALBEDO = face_linear_to_srgb(face_srgb_to_linear(lit_albedo) * (1.0 - edge_print));
			EMISSION = face_linear_to_srgb(mix(face_srgb_to_linear(lit_emission),
				face_srgb_to_linear(edge_emission), edge_print));
		}
		#endif
		ROUGHNESS = mix(roughness, 0.86, printed_art);
		METALLIC = clamp(metallic * (1.0 - printed_art), 0.0, 1.0) * (1.0 - edge_print);
		SPECULAR = mix(0.55, 0.0, printed_art) * (1.0 - edge_print);
	}

	// Optional local illumination of the print immediately adjacent to the bevel.
	if (speed_spill_rank > 0 && dissolve <= 0.0) {
		vec2 edge_position = vec2(UV.x - 0.5, (0.5 - UV.y) * CARD_ASPECT);
		float bounce = speed_socket_spill(edge_position);
		EMISSION += speed_spill_tint.rgb * bounce * (0.16 + color * 0.27);
	}
	if (speed_preview_panels_enabled && UV.y >= speed_preview_panel_level_height) {
		vec4 panel = texture(speed_preview_panel_texture, speed_preview_panel_uv_rect.xy + UV * speed_preview_panel_uv_rect.zw);
		float uncovered = 1.0 - panel.a;
		ALBEDO *= uncovered;
		EMISSION = EMISSION * uncovered + panel.rgb;
		ROUGHNESS = mix(1.0, ROUGHNESS, uncovered);
		METALLIC *= uncovered;
		SPECULAR *= uncovered;
	}
	ALPHA = cutout_enabled ? cutout : 1.0;
	if (cutout_enabled && cutout < 0.004) {
		discard;
	}
	if (dissolve > 0.0 && breakup < dissolve) {
		discard;
	}
}
