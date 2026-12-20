uniform sampler2D stealth_face : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D stealth_eyes : filter_linear, repeat_disable;
uniform sampler2D stealth_breath_mask : filter_linear, repeat_disable;
uniform float stealth_amount = 0.0;
uniform float stealth_aspect = 0.618;
uniform float stealth_breath = 0.0;
uniform float stealth_eye_open = 1.0;
uniform float stealth_eye_light = 0.1;
uniform float stealth_ambient = 0.04;
uniform float stealth_drift = 0.0;

// Compress the aperture while moving the painted eyelids, as in OG's living face.
vec2 stealth_blink_eye(vec2 p, vec2 center, float angle, inout float lid_dark) {
	float c = cos(angle);
	float s = sin(angle);
	vec2 d = p - center;
	float u = dot(d, vec2(c, s));
	float v = dot(d, vec2(-s, c));
	float gate = 1.0 - smoothstep(0.064, 0.112, abs(u));
	float h = 0.029 * gate;
	float r = 0.080;
	float aperture = max(0.028, stealth_eye_open);
	float h2 = max(h * aperture, 0.00001);
	float av = abs(v);
	float mapped = av;
	if (av < r) {
		mapped = av < h2 ? av / aperture : h + (av - h2) * (r - h) / (r - h2);
	}
	float shift = (mapped - av) * sign(v) * gate;
	lid_dark = max(lid_dark, (1.0 - smoothstep(0.002, 0.010, av))
		* (1.0 - smoothstep(0.043, 0.079, abs(u))) * pow(1.0 - stealth_eye_open, 4.0));
	return p + vec2(-s, c) * shift;
}

vec3 living_stealth_color(vec2 uv) {
	// Crop the square portrait to the rectangular card without stretching its eyes.
	vec2 crop = vec2(min(stealth_aspect, 1.0), min(1.0 / stealth_aspect, 1.0));
	vec2 p = vec2(0.5) + (uv - vec2(0.5)) * crop / (1.032 + stealth_breath * 0.010);
	float muzzle = smoothstep(0.38, 0.90, p.y);
	p.y -= stealth_breath * 0.009 * muzzle;
	p.x -= (p.x - 0.5) * stealth_breath * 0.021 * muzzle;
	p.x += stealth_drift * 0.003;
	float lid_dark = 0.0;
	p = stealth_blink_eye(p, vec2(0.267, 0.343), 0.39, lid_dark);
	p = stealth_blink_eye(p, vec2(0.748, 0.343), -0.48, lid_dark);
	vec3 color = texture(stealth_face, p).rgb * (1.0 - lid_dark * 0.48);
	color += texture(stealth_eyes, p).r * stealth_eye_light * stealth_eye_open * vec3(0.23, 0.17, 0.075);
	color += texture(stealth_breath_mask, p).r * stealth_ambient * vec3(0.12, 0.16, 0.18);
	return clamp(color, vec3(0.0), vec3(1.0));
}
