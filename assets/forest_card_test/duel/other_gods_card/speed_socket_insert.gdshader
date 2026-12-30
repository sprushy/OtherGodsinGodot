shader_type spatial;
render_mode diffuse_burley, specular_disabled;

uniform bool occupied = false;
uniform vec4 tint : source_color = vec4(1.0, 0.025, 0.045, 1.0);
uniform float luminance = 1.0;
uniform float core_boost = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise21(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float across = abs(UV.y * 2.0 - 1.0);
	float grain = noise21(UV * vec2(125.0, 18.0));
	float along = smoothstep(0.0, 0.055, UV.x) * (1.0 - smoothstep(0.945, 1.0, UV.x));
	if (occupied) {
		// Optical saturation rather than a painted stripe: a hot, still
		// coloured centre gently diffuses into the equally coloured glass.
		// No separate dark outline, chrome reflection or white centreline.
		float heat = exp(-across * across * 2.4);
		vec3 hot_tint = pow(tint.rgb, vec3(0.40));
		vec3 optical_colour = mix(tint.rgb, hot_tint, 0.13 + 0.87 * heat);
		float strength = (0.80 + 0.22 * heat) * (0.94 + 0.07 * luminance);
		// Modulate the actual glowing diffuser as well as its optical halo.
		// At luminance 1.15 this is exactly one, preserving the reference look.
		strength *= 1.0 + 0.45 * (luminance - 1.15);
		// A fine diffuser grain is only perceptible when inspecting closely.
		strength *= 0.985 + 0.025 * grain;
		strength *= mix(1.0, core_boost, heat);
		ALBEDO = tint.rgb * 0.012;
		EMISSION = optical_colour * strength;
	} else {
		// Precisely the same light, switched off. The rounded dark smoked
		// diffuser remains visible, without a separate frame or metal lip.
		float centre = 1.0 - smoothstep(0.25, 0.95, across);
		ALBEDO = mix(vec3(0.012, 0.015, 0.016), vec3(0.071, 0.077, 0.081), centre) * (0.89 + 0.16 * grain) * (0.76 + 0.24 * along);
		EMISSION = ALBEDO * 0.16;
	}
	ROUGHNESS = 0.72;
	SPECULAR = 0.0;
}

void light() {
	// The actual local lights are confined to the optical surfaces.
	// Reflect only a restrained contribution, preserving the uniform
	// colour of the diffusing lens instead of producing pinprick hotspots.
	vec3 incoming = LIGHT_COLOR * ATTENUATION;
	float peak = max(incoming.r, max(incoming.g, incoming.b));
	incoming *= min(1.0, 0.22 / max(peak, 0.0001));
	DIFFUSE_LIGHT += incoming * max(dot(NORMAL, LIGHT), 0.0);
}
