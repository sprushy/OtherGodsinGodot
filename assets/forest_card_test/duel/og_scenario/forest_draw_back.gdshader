shader_type canvas_item;
uniform vec3 accent : source_color = vec3(0.82, 0.60, 0.38);
uniform vec3 ink : source_color = vec3(0.045, 0.062, 0.056);
uniform bool sun_motif = false;
uniform bool use_keyhole = true;
uniform sampler2D keyhole_glow : source_color, filter_linear;
float sd_round_rect(vec2 p, vec2 half_size, float radius) {
	vec2 q = abs(p) - (half_size - vec2(radius));
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
}

float line_cover(float d, float width) {
	return 1.0 - smoothstep(width * 0.5 - 1.0, width * 0.5 + 1.0, abs(d));
}

float fill_cover(float d) {
	return 1.0 - smoothstep(-1.1, 1.1, d);
}

float cell_hash(vec2 seed) {
	return fract(sin(dot(seed, vec2(73.31, 159.17))) * 17819.43);
}

void fragment() {
	vec2 px = UV * vec2(512.0, 828.0);
	vec2 p = px - vec2(256.0, 414.0);
	vec2 ap = abs(p);

	// Deep ink backdrop with a soft central glow and an engraved diagonal weave.
	float radial = length(p / vec2(256.0, 414.0));
	vec3 base = ink * (0.70 + 0.75 * smoothstep(0.95, 0.05, radial));
	base += accent * 0.05 * smoothstep(0.85, 0.0, radial);
	float weave = step(0.5, fract((px.x + px.y) / 16.0)) * step(0.5, fract((px.x - px.y) / 16.0));
	base *= 1.0 + 0.10 * weave;

	float gold = 0.0;

	// Border frames.
	gold = max(gold, line_cover(sd_round_rect(p, vec2(240.0, 398.0), 30.0), 3.0));
	gold = max(gold, line_cover(sd_round_rect(p, vec2(230.0, 388.0), 24.0), 1.4) * 0.6);
	gold = max(gold, line_cover(sd_round_rect(p, vec2(222.0, 380.0), 20.0), 1.0) * 0.45);

	// Corner studs.
	float stud = length(ap - vec2(184.0, 338.0));
	gold = max(gold, fill_cover(stud - 6.0) * 0.95);
	gold = max(gold, line_cover(stud - 13.0, 1.5) * 0.55);

	// Central eclipse medallion.
	float d = length(p);
	float a = atan(p.y, p.x);
	float teeth = smoothstep(-0.15, 0.15, sin(a * 36.0));
	float gear_band = smoothstep(188.0, 187.0, d) * smoothstep(164.0, 165.0, d);
	gold = max(gold, gear_band * teeth * 0.9);
	gold = max(gold, line_cover(d - 164.0, 2.2) * 0.85);
	gold = max(gold, line_cover(d - 190.0, 1.4) * 0.6);
	gold = max(gold, line_cover(d - 150.0, 1.4) * 0.55);
	gold = max(gold, line_cover(d - 132.0, 1.2) * 0.45);

	// Compass needles between the inner rings.
	float needle_width = 0.6 + max(126.0 - d, 0.0) * 0.045;
	float needle = 1.0 - smoothstep(needle_width, needle_width + 1.4, d * abs(sin(a * 4.0)) * 0.25);
	needle *= step(68.0, d) * step(d, 126.0);
	gold = max(gold, needle * 0.75);

	// Diagonal star studs.
	float star = length(ap - vec2(64.0, 64.0));
	gold = max(gold, fill_cover(star - 4.5) * 0.85);

	// Crescent eclipse at the centre.
	float moon = fill_cover(d - 46.0);
	float shade = fill_cover(length(p - vec2(19.0, -9.0)) - 39.0);
	gold = max(gold, sun_motif ? moon : moon * (1.0 - shade));
	gold = max(gold, line_cover(d - 60.0, 1.6) * 0.7);
	if (sun_motif) {
		gold = max(gold, step(60.0, d) * step(d, 90.0) * (1.0 - smoothstep(0.06, 0.16, abs(sin(a * 8.0)))));
	}

	// Vertical stems with studs, above and below the medallion.
	float stem = line_cover(p.x, 2.4) * step(198.0, ap.y) * step(ap.y, 360.0);
	gold = max(gold, stem * 0.7);
	gold = max(gold, fill_cover(length(vec2(p.x, ap.y - 252.0)) - 5.0) * 0.9);
	gold = max(gold, fill_cover(length(vec2(p.x, ap.y - 300.0)) - 3.5) * 0.75);
	gold = max(gold, fill_cover(length(vec2(p.x, ap.y - 356.0)) - 7.0) * 0.95);
	float bar = line_cover(ap.y - 228.0, 2.0) * step(ap.x, 26.0);
	gold = max(gold, bar * 0.6);

	float gold_mask = clamp(gold, 0.0, 1.0);
	vec3 gold_color = accent * (0.86 + 0.22 * (1.0 - smoothstep(0.0, 1.0, radial)));
	vec3 col = mix(base, gold_color, gold_mask) + accent * 0.06 * gold_mask;

	if (use_keyhole) {
		vec4 painted = texture(TEXTURE, UV);
		vec4 glow = texture(keyhole_glow, UV);
		float pulse = 0.65 * (0.82 + 0.18 * sin(TIME * 1.8)) * glow.a;
		col = mix(painted.rgb, glow.rgb, pulse);
	}
	COLOR = vec4(col, COLOR.a);
}
