extends Node3D

const MARK := preload("res://assets/forest_card_test/duel/duel_marks.gdshader")
const TRAIL := preload("res://assets/forest_card_test/duel/attack_trail.gdshader")
const GRAVE_ARRIVAL := preload("res://assets/forest_card_test/duel/grave_arrival.gdshader")
const AMBER := Color(0.98, 0.68, 0.33)
const TEAL := Color(0.45, 0.94, 0.80)

var _target_outline: MeshInstance3D
var _field: MeshInstance3D
var _charge: MeshInstance3D
var _wisp: MeshInstance3D
var _wisp_trail: MeshInstance3D
var _wisp_second_trail: MeshInstance3D
var _well_pulse: MeshInstance3D
var _grave_card: MeshInstance3D
var _guard_pulse: MeshInstance3D
var _damage_pulse: MeshInstance3D
var _preview_target: MeshInstance3D
var _heavy_charge: MeshInstance3D
var _heavy_impact: MeshInstance3D
var _flight_arcs: Array[MeshInstance3D] = []


func _ready() -> void:
	_target_outline = _make_mark("TargetOutline", Vector2(0.062, 0.100), 0, AMBER)
	_field = _make_mark("ActiveField", Vector2(0.64, 0.24), 1, Color(0.22, 0.64, 0.60))
	_charge = _make_mark("Charge", Vector2(0.152, 0.152), 2, AMBER)
	_wisp = _make_mark("GraveWisp", Vector2(0.062, 0.062), 2, TEAL)
	_wisp_trail = _make_ribbon("GraveTrail")
	_wisp_second_trail = _make_ribbon("GraveSecondTrail")
	_well_pulse = _make_quad("WellArrival", Vector2(0.102, 0.068))
	var well_material := ShaderMaterial.new()
	well_material.shader = GRAVE_ARRIVAL
	well_material.render_priority = 14
	_well_pulse.material_override = well_material
	_grave_card = _make_quad("GraveArrivalCard", Vector2(0.054, 0.081))
	var card_material := StandardMaterial3D.new()
	card_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	card_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	card_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	card_material.render_priority = 13
	_grave_card.material_override = card_material
	_guard_pulse = _make_mark("GuardImpact", Vector2(0.19, 0.19), 2, Color(0.68, 0.83, 1.0))
	_damage_pulse = _make_mark("FieldDamage", Vector2(0.43, 0.19), 2, Color(0.97, 0.58, 0.30))
	_heavy_charge = _make_mark("HeavyWindup", Vector2(0.15, 0.15), 2, AMBER)
	_heavy_impact = _make_mark("HeavyShockwave", Vector2(0.34, 0.34), 2, Color(1.0, 0.78, 0.36))
	_flight_arcs.append(_make_mark("FlightArcLead", Vector2(0.086, 0.086), 3, AMBER))
	_flight_arcs.append(_make_mark("FlightArcTrail", Vector2(0.067, 0.067), 3, TEAL))


func wind_up(source: Vector3, target: Vector3) -> void:
	var side := signf(source.z)
	_field.position = Vector3(0.0, 0.005, side * 0.121)
	_field.show()
	_target_outline.position = target + Vector3.UP * 0.002
	_target_outline.show()
	_charge.position = source + Vector3.UP * 0.002
	_charge.show()
	_charge.scale = Vector3.ONE * 0.64
	create_tween().tween_property(_charge, "scale", Vector3.ONE, 0.23).set_trans(Tween.TRANS_SINE)


func launch() -> void:
	_charge.hide()


func set_preview_target(point: Vector3, shown: bool) -> void:
	if _preview_target == null:
		_preview_target = _make_mark("PreviewTarget", Vector2(0.061, 0.098), 0, Color(1.0, 0.84, 0.49))
	_preview_target.position = point + Vector3.UP * 0.003
	_preview_target.visible = shown


func hide_preview_target() -> void:
	if _preview_target != null:
		_preview_target.hide()


func show_guard(point: Vector3) -> void:
	_pulse(_guard_pulse, point + Vector3.UP * 0.033, 0.40, 0.60, 1.24)


func react_to_damage(side_end: Vector3) -> void:
	_pulse(_damage_pulse, side_end + Vector3.UP * 0.004, 0.64, 0.64, 1.0, 0.5)


func show_heavy_charge(origin: Vector3, duration: float) -> void:
	_pulse(_heavy_charge, origin + Vector3.UP * 0.004, duration, 1.12, 0.56, 0.86)


func show_heavy_impact(point: Vector3) -> void:
	_pulse(_heavy_impact, point + Vector3.UP * 0.007, 0.52, 0.27, 1.22, 0.88)


func _pulse(mark: MeshInstance3D, point: Vector3, duration: float, start_scale: float, end_scale: float, strength: float = 1.0) -> Tween:
	mark.position = point
	mark.scale = Vector3.ONE * start_scale
	var material := mark.material_override as ShaderMaterial
	material.set_shader_parameter("intensity", strength)
	mark.show()
	var tween := create_tween().set_parallel()
	tween.tween_property(mark, "scale", Vector3.ONE * end_scale, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "shader_parameter/intensity", 0.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(mark.hide)
	return tween


func draw_flight(progress: float, start: Vector3, end: Vector3) -> void:
	for index in _flight_arcs.size():
		var phase := maxf(progress - (0.18 + index * 0.19), 0.0)
		var arc := _flight_arcs[index]
		arc.position = start.lerp(end, phase) + Vector3.UP * (0.038 * sin(phase * PI))
		arc.rotation_degrees = Vector3(-55, progress * 150.0 + index * 27.0, 0.0)
		var material := arc.material_override as ShaderMaterial
		material.set_shader_parameter("intensity", smoothstep(0.0, 0.18, phase) * 0.72)
		arc.show()


func hit(heavy: bool = false) -> void:
	_target_outline.hide()
	for arc in _flight_arcs:
		arc.hide()
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var origin := Vector2(camera.h_offset, camera.v_offset)
	create_tween().tween_method(_shake.bind(camera, origin, 2.0 if heavy else 1.0),
		0.0, 1.0, 0.38 if heavy else 0.26)


func send_to_grave(from: Vector3, to: Vector3, face_texture: Texture2D, on_arrival: Callable, double_trail: bool) -> void:
	var points: Array[Vector3] = []
	for index in range(25):
		points.append(_arc(from, to, float(index) / 24.0))
	_draw_ribbon(_wisp_trail, points, 0.011, Color(TEAL, 0.72))
	_wisp.show()
	_wisp_trail.show()
	_wisp.scale = Vector3.ONE
	var material := _wisp_trail.material_override as ShaderMaterial
	_prepare_trail(material)
	var second_material := _wisp_second_trail.material_override as ShaderMaterial
	if double_trail:
		var sideways := Vector3.UP.cross(to - from).normalized()
		for index in points.size():
			var ratio := float(index) / 24.0
			points[index] += sideways * (0.017 * sin(TAU * ratio)) + Vector3.UP * 0.005
		_draw_ribbon(_wisp_second_trail, points, 0.004, Color(0.96, 0.91, 0.62, 0.8))
		_prepare_trail(second_material)
		_wisp_second_trail.show()
	var flight := create_tween()
	flight.tween_method(_fly_wisp.bind(from, to), 0.0, 1.0, 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	await flight.finished
	var tween := create_tween().set_parallel()
	tween.tween_property(_wisp, "scale", Vector3.ONE * 0.15, 0.16)
	tween.tween_property(material, "shader_parameter/dissolve", 1.0, 0.16)
	if double_trail:
		tween.tween_property(second_material, "shader_parameter/dissolve", 1.0, 0.16)
	on_arrival.call()
	_animate_well_arrival(tween, to, face_texture)
	await tween.finished
	_wisp.hide()
	_wisp_trail.hide()
	_wisp_second_trail.hide()
	_well_pulse.hide()
	_grave_card.hide()
	_field.hide()


func _animate_well_arrival(tween: Tween, point: Vector3, face_texture: Texture2D) -> void:
	var pulse_material := _well_pulse.material_override as ShaderMaterial
	pulse_material.set_shader_parameter("progress", 0.0)
	_well_pulse.position = point
	_well_pulse.show()
	tween.tween_property(pulse_material, "shader_parameter/progress", 1.0, 0.68)
	var card_material := _grave_card.material_override as StandardMaterial3D
	card_material.albedo_texture = face_texture
	card_material.albedo_color = Color.WHITE
	_grave_card.position = point + Vector3.UP * 0.050
	_grave_card.rotation = Vector3(-1.12, -0.28, 0.27)
	_grave_card.scale = Vector3.ONE * 0.65
	_grave_card.show()
	tween.tween_property(_grave_card, "position", point - Vector3.UP * 0.013, 0.40).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(_grave_card, "rotation", Vector3(-2.20, 0.48, 0.04), 0.40)
	tween.tween_property(_grave_card, "scale", Vector3.ONE * 0.10, 0.40)
	tween.tween_property(card_material, "albedo_color:a", 0.0, 0.15).set_delay(0.25)


func _shake(progress: float, camera: Camera3D, origin: Vector2, gain: float) -> void:
	if not is_instance_valid(camera):
		return
	var strength := 0.010 * gain * sin(progress * PI) * (1.0 - progress)
	camera.h_offset = origin.x + sin(progress * TAU * 1.6) * strength
	camera.v_offset = origin.y + sin(progress * TAU * 2.0) * strength * 0.66


func _fly_wisp(progress: float, from: Vector3, to: Vector3) -> void:
	_wisp.position = _arc(from, to, progress)
	var material := _wisp_trail.material_override as ShaderMaterial
	material.set_shader_parameter("tip", progress)
	if _wisp_second_trail.visible:
		var second_material := _wisp_second_trail.material_override as ShaderMaterial
		second_material.set_shader_parameter("tip", progress)


func _prepare_trail(material: ShaderMaterial) -> void:
	material.set_shader_parameter("dissolve", 0.0)
	material.set_shader_parameter("track_tip", true)
	material.set_shader_parameter("trail_length", 0.43)
	material.set_shader_parameter("tip", 0.0)


func _arc(from: Vector3, to: Vector3, progress: float) -> Vector3:
	return from.lerp(to, progress) + Vector3.UP * (0.079 * sin(progress * PI))


func _make_mark(node_name: String, size: Vector2, pattern: int, tint: Color) -> MeshInstance3D:
	var mark := _make_quad(node_name, size)
	var material := ShaderMaterial.new()
	material.shader = MARK
	material.render_priority = 14
	material.set_shader_parameter("pattern", pattern)
	material.set_shader_parameter("tint", tint)
	mark.material_override = material
	return mark


func _make_quad(node_name: String, size: Vector2) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	var mark := MeshInstance3D.new()
	mark.name = node_name
	mark.mesh = quad
	mark.rotation_degrees.x = -90.0
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.hide()
	add_child(mark)
	return mark


func _make_ribbon(node_name: String) -> MeshInstance3D:
	var material := ShaderMaterial.new()
	material.shader = TRAIL
	material.render_priority = 14
	material.set_shader_parameter("dissolve", 0.0)
	var ribbon := MeshInstance3D.new()
	ribbon.name = node_name
	ribbon.mesh = ImmediateMesh.new()
	ribbon.material_override = material
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ribbon.hide()
	add_child(ribbon)
	return ribbon


func _draw_ribbon(instance: MeshInstance3D, points: Array[Vector3], width: float, tint: Color) -> void:
	var mesh := instance.mesh as ImmediateMesh
	var across := Vector3.UP.cross(points.back() - points.front()).normalized() * width
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for index in points.size():
		var fraction := float(index) / float(points.size() - 1)
		var edge := across * lerpf(0.28, 1.0, fraction)
		mesh.surface_set_color(Color(tint, tint.a * lerpf(0.18, 1.0, fraction)))
		mesh.surface_set_uv(Vector2(fraction, 0))
		mesh.surface_add_vertex(points[index] - edge)
		mesh.surface_set_uv(Vector2(fraction, 1))
		mesh.surface_add_vertex(points[index] + edge)
	mesh.surface_end()
