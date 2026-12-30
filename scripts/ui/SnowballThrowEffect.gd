extends Control

signal impact_landed

const ROTATION_SHEET := preload("res://images/ui/snowball/rotation_sheet.png")
const IMPACT_SHEET := preload("res://images/ui/snowball/impact_sheet.png")
const SHADOW := preload("res://images/ui/snowball/shadow.png")
const THROW_SOUND := preload("res://audio/snowball_whoosh.wav")
const IMPACT_SOUND := preload("res://audio/snowball_splat.wav")
const SHEET_COLUMNS := 4
const ROTATION_CELL := 256
const IMPACT_CELL := 512
const ROTATION_FRAMES := 16
const IMPACT_FRAMES := 8
const FRAMES_PER_SECOND := 24.0
const IMPACT_DURATION := IMPACT_FRAMES / FRAMES_PER_SECOND

var target_uid := ""
var _origin := Vector2.ZERO
var _target := Vector2.ZERO
var _sprite_scale := 1.0
var _arc_height := 0.0
var _flight_duration := 0.0
var _elapsed := 0.0


func play(origin: Vector2, target: Vector2, target_size: Vector2) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_origin = origin
	_target = target
	var unit := maxf(1.0, minf(target_size.x, target_size.y))
	var distance := origin.distance_to(target)
	_sprite_scale = unit * 0.6 / ROTATION_CELL
	_arc_height = minf(distance * 0.2, unit * 1.1)
	_flight_duration = clampf(distance / unit * 0.095, 0.24, 0.55)
	queue_redraw()


func _process(delta: float) -> void:
	var previous_elapsed := _elapsed
	_elapsed += delta
	if previous_elapsed == 0.0 and _elapsed > 0.0:
		_play_sound(THROW_SOUND, -9.0)
	if previous_elapsed < _flight_duration and _elapsed >= _flight_duration:
		set_meta("grave_departures_allowed", true)
		_play_sound(IMPACT_SOUND, -10.0)
		impact_landed.emit()
	if _elapsed >= _flight_duration + IMPACT_DURATION:
		queue_free()
		return
	queue_redraw()


func _play_sound(sound: AudioStream, volume_db: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var player := AudioStreamPlayer.new()
	player.bus = &"SFX"
	player.stream = sound
	player.volume_db = volume_db
	player.finished.connect(player.queue_free)
	add_child(player)
	player.play()


func _draw() -> void:
	if _elapsed >= _flight_duration:
		var impact_age := _elapsed - _flight_duration
		var impact_frame := mini(int(impact_age * FRAMES_PER_SECOND), IMPACT_FRAMES - 1)
		var opacity := 1.0 - smoothstep(IMPACT_DURATION * 0.7, IMPACT_DURATION, impact_age)
		_draw_sheet_frame(IMPACT_SHEET, IMPACT_CELL, impact_frame, _target, opacity)
		return
	var progress := _elapsed / _flight_duration
	var arc := 4.0 * progress * (1.0 - progress)
	var ground := _origin.lerp(_target, progress)
	var shadow_size := SHADOW.get_size() * _sprite_scale * lerpf(0.9, 0.65, arc)
	draw_texture_rect(
		SHADOW, Rect2(ground - shadow_size * 0.5, shadow_size), false,
		Color(1.0, 1.0, 1.0, lerpf(0.55, 0.2, arc))
	)
	var frame := int(_elapsed * FRAMES_PER_SECOND) % ROTATION_FRAMES
	_draw_sheet_frame(ROTATION_SHEET, ROTATION_CELL, frame, ground + Vector2.UP * _arc_height * arc)


func _draw_sheet_frame(sheet: Texture2D, cell: int, frame: int, center: Vector2, opacity: float = 1.0) -> void:
	var row := floori(float(frame) / SHEET_COLUMNS)
	var region := Rect2(frame % SHEET_COLUMNS * cell, row * cell, cell, cell)
	var extent := Vector2.ONE * cell * _sprite_scale
	draw_texture_rect_region(sheet, Rect2(center - extent * 0.5, extent), region, Color(1.0, 1.0, 1.0, opacity))
