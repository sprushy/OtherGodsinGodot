uniform vec3 torch_origin;
uniform vec3 torch_axis = vec3(0.0, -1.0, 0.0);
uniform float torch_cone_slope;
uniform float torch_clear_range;
uniform float torch_clear_strength = 0.0;

float torch_shadow_clearance(vec3 world_position) {
	if (torch_clear_strength <= 0.0) {
		return 0.0;
	}
	vec3 to_surface = world_position - torch_origin;
	float depth = dot(to_surface, torch_axis);
	if (depth <= 0.0 || depth >= torch_clear_range) {
		return 0.0;
	}
	float radius = depth * torch_cone_slope;
	float from_axis = length(to_surface - torch_axis * depth);
	return torch_clear_strength * (1.0 - smoothstep(radius * 0.33, radius * 0.82, from_axis));
}
