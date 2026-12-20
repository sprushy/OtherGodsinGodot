extends Node3D

const LEAF_ATLAS := preload("res://assets/forest_card_test/ambience/falling_leaf_atlas.png")
const LEAF_SHADER := preload("res://assets/forest_card_test/ambience/falling_leaf.gdshader")
const SHAFT_SHADER := preload("res://assets/forest_card_test/ambience/sun_shafts.gdshader")

@export_range(0.0, 0.55, 0.01) var shaft_strength := 0.24
@export_range(0.0, 0.15, 0.001) var center_trim := 0.0

func _ready() -> void:
	var leaf_material := ShaderMaterial.new()
	leaf_material.shader = LEAF_SHADER
	leaf_material.set_shader_parameter("leaf_atlas", LEAF_ATLAS)
	var leaf_mesh := QuadMesh.new()
	leaf_mesh.size = Vector2(0.015, 0.015)
	leaf_mesh.material = leaf_material

	var leaf_fade := Gradient.new()
	leaf_fade.offsets = PackedFloat32Array([0.0, 0.12, 0.65, 1.0])
	leaf_fade.colors = PackedColorArray([
		Color(0.52, 0.76, 0.27, 0.0),
		Color(0.56, 0.80, 0.32, 0.95),
		Color(0.48, 0.72, 0.27, 0.9),
		Color(0.46, 0.68, 0.25, 0.0),
	])

	for side in [-1.0, 1.0]:
		for end in [-1.0, 1.0]:
			var phase: float = side * 0.9 + end * 1.2 + 2.4
			_add_leaf_emitter(side, end, phase, leaf_mesh, leaf_fade)
			for ray in range(3):
				var offset := float(ray - 1) * 0.022
				var start := Vector3(side * (0.493 + offset * 0.22), 0.132 + offset * 0.25, end * (0.237 + offset - center_trim))
				var finish := Vector3(side * (0.365 + offset * 0.43), 0.022, end * (0.177 + offset * 1.25 - center_trim))
				_add_shaft(start, finish, 0.021 + float(ray) * 0.006, phase + float(ray) * 1.47)


func _add_leaf_emitter(side: float, end: float, phase: float, mesh: Mesh, fade: Gradient) -> void:
	var emitter := CPUParticles3D.new()
	emitter.name = "FallingLeaves_%s_%s" % ["East" if side > 0 else "West", "Far" if end > 0 else "Near"]
	emitter.position = Vector3(side * 0.463, 0.154, end * (0.228 - center_trim))
	emitter.emitting = false
	emitter.mesh = mesh
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emitter.amount = 3
	emitter.lifetime = 3.65
	emitter.lifetime_randomness = 0.22
	emitter.preprocess = phase * 0.82
	emitter.randomness = 0.66
	emitter.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	emitter.emission_box_extents = Vector3(0.036, 0.013, 0.088)
	emitter.direction = Vector3(-side * 0.85, -0.5, -end * 0.32).normalized()
	emitter.spread = 27.0
	emitter.gravity = Vector3(-side * 0.003, -0.012, -0.0007)
	emitter.initial_velocity_min = 0.018
	emitter.initial_velocity_max = 0.038
	emitter.particle_flag_rotate_y = true
	emitter.angle_min = -175.0
	emitter.angle_max = 175.0
	emitter.angular_velocity_min = -47.0
	emitter.angular_velocity_max = 63.0
	emitter.scale_amount_min = 0.7
	emitter.scale_amount_max = 1.22
	emitter.anim_offset_max = 0.999
	emitter.color_ramp = fade
	add_child(emitter)
	emitter.emitting = true


func _add_shaft(start: Vector3, finish: Vector3, width: float, phase: float) -> void:
	var direction := finish - start
	var across := Vector3(-direction.z, 0.0, direction.x).normalized() * width
	var corners := [
		start - across * 0.31,
		start + across * 0.31,
		finish + across * 0.65,
		finish - across * 0.65,
	]
	var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for vertex in [0, 1, 2, 0, 2, 3]:
		mesh.set_uv(uv[vertex])
		mesh.add_vertex(corners[vertex])
	mesh.generate_normals()

	var material := ShaderMaterial.new()
	material.shader = SHAFT_SHADER
	material.set_shader_parameter("phase", phase)
	material.set_shader_parameter("strength", shaft_strength)
	var shaft := MeshInstance3D.new()
	shaft.name = "SunShaft"
	shaft.mesh = mesh.commit()
	shaft.material_override = material
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shaft, true)
