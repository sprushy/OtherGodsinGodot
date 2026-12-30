shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

#include "res://assets/forest_card_test/ambience/torch_cursor/torch_shadow_region.gdshaderinc"

uniform sampler2D surface_texture : source_color, hint_default_white, filter_linear_mipmap;
uniform vec4 surface_tint : source_color = vec4(1.0);
uniform float surface_roughness = 0.86;
varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float clearance = torch_shadow_clearance(world_position);
	if (clearance <= 0.0) {
		discard;
	}
	ALBEDO = (texture(surface_texture, UV) * surface_tint).rgb;
	ROUGHNESS = surface_roughness;
	ALPHA = clearance * 0.42;
}
