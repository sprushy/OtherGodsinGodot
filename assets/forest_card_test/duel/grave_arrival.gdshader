shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform float progress : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float radius = length(p);
	float angle = atan(p.y, p.x);
	float fade = 1.0 - smoothstep(0.26, 1.0, progress);
	float rim = 1.0 - smoothstep(0.023, 0.068, abs(radius - 0.35));
	float ripple_radius = mix(0.35, 0.93, progress * (2.0 - progress));
	float ripple = 1.0 - smoothstep(0.016, 0.060, abs(radius - ripple_radius));
	float spiral = pow(0.5 + 0.5 * cos(angle * 3.0 - radius * 12.0 + progress * 10.0), 4.0);
	float center = (1.0 - smoothstep(0.05, 0.33, radius)) * (0.36 + 0.64 * spiral);
	ALBEDO = mix(vec3(0.19, 0.72, 0.85), vec3(0.71, 0.98, 1.0), rim * 0.76);
	ALPHA = fade * (rim * 0.74 + ripple * 0.50 + center * 0.78);
}
