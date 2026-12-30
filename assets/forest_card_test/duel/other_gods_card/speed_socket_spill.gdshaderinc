// Local bounced light from the illuminated ribbons, in card-width units.
// Matches the speed indicator's scaled positions and steep falloff.
uniform int speed_spill_rank = 0;
uniform vec4 speed_spill_tint : source_color = vec4(1.0, 0.255, 0.015, 1.0);
uniform float speed_spill_strength = 1.0;

float speed_socket_spill(vec2 p) {
	// Evaluate both edges in the same left-edge coordinate system.
	p.x = -abs(p.x);
	if (speed_spill_rank <= 0 || p.x > -0.405 || p.x < -0.54) {
		return 0.0;
	}
	float result = 0.0;
	for (int i = 0; i < 7; i++) {
		if (i >= speed_spill_rank) {
			break;
		}
		float y = -0.725 + float(i) * 0.065;
		vec2 a = vec2(-0.496, y + 0.0209);
		vec2 b = vec2(-0.444, y - 0.0190);
		vec2 ab = b - a;
		float t = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
		float d = length(p - a - ab * t);
		float scatter = exp(-d * d / (0.020 * 0.020));
		result = max(result, scatter);
	}
	return result * (1.0 - smoothstep(-0.435, -0.405, p.x)) * speed_spill_strength;
}
