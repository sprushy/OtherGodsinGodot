uniform bool mummu_motion_enabled = false;
uniform float mummu_hover_amount = 0.0;
uniform float mummu_surge_amount = 0.0;

// Coordinates are in the original Mummu illustration, before the card crop.
float mummu_art_mask(vec2 uv, vec2 center, vec2 radii) {
	vec2 offset = (uv - center) / radii;
	return 1.0 - smoothstep(0.0, 1.0, dot(offset, offset));
}

float mummu_breath_cycle() {
	return 0.5 - 0.5 * cos(TIME * 1.58);
}

vec2 mummu_smoke_roll(vec2 uv, vec2 center, vec2 radii, float phase) {
	vec2 offset = (uv - center) / radii;
	float weight = 1.0 - smoothstep(0.0, 1.0, dot(offset, offset));
	float turn = (0.35 + 0.65 * sin(phase + offset.y * 2.4)) * weight;
	return vec2(-offset.y, offset.x) * radii * turn;
}

// Move the painted tip inside its feathered patch, with the root pinned below it.
vec2 mummu_edge_curl_shift(vec2 uv, vec2 center, vec2 radii, vec2 travel, float phase) {
	vec2 offset = uv - center;
	vec2 local = offset / radii;
	float weight = 1.0 - smoothstep(0.11, 1.0, dot(local, local));
	float free_tip = 1.0 - smoothstep(0.16, 0.94, local.y);
	vec2 curl = vec2(-offset.y, offset.x) * (0.32 * sin(phase + 0.7));
	return -(travel + curl) * weight * free_tip;
}

vec2 mummu_head_shift(vec2 uv) {
	vec2 influence = (uv - vec2(0.502, 0.204)) / vec2(0.077, 0.073);
	float weight = 1.0 - smoothstep(0.24, 1.0, dot(influence, influence));
	vec2 art_aspect = vec2(1.0, 1.60);
	vec2 neck_offset = (uv - vec2(0.502, 0.262)) * art_aspect;
	float phase = TIME * 1.09;
	float tilt = sin(phase - 0.62) * 0.054;
	vec2 tilted = vec2(cos(tilt) * neck_offset.x - sin(tilt) * neck_offset.y,
		sin(tilt) * neck_offset.x + cos(tilt) * neck_offset.y);
	vec2 nod = vec2(0.0065 * sin(phase + 0.14), 0.0033 * sin(TIME * 1.31 + 0.35));
	return ((tilted - neck_offset) / art_aspect - nod) * weight;
}

vec2 mummu_animated_uv(vec2 uv) {
	float torso = mummu_art_mask(uv, vec2(0.477, 0.382), vec2(0.37, 0.25))
		* smoothstep(0.215, 0.274, uv.y);
	float breath = mummu_breath_cycle() * torso * 0.80;
	vec2 p = uv + vec2(-(uv.x - 0.477) * 0.14, 0.012) * breath;

	float crown = mummu_art_mask(uv, vec2(0.570, 0.040), vec2(0.31, 0.154));
	float left_wisps = mummu_art_mask(uv, vec2(0.274, 0.333), vec2(0.135, 0.172));
	float right_wisps = mummu_art_mask(uv, vec2(0.716, 0.334), vec2(0.156, 0.180));
	float tendrils = max(crown, max(left_wisps, right_wisps) * 0.77);
	float phase = TIME * 2.16;
	float crown_phase = TIME * 1.82;
	float curl_offset = uv.y * 28.0 - uv.x * 11.0;
	float curl = mix(sin(crown_phase + curl_offset), sin(phase + curl_offset), smoothstep(0.12, 0.23, uv.y));
	float outward = smoothstep(0.38, 0.64, uv.x) - (1.0 - smoothstep(0.25, 0.50, uv.x));
	p.x += tendrils * (0.006 * curl + mummu_surge_amount * (0.012 * curl - 0.037 * outward));
	p.y += tendrils * mummu_surge_amount * (0.054 + 0.012 * curl);

	// The crown and shoulder wisps roll out of phase and curl in opposite directions.
	vec2 roll = mummu_smoke_roll(uv, vec2(0.573, 0.076), vec2(0.228, 0.112), crown_phase);
	roll += mummu_smoke_roll(uv, vec2(0.247, 0.326), vec2(0.133, 0.151), phase + 1.7);
	roll -= mummu_smoke_roll(uv, vec2(0.722, 0.354), vec2(0.145, 0.157), phase - 1.1);
	p += roll * (0.29 + mummu_surge_amount * 0.40);

	if (uv.y > 0.13 && uv.y < 0.28) {
		if (uv.x > 0.425 && uv.x < 0.58) {
			p += mummu_head_shift(uv);
		}
		if (uv.x > 0.34 && uv.x < 0.47) {
			float shoulder = phase + 1.42;
			vec2 travel = vec2(0.011 * sin(shoulder), 0.009 * cos(shoulder));
			p += mummu_edge_curl_shift(uv, vec2(0.405, 0.188), vec2(0.058, 0.051), travel, shoulder);
		}
	}

	float lower_left_phase = TIME * 1.78 + 0.6;
	if (uv.x > 0.14 && uv.x < 0.32 && uv.y > 0.39 && uv.y < 0.58) {
		// Carry the lower coil's motion through the shoulder where it meets the body.
		vec2 travel = vec2(0.013 * sin(lower_left_phase), 0.011 * cos(lower_left_phase));
		p += mummu_edge_curl_shift(uv, vec2(0.231, 0.475), vec2(0.085, 0.084), travel, lower_left_phase);
	}

	if (uv.y > 0.47) {
		// A tight left curl and a wider, slower right curl carry the lower smoke.
		vec2 left_coil = mummu_smoke_roll(uv, vec2(0.220, 0.665), vec2(0.155, 0.179), lower_left_phase);
		vec2 right_coil = mummu_smoke_roll(uv, vec2(0.750, 0.677), vec2(0.183, 0.204), TIME * 1.26 - 0.9);
		p += (left_coil * 0.43 - right_coil * 0.56) * (1.0 + mummu_surge_amount * 0.34);

		float loose_tail = mummu_art_mask(uv, vec2(0.493, 0.830), vec2(0.176, 0.126));
		float sway = sin(TIME * 0.96 + uv.y * 8.0);
		p += loose_tail * vec2(sway * 0.014, (0.5 + 0.5 * sway) * 0.020 + mummu_surge_amount * 0.019);
	}

	// The two outside tips curl inward from the crop, while the hook above them rocks in place.
	if (uv.x < 0.16 && uv.y > 0.50 && uv.y < 0.63) {
		float flick = TIME * 1.92 + 0.8;
		vec2 travel = vec2(0.016 + 0.016 * sin(flick), 0.014 * cos(flick) - 0.009 * mummu_surge_amount);
		p += mummu_edge_curl_shift(uv, vec2(0.083, 0.565), vec2(0.064, 0.059), travel, flick);
	}
	if (uv.x > 0.78 && uv.y > 0.42 && uv.y < 0.63) {
		float hook = TIME * 1.67 + 1.7;
		vec2 rock = vec2(0.020 * sin(hook), 0.013 * cos(hook) - 0.012 * mummu_surge_amount);
		p += mummu_edge_curl_shift(uv, vec2(0.860, 0.490), vec2(0.061, 0.049), rock, hook);

		float outer = TIME * 1.38 - 0.7;
		vec2 sway = vec2(-0.021 - 0.019 * sin(outer), 0.017 * cos(outer) - 0.011 * mummu_surge_amount);
		p += mummu_edge_curl_shift(uv, vec2(0.928, 0.556), vec2(0.063, 0.058), sway, outer);
	}
	return p;
}

float mummu_tendril_mask(vec2 uv, int tendril) {
	if (tendril == 0) {
		return mummu_art_mask(uv, vec2(0.386, 0.175), vec2(0.047, 0.026));
	}
	float crest = mummu_art_mask(uv, vec2(0.771, 0.111), vec2(0.052, 0.088));
	float sweep = mummu_art_mask(uv, vec2(0.782, 0.210), vec2(0.079, 0.073));
	float tip = mummu_art_mask(uv, vec2(0.829, 0.269), vec2(0.047, 0.071));
	return max(max(crest, sweep), tip);
}

vec3 mummu_tendril_delta(sampler2D art, vec2 uv, vec2 dx, vec2 dy, vec2 motion, vec2 clear_offset, int tendril) {
	vec2 moved_uv = uv - motion;
	float resting_mask = mummu_tendril_mask(uv, tendril);
	float moving_mask = mummu_tendril_mask(moved_uv, tendril);
	if (max(resting_mask, moving_mask) <= 0.0) {
		return vec3(0.0);
	}
	// Separate the painted smoke from the nearby clear backdrop before moving it.
	vec3 weights = vec3(0.24, 0.58, 0.18);
	vec3 backdrop = textureGrad(art, uv + clear_offset, dx, dy).rgb;
	vec3 resting_color = textureGrad(art, uv, dx, dy).rgb;
	vec3 moving_color = textureGrad(art, moved_uv, dx, dy).rgb;
	vec3 resting = resting_color - backdrop;
	vec3 moving = moving_color - backdrop;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec2 smoke_range = vec2(0.22, 0.42);
	vec2 contrast_range = vec2(-0.13, -0.02);
	#else
	vec2 smoke_range = vec2(0.04, 0.15);
	vec2 contrast_range = vec2(-0.14, -0.026);
	#endif
	// Keep the opaque body in the base layer when a wisp crosses it.
	float clear_of_body = smoothstep(smoke_range.x, smoke_range.y, dot(resting_color, weights));
	float moving_smoke = smoothstep(smoke_range.x, smoke_range.y, dot(moving_color, weights));
	float resting_ink = 1.0 - smoothstep(contrast_range.x, contrast_range.y, dot(resting, weights));
	float moving_ink = 1.0 - smoothstep(contrast_range.x, contrast_range.y, dot(moving, weights));
	return (moving * moving_mask * moving_ink * moving_smoke - resting * resting_mask * resting_ink) * clear_of_body;
}

vec3 mummu_composite_tendrils(sampler2D art, vec2 uv, vec3 color) {
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	vec3 wisps = vec3(0.0);
	if (uv.x > 0.31 && uv.x < 0.47 && uv.y > 0.11 && uv.y < 0.23) {
		float phase = TIME * 2.45 + 0.9;
		vec2 flick = vec2(0.013 * sin(phase), 0.009 * cos(phase) - 0.010 * mummu_surge_amount);
		wisps += mummu_tendril_delta(art, uv, dx, dy, flick, vec2(-0.052, -0.029), 0);
	}
	if (uv.x > 0.62 && uv.y < 0.36) {
		float phase = TIME * 1.48 + uv.y * 17.0;
		float lift = 1.0 - smoothstep(0.281, 0.342, uv.y);
		vec2 sweep = vec2(0.026 * sin(phase), 0.011 * cos(phase) - 0.020 * mummu_surge_amount) * lift;
		wisps += mummu_tendril_delta(art, uv, dx, dy, sweep, vec2(0.083, -0.008), 1);
	}
	return clamp(color + wisps * 0.82, 0.0, 1.0);
}

vec3 mummu_animated_light(vec2 uv, vec3 color) {
	float chest = mummu_art_mask(uv, vec2(0.472, 0.303), vec2(0.13, 0.076));
	float left_eye = mummu_art_mask(uv, vec2(0.479, 0.204), vec2(0.012, 0.0085));
	float right_eye = mummu_art_mask(uv, vec2(0.509, 0.207), vec2(0.013, 0.0085));
	float painted_blue = clamp((color.b - color.r * 1.12) * 2.2, 0.0, 1.0);
	float glow = max(left_eye, right_eye) * painted_blue * 0.17;
	float breath = chest * painted_blue * mummu_breath_cycle() * 0.15;
	float surge = mummu_surge_amount * chest * painted_blue * 0.38;
	vec3 light = vec3(0.17, 0.65, 1.0) * (glow * mummu_hover_amount + breath + surge);
	float lower_smoke = smoothstep(0.48, 0.64, uv.y) * (1.0 - smoothstep(0.83, 0.98, uv.y));
	light += vec3(0.24, 0.44, 0.53) * (painted_blue * lower_smoke * 0.070);
	return clamp(color + light * (1.0 - color * 0.48), 0.0, 1.0);
}
