shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D ghost_mask : filter_linear, repeat_disable;
uniform float opacity : hint_range(0.0, 1.0) = 0.0;
uniform float age = 0.0;

void vertex() {
	// The prefab flattens the curved particle mesh along the well's Y axis.
	VERTEX.y = 0.0;
}

void fragment() {
	vec2 uv = UV;
	uv.y += sin(uv.x * 17.0 - age * 5.0) * 0.025;
	// fxm_grave_ghost_001 selects red from the packed texture.
	float mask = texture(ghost_mask, uv).r;
	ALBEDO = vec3(0.1411765, 1.0666667, 1.945098);
	ALPHA = smoothstep(0.14, 0.58, mask) * opacity;
}
