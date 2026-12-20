shader_type spatial;
render_mode unshaded, depth_draw_never;

uniform sampler2D symbol : source_color, filter_linear_mipmap, repeat_disable;

void fragment() {
	vec2 panel = abs(UV - vec2(0.5)) - vec2(0.375);
	float edge = length(max(panel, vec2(0.0))) + min(max(panel.x, panel.y), 0.0) - 0.125;
	float aa = max(fwidth(edge), 0.001);
	float border = smoothstep(-0.049, -0.024, edge);
	vec2 image_uv = (UV - vec2(0.5)) * vec2(1.72, 1.17) + vec2(0.5);
	vec4 image = texture(symbol, image_uv);
	vec2 inside = step(vec2(0.0), image_uv) * step(image_uv, vec2(1.0));
	vec3 backing = mix(vec3(0.07, 0.10, 0.16), vec3(0.84, 0.88, 0.96), border);
	ALBEDO = mix(backing, image.rgb, image.a * inside.x * inside.y);
	ALPHA = 0.96 * (1.0 - smoothstep(-aa, 0.0, edge));
}
