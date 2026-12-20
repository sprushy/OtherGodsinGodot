shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D shade_mask : source_color, filter_linear_mipmap_anisotropic;
uniform float shade_strength = 0.65;
uniform float sun_strength = 0.19;
uniform float phase = 0.0;
uniform float center_trim = 0.0;
uniform vec2 board_origin = vec2(0.0);
varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz - board_origin;
}

void fragment() {
	vec2 drift = vec2(sin(TIME * 0.91 + phase), sin(TIME * 0.66 + phase * 1.4));
	vec4 shade = texture(shade_mask, UV + drift * vec2(0.011, 0.008));
	float shadow = shade.a * shade_strength;

	float edge = smoothstep(0.36, 0.42, abs(world_xz.x))
		* (1.0 - smoothstep(0.475, 0.56, abs(world_xz.x)));
	float gap = 1.0 - smoothstep(0.026, 0.111, abs(abs(world_xz.y) - (0.219 - center_trim)));
	float streak = 0.5 + 0.5 * sin(abs(world_xz.x) * 57.0 + world_xz.y * 72.0 + TIME * 0.52 + phase);
	float flicker = 0.72 + 0.28 * sin(TIME * 0.86 + world_xz.y * 7.0 + phase);
	float sun = edge * gap * mix(0.27, 1.0, smoothstep(0.23, 0.87, streak)) * (1.0 - shade.a) * flicker * sun_strength;

	ALBEDO = mix(shade.rgb, vec3(1.0, 0.86, 0.46), sun / max(shadow + sun, 0.001));
	ALPHA = clamp(shadow + sun, 0.0, 1.0);
}
