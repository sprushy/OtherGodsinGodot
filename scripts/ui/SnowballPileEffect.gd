extends Control

const POWDER := preload("res://images/ui/snowball/powder_01.png")
const MELT_DURATION := 2.4
# Draw above card art while staying below the attack target tint at card Z + 4.
const CARD_Z_OFFSET := 2

var placed_turn := -1
var hit_count := 0:
	set(value):
		hit_count = value
		queue_redraw()
var _geometry: Callable
var _target: Dictionary = {}
var _melt_elapsed := 0.0


func play(turn: int, target_geometry: Callable) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	placed_turn = turn
	_geometry = target_geometry
	_target = _geometry.call()
	z_index = int(_target.get("z_index", 0)) + CARD_Z_OFFSET
	queue_redraw()


func _process(delta: float) -> void:
	var target: Dictionary = _geometry.call()
	if target.is_empty():
		queue_free()
		return
	if int(target["turn"]) > placed_turn:
		_melt_elapsed += delta
		if _melt_elapsed >= MELT_DURATION:
			queue_free()
			return
	if target != _target or _melt_elapsed > 0.0:
		_target = target
		z_index = int(target["z_index"]) + CARD_Z_OFFSET
		queue_redraw()


func _draw() -> void:
	if _target.is_empty() or hit_count == 0:
		return
	var card_size: Vector2 = _target["size"]
	var unit := minf(card_size.x, card_size.y)
	var base: Vector2 = _target["center"] + Vector2(0.0, card_size.y * 0.23)
	var buildup := 1.0 - pow(0.82, hit_count - 1)
	var growth := Vector2(1.0 + buildup * 0.3, 1.0 + buildup * 0.7)
	var progress := _melt_elapsed / MELT_DURATION
	var melt := smoothstep(0.0, 1.0, progress)
	if progress > 0.0:
		var puddle := Vector2(0.76, 0.13) * unit * growth.x * lerpf(0.7, 1.0, melt)
		var water_opacity := sin(progress * PI) * 0.55
		draw_texture_rect(POWDER, Rect2(base - puddle * 0.5, puddle), false, Color(0.53, 0.76, 0.92, water_opacity))
	var pile := Vector2(0.82 * lerpf(1.0, 0.55, melt), 0.42 * lerpf(1.0, 0.12, melt)) * unit * growth
	var snow_opacity := 1.0 - smoothstep(0.25, 1.0, progress)
	var pile_rect := Rect2(base - pile * Vector2(0.5, 0.76), pile)
	draw_texture_rect(POWDER, pile_rect, false, Color(1.0, 1.0, 1.0, snow_opacity))
