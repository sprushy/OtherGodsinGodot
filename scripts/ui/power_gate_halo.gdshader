shader_type canvas_item;
render_mode unshaded, blend_add;

// Travelling conic energy mask over the veil (animation.js: rim() halo canvas).
uniform sampler2D energy_tex : filter_linear, repeat_disable;
uniform vec2 center = vec2(0.5, 0.478);
uniform float clock = 0.0;
uniform float charge = 0.0;
uniform float intensity = 0.0;
uniform float aspect = 1.0;

float wave_at(float x, float c) {
	return clamp(0.37 + 0.29 * sin(x * 3.0 + c * 2.7) + 0.21 * sin(x * 5.0 - c * 3.1) + 0.10 * cos(x * 8.0 + c * 4.2), 0.0, 1.0);
}

void fragment() {
	vec4 energy = texture(energy_tex, UV);
	vec2 p = UV - center;
	p.x *= aspect;
	float ang = atan(p.y, p.x);
	float start = clock * (0.40 + 0.56 * charge);
	float s = fract((ang - start) / TAU);
	float jf = s * 32.0;
	float j0 = floor(jf);
	float f = jf - j0;
	float w = mix(wave_at(j0 / 32.0 * TAU, clock), wave_at((j0 + 1.0) / 32.0 * TAU, clock), f);
	COLOR = vec4(energy.rgb, energy.a * w * intensity);
}
