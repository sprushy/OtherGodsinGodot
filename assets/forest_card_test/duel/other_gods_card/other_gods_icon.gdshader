shader_type spatial;
render_mode depth_prepass_alpha;

uniform sampler2D artwork : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
varying float front;

void vertex() {
	front = smoothstep(0.05, 0.65, NORMAL.z);
}

void fragment() {
	vec3 art = texture(artwork, UV).rgb;
	vec3 metal = mix(art * 0.35 + vec3(0.045, 0.050, 0.055), art, front);
	ALBEDO = metal * 0.34;
	EMISSION = metal * mix(0.43, 0.84, front);
	METALLIC = 0.28;
	ROUGHNESS = 0.47;
	ALPHA = opacity;
}
