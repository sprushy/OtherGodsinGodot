shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear, repeat_disable;
uniform float heat = 1.0;

void fragment() {
	// The pack's rising ripple, rescaled to a small screen-space plume.
	vec2 p = (UV - vec2(0.5)) * vec2(2.2, 2.0);
	float mask = pow(max(1.0 - length(p), 0.0), 1.8);
	vec2 ripple = vec2(
		sin(UV.y * 26.0 + TIME * 5.2 + sin(UV.x * 13.0 + TIME * 2.7)),
		cos(UV.y * 33.0 + TIME * 4.4 + sin(UV.x * 17.0 - TIME * 2.0))
	);
	vec2 screen_per_uv = SCREEN_PIXEL_SIZE / max(abs(vec2(dFdx(UV.x), dFdy(UV.y))), vec2(0.0001));
	vec2 offset = ripple * screen_per_uv * (mask * heat * 0.055);
	vec2 margin = SCREEN_PIXEL_SIZE * 0.5;
	vec3 backdrop = texture(screen_texture, clamp(SCREEN_UV + offset, margin, 1.0 - margin)).rgb;
	COLOR = vec4(backdrop, mask * heat * 0.84);
}
