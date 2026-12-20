shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform float dissolve : hint_range(0.0, 1.0) = 1.0;
uniform bool track_tip = false;
uniform float tip : hint_range(0.0, 1.0) = 0.0;
uniform float trail_length : hint_range(0.01, 1.0) = 0.64;

void fragment() {
	ALBEDO = COLOR.rgb;
	float visibility = 1.0;
	if (track_tip) {
		float lag = tip - UV.x;
		visibility = smoothstep(0.0, 0.028, lag)
			* (1.0 - smoothstep(trail_length * 0.18, trail_length, lag));
	}
	ALPHA = COLOR.a * (1.0 - dissolve) * visibility;
}
