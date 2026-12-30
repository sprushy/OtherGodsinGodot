shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D panel_texture : source_color, filter_linear, repeat_disable;
uniform float strip_uv_height = 0.063;

void fragment() {
	vec4 panel = texture(panel_texture, vec2(UV.x, UV.y * strip_uv_height));
	if (panel.a <= 0.001) {
		discard;
	}
	// The transparent canvas render target contains premultiplied RGB.
	ALBEDO = panel.rgb / max(panel.a, 0.001);
	ALPHA = panel.a;
}
