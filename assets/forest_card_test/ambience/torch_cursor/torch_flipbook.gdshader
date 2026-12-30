shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform sampler2D flame_atlas : source_color, filter_linear, repeat_disable;
uniform float frame = 0.0;
uniform vec2 flame_size = vec2(25.0, 30.0);
uniform vec2 padding = vec2(28.0, 16.0);
uniform vec2 wick = vec2(0.5, 0.89);
uniform float bend_falloff = 0.22;
uniform float bend = 0.0;
uniform float height_scale = 1.0;
uniform float light_strength = 1.0;
uniform vec3 tongue_frame_offsets = vec3(12.0, 27.0, 42.0);

vec4 sample_frame(float index, vec2 uv) {
	vec2 cell = vec2(mod(index, 8.0), floor(index / 8.0));
	vec2 pixels = vec2(192.0, 256.0);
	vec2 safe_uv = (uv * (pixels - 2.0) + 1.0) / pixels;
	vec4 color = texture(flame_atlas, (cell + safe_uv) / vec2(8.0, 9.0));
	return vec4(color.rgb * color.a, color.a);
}

vec4 animated_flame(vec2 uv, float time) {
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
		return vec4(0.0);
	}
	float index = floor(time);
	return mix(sample_frame(index, uv), sample_frame(mod(index + 1.0, 72.0), uv), fract(time));
}

void fragment() {
	vec2 uv = (UV * (flame_size + padding * 2.0) - padding) / flame_size;
	// Undo the bend around the wick to sample the original flame.
	uv.y = wick.y + (uv.y - wick.y) / height_scale;
	float rise = max(wick.y - uv.y, 0.0);
	uv.x -= (bend / flame_size.x) * rise / (rise + bend_falloff);
	vec4 flame = animated_flame(uv, frame);
	// Three shorter, separately phased tongues rise from the same fuel bed.
	for (int i = 0; i < 3; i++) {
		float index = float(i);
		vec2 root = vec2(0.37 + index * 0.13, 0.93);
		vec2 tongue_uv = (uv - root) / vec2(0.37, 0.48 - abs(index - 1.0) * 0.055) + wick;
		vec4 tongue = animated_flame(tongue_uv, mod(frame + tongue_frame_offsets[i], 72.0)) * 0.68;
		flame = tongue + flame * (1.0 - tongue.a);
	}
	flame.rgb *= mix(vec3(0.94, 0.74, 0.54), vec3(1.0), light_strength);
	COLOR = flame;
}
