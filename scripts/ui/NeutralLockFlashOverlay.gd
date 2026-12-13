extends Control

## One-shot feedback for a blocked creature ability: stamps the retired neutral
## power lock (the chained padlock) over the card whose ability was blocked and
## over the card that blocked it, then fades away after about a second.
const LOCK_TEXTURE := preload("res://images/Default Power Lock.png")
const FADE_IN_SECONDS := 0.12
const HOLD_SECONDS := 0.58
const FADE_OUT_SECONDS := 0.30
const POP_SECONDS := 0.16
const PEAK_ALPHA := 0.95
const LOCK_SIZE_SCALE := 1.08
const POP_START_SCALE := 0.84

var _locks: Array[TextureRect] = []
var _elapsed := 0.0
var _duration := FADE_IN_SECONDS + HOLD_SECONDS + FADE_OUT_SECONDS


func play(entries: Array) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for entry in entries:
		if not (entry is Dictionary):
			continue
		var center: Vector2 = (entry as Dictionary).get("center", Vector2.ZERO)
		var source_size: Vector2 = (entry as Dictionary).get("size", Vector2.ZERO)
		var diameter := maxf(source_size.x, source_size.y) * LOCK_SIZE_SCALE
		if diameter <= 0.0:
			continue
		var lock := TextureRect.new()
		lock.texture = LOCK_TEXTURE
		lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lock.size = Vector2.ONE * diameter
		lock.position = center - lock.size * 0.5
		lock.pivot_offset = lock.size * 0.5
		lock.modulate = Color(1.0, 1.0, 1.0, 0.0)
		add_child(lock)
		_locks.append(lock)
	if _locks.is_empty():
		queue_free()
		return
	set_process(true)


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		queue_free()
		return
	var alpha := PEAK_ALPHA
	if _elapsed < FADE_IN_SECONDS:
		alpha *= clampf(_elapsed / FADE_IN_SECONDS, 0.0, 1.0)
	else:
		var hold_end := FADE_IN_SECONDS + HOLD_SECONDS
		if _elapsed > hold_end:
			alpha *= clampf(1.0 - (_elapsed - hold_end) / FADE_OUT_SECONDS, 0.0, 1.0)
	var pop_t := clampf(_elapsed / POP_SECONDS, 0.0, 1.0)
	var lock_scale := lerpf(POP_START_SCALE, 1.0, 1.0 - pow(1.0 - pop_t, 3.0))
	for lock in _locks:
		if not is_instance_valid(lock):
			continue
		lock.modulate.a = clampf(alpha, 0.0, 1.0)
		lock.scale = Vector2.ONE * lock_scale
