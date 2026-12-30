extends OmniLight3D


func _init() -> void:
	light_color = Color(1.0, 0.60, 0.29)
	light_specular = 0.48
	omni_range = 4.0
	omni_attenuation = 1.45
	hide()


func illuminate(camera: Camera3D, uv: Vector2, strength: float) -> void:
	visible = strength > 0.0
	if not visible:
		return
	var viewport_size := camera.get_viewport().get_visible_rect().size
	# Stand the light farther off the miniatures and map cursor travel to a
	# smaller sweep so nearby movement is visible without a sharp hotspot.
	var torch_depth := camera.global_position.length() - 0.88
	var projected_uv := Vector2(0.5, 0.5).lerp(uv, 0.52)
	global_position = camera.project_position(projected_uv * viewport_size, torch_depth)
	light_energy = strength * 0.77
