shader_type canvas_item;
render_mode unshaded;

uniform bool icon = false;
uniform vec2 torch_position = vec2(0.0);
uniform float torch_width = 70.0;
uniform float torch_strength = 0.0;
varying vec2 canvas_position;

float relief_height(vec4 pixel) {
	return icon ? pixel.a * dot(pixel.rgb, vec3(0.299, 0.587, 0.114)) : pixel.a;
}

void vertex() {
	canvas_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 surface = texture(TEXTURE, UV);
	vec2 dx = dFdx(UV) * 1.12;
	vec2 dy = dFdy(UV) * 1.12;
	vec2 slope = vec2(relief_height(texture(TEXTURE, UV + dx)) - relief_height(texture(TEXTURE, UV - dx)),
		relief_height(texture(TEXTURE, UV + dy)) - relief_height(texture(TEXTURE, UV - dy)));
	vec3 pigment = COLOR.rgb;
	if (icon) {
		// The white mark stands above a dark, bevelled plate.
		vec2 lip = smoothstep(vec2(0.0), vec2(0.085), UV) - smoothstep(vec2(0.0), vec2(0.085), 1.0 - UV);
		slope -= lip * 0.83;
		float level = relief_height(surface);
		pigment = mix(vec3(0.10, 0.068, 0.045), vec3(0.94, 0.90, 0.81), level);
	}
	vec3 normal = normalize(vec3(-slope * 1.25, 1.0));
	vec3 daylight = normalize(vec3(-0.54, -0.65, 0.69));
	float bevel = dot(normal, daylight) - daylight.z;
	vec2 to_torch = (torch_position - canvas_position) / max(torch_width, 1.0);
	vec3 torch_direction = normalize(vec3(to_torch, 0.32));
	float torch_bevel = dot(normal, torch_direction) - torch_direction.z;
	float torch = torch_strength * exp(-dot(to_torch, to_torch));
	float relief = max(0.0, bevel) * 0.43 + max(0.0, torch_bevel) * 0.38 * torch;
	float shade = max(0.0, -bevel) * 0.45 + max(0.0, -torch_bevel) * 0.22 * torch;
	// Keep antialiased glyph edges dark so the relief does not soften the ink.
	float depth = icon ? 1.0 : 0.35 * smoothstep(0.78, 1.0, surface.a);
	COLOR.rgb = pigment * (1.0 - shade * depth) + vec3(1.0, 0.78, 0.49) * relief * depth;
}
