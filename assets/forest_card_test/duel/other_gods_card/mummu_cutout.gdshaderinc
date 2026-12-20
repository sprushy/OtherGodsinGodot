// Recover the painted, translucent smoke around the solid figure matte.
// Reference samples sit in the clear backdrop alongside each sweep of smoke.
float mummu_wisp_coverage(vec2 uv) {
	float areas;
	if (uv.x < 0.5) {
		float crown = mummu_art_mask(uv, vec2(0.406, 0.099), vec2(0.116, 0.161));
		float hooks = mummu_art_mask(uv, vec2(0.243, 0.337), vec2(0.155, 0.154));
		float edge = mummu_art_mask(uv, vec2(0.146, 0.554), vec2(0.145, 0.135));
		areas = max(max(crown, hooks), edge);
	} else {
		float crown = mummu_art_mask(uv, vec2(0.777, 0.178), vec2(0.156, 0.176));
		float hooks = mummu_art_mask(uv, vec2(0.887, 0.515), vec2(0.113, 0.131));
		float edge = mummu_art_mask(uv, vec2(0.967, 0.633), vec2(0.067, 0.085));
		areas = max(max(crown, hooks), edge);
	}
	return smoothstep(0.0, 0.32, areas);
}

#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
vec3 mummu_matte_to_srgb(vec3 rgb) {
	vec3 value = max(rgb, vec3(0.0));
	return mix(12.92 * value, 1.055 * pow(value, vec3(1.0 / 2.4)) - 0.055,
		step(vec3(0.0031308), value));
}

vec3 mummu_matte_to_linear(vec3 rgb) {
	return mix(rgb / 12.92, pow((rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), rgb));
}
#endif

vec4 mummu_cutout_foreground(sampler2D art, vec2 uv, vec3 original_ink, vec3 color, float solid_matte) {
	if (solid_matte >= 0.995) {
		return vec4(color, solid_matte);
	}
	float wisp_weight = mummu_wisp_coverage(uv);
	if (wisp_weight <= 0.001 && solid_matte <= 0.004) {
		return vec4(0.0);
	}

	float reference_x;
	if (uv.x < 0.5) {
		reference_x = mix(0.323, 0.143, smoothstep(0.201, 0.258, uv.y));
		reference_x = mix(reference_x, 0.033, smoothstep(0.436, 0.535, uv.y));
		reference_x = min(reference_x, uv.x);
	} else {
		reference_x = mix(0.862, 0.976, smoothstep(0.316, 0.475, uv.y));
		reference_x = max(reference_x, uv.x);
	}
	vec3 backdrop = textureLod(art, vec2(reference_x, uv.y), 4.8).rgb;
	#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	backdrop = mummu_matte_to_srgb(backdrop);
	original_ink = mummu_matte_to_srgb(original_ink);
	color = mummu_matte_to_srgb(color);
	#endif

	const vec3 luminance = vec3(0.55, 0.31, 0.14);
	float darkness = dot(backdrop - original_ink, luminance);
	float smoke_contrast = max(dot(backdrop, luminance) - 0.12, 0.16);
	float pale_tip;
	if (uv.x < 0.5) {
		pale_tip = mummu_art_mask(uv, vec2(0.083, 0.568), vec2(0.056, 0.049));
	} else {
		pale_tip = mummu_art_mask(uv, vec2(0.928, 0.556), vec2(0.052, 0.045));
	}
	float noise_floor = mix(0.012, 0.005, pale_tip);
	float soft_matte = max(darkness - noise_floor, 0.0) / smoke_contrast;
	soft_matte *= smoothstep(noise_floor, noise_floor + 0.024, darkness) * wisp_weight;
	float coverage = max(solid_matte, clamp(soft_matte, 0.0, 1.0));

	// Remove the original backdrop color from the translucent pixels before compositing.
	vec3 foreground = clamp(backdrop + (color - backdrop) / max(coverage, 0.035), 0.0, 1.0);
	#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	foreground = mummu_matte_to_linear(foreground);
	#endif
	return vec4(foreground, coverage);
}
