shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D trail_mask : filter_linear_mipmap, repeat_disable;
uniform vec4 outer_color : source_color;
uniform vec4 core_color : source_color;
uniform float dissolve : hint_range(0.0, 1.0) = 1.0;
uniform float tip : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float lag = tip - UV.x;
	float visible = smoothstep(0.0, 0.022, lag) * (1.0 - smoothstep(0.12, 0.64, lag));
	vec3 pattern = texture(trail_mask, UV).rgb;
	float feather = smoothstep(0.0, 0.15, UV.y) * (1.0 - smoothstep(0.85, 1.0, UV.y));
	ALBEDO = mix(outer_color.rgb, core_color.rgb, pattern.g);
	ALPHA = COLOR.a * (1.0 - dissolve) * visible * feather * pattern.r;
}
