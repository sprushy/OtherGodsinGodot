shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D cursor_art : filter_linear, repeat_disable;

void fragment() {
	vec4 art = texture(cursor_art, UV);
	// Canvas viewports store premultiplied color.
	ALBEDO = art.rgb / max(art.a, 0.001);
	ALPHA = art.a;
}
