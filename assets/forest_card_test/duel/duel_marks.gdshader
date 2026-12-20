shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform int pattern = 0;
uniform float intensity : hint_range(0.0, 1.0) = 1.0;
uniform vec4 tint : source_color = vec4(1.0, 0.73, 0.39, 1.0);

void fragment() {
	vec2 p = UV * 2.0 - vec2(1.0);
	vec2 ab = abs(p);
	float r = length(p);
	float angle = atan(p.y, p.x);
	float glow = 0.0;
	if (pattern == 0) {
		// Target corners leave the artwork and nearby zones readable.
		float outline = max(ab.x, ab.y) - 0.86;
		float corner = smoothstep(1.26, 1.54, ab.x + ab.y);
		glow = exp(-outline * outline * 1700.0) * corner * 0.85;
	} else if (pattern == 1) {
		float edge = 1.0 - smoothstep(0.76, 1.0, max(ab.x, ab.y));
		glow = edge * 0.062;
	} else if (pattern == 2) {
		float outer = r - 0.78;
		float inner = r - 0.54;
		float petals = 0.60 + 0.40 * sin(angle * 6.0 - TIME * 4.0);
		glow = exp(-outer * outer * 390.0) * petals
			+ exp(-inner * inner * 115.0) * 0.40
			+ exp(-r * r * 7.5) * 0.27;
		glow *= 1.0 - smoothstep(0.84, 1.0, r);
	} else {
		float outline = r - 0.76;
		float cuts = smoothstep(0.10, 0.52, sin(angle * 3.0 - TIME * 9.0));
		glow = exp(-outline * outline * 920.0) * cuts;
	}
	ALBEDO = tint.rgb;
	ALPHA = glow * intensity;
}
