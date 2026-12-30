shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 liquid_torch_position = vec3(0.0);
uniform float liquid_torch_energy = 0.0;

varying vec3 sphere_position;
varying vec3 view_direction;

float hash_cell(vec3 cell) {
	return fract(sin(dot(cell, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float liquid_noise(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	vec3 blend = f * f * (3.0 - 2.0 * f);
	float low = mix(mix(hash_cell(cell), hash_cell(cell + vec3(1, 0, 0)), blend.x),
		mix(hash_cell(cell + vec3(0, 1, 0)), hash_cell(cell + vec3(1, 1, 0)), blend.x), blend.y);
	float high = mix(mix(hash_cell(cell + vec3(0, 0, 1)), hash_cell(cell + vec3(1, 0, 1)), blend.x),
		mix(hash_cell(cell + vec3(0, 1, 1)), hash_cell(cell + vec3(1, 1, 1)), blend.x), blend.y);
	return mix(low, high, blend.z);
}

// The procedural palette was authored against the Compatibility renderer.
// Forward+ and Mobile instead expect linear shader output. Convert the final
// authored colours, not the noise or liquid integration, to retain the curls.
vec3 mana_srgb_to_linear(vec3 rgb) {
	return mix(rgb / 12.92, pow((rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), rgb));
}

void vertex() {
	sphere_position = normalize(VERTEX);
	// The preview camera is orthographic. Trace the liquid in sphere space.
	view_direction = mat3(inverse(MODEL_MATRIX)) * INV_VIEW_MATRIX[2].xyz;
}

void fragment() {
	vec3 entry = normalize(sphere_position);
	vec3 view_axis = normalize(view_direction);
	float thickness = max(0.0, 2.0 * dot(entry, view_axis));
	float step_length = thickness / 10.0;
	float drift = TIME * 0.60;
	vec3 liquid_color = vec3(0.0);
	float transmittance = 1.0;
	for (int i = 0; i < 10; i++) {
		vec3 p = entry - view_axis * ((float(i) + 0.5) * step_length);
		vec3 to_torch = liquid_torch_position - p;
		float scatter = clamp(liquid_torch_energy / (0.34 + 0.46 * dot(to_torch, to_torch)), 0.0, 1.0);
		float angle = p.z * 1.8 + drift * 0.65;
		float c = cos(angle);
		float s = sin(angle);
		p.xy = mat2(vec2(c, s), vec2(-s, c)) * p.xy;
		vec3 flow = p * 2.2 + vec3(0.0, -drift * 0.48, drift * 0.25);
		float ripple = liquid_noise(flow * 1.7 + vec3(7.0, 2.0, -3.0));
		float plume = liquid_noise(flow + vec3(ripple, -ripple, ripple) * 0.85);
		float curl = cos(flow.y * 6.0 + flow.z * 2.0 + plume * 6.5);
		float glow = smoothstep(0.19, 0.75, plume * 0.79 + curl * 0.23);
		float density = mix(0.34, 1.55, glow);
		float opacity = 1.0 - exp(-density * step_length);
		vec3 bright = mix(vec3(0.18, 0.11, 0.63), vec3(0.045, 0.45, 1.0), ripple);
		vec3 color = mix(vec3(0.006, 0.014, 0.080), bright, glow * glow);
		// Torchlight scatters through the blue liquid, revealing the brighter curls.
		vec3 royal_blue = mix(vec3(0.012, 0.032, 0.19), vec3(0.075, 0.24, 0.94), glow);
		color = mix(color, royal_blue, scatter);
		liquid_color += transmittance * color * opacity;
		transmittance *= 1.0 - opacity;
	}
	// The glass surface also catches direct highlights from the preview lights.
	vec3 glass_color = vec3(0.012, 0.020, 0.047) + liquid_color * 0.28;
	vec3 liquid_emission = liquid_color * 1.64;
	if (!OUTPUT_IS_SRGB) {
		glass_color = mana_srgb_to_linear(glass_color);
		liquid_emission = mana_srgb_to_linear(liquid_emission);
	}
	ALBEDO = glass_color;
	EMISSION = liquid_emission;
	ROUGHNESS = 0.20;
	METALLIC = 0.04;
	SPECULAR = 0.72;
	CLEARCOAT = 0.85;
	CLEARCOAT_ROUGHNESS = 0.19;
}
