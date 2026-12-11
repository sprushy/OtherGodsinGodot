shader_type canvas_item;
render_mode unshaded, blend_add;

// Internal annular light source, drawn behind the stone (animation.js: ring gradient).
uniform vec2 center = vec2(0.5, 0.478);
uniform float surge = 0.0;
uniform float ring_alpha = 0.0;
uniform float aspect = 1.0;

void fragment() {
	vec2 p = UV - center;
	p.x *= aspect;
	float u = clamp((length(p) - 0.12) / 0.14, 0.0, 1.0);
	vec3 col;
	float a;
	if (u < 0.24) {
		float k = u / 0.24;
		col = mix(vec3(189.0, 24.0, 7.0), vec3(255.0, 67.0, 12.0), k) / 255.0;
		a = mix(0.0, 0.46, k);
	} else if (u < 0.39) {
		float k = (u - 0.24) / 0.15;
		col = mix(vec3(255.0, 67.0, 12.0), vec3(255.0, 202.0, 91.0), k) / 255.0;
		a = mix(0.46, 0.95, k);
	} else if (u < 0.42) {
		float k = (u - 0.39) / 0.03;
		col = mix(vec3(255.0, 202.0, 91.0), vec3(255.0, 255.0, 225.0), k) / 255.0;
		a = mix(0.95, 1.0, k);
	} else if (u < 0.46) {
		float k = (u - 0.42) / 0.04;
		col = mix(vec3(255.0, 255.0, 225.0), vec3(255.0, 176.0, 61.0), k) / 255.0;
		a = mix(1.0, 0.92, k);
	} else if (u < 0.70) {
		float k = (u - 0.46) / 0.24;
		col = mix(vec3(255.0, 176.0, 61.0), vec3(245.0, 39.0, 9.0), k) / 255.0;
		a = mix(0.92, 0.35, k);
	} else {
		float k = (u - 0.70) / 0.30;
		col = mix(vec3(245.0, 39.0, 9.0), vec3(100.0, 6.0, 2.0), k) / 255.0;
		a = mix(0.35, 0.0, k);
	}
	COLOR = vec4(col * a * surge * ring_alpha, 1.0);
}
