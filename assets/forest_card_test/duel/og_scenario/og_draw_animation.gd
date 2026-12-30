extends Control
## Draw-to-hand flight animation modeled after Other Gods' CardDrawAnimation.
## Lifts the card from the 3D deck slab's projected screen position, flips from
## the painted OG card back to the real card face, pauses briefly for reading,
## and arcs into the hand slot with a golden trail, arrival rim, and caption.

signal landed

const CARD := preload("res://assets/forest_card_test/duel/other_gods_card/other_gods_card.gd")
const FOREST_CARD_PREVIEW := preload("res://assets/forest_card_test/duel/card_preview_overlay.gd")
const FOREST_CARD_PREVIEW_SHADER := preload("res://assets/forest_card_test/duel/card_preview.gdshader")
const CARD_BACK := preload("res://images/ui/deck/card_back_painted.png")
const GOLD := Color(0.97, 0.79, 0.43)
const BASE_FACE_SIZE := Vector2(180.0, 291.0)
const LOGICAL_FACE_SIZE := Vector2(512.0, 828.0)
const FACE_RESOLUTION := Vector2i(512, 828)

var opponent_hand := false
var back_style := "keyhole"

var _flight: Control
var _face: TextureRect
var _viewport: SubViewport
var _back: TextureRect
var _face_size := BASE_FACE_SIZE
var _flight_halo: StyleBoxFlat
var _arrival_rim: StyleBoxFlat
var _target_geometry: Callable
var _source_center := Vector2.ZERO
var _source_size := Vector2(72.0, 116.0)
var _source_rotation := 0.0
var _progress := 0.0
var _burst := 0.0
var _has_landed := false
var _trail: Array[Vector2] = []
var _tween: Tween
var _delay := 0.0
var _duration := 1.15
var _back_only := false


func play(face_config: Dictionary, source_center: Vector2, source_size: Vector2, source_rotation: float,
		target_geometry: Callable, delay: float = 0.0, p_opponent_hand: bool = false, duration_override: float = -1.0,
		details: Resource = null) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	opponent_hand = p_opponent_hand
	_back_only = p_opponent_hand or face_config.is_empty()
	_source_center = source_center
	_source_size = source_size
	_source_rotation = source_rotation
	_target_geometry = target_geometry
	_delay = delay
	if duration_override > 0.0:
		_duration = duration_override
	else:
		_duration = 0.56 if opponent_hand else 1.18

	_flight = Control.new()
	_flight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flight.size = _face_size
	_flight.pivot_offset = _face_size * 0.5
	add_child(_flight)

	if not _back_only:
		var card: Node3D = CARD.new()
		CARD.configure_from_face(card, CARD.hud_face_config(face_config))
		card.set_face_mode(CARD.FaceMode.LIT_BEVEL)
		_viewport = CARD.create_hud_viewport(card, FACE_RESOLUTION)
		add_child(_viewport)
		_face = TextureRect.new()
		_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_face.stretch_mode = TextureRect.STRETCH_SCALE
		_face.texture = _viewport.get_texture()
		_face.size = LOGICAL_FACE_SIZE
		_face.scale = _face_size / LOGICAL_FACE_SIZE
		_flight.add_child(_face)
		var face_material := ShaderMaterial.new()
		face_material.shader = FOREST_CARD_PREVIEW_SHADER
		_face.material = face_material
		if details != null:
			var overlay := FOREST_CARD_PREVIEW.new()
			overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_face.add_child(overlay)
			overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			overlay.show_details(details)
			overlay.set_preview_controls_visible(false)
			overlay.torch_updated.connect(func(uv: Vector2, strength: float):
				face_material.set_shader_parameter("torch_uv", uv)
				face_material.set_shader_parameter("torch_strength", strength))
		CARD.refresh_hud_view(_viewport)

	_back = TextureRect.new()
	_back.texture = CARD_BACK
	var back_material := ShaderMaterial.new()
	back_material.shader = preload("res://assets/forest_card_test/duel/og_scenario/forest_draw_back.gdshader")
	var sun := back_style == "sun" or (back_style == "celestial" and opponent_hand)
	back_material.set_shader_parameter("use_keyhole", back_style == "keyhole")
	back_material.set_shader_parameter("sun_motif", sun)
	back_material.set_shader_parameter("accent", Color(0.82, 0.60, 0.38) if sun else Color(0.46, 0.72, 0.62))
	back_material.set_shader_parameter("keyhole_glow", preload("res://images/ui/deck/keyhole_glow.png"))
	_back.material = back_material
	_back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_back.stretch_mode = TextureRect.STRETCH_SCALE
	_back.size = _face_size
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flight.add_child(_back)

	_flight_halo = StyleBoxFlat.new()
	_flight_halo.bg_color = Color(0.0, 0.0, 0.0, 0.08)
	_flight_halo.set_border_width_all(2)
	_flight_halo.set_corner_radius_all(8)
	_flight_halo.shadow_color = Color(GOLD, 0.25)
	_flight_halo.shadow_size = 18
	_flight_halo.shadow_offset = Vector2(0.0, 5.0)

	_arrival_rim = StyleBoxFlat.new()
	_arrival_rim.bg_color = Color.TRANSPARENT
	_arrival_rim.set_border_width_all(2)
	_arrival_rim.set_corner_radius_all(7)
	_arrival_rim.shadow_size = 12

	_set_progress(0.0)
	_begin_flight()


func _begin_flight() -> void:
	# Allow newly rebuilt HBoxContainer hand slots to lay out before reading target rect.
	await get_tree().process_frame
	if not is_inside_tree() or is_queued_for_deletion():
		return
	await get_tree().process_frame
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_set_progress(0.0)
	if is_queued_for_deletion():
		return
	_tween = create_tween()
	if _delay > 0.0:
		_flight.visible = false
		_tween.tween_interval(_delay)
		_tween.tween_callback(_flight.show)
	_tween.tween_method(_set_progress, 0.0, 1.0, _duration)
	_tween.tween_callback(_land)
	if not opponent_hand:
		_tween.tween_method(_set_burst, 0.0, 1.0, 0.44)
	_tween.tween_callback(queue_free)


func cancel() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	queue_free()


func _set_progress(value: float) -> void:
	_progress = value
	if not _target_geometry.is_valid():
		_land()
		cancel()
		return
	var target: Dictionary = _target_geometry.call()
	if target.is_empty():
		_land()
		cancel()
		return
	if opponent_hand:
		_set_opponent_progress(value, target)
	else:
		_set_draw_progress(value, target)
	var center := _flight.position + _flight.pivot_offset
	if _trail.is_empty() or _trail.back().distance_to(center) > 3.0:
		_trail.append(center)
		if _trail.size() > 18:
			_trail.pop_front()
	queue_redraw()


func _set_opponent_progress(value: float, target: Dictionary) -> void:
	var travel := smoothstep(0.0, 1.0, value)
	var destination: Vector2 = target["center"]
	var destination_size: Vector2 = target["size"]
	var bend := Vector2(lerpf(_source_center.x, destination.x, 0.8), lerpf(_source_center.y, destination.y, 0.35) - 34.0)
	var center := _source_center.lerp(bend, travel).lerp(bend.lerp(destination, travel), travel)
	var card_scale := _source_size.lerp(destination_size, travel) / _face_size
	if _face != null:
		_face.visible = false
	_back.visible = true
	_flight.position = center - _face_size * 0.5
	_flight.scale = card_scale
	_flight.rotation = lerp_angle(_source_rotation, float(target.get("rotation", 0.0)), travel)


func _set_draw_progress(value: float, target: Dictionary) -> void:
	var preview_scale := minf(1.08, (size.y * 0.48) / maxf(1.0, _face_size.y))
	var half_reveal := _face_size * preview_scale * 0.5
	# Lift toward upper-right / center-right above the hand so it reads cleanly.
	var desired_x := _source_center.x - 190.0 if _source_center.x > size.x * 0.55 else _source_center.x + 190.0
	var reveal_center := Vector2(
		clampf(desired_x, half_reveal.x + 28.0, size.x - half_reveal.x - 28.0),
		clampf(_source_center.y - 120.0, half_reveal.y + 88.0, size.y - half_reveal.y - 170.0)
	)
	var destination: Vector2 = target["center"]
	var destination_size: Vector2 = target["size"]
	var destination_rotation := float(target.get("rotation", 0.0))
	var center := reveal_center
	var card_scale := Vector2.ONE * preview_scale
	var angle := 0.0
	var show_back := value < 0.365
	_back.visible = show_back
	if _face != null:
		_face.visible = not show_back
	if value < 0.25:
		var lift := _ease_out_cubic(value / 0.25)
		center = _source_center.lerp(reveal_center, lift)
		center.y -= sin(lift * PI) * 40.0
		card_scale = (_source_size / _face_size).lerp(Vector2.ONE * preview_scale, lift)
		angle = lerpf(_source_rotation, deg_to_rad(7.0), lift)
	elif value < 0.48:
		var flip := (value - 0.25) / 0.23
		card_scale.x *= maxf(0.025, absf(cos(flip * PI)))
		angle = lerpf(deg_to_rad(7.0), 0.0, flip)
	elif value >= 0.65:
		var travel := _ease_in_out_cubic((value - 0.65) / 0.35)
		var bend := Vector2(lerpf(reveal_center.x, destination.x, 0.55), minf(reveal_center.y, destination.y) - 52.0)
		center = reveal_center.lerp(bend, travel).lerp(bend.lerp(destination, travel), travel)
		card_scale = (Vector2.ONE * preview_scale).lerp(destination_size / _face_size, travel)
		angle = lerpf(0.0, destination_rotation, travel)
	_flight.position = center - _face_size * 0.5
	_flight.scale = card_scale
	_flight.rotation = angle


func _land() -> void:
	if _has_landed:
		return
	_has_landed = true
	if _flight != null:
		_flight.visible = false
	landed.emit()
	queue_redraw()


func _set_burst(value: float) -> void:
	_burst = value
	queue_redraw()


func _draw() -> void:
	if _flight == null or opponent_hand:
		return
	if not _has_landed and not _flight.visible:
		return
	if not _has_landed:
		for i in range(1, _trail.size()):
			var alpha := float(i) / float(_trail.size()) * 0.28
			draw_line(_trail[i - 1], _trail[i], Color(GOLD, alpha), 1.0 + float(i) * 0.24, true)
		var center := _flight.position + _flight.pivot_offset
		draw_set_transform(center, _flight.rotation, _flight.scale)
		_flight_halo.border_color = Color(GOLD, 0.48 + sin(_progress * PI) * 0.42)
		draw_style_box(_flight_halo, Rect2(-_flight.size * 0.5, _flight.size).grow(3.0))
		draw_set_transform(Vector2.ZERO)
	else:
		if not _target_geometry.is_valid():
			return
		var target: Dictionary = _target_geometry.call()
		if target.is_empty():
			return
		var card_size: Vector2 = target["size"]
		var center: Vector2 = target["center"]
		var top := center - Vector2(0.0, card_size.y * 0.5)
		var fade := 1.0 - _burst
		for i in range(12):
			var ray_angle := PI + float(i) * PI / 11.0
			var direction := Vector2(cos(ray_angle), sin(ray_angle))
			var point := top + direction * (16.0 + _burst * 56.0)
			draw_line(point - direction * (3.0 + fade * 5.0), point + direction * 3.0, Color(GOLD, fade), 1.6, true)
		draw_set_transform(center, float(target.get("rotation", 0.0)))
		_arrival_rim.border_color = Color(GOLD, fade)
		_arrival_rim.shadow_color = Color(GOLD, fade * 0.35)
		draw_style_box(_arrival_rim, Rect2(-card_size * 0.5, card_size).grow(2.0 + _burst * 5.0))
		draw_set_transform(Vector2.ZERO)
		var font := get_theme_default_font()
		var caption := "+1 to hand"
		var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		draw_string_outline(font, top + Vector2(-width * 0.5, -18.0 - _burst * 18.0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 5, Color(0.03, 0.035, 0.04, fade))
		draw_string(font, top + Vector2(-width * 0.5, -18.0 - _burst * 18.0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(1.0, 0.91, 0.67, fade))


func _ease_out_cubic(value: float) -> float:
	return 1.0 - pow(1.0 - value, 3.0)


func _ease_in_out_cubic(value: float) -> float:
	return 4.0 * value * value * value if value < 0.5 else 1.0 - pow(-2.0 * value + 2.0, 3.0) * 0.5
