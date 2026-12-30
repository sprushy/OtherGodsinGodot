extends Control
## Canvas fallback for a strike involving a hand/profile or a legacy board.
signal impact_landed
const STRIKE_SHEET := preload("res://images/ui/poison/clinging_vat/overlay.res")
const CELL := 192
const COLS := 8
const FRAMES := 76
const IMPACT_TIME := 0.64
const DURATION := 3.8

var _source := Vector2.ZERO
var _target := Vector2.ZERO
var _extent := Vector2.ZERO
var _angle := 0.0
var _elapsed := 0.0
var _landed := false
var _follow_target: Callable


func play(geometry: Dictionary, source_geometry: Dictionary = {}, follow_target: Callable = Callable()) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_follow_target = follow_target
	_target = geometry.get("center", Vector2.ZERO)
	var card_size: Vector2 = geometry.get("size", Vector2.ZERO)
	var unit := minf(card_size.x, card_size.y)
	if unit <= 0.0:
		queue_free()
		return
	_source = source_geometry.get("center", _target)
	_angle = (_target - _source).angle() if _target.distance_to(_source) > 1.0 else 0.0
	_extent = Vector2.ONE * unit * (3.35 / 1.38)
	_elapsed = 23.0 / 40.0 if source_geometry.is_empty() else 0.0
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	if not _landed and _elapsed >= IMPACT_TIME:
		_landed = true
		set_meta("grave_departures_allowed", true)
		impact_landed.emit()
	if _landed and _follow_target.is_valid():
		var center: Vector2 = _follow_target.call()
		if center != Vector2.INF:
			_target = center
	if _elapsed >= DURATION:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	if _extent.x <= 0.0:
		return
	var pose := _elapsed * 40.0 if _elapsed < 1.2 else 48.0 + (_elapsed - 1.2) * 16.0
	var frame := mini(int(pose), FRAMES - 1)
	var progress := smoothstep(2.0, 23.0, float(frame))
	var anchor := _source.lerp(_target, progress)
	var region := Rect2(Vector2(frame % COLS, floori(float(frame) / COLS)) * CELL, Vector2.ONE * CELL)
	var fade := 1.0 - smoothstep(2.9, DURATION, _elapsed)
	draw_set_transform(anchor, _angle)
	draw_texture_rect_region(STRIKE_SHEET, Rect2(-_extent * 0.5, _extent), region, Color(1.0, 1.0, 1.0, fade))
	draw_set_transform(Vector2.ZERO)
