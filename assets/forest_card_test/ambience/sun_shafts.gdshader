shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform float phase = 0.0;
uniform float strength = 0.19;
uniform vec4 sunlight : source_color = vec4(1.0, 0.82, 0.42, 1.0);

void fragment() {
	float across = UV.x - 0.5 + 0.025 * sin(TIME * 0.83 + UV.y * 4.0 + phase);
	float core = exp(-across * across * 34.0);
	float soft_edges = 1.0 - smoothstep(0.31, 0.5, abs(across));
	float length_fade = smoothstep(0.03, 0.26, UV.y) * (1.0 - smoothstep(0.44, 1.0, UV.y));
	float flicker = 0.6 + 0.23 * sin(TIME * 0.82 + phase)
		+ 0.12 * sin(TIME * 1.18 + phase * 1.6 + UV.y * 4.0);
	ALBEDO = sunlight.rgb;
	ALPHA = core * soft_edges * length_fade * strength * flicker;
}
