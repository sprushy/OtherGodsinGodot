shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(0.99, 0.66, 0.30, 1.0);

void fragment() {
	vec2 radial = (UV - vec2(0.5)) * 2.0;
	float radius = length(radial);
	float angle = atan(radial.y, radial.x);
	float front = mix(0.09, 0.91, 1.0 - pow(1.0 - progress, 2.1));
	float crest = radius - front;
	float ring = exp(-crest * crest * 370.0);
	float wave = crest + 0.13;
	float wake = 0.34 * exp(-wave * wave * 115.0);
	float rays = pow(0.5 + 0.5 * sin(angle * 11.0 + 1.3 * sin(angle * 3.0)), 6.0);
	float rays_falloff = (1.0 - smoothstep(0.13, 0.69, radius)) * exp(-progress * 5.2);
	float flash = exp(-radius * radius * (28.0 + 36.0 * progress)) * exp(-progress * 6.0);
	float facets = 0.37 + 0.63 * smoothstep(-0.15, 0.53, sin(angle * 7.0 - 0.55));
	float fade = (1.0 - progress) * (1.0 - smoothstep(0.8, 1.0, radius));
	ALBEDO = mix(tint.rgb, vec3(1.0, 0.98, 0.81), clamp(flash + rays * rays_falloff * 0.7, 0.0, 1.0));
	ALPHA = fade * (ring * 0.67 * facets + wake * 0.65 + flash * 0.93 + rays * rays_falloff * 0.92);
}
