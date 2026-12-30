shader_type spatial;
// Keep depth ordering for overlapping leaves through the translucent part of the fade.
render_mode world_vertex_coords, cull_disabled, depth_prepass_alpha, depth_draw_always;

uniform sampler2D foliage : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
uniform float sway_distance = 0.0028;
uniform float ground_height = 0.0;
uniform float surface_roughness = 0.86;
uniform float surface_specular = 0.22;
uniform bool transmit_torchlight = true;
uniform vec3 torch_origin;
uniform vec3 torch_axis = vec3(0.0, -1.0, 0.0);
uniform float torch_strength = 0.0;
uniform float torch_occluder_fade = 0.0;
uniform vec3 torch_camera_position;
varying vec3 leaf_position;

void vertex() {
	float weight = smoothstep(0.035, 0.14, VERTEX.y - ground_height);
	vec2 p = VERTEX.xz;
	float gust = sin(TIME * 1.14 + dot(p, vec2(6.7, -9.1)));
	float flutter = sin(TIME * 2.37 + dot(p, vec2(-26.0, 17.0)));
	float crosswind = sin(TIME * 0.87 + dot(p, vec2(5.2, 8.0)));
	VERTEX.xz += weight * sway_distance * (
		vec2(0.88, 0.42) * (gust + flutter * 0.19) + vec2(-0.2, 0.53) * crosswind
	);
	leaf_position = VERTEX;
}

void fragment() {
	vec4 texel = texture(foliage, UV);
	if (texel.a < 0.5) {
		discard;
	}
	vec3 from_flame = leaf_position - torch_origin;
	float fade = 0.0;
	if (torch_occluder_fade > 0.0 && distance(INV_VIEW_MATRIX[3].xyz, torch_camera_position) < 0.001) {
		float ahead_of_flame = -dot(torch_axis, from_flame);
		if (ahead_of_flame > 0.0) {
			float from_view_ray = length(cross(torch_axis, from_flame));
			// Ease from 25% opacity at the centre to full opacity at the edge.
			float radial = 1.0 - smoothstep(0.0, 0.068, from_view_ray);
			fade = 0.75 * torch_occluder_fade
				* smoothstep(0.0, 0.004, ahead_of_flame)
				* radial;
		}
	}
	ALBEDO = texel.rgb * tint.rgb;
	ROUGHNESS = surface_roughness;
	SPECULAR = surface_specular;
	if (transmit_torchlight && torch_strength > 0.0 && from_flame.y > 0.0 && from_flame.y < 0.082) {
		// Lower leaves transmit a little of the warm light coming from beneath them.
		float above = smoothstep(0.0, 0.014, from_flame.y)
			* (1.0 - smoothstep(0.045, 0.082, from_flame.y));
		float reach = 1.0 - smoothstep(0.024, 0.095, length(from_flame));
		float spread = 1.0 - smoothstep(0.016, 0.051, length(cross(torch_axis, from_flame)));
		EMISSION = ALBEDO * vec3(0.70, 0.35, 0.13) * (above * reach * spread * torch_strength);
	}
	ALPHA = 1.0 - fade;
}
