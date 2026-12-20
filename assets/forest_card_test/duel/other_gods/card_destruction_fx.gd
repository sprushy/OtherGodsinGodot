extends Node2D
## Other Gods pack player adapted to project a duel card onto the comparison viewport.

signal arrived
signal finished
@export var sound_enabled: bool = true
@export var tint: Color = Color.WHITE
@export var auto_hide: bool = true

const CRACK = preload("res://assets/forest_card_test/duel/other_gods/textures/crack/crack_core.png")
const GLOW = preload("res://assets/forest_card_test/duel/other_gods/textures/crack/crack_glow.png")
const BORDER = preload("res://assets/forest_card_test/duel/other_gods/textures/crack/border_highlight.png")
const BURST = preload("res://assets/forest_card_test/duel/other_gods/sequences/break_burst_sheet.png")
const SPARKS = preload("res://assets/forest_card_test/duel/other_gods/sequences/sparks_sheet.png")
const SMOKE = preload("res://assets/forest_card_test/duel/other_gods/sequences/smoke_puff_sheet.png")
const STREAK = preload("res://assets/forest_card_test/duel/other_gods/textures/transfer/flight_streak_right.png")
const MOTE = preload("res://assets/forest_card_test/duel/other_gods/textures/particles/trail_mote.png")
const GRAVE = preload("res://assets/forest_card_test/duel/other_gods/sequences/grave_pulse_sheet.png")
const BREAK_SOUND = preload("res://assets/forest_card_test/duel/other_gods/audio/card_break.wav")
const WHOOSH_SOUND = preload("res://assets/forest_card_test/duel/other_gods/audio/grave_transfer_whoosh.wav")
const ARRIVAL_SOUND = preload("res://assets/forest_card_test/duel/other_gods/audio/grave_arrival.wav")
const SHARDS = [
	preload("res://assets/forest_card_test/duel/other_gods/textures/shards/shard_01.png"), preload("res://assets/forest_card_test/duel/other_gods/textures/shards/shard_02.png"),
	preload("res://assets/forest_card_test/duel/other_gods/textures/shards/shard_03.png"), preload("res://assets/forest_card_test/duel/other_gods/textures/shards/shard_04.png"),
	preload("res://assets/forest_card_test/duel/other_gods/textures/shards/shard_05.png"), preload("res://assets/forest_card_test/duel/other_gods/textures/shards/shard_06.png"),
	preload("res://assets/forest_card_test/duel/other_gods/textures/shards/shard_07.png"), preload("res://assets/forest_card_test/duel/other_gods/textures/shards/shard_08.png"),
	preload("res://assets/forest_card_test/duel/other_gods/textures/shards/shard_09.png"), preload("res://assets/forest_card_test/duel/other_gods/textures/shards/shard_10.png")
]
const BREAK_T = 0.41
const FLIGHT_T = 0.63
const ARRIVE_T = 1.28
const DROP_END = 1.48
const END_T = 1.86

var elapsed: float = -1.0
var art: Texture2D
var origin: Vector2
var grave: Vector2
var card_size: Vector2
var card_corners: PackedVector2Array
var card_rotation: float
var shards: Array = []
var audio_players: Array[AudioStreamPlayer] = []

func _ready() -> void:
	for cue in [BREAK_SOUND, WHOOSH_SOUND, ARRIVAL_SOUND]:
		var player := AudioStreamPlayer.new()
		player.stream = cue
		player.volume_db = -6
		add_child(player)
		audio_players.append(player)
	set_process(false)

func play(card_texture: Texture2D, corners: PackedVector2Array, destination: Vector2) -> void:
	art = card_texture
	card_corners = corners
	var top := (corners[0] + corners[1]) * 0.5
	var bottom := (corners[2] + corners[3]) * 0.5
	origin = (top + bottom) * 0.5
	grave = destination
	card_size = Vector2((corners[0].distance_to(corners[1]) + corners[2].distance_to(corners[3])) * 0.5,
		top.distance_to(bottom))
	card_rotation = (bottom - top).angle() - PI * 0.5
	elapsed = 0.0
	shards.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1924
	for i in range(18):
		var angle := TAU * float(i) / 18.0 + rng.randf_range(-0.15, 0.15)
		shards.append([angle, rng.randf_range(135.0, 330.0), rng.randf_range(0.10, 0.27), rng.randf_range(-12.0, 12.0), rng.randf_range(0.0, TAU)])
	for player in audio_players:
		player.stop()
	show()
	set_process(true)
	queue_redraw()

func _process(delta: float) -> void:
	var old := elapsed
	elapsed += delta
	if sound_enabled:
		for i in range(3):
			var at: float = [BREAK_T, FLIGHT_T, ARRIVE_T][i]
			if old < at and elapsed >= at:
				audio_players[i].play()
	if old < ARRIVE_T and elapsed >= ARRIVE_T:
		arrived.emit()
	if elapsed >= END_T:
		elapsed = -1.0
		set_process(false)
		queue_redraw()
		if auto_hide:
			hide()
		finished.emit()
		return
	queue_redraw()

func _flight_position(t: float) -> Vector2:
	var s := clampf(t, 0.0, 1.0)
	var control := (origin + grave) / 2.0 + Vector2(0, -minf(125.0, origin.distance_to(grave) * 0.24))
	return (1.0-s)*(1.0-s)*origin + 2.0*s*(1.0-s)*control + s*s*grave

func _sprite(tex: Texture2D, pos: Vector2, size: Vector2, alpha: float = 1.0, rotation: float = 0.0, anchor: Vector2 = Vector2(0.5, 0.5)) -> void:
	draw_set_transform(pos, rotation)
	draw_texture_rect(tex, Rect2(-size * anchor, size), false, Color(tint.r,tint.g,tint.b,clampf(alpha,0.0,1.0)*tint.a))
	draw_set_transform(Vector2.ZERO)

func _card_layer(texture: Texture2D, opacity: float = 1.0) -> void:
	var uvs := PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	draw_polygon(card_corners, PackedColorArray([Color(tint, tint.a * opacity)]), uvs, texture)


func _frame(tex: Texture2D, count: int, columns: int, cell: Vector2, time: float, pos: Vector2, size: Vector2, anchor: Vector2 = Vector2(0.5, 0.5)) -> void:
	var f := int(floor(time * 60.0))
	if f < 0 or f >= count:
		return
	var src := Rect2(Vector2(float(f % columns),floorf(float(f)/columns))*cell, cell)
	draw_texture_rect_region(tex, Rect2(pos-size*anchor,size),src,tint)

func _draw() -> void:
	if elapsed < 0.0 or art == null:
		return
	var scale_factor := card_size.y / 240.0
	var age := elapsed - BREAK_T
	if elapsed < BREAK_T:
		_card_layer(art)
		var pulse := clampf(elapsed / 0.12,0.0,1.0)
		_card_layer(CRACK, pulse)
		_card_layer(GLOW, pulse * (0.62 + 0.38 * pow(sin(elapsed * 18.0), 2.0)))
		_card_layer(BORDER, pulse * 0.65)
	if age >= 0.0 and age < 0.75:
		_frame(BURST,17,5,Vector2(384,384),age,origin,Vector2.ONE*430.0*scale_factor)
		_frame(SMOKE,16,4,Vector2(384,384),age,origin,Vector2.ONE*315.0*scale_factor)
		_frame(SPARKS,8,4,Vector2(256,256),age,origin,Vector2.ONE*360.0*scale_factor)
		for i in range(shards.size()):
			var f: Array = shards[i]
			var v := Vector2.from_angle(f[0])*float(f[1])*scale_factor
			var p := origin + v*age + Vector2(0,88)*age*age*scale_factor
			var s := float(f[2])*card_size.y*(1.0-0.45*age)
			_sprite(SHARDS[i % SHARDS.size()],p,Vector2.ONE*s,clampf(1.0-age/0.75,0.0,1.0),float(f[4])+float(f[3])*age)
	if elapsed >= BREAK_T and elapsed < FLIGHT_T:
		var pre := (elapsed-BREAK_T)/(FLIGHT_T-BREAK_T)
		_sprite(art,origin,card_size.lerp(card_size*0.60,pre),0.7 * (1.0 - pre) + 0.3, card_rotation)
	if elapsed >= FLIGHT_T and elapsed < ARRIVE_T:
		var u := clampf((elapsed-FLIGHT_T)/(ARRIVE_T-FLIGHT_T),0.0,1.0)
		var p := _flight_position(u)
		var angle := (_flight_position(minf(1.0,u+0.01))-_flight_position(maxf(0.0,u-0.01))).angle()
		for i in range(28):
			var back := u-float(i)*0.012
			if back < 0:
				continue
			var q := _flight_position(back)+Vector2(0,sin(float(i)*2.1+u*5.0)*7.0*scale_factor)
			var life := 1.0-float(i)/28.0
			_sprite(MOTE,q,Vector2.ONE*(12.0+12.0*life)*scale_factor,life*0.75)
		_sprite(STREAK,p,Vector2(245,86)*scale_factor,0.83,angle,Vector2(0.87,0.5))
		_sprite(art,p,card_size*lerpf(0.60,0.22,u),lerpf(1.0,0.72,u),card_rotation + sin(u * PI) * 0.4)
	if elapsed >= ARRIVE_T:
		var drop := clampf((elapsed-ARRIVE_T)/(DROP_END-ARRIVE_T),0.0,1.0)
		if drop < 1:
			_sprite(art,grave+Vector2(0,drop*15.0*scale_factor),card_size*0.22*(1-drop),0.72 * (1 - drop), card_rotation)
		_frame(GRAVE,25,5,Vector2(384,384),elapsed-ARRIVE_T,grave,Vector2.ONE*300.0*scale_factor,Vector2(0.5,0.68))
