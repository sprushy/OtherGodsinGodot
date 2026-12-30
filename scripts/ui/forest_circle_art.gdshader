shader_type canvas_item;

void fragment() {
	vec2 tex_size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 crop = min(tex_size.x, tex_size.y) / tex_size;
	vec2 art_uv = vec2(0.5) + (UV - vec2(0.5)) * crop;
	vec4 art = texture(TEXTURE, art_uv);
	float edge = 1.0 - smoothstep(0.475, 0.495, length(UV - vec2(0.5)));
	COLOR = vec4(art.rgb, art.a * edge);
}
