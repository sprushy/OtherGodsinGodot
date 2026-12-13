extends "res://scripts/ui/CardDrawAnimation.gd"

const INSERT_START := 0.68
const APPROACH_END_SLOPE := 1.3
const INSERT_CLEARANCE := 4.0
const INSERT_BEND_HEIGHT := 12.0
const INSERT_SEGMENTS := 20

var _insert_card: Callable
var _on_top: bool = false
var lands_on_empty_deck := false
var _insertion_slot: Rect2
var _insertion_start_slope := 0.0

func play_shelve(card: Card, source: Dictionary, target_geometry: Callable, insert_card: Callable, on_top: bool = false) -> void:
	_insert_card = insert_card
	_on_top = on_top
	super.play(card, source["center"], source["size"], float(source["rotation"]), target_geometry)

func _sync_flight_size() -> void:
	super._sync_flight_size()
	# The back changes proportions independently of the face. Scale it about
	# the flight's center so reshaping cannot displace it along the path.
	_back.pivot_offset = _face_size * 0.5

func _begin_flight() -> void:
	await RenderingServer.frame_post_draw
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_sync_flight_size()
	_set_progress(0.0)
	if is_queued_for_deletion():
		return
	_tween = create_tween()
	_tween.tween_method(_set_progress, 0.0, 1.0, 0.90 if _on_top else 1.16)
	_tween.tween_callback(_finish_shelve)

func _set_progress(value: float) -> void:
	_progress = value
	var target: Dictionary = _target_geometry.call()
	if target.is_empty():
		cancel()
		return
	var destination: Vector2 = target["center"]
	var destination_size: Vector2 = target["size"]
	var travel: float
	var bend: Vector2
	if _on_top:
		travel = _ease_in_out_cubic(value)
		bend = Vector2((_source_center.x + destination.x) * 0.5, minf(_source_center.y, destination.y) - 65.0)
	else:
		_insertion_slot = Rect2(destination - destination_size * 0.5, destination_size)
		var slide_distance := destination_size.x + INSERT_CLEARANCE
		destination.x += slide_distance
		var bend_distance := clampf((_source_center.x - destination.x) * 0.3, slide_distance * 0.45, slide_distance * 1.3)
		# Match the approach's horizontal speed at the start of the under-slide.
		_insertion_start_slope = 2.0 * bend_distance * APPROACH_END_SLOPE / slide_distance * (1.0 - INSERT_START) / INSERT_START
		if value >= INSERT_START:
			_flight.hide()
			queue_redraw()
			return
		var approach := value / INSERT_START
		travel = smoothstep(0.0, 1.0, approach) - APPROACH_END_SLOPE * approach * approach * (1.0 - approach)
		bend = destination + Vector2(bend_distance, 0.0)
	var center := _source_center.lerp(bend, travel).lerp(bend.lerp(destination, travel), travel)
	var card_scale := (_source_size / _face_size).lerp(destination_size / _face_size, travel)
	# A primed card lands face up. Shelved cards slide under the deck face down.
	var turn := 0.0 if _on_top and not lands_on_empty_deck else smoothstep(0.18, 0.34, value)
	_face.visible = turn < 1.0
	_face.modulate.a = 1.0 - turn
	_back.visible = turn > 0.0
	_back.modulate.a = turn
	# The field representation can be square while the deck back is tall.
	# Shape the back independently during the flip so it reaches the deck's
	# rectangular proportions as the face disappears, rather than waiting for
	# the later travel scaling to do it.
	if _back.visible:
		var current_back_size := _face_size * card_scale
		var target_back_size := current_back_size.lerp(destination_size, turn)
		_back.scale = target_back_size / current_back_size
	else:
		_back.scale = Vector2.ONE
	_flight.position = center - _face_size * 0.5
	_flight.scale = card_scale
	_flight.rotation = lerpf(_source_rotation, float(target["rotation"]), travel)
	if _trail.is_empty() or _trail.back().distance_to(center) > 3.0:
		_trail.append(center)
		if _trail.size() > 18:
			_trail.pop_front()
	queue_redraw()

func _finish_shelve() -> void:
	_has_landed = true
	_flight.visible = false
	if _insert_card.is_valid():
		_insert_card.call()
	queue_free()

func _draw() -> void:
	if _has_landed:
		return
	if not _on_top and _progress >= INSERT_START:
		_draw_insertion()
		return
	# Keep the motion trail, without the draw animation's enclosing halo.
	var trail_fade := 1.0 if _on_top else 1.0 - smoothstep(0.45, INSERT_START, _progress)
	for i in range(1, _trail.size()):
		var alpha := float(i) / float(_trail.size()) * 0.24 * trail_fade
		draw_line(_trail[i - 1], _trail[i], Color(GOLD, alpha), 1.0 + float(i) * 0.22, true)

func _draw_insertion() -> void:
	var progress := inverse_lerp(INSERT_START, 1.0, _progress)
	var slot := _insertion_slot
	var seam := slot.end.x
	var travel := smoothstep(0.0, 1.0, progress) + _insertion_start_slope * progress * pow(1.0 - progress, 2.0)
	var left := lerpf(seam + INSERT_CLEARANCE, slot.position.x, travel)
	var flex := smoothstep(0.0, 0.28, progress) * (1.0 - smoothstep(0.48, 1.0, progress))
	var opacity := 1.0 - smoothstep(0.9, 1.0, progress)
	var vertices := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for column in range(INSERT_SEGMENTS + 1):
		var u := float(column) / INSERT_SEGMENTS
		var x := left + u * slot.size.x
		# The portion under the stack lies flat. Only the exposed tail bows.
		var exposed := clampf((x - seam) / slot.size.x, 0.0, 1.0)
		var lift := INSERT_BEND_HEIGHT * flex * smoothstep(0.0, 0.7, exposed)
		var shade := 1.0 - 0.24 * flex * (1.0 - smoothstep(0.0, 0.4, exposed))
		vertices.append(Vector2(x, slot.position.y - lift))
		vertices.append(Vector2(x, slot.end.y - lift))
		uvs.append(Vector2(u, 0.0))
		uvs.append(Vector2(u, 1.0))
		colors.append(Color(shade, shade, shade, opacity))
		colors.append(Color(shade, shade, shade, opacity))
		if column < INSERT_SEGMENTS:
			var i := column * 2
			indices.append_array(PackedInt32Array([i, i + 2, i + 1, i + 2, i + 3, i + 1]))
	RenderingServer.canvas_item_add_triangle_array(
		get_canvas_item(), indices, vertices, colors, uvs,
		PackedInt32Array(), PackedFloat32Array(), CARD_BACK.get_rid()
	)
