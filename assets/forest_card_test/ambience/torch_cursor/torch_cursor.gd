extends CanvasLayer

const BODY := preload("res://assets/forest_card_test/ambience/torch_cursor/forged_torch_body.png")
const FLIPBOOK := preload("res://assets/forest_card_test/ambience/torch_cursor/flame_flipbook_8x9.png")
const FLAME_SHADER := preload("res://assets/forest_card_test/ambience/torch_cursor/torch_flipbook.gdshader")
const WORLD_ART_SHADER := preload("res://assets/forest_card_test/ambience/torch_cursor/torch_world_art.gdshader")
const EFFECTS := preload("res://assets/forest_card_test/ambience/torch_cursor/torch_effects.gd")
const BODY_WICK := Vector2(74.82, 40.59)
const BODY_SCALE := 0.21
const FLAME_SIZE := Vector2(25.0, 30.0)
const FLAME_PADDING := Vector2(28.0, 16.0)
const FLAME_WICK := Vector2(0.5, 0.89)
const FLAME_FRAME_SIZE := Vector2(192.0, 256.0)
const FLAME_BEND := 31.0
const BEND_FALLOFF := 0.22
const VERTICAL_WIND := 0.52
const WIND_SPEED := 440.0
const WIND_RESPONSE := 22.0
const WIND_SETTLE := 8.0
const LIGHT_DIM := 0.66
const LIGHT_RESPONSE := 18.0
const FRAME_COUNT := 72
const LOOP_MSEC := 3000
const TONGUE_FRAME_OFFSETS := Vector3(12.0, 27.0, 42.0)
const ART_VIEWPORT_SIZE := Vector2i(96, 104)
const ART_RENDER_SCALE := 2

# Alpha-weighted brightness of the imported flame frames, normalized around 0.92.
const FRAME_LIGHT := [
	0.923, 0.935, 0.941, 0.941, 0.935, 0.929, 0.929, 0.929,
	0.923, 0.916, 0.912, 0.909, 0.906, 0.902, 0.902, 0.904,
	0.910, 0.915, 0.918, 0.925, 0.932, 0.932, 0.930, 0.927,
	0.916, 0.898, 0.888, 0.884, 0.888, 0.896, 0.908, 0.923,
	0.943, 0.963, 0.980, 0.991, 0.994, 0.989, 0.977, 0.960,
	0.944, 0.934, 0.923, 0.908, 0.891, 0.872, 0.856, 0.849,
	0.845, 0.842, 0.843, 0.849, 0.860, 0.877, 0.894, 0.909,
	0.924, 0.938, 0.950, 0.957, 0.960, 0.963, 0.961, 0.955,
	0.947, 0.941, 0.935, 0.929, 0.921, 0.912, 0.911, 0.916,
]

# Centers of the bright flame core, including the three tongues, sampled every third frame.
const CORE_FRAME_STEP := 3.0
const FRAME_CORE := [
	Vector2(96, 186), Vector2(94, 184), Vector2(93, 187), Vector2(94, 188),
	Vector2(94, 188), Vector2(94, 188), Vector2(95, 188), Vector2(94, 185),
	Vector2(92, 186), Vector2(93, 191), Vector2(94, 191), Vector2(93, 187),
	Vector2(93, 185), Vector2(95, 186), Vector2(96, 185), Vector2(95, 190),
	Vector2(94, 192), Vector2(94, 192), Vector2(93, 188), Vector2(92, 186),
	Vector2(94, 186), Vector2(94, 187), Vector2(95, 188), Vector2(96, 189),
]

var _art: Node2D
var _screen_art: Sprite2D
var _world_art: Sprite3D
var _flame_material: ShaderMaterial
var _effects: EFFECTS
var _owns_mouse_mode := false
var external_cursor_owner := false
var _wind := Vector2.ZERO
var light_offset := Vector2.ZERO
var light_factor := 1.0
var light_strength := 0.0


func _ready() -> void:
	layer = 8
	_effects = EFFECTS.new()
	_effects.name = "TorchEffects"
	add_child(_effects)
	_art = Node2D.new()
	_art.hide()
	add_child(_art)

	var art_viewport := SubViewport.new()
	art_viewport.size = ART_VIEWPORT_SIZE * ART_RENDER_SCALE
	art_viewport.size_2d_override = ART_VIEWPORT_SIZE
	art_viewport.size_2d_override_stretch = true
	art_viewport.disable_3d = true
	art_viewport.transparent_bg = true
	add_child(art_viewport)
	var artwork := Node2D.new()
	artwork.position = Vector2(ART_VIEWPORT_SIZE) * 0.5
	art_viewport.add_child(artwork)
	var artwork_texture := art_viewport.get_texture()

	_screen_art = Sprite2D.new()
	_screen_art.texture = artwork_texture
	_screen_art.scale = Vector2.ONE / ART_RENDER_SCALE
	var screen_material := CanvasItemMaterial.new()
	screen_material.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	_screen_art.material = screen_material
	_art.add_child(_screen_art)

	_world_art = Sprite3D.new()
	_world_art.texture = artwork_texture
	_world_art.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var world_material := ShaderMaterial.new()
	world_material.shader = WORLD_ART_SHADER
	world_material.render_priority = 2
	world_material.set_shader_parameter("cursor_art", artwork_texture)
	_world_art.material_override = world_material
	_world_art.hide()
	add_child(_world_art)

	var flame := ColorRect.new()
	flame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flame.size = FLAME_SIZE + FLAME_PADDING * 2.0
	flame.position = -FLAME_SIZE * FLAME_WICK - FLAME_PADDING
	_flame_material = ShaderMaterial.new()
	_flame_material.shader = FLAME_SHADER
	_flame_material.set_shader_parameter("flame_atlas", FLIPBOOK)
	_flame_material.set_shader_parameter("flame_size", FLAME_SIZE)
	_flame_material.set_shader_parameter("padding", FLAME_PADDING)
	_flame_material.set_shader_parameter("wick", FLAME_WICK)
	_flame_material.set_shader_parameter("bend_falloff", BEND_FALLOFF)
	_flame_material.set_shader_parameter("tongue_frame_offsets", TONGUE_FRAME_OFFSETS)
	flame.material = _flame_material
	artwork.add_child(flame)

	var body := Sprite2D.new()
	body.centered = false
	body.texture = BODY
	body.scale = Vector2.ONE * BODY_SCALE
	body.position = -BODY_WICK * BODY_SCALE
	artwork.add_child(body)


static func animation_frame() -> float:
	return (Time.get_ticks_msec() % LOOP_MSEC) * (float(FRAME_COUNT) / LOOP_MSEC)


static func light_at(frame: float) -> float:
	var tongues := (
		_sample_frame_light(frame + TONGUE_FRAME_OFFSETS.x)
		+ _sample_frame_light(frame + TONGUE_FRAME_OFFSETS.y)
		+ _sample_frame_light(frame + TONGUE_FRAME_OFFSETS.z)
	) / 3.0
	var frame_light := lerpf(_sample_frame_light(frame), tongues, 0.12)
	return 0.76 + (frame_light - 0.92) * 2.45


static func _sample_frame_light(frame: float) -> float:
	var wrapped := fposmod(frame, float(FRAME_COUNT))
	var index := int(wrapped)
	return lerpf(FRAME_LIGHT[index], FRAME_LIGHT[(index + 1) % FRAME_COUNT], wrapped - index)


static func _flame_core_offset(frame: float, bend: float, height_scale: float) -> Vector2:
	var sample := fposmod(frame, float(FRAME_COUNT)) / CORE_FRAME_STEP
	var index := int(sample)
	var core: Vector2 = FRAME_CORE[index].lerp(FRAME_CORE[(index + 1) % FRAME_CORE.size()], sample - index)
	var from_wick := core / FLAME_FRAME_SIZE - FLAME_WICK
	var rise := maxf(-from_wick.y, 0.0)
	# Apply the forward version of the atlas warp used in torch_flipbook.gdshader.
	return Vector2(
		from_wick.x * FLAME_SIZE.x + bend * rise / (rise + BEND_FALLOFF),
		from_wick.y * FLAME_SIZE.y * height_scale
	)


func track(pointer: Vector2, frame: float, delta: float) -> void:
	if not external_cursor_owner:
		if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
			_owns_mouse_mode = true
		if not _owns_mouse_mode or Input.mouse_mode != Input.MOUSE_MODE_HIDDEN:
			release()
			return
	# Pointer travel acts as a headwind. Smooth the response and cap fast sweeps.
	var target_wind := Vector2.ZERO
	if _art.visible and delta > 0.0:
		target_wind = ((_art.position - pointer) / (delta * WIND_SPEED)).limit_length()
	var response := WIND_SETTLE if target_wind.is_zero_approx() else WIND_RESPONSE
	_wind = _wind.lerp(target_wind, 1.0 - exp(-delta * response))
	light_factor = 1.0 - LIGHT_DIM * _wind.length()
	var target_light := light_at(frame) * light_factor
	light_strength = lerpf(light_strength, target_light, 1.0 - exp(-delta * LIGHT_RESPONSE)) if _art.visible else target_light
	_art.position = pointer
	_art.scale.x = -1.0 if pointer.x > get_viewport().get_visible_rect().end.x - 20.0 else 1.0
	var bend := _wind.x * _art.scale.x * FLAME_BEND
	var height_scale := 1.0 - _wind.y * VERTICAL_WIND
	light_offset = _flame_core_offset(frame, bend, height_scale) * _art.scale
	_flame_material.set_shader_parameter("frame", frame)
	_flame_material.set_shader_parameter("bend", bend)
	_flame_material.set_shader_parameter("height_scale", height_scale)
	_flame_material.set_shader_parameter("light_strength", light_strength)
	_effects.follow(pointer, _wind, light_strength)
	_art.show()


func release() -> void:
	_art.hide()
	_world_art.hide()
	_effects.release()
	_wind = Vector2.ZERO
	light_offset = Vector2.ZERO
	light_factor = 1.0
	_restore_mouse_mode()


func place_in_scene(camera: Camera3D, wick_position: Vector3, over_interface: bool) -> void:
	_screen_art.visible = over_interface
	_world_art.visible = _art.visible and not over_interface
	if not _world_art.visible:
		return
	var depth := -(camera.global_transform.affine_inverse() * wick_position).z
	var next_pixel := camera.project_position(_art.position + Vector2.RIGHT, depth)
	_world_art.pixel_size = wick_position.distance_to(next_pixel) / ART_RENDER_SCALE
	_world_art.flip_h = _art.scale.x < 0.0
	_world_art.global_transform = Transform3D(camera.global_basis.orthonormalized(), wick_position)


func is_in_scene() -> bool:
	return _world_art.visible


func _exit_tree() -> void:
	_restore_mouse_mode()


func _restore_mouse_mode() -> void:
	if _owns_mouse_mode and Input.mouse_mode == Input.MOUSE_MODE_HIDDEN:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_owns_mouse_mode = false
