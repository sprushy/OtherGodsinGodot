shader_type canvas_item;
render_mode blend_premul_alpha;

// The live artwork fills the entire preview behind the details overlay.
uniform float corner_radius : hint_range(0.0, 0.5) = 0.06;
uniform float aspect = 1.61803398875;
uniform bool cutout = false;
uniform vec2 torch_uv = vec2(0.5);
uniform float torch_strength = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	// The rounded silhouette is measured in units of the card width.
	vec2 card_scale = vec2(1.0, aspect);
	vec2 torch_delta = (UV - torch_uv) * card_scale;
	float torch_distance = dot(torch_delta, torch_delta);
	float light = 0.77 * torch_strength * exp(-torch_distance * 43.0);
	vec3 torch_tint = vec3(0.48, 0.225, 0.065);
	vec3 bounce = vec3(0.125, 0.049, 0.014) * tex.a;
	vec3 headroom = max(vec3(tex.a) - tex.rgb, vec3(0.0));
	tex.rgb += min((tex.rgb * torch_tint + bounce) * light, headroom);
	vec2 p = (UV - vec2(0.5)) * card_scale;
	vec2 half_size = card_scale * 0.5;
	float radius = cutout ? 0.0 : min(corner_radius, min(half_size.x, half_size.y));
	vec2 q = abs(p) - (half_size - vec2(radius));
	float dist = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
	float aa = max(fwidth(dist), 1e-5);
	float alpha = 1.0 - smoothstep(-aa, aa, dist);
	// The preview viewport already provides premultiplied color.
	COLOR = tex * alpha;
}
