shader_type canvas_item;
render_mode unshaded;
uniform vec2 crop_scale = vec2(1.0);
uniform vec2 crop_center = vec2(0.5);
void fragment(){
	vec2 p = UV - vec2(0.5);
	vec2 art_uv = p * crop_scale + crop_center;
	vec4 art = texture(TEXTURE, art_uv);
	// A smooth circular silhouette with a subtle printed-art edge vignette.
	float r = length(p) * 2.0;
	float mask = 1.0 - smoothstep(0.985, 0.999, r);
	art.rgb *= 1.0 - 0.24 * smoothstep(0.70, 1.0, r);
	COLOR = vec4(art.rgb, art.a * mask);
}

