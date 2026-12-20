extends Node3D

const GHOST_MASK := preload("res://assets/forest_card_test/duel/comparison/mdpro4/grave_ghost.png")
const GHOST_ARC := preload("res://assets/forest_card_test/duel/comparison/mdpro4/grave_ghost_arc.obj")
const GHOST_SHADER := preload("res://assets/forest_card_test/duel/comparison/mdpro4/grave_ghost.gdshader")
const GHOST_COUNT := 3
# Grave_002 / fxp_UI_grave_inend_001 emits one particle from each Ghost_01–03.
const LIFETIME := 1.0
const FADE_IN_FRACTION := 0.2
const START_ANGULAR_VELOCITY := 1.0
const END_ANGULAR_VELOCITY := 0.24898
const PARTICLE_SCALE := 2.0 * 0.01
const GRAVE_ASPECT := Vector3(1.0, 1.0, 0.62)

var _enabled := true


func set_enabled(enabled: bool) -> void:
	_enabled = enabled
	if not enabled:
		clear()


func clear() -> void:
	for effect: Node3D in get_children():
		effect.hide()
		effect.queue_free()


func play(point: Vector3) -> void:
	if not _enabled:
		return
	var burst := Node3D.new()
	burst.position = point
	burst.scale = GRAVE_ASPECT * PARTICLE_SCALE
	add_child(burst)
	var material := ShaderMaterial.new()
	material.shader = GHOST_SHADER
	material.render_priority = 15
	material.set_shader_parameter("ghost_mask", GHOST_MASK)
	for index in GHOST_COUNT:
		var ghost := MeshInstance3D.new()
		ghost.name = "Ghost_%02d" % (index + 1)
		ghost.mesh = GHOST_ARC
		ghost.rotation.y = TAU * index / GHOST_COUNT
		ghost.material_override = material
		ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		burst.add_child(ghost)
	var tween := burst.create_tween()
	tween.tween_method(_animate.bind(burst, material), 0.0, 1.0, LIFETIME)
	tween.tween_callback(burst.queue_free)


func _animate(age: float, burst: Node3D, material: ShaderMaterial) -> void:
	# Integrate the source's linear Y velocity curve, reflected for Godot's mesh axes.
	var angular_velocity := lerpf(START_ANGULAR_VELOCITY, END_ANGULAR_VELOCITY, age)
	var spin := (START_ANGULAR_VELOCITY + angular_velocity) * 0.5 * age * LIFETIME
	# Keep the orbit aligned to the grave while the ghosts travel around it.
	for index in GHOST_COUNT:
		var ghost := burst.get_child(index) as MeshInstance3D
		ghost.rotation.y = spin + TAU * index / GHOST_COUNT
	var opacity := minf(age / FADE_IN_FRACTION, (1.0 - age) / (1.0 - FADE_IN_FRACTION))
	material.set_shader_parameter("opacity", opacity)
	material.set_shader_parameter("age", age)
