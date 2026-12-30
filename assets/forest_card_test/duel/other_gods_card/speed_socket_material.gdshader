shader_type spatial;
render_mode diffuse_burley, specular_disabled;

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
	float grain = noise21(UV * vec2(16.0, 115.0));
	float mottling = noise21(UV * vec2(23.0, 7.0));
	float transverse = abs(UV.y * 2.0 - 1.0);
	// Machined, dark patinated bronze, with a warmer burnished bevel
	// surrounding the recessed optical insert. The outer wall stays dark.
	float bevel = smoothstep(0.48, 0.63, transverse) * (1.0 - smoothstep(0.78, 0.98, transverse));
	float lip = smoothstep(0.49, 0.56, transverse) * (1.0 - smoothstep(0.60, 0.69, transverse));
	vec3 bronze = mix(vec3(0.075, 0.053, 0.035), vec3(0.29, 0.19, 0.105), bevel);
	bronze = mix(bronze, vec3(0.35, 0.24, 0.135), lip * 0.38);
	float machining = 0.87 + 0.16 * grain + 0.12 * mottling;
	ALBEDO = bronze * machining;
	// A small warm floor preserves the sculpted bezel in deep shadow.
	EMISSION = bronze * 0.052;
	METALLIC = 0.0;
	ROUGHNESS = mix(0.88, 0.55, bevel);
	SPECULAR = 0.0;
}

void light() {
	// At card scale an adjacent point light can yield an extreme contribution.
	// Bound the intensity without clipping individual RGB channels to white.
	vec3 incoming = LIGHT_COLOR * ATTENUATION;
	float peak = max(incoming.r, max(incoming.g, incoming.b));
	incoming *= min(1.0, 0.38 / max(peak, 0.0001));
	float facing = max(dot(NORMAL, LIGHT), 0.0);
	// A restrained, broad reflection shares the light's hue instead of
	// adding a white specular streak to a coloured band.
	vec3 half_dir = normalize(LIGHT + VIEW);
	float reflection = pow(max(dot(NORMAL, half_dir), 0.0), 16.0) * facing;
	DIFFUSE_LIGHT += incoming * (facing * 0.90 + reflection * 0.12);
}
