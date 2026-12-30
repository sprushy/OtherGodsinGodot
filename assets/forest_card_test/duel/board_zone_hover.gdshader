shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform float pulse : hint_range(0.0, 1.0) = 0.5;
uniform vec4 torch_color : source_color = vec4(1.0, 0.58, 0.28, 1.0);

void fragment() {
	float across = min(UV.x, 1.0 - UV.x);
	float along = min(UV.y, 1.0 - UV.y);
	float glow = smoothstep(0.0, 0.17, across) * smoothstep(0.0, 0.14, along);
	ALBEDO = torch_color.rgb;
	ALPHA = glow * mix(0.11, 0.22, pulse);
}
