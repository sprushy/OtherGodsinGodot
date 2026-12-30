extends Node3D

signal fade_out_finished

const FACE := preload("res://images/ui/living_stealth/stealth_face_open.png")
const EYES := preload("res://images/ui/living_stealth/stealth_eye_light_mask.png")
const BREATH_MASK := preload("res://images/ui/living_stealth/ambiguous_breath.png")
const SMOKE := preload("res://images/ui/stealth_fog/lelu_smoke_b7.png")
const CLOUD := preload("res://images/ui/stealth_fog/lelu_cloud_noise_tiled.png")
const DETAIL := preload("res://images/ui/stealth_fog/seamless_noise_02.png")
const FOG_SHADER := preload("res://assets/forest_card_test/duel/other_gods_card/stealth/card_stealth_fog.gdshader")
const EDGE_FOG_SHADER := preload("res://assets/forest_card_test/duel/other_gods_card/stealth/card_stealth_edge_fog.gdshader")
const OUTSIDE := Vector2(-10.0, -10.0)
const TRAIL_COUNT := 12
const TRAIL_INTERVAL := 0.105
const TRAIL_LIFETIME := 1.30
const BREATH_PERIOD := 12.0
const BLINK_CLOSE := 0.72
const BLINK_HOLD := 0.28
const BLINK_OPEN := 0.90
const CARD_UV_RECT := Rect2(Vector2.ZERO, Vector2.ONE)
const FOG_UV_RECT := Rect2(-0.15, -0.12, 1.30, 1.24)

class CursorStroke:
	var segment: Vector4
	var strength: float
	var age := 0.0

	func _init(from: Vector2, to: Vector2, power: float) -> void:
		segment = Vector4(from.x, from.y, to.x, to.y)
		strength = power


var _face: ShaderMaterial
var _card_size: Vector2
var _layers: Array[ShaderMaterial] = []
var _brush_materials: Array[ShaderMaterial] = []
var _edge_fog: MeshInstance3D
var _edge_material: ShaderMaterial
var _trail: Array[CursorStroke] = []
var _wake_segments := PackedVector4Array()
var _wake_strengths := PackedFloat32Array()
var _brush_published := false
var _brush_position := Vector2.ZERO
var _brush_start := Vector2.ZERO
var _brush_active := false
var _brush_strength := 0.0
var _brush_radius := 32.0
var _stroke_time := 0.0
var _elapsed := 0.0
var _amount := 0.0
var _hover := 0.0
var _cursor_inside := false
var _blink := -1.0
var _blink_wait := 12.0
var _enabled := false
var _magical := false


func configure(card_size: Vector2, face: ShaderMaterial, magical: bool = false) -> void:
	_card_size = card_size
	_face = face
	_magical = magical
	_face.set_shader_parameter("stealth_face", FACE)
	_face.set_shader_parameter("stealth_eyes", EYES)
	_face.set_shader_parameter("stealth_breath_mask", BREATH_MASK)
	_face.set_shader_parameter("stealth_aspect", card_size.aspect())
	for index in range(2):
		var padding := Vector2(1.20, 1.14) + Vector2.ONE * (0.055 * index)
		var quad := QuadMesh.new()
		quad.size = card_size * padding
		var material := ShaderMaterial.new()
		material.shader = FOG_SHADER
		material.render_priority = 2 + index
		material.set_shader_parameter("card_scale", padding)
		material.set_shader_parameter("smoke_texture", SMOKE)
		material.set_shader_parameter("cloud_texture", CLOUD)
		material.set_shader_parameter("detail_texture", DETAIL)
		material.set_shader_parameter("phase", float(index) * 2.1)
		material.set_shader_parameter("fog_alpha", (0.35 - float(index) * 0.06) * (0.55 if magical else 1.0))
		material.set_shader_parameter("silver_magic", 1.0 if magical else 0.0)
		var layer := MeshInstance3D.new()
		layer.name = "Mist%d" % (index + 1)
		layer.mesh = quad
		layer.material_override = material
		layer.position.z = 0.0004 + float(index) * 0.0005
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(layer)
		_layers.append(material)
	_build_edge_fog()
	_brush_materials.assign(_layers)
	_brush_materials.append(_edge_material)
	_wake_segments.resize(TRAIL_COUNT)
	_wake_strengths.resize(TRAIL_COUNT)
	hide()
	set_process(false)


func _build_edge_fog() -> void:
	var box := BoxMesh.new()
	box.size = Vector3(_card_size.x * 1.60, _card_size.y + _card_size.x * 0.60, _card_size.x * 0.78)
	var box_height := _card_size.x * 0.23
	_edge_material = ShaderMaterial.new()
	_edge_material.shader = EDGE_FOG_SHADER
	_edge_material.render_priority = 4
	_edge_material.set_shader_parameter("half_box", box.size * 0.5)
	_edge_material.set_shader_parameter("card_size", _card_size)
	_edge_material.set_shader_parameter("box_height", box_height)
	_edge_material.set_shader_parameter("smoke_texture", SMOKE)
	_edge_material.set_shader_parameter("cloud_texture", CLOUD)
	_edge_material.set_shader_parameter("silver_magic", 1.0 if _magical else 0.0)
	_edge_fog = MeshInstance3D.new()
	_edge_fog.name = "EdgeFogVolume"
	_edge_fog.mesh = box
	_edge_fog.material_override = _edge_material
	_edge_fog.position.z = box_height
	_edge_fog.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_edge_fog)


func set_active(enabled: bool) -> void:
	if _enabled == enabled:
		return
	_enabled = enabled
	if enabled:
		show()
	set_process(true)


func is_concealing() -> bool:
	return _enabled or _amount > 0.0


func _process(delta: float) -> void:
	var previous_amount := _amount
	_amount = move_toward(_amount, 1.0 if _enabled else 0.0, delta * 2.5)
	if _amount != previous_amount:
		var opacity := smoothstep(0.0, 1.0, _amount)
		if not _magical:
			_face.set_shader_parameter("stealth_amount", opacity)
		for material in _brush_materials:
			material.set_shader_parameter("amount", opacity * (0.55 if _magical and material == _edge_material else 1.0))
	if _amount <= 0.0 and not _enabled:
		_reset_brush()
		_cursor_inside = false
		hide()
		set_process(false)
		fade_out_finished.emit()
		return
	if not is_visible_in_tree():
		_reset_brush()
		return
	var inside := CARD_UV_RECT.has_point(_project_cursor())
	if inside and not _cursor_inside and _blink < 0.0:
		_blink = 0.0
	_cursor_inside = inside
	_hover = lerpf(_hover, 1.0 if inside else 0.0, 1.0 - exp(-delta * 3.0))
	_elapsed += delta
	_edge_material.set_shader_parameter("motion", _elapsed)
	_update_brush(delta)
	if not _magical:
		_animate_face(delta)
	_animate_fog()


func _project_cursor() -> Vector2:
	var viewport := get_viewport()
	var camera := viewport.get_camera_3d()
	var mouse := viewport.get_mouse_position()
	if camera == null or not viewport.get_visible_rect().has_point(mouse):
		return OUTSIDE
	var hit: Variant = Plane(global_basis.z.normalized(), global_position).intersects_ray(
		camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
	if hit == null:
		return OUTSIDE
	var point := to_local(hit as Vector3)
	var uv := Vector2(point.x, -point.y) / _card_size + Vector2(0.5, 0.5)
	return uv if FOG_UV_RECT.has_point(uv) else OUTSIDE


func _animate_face(delta: float) -> void:
	var phase := fposmod(_elapsed, BREATH_PERIOD) / BREATH_PERIOD * TAU
	var breath := (0.72 * sin(phase) + 0.28 * sin(phase - 0.48)) * 0.25
	var pulse := 0.55 + 0.29 * sin(phase - 0.40) + 0.12 * sin(_elapsed * 0.71 + 1.6)
	_face.set_shader_parameter("stealth_breath", breath)
	_face.set_shader_parameter("stealth_drift", sin(_elapsed * 0.47) * 0.25)
	_face.set_shader_parameter("stealth_eye_open", _eye_openness(delta))
	_face.set_shader_parameter("stealth_eye_light", 0.10 + _hover * (0.30 + 0.65 * pulse))
	_face.set_shader_parameter("stealth_ambient", 0.04 + _hover * (0.06 + 0.18 * pulse))


func _eye_openness(delta: float) -> float:
	if _blink < 0.0:
		if _hover > 0.22:
			_blink_wait -= delta
			if _blink_wait <= 0.0:
				_blink = 0.0
		return 1.0
	_blink += delta
	var reopen := BLINK_CLOSE + BLINK_HOLD
	if _blink < BLINK_CLOSE:
		return 1.0 - smoothstep(0.0, BLINK_CLOSE, _blink)
	if _blink < reopen:
		return 0.0
	if _blink < reopen + BLINK_OPEN:
		return smoothstep(reopen, reopen + BLINK_OPEN, _blink)
	_blink = -1.0
	_blink_wait = randf_range(10.0, 16.0)
	return 1.0


func _update_brush(delta: float) -> void:
	for index in range(_trail.size() - 1, -1, -1):
		_trail[index].age += delta
		if _trail[index].age >= TRAIL_LIFETIME:
			_trail.remove_at(index)
	var viewport := get_viewport()
	var rect := viewport.get_visible_rect()
	if not rect.has_area():
		return
	var mouse := viewport.get_mouse_position()
	var camera := viewport.get_camera_3d()
	var active := false
	if camera != null and rect.has_point(mouse):
		var span := camera.unproject_position(to_global(Vector3(_card_size.x * 0.5, 0, 0))).distance_to(
			camera.unproject_position(to_global(Vector3(-_card_size.x * 0.5, 0, 0))))
		_brush_radius = clampf(span * 0.39, 19.0, 52.0)
		var bounds := _projected_fog_bounds(camera)
		active = bounds.has_area() and bounds.grow(_brush_radius).has_point(mouse)
	var point := (mouse - rect.position) / rect.size
	_advance_brush(point, active, delta)
	_publish_brush(rect.size / _brush_radius)


func _projected_fog_bounds(camera: Camera3D) -> Rect2:
	var box := _edge_fog.get_aabb()
	var first := true
	var bounds := Rect2()
	for index in range(8):
		var corner := _edge_fog.to_global(box.get_endpoint(index))
		if camera.is_position_behind(corner):
			continue
		var point := camera.unproject_position(corner)
		bounds = Rect2(point, Vector2.ZERO) if first else bounds.expand(point)
		first = false
	return bounds


func _advance_brush(point: Vector2, active: bool, delta: float) -> void:
	if active:
		if not _brush_active:
			_brush_position = point
			_brush_start = point
			_stroke_time = 0.0
		else:
			_brush_position = _brush_position.lerp(point, 1.0 - exp(-delta * 48.0))
			_stroke_time += delta
			if _stroke_time >= TRAIL_INTERVAL:
				if not _brush_start.is_equal_approx(_brush_position):
					_leave_wake()
				_brush_start = _brush_position
				_stroke_time = fmod(_stroke_time, TRAIL_INTERVAL)
		_brush_strength = move_toward(_brush_strength, 1.0, delta * 13.0)
	else:
		if _brush_active:
			_leave_wake()
			_brush_start = _brush_position
		_brush_strength = move_toward(_brush_strength, 0.0, delta * 4.5)
	_brush_active = active


func _leave_wake() -> void:
	_trail.push_front(CursorStroke.new(_brush_start, _brush_position, _brush_strength))
	if _trail.size() > TRAIL_COUNT:
		_trail.resize(TRAIL_COUNT)


func _publish_brush(screen_scale: Vector2) -> void:
	var has_wake := not _trail.is_empty()
	var brush_visible := _brush_strength > 0.0 or has_wake
	if not brush_visible and not _brush_published:
		return
	_brush_published = brush_visible
	for index in _trail.size():
		var sample := _trail[index]
		_wake_segments[index] = sample.segment
		_wake_strengths[index] = sample.strength * (1.0 - smoothstep(0.0, TRAIL_LIFETIME, sample.age))
	var live := Vector4(_brush_start.x, _brush_start.y, _brush_position.x, _brush_position.y)
	for material in _brush_materials:
		material.set_shader_parameter("brush_screen_scale", screen_scale)
		material.set_shader_parameter("brush_segment", live)
		material.set_shader_parameter("brush_strength", _brush_strength)
		material.set_shader_parameter("brush_wake_count", _trail.size())
		if has_wake:
			material.set_shader_parameter("brush_wake", _wake_segments)
			material.set_shader_parameter("brush_wake_strength", _wake_strengths)


func _reset_brush() -> void:
	_trail.clear()
	_brush_active = false
	_brush_strength = 0.0
	_publish_brush(Vector2.ONE)


func _animate_fog() -> void:
	var cycle := fposmod(_elapsed, BREATH_PERIOD) / BREATH_PERIOD
	var exhale := 0.0 if _magical else 2.8 * smoothstep(0.0, 0.20, cycle) * (1.0 - smoothstep(0.34, 0.68, cycle))
	for layer in _layers:
		layer.set_shader_parameter("motion", _elapsed)
		layer.set_shader_parameter("exhale", exhale)
