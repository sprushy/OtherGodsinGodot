shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

#include "res://assets/forest_card_test/duel/other_gods_card/stealth/fog_cursor_brush.gdshaderinc"

uniform sampler2D smoke_texture : filter_linear, repeat_disable;
uniform sampler2D cloud_texture : filter_linear, repeat_enable;
uniform sampler2D detail_texture : filter_linear, repeat_enable;
uniform float amount = 0.0;
uniform float fog_alpha = 0.42;
uniform float silver_magic = 0.0;
uniform float motion = 0.0;
uniform float phase = 0.0;
uniform float exhale = 0.0;
uniform vec2 card_scale = vec2(1.20, 1.14);

vec2 rotate_uv(vec2 uv, float angle) {
	float s = sin(angle);
	float c = cos(angle);
	vec2 p = uv - vec2(0.5);
	return vec2(p.x * c - p.y * s, p.x * s + p.y * c) + vec2(0.5);
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * card_scale + vec2(0.5);
	vec3 brush = fog_cursor_brush(SCREEN_UV);
	vec2 displacement = brush.xy * 0.28 / brush_screen_scale;
	// Inverse sampling pushes the smoke away while remaining aligned to the cursor.
	p -= dFdx(p) * (displacement.x / dFdx(SCREEN_UV.x))
		+ dFdy(p) * (displacement.y / dFdy(SCREEN_UV.y));
	vec2 mouth_delta = p - vec2(0.5, 0.63);
	vec2 plume = mouth_delta * vec2(3.2, 2.8);
	float breathing = exhale * exp(-dot(plume, plume)) * smoothstep(-0.09, 0.08, mouth_delta.y);
	p -= vec2(mouth_delta.x * 0.13, 0.031 + max(mouth_delta.y, 0.0) * 0.10) * breathing;
	float t = motion * 0.29 + phase;
	vec2 drift = vec2(sin(t * 0.71), cos(t * 0.53)) * 0.09;
	float smoke_a = texture(smoke_texture, rotate_uv(p + drift, phase + sin(t * 0.36) * 0.22)).a;
	float smoke_b = texture(smoke_texture, rotate_uv(p - drift * 0.74, phase + 2.1 + cos(t * 0.30) * 0.18)).a;
	float cloud = texture(cloud_texture, p * 1.23 + vec2(t * 0.043, -t * 0.035)).r;
	float detail = texture(detail_texture, p * 2.74 - vec2(t * 0.061, t * 0.05)).r;
	float smoke = smoothstep(0.025, 0.61, max(smoke_a, smoke_b * 0.86));
	float density = clamp(smoke * (0.50 + cloud * 0.38) + cloud * 0.16 + detail * 0.11, 0.0, 1.0);
	density *= 1.0 - smoothstep(0.0, 0.92, brush.z);
	vec2 edge = min(UV, vec2(1.0) - UV);
	float feather = smoothstep(0.0, 0.15, edge.x) * smoothstep(0.0, 0.13, edge.y);
	ALBEDO = mix(vec3(0.32, 0.37, 0.43), vec3(0.73, 0.80, 0.86), cloud * 0.65 + smoke * 0.25);
	float wisps = pow(clamp(smoke * (0.55 + detail * 0.65), 0.0, 1.0), 3.0);
	ALBEDO = mix(ALBEDO, vec3(0.78, 0.84, 0.92) + wisps * vec3(0.20, 0.20, 0.18), silver_magic);
	ALPHA = density * feather * fog_alpha * amount;
}
