extends Node2D

const HEAT_SHADER := preload("res://assets/forest_card_test/ambience/torch_cursor/torch_heat_shimmer.gdshader")
const SMOKE_TEXTURE := preload("res://assets/forest_card_test/ambience/torch_cursor/smoke_wisp.png")
const WISP_TEXTURE := preload("res://assets/forest_card_test/ambience/torch_cursor/soft_glow.png")
const EMBER_TEXTURE := preload("res://assets/forest_card_test/ambience/torch_cursor/ember.png")
const HEAT_RECT := Rect2(-20.0, -53.0, 40.0, 46.0)
const COPY_MARGIN := 6.0

var _back_buffer: BackBufferCopy
var _shimmer: ColorRect
var _heat_material: ShaderMaterial
var _smoke: CPUParticles2D
var _wisps: CPUParticles2D
var _embers: CPUParticles2D
var _copy_in_framebuffer_pixels := false


func _ready() -> void:
	_copy_in_framebuffer_pixels = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	_back_buffer = BackBufferCopy.new()
	_back_buffer.name = "HeatBackBuffer"
	_back_buffer.copy_mode = BackBufferCopy.COPY_MODE_RECT
	_back_buffer.rect = HEAT_RECT.grow(COPY_MARGIN)
	_back_buffer.hide()
	add_child(_back_buffer)

	_shimmer = ColorRect.new()
	_shimmer.name = "HeatShimmer"
	_shimmer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shimmer.position = HEAT_RECT.position
	_shimmer.size = HEAT_RECT.size
	_heat_material = ShaderMaterial.new()
	_heat_material.shader = HEAT_SHADER
	_shimmer.material = _heat_material
	_shimmer.hide()
	add_child(_shimmer)

	_smoke = _make_particles("Smoke", SMOKE_TEXTURE, 8, 1.65, 20.0, Vector2(17, 26), -17.0, true, [
		Color(0.35, 0.30, 0.26, 0.0), Color(0.38, 0.33, 0.29, 0.57),
		Color(0.32, 0.32, 0.32, 0.37), Color(0.25, 0.25, 0.25, 0.0),
	])
	_wisps = _make_particles("FlameWisps", WISP_TEXTURE, 7, 0.43, 9.0, Vector2(22, 38), -5.0, false, [
		Color(1.0, 0.80, 0.20, 0.0), Color(1.0, 0.37, 0.03, 0.32),
		Color(0.93, 0.11, 0.015, 0.16), Color(0.30, 0.02, 0.0, 0.0),
	])
	_embers = _make_particles("Embers", EMBER_TEXTURE, 6, 1.05, 4.2, Vector2(33, 54), -9.0, false, [
		Color(1.0, 0.85, 0.35, 0.0), Color(1.0, 0.57, 0.12, 1.0),
		Color(1.0, 0.22, 0.025, 0.68), Color(0.35, 0.035, 0.0, 0.0),
	])


func follow(wick: Vector2, wind: Vector2, heat: float) -> void:
	position = wick
	_shimmer.position = HEAT_RECT.position + wind * 5.0
	var copy_rect := Rect2(_shimmer.position, HEAT_RECT.size).grow(COPY_MARGIN)
	if _copy_in_framebuffer_pixels:
		# Compatibility reads BackBufferCopy's rectangle without the canvas transform.
		copy_rect = get_viewport().get_final_transform() * (get_global_transform_with_canvas() * copy_rect)
	_back_buffer.rect = copy_rect
	_heat_material.set_shader_parameter("heat", heat)
	_back_buffer.show()
	_shimmer.show()
	_smoke.gravity = Vector2(0, -5) + wind * 34.0
	_wisps.gravity = Vector2(0, -37) + wind * 55.0
	_embers.gravity = Vector2(0, -8) + wind * 49.0
	if not _smoke.emitting:
		_smoke.emitting = true
		_wisps.emitting = true
		_embers.emitting = true


func release() -> void:
	if not _shimmer.visible:
		return
	_shimmer.hide()
	_back_buffer.hide()
	_smoke.emitting = false
	_wisps.emitting = false
	_embers.emitting = false


func _make_particles(
		name_hint: String, texture: Texture2D, count: int, lifetime: float, width: float,
		speeds: Vector2, offset_y: float, expands: bool, colors: Array[Color]
) -> CPUParticles2D:
	var emitter := CPUParticles2D.new()
	emitter.name = name_hint
	emitter.texture = texture
	emitter.amount = count
	emitter.lifetime = lifetime
	emitter.lifetime_randomness = 0.26
	emitter.randomness = 0.65
	emitter.local_coords = false
	emitter.position.y = offset_y
	emitter.direction = Vector2.UP
	emitter.spread = 27.0 if expands else 18.0
	emitter.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	emitter.emission_sphere_radius = 2.8
	emitter.initial_velocity_min = speeds.x
	emitter.initial_velocity_max = speeds.y
	emitter.angle_min = -180.0
	emitter.angle_max = 180.0
	emitter.angular_velocity_min = -40.0
	emitter.angular_velocity_max = 40.0
	emitter.scale_amount_min = width * 0.63 / texture.get_width()
	emitter.scale_amount_max = width * 1.27 / texture.get_width()
	var size_over_life := Curve.new()
	size_over_life.max_value = 1.65
	size_over_life.add_point(Vector2(0.0, 0.35 if expands else 0.52))
	size_over_life.add_point(Vector2(0.49 if expands else 0.22, 1.0))
	size_over_life.add_point(Vector2(1.0, 1.65 if expands else 0.08))
	emitter.scale_amount_curve = size_over_life
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.17, 0.58, 1.0])
	ramp.colors = PackedColorArray(colors)
	emitter.color_ramp = ramp
	emitter.emitting = false
	add_child(emitter)
	return emitter
