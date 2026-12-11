shader_type canvas_item;
render_mode unshaded;

// Warm light behind the cracked stone (animation.js: radial gradient in render()).
uniform vec2 center = vec2(0.5, 0.478);
uniform float surge = 0.0;
uniform float aspect = 1.0;

void fragment() {
	vec2 p = UV - center;
	p.x *= aspect;
	float t = clamp(length(p) / 0.42, 0.0, 1.0);
	vec3 col;
	float a;
	if (t < 0.34) {
		float k = t / 0.34;
		col = mix(vec3(255.0, 246.0, 198.0), vec3(255.0, 157.0, 48.0), k) / 255.0;
		a = mix(0.95, 0.94, k);
	} else if (t < 0.60) {
		float k = (t - 0.34) / 0.26;
		col = mix(vec3(255.0, 157.0, 48.0), vec3(245.0, 45.0, 10.0), k) / 255.0;
		a = mix(0.94, 0.73, k);
	} else {
		float k = (t - 0.60) / 0.40;
		col = mix(vec3(245.0, 45.0, 10.0), vec3(80.0, 8.0, 2.0), k) / 255.0;
		a = mix(0.73, 0.0, k);
	}
	COLOR = vec4(col, a * surge);
}
