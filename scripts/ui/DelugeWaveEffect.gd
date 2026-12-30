extends Control
## Canvas presentation of The Deluge for the legacy board. It sweeps the baked
## flipbook across the board and carries adopted grave-card actors with the surge.

signal departure_requested(card_uid: String, tumble_turns: float)

const WAVE_SHEET := preload("res://images/ui/deluge/overlay.res")
const COLS := 8
const CELL := Vector2(256.0, 160.0)
const FPS := 40.0
const FRAMES := 48
const DURATION := FRAMES / FPS
const SIM_FRAME_OFFSET := 4
const SIM_FRONT_START := -2.166
const SIM_FRONT_END := 4.152
const OVERLAY_SIM_SPAN := 9.4
const OVERLAY_FRONT_U := 0.248
const SWEEP_TIME := 0.38
const LINGER := 0.25
# Simulated wave-front X for the whole VAT bake; the flipbook starts at frame 4.
const FRONT_SIM_X := [
	-2.166, -2.031, -1.879, -1.725, -1.567, -1.412, -1.257, -1.100,
	-0.947, -0.796, -0.639, -0.489, -0.301, -0.110, 0.074, 0.261,
	0.449, 0.634, 0.816, 0.996, 1.188, 1.378, 1.564, 1.751,
	1.971, 2.180, 2.387, 2.588, 2.754, 2.904, 3.049, 3.174,
	3.291, 3.404, 3.516, 3.637, 3.805, 3.982, 4.133, 4.152,
	4.152, 4.148, 4.152, 4.152, 4.152, 4.152, 4.152, 4.152,
	4.152, 4.152, 4.152, 4.152, 4.152, 4.152, 4.152, 4.152,
]

var source_uid := ""
var _geometry: Callable
var _board: Dictionary = {}
var _victims: Array[Dictionary] = []
var _elapsed := 0.0


func play(card_uid: String, board_geometry: Callable) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	source_uid = card_uid
	_geometry = board_geometry
	_board = _geometry.call() if _geometry.is_valid() else {}
	if _board.is_empty():
		queue_free()


func adopt_grave_card(card_uid: String, animation: Control, source: Dictionary) -> void:
	if animation == null:
		return
	animation.set_meta("grave_sequence_controller", self)
	var start: Vector2 = source.get("center", Vector2.ZERO)
	var card_size: Vector2 = source.get("size", Vector2.ZERO)
	var hit_time := _compute_hit_time(start.x, card_size.x)
	hit_time = maxf(hit_time, _elapsed + 0.01 + float(_victims.size()) * 0.028)
	hit_time = minf(hit_time, maxf(0.05, DURATION - SWEEP_TIME * 0.92))
	var seed_value := float(absi(card_uid.hash()) % 997) / 996.0
	var index := _victims.size()
	_victims.append({
		"uid": card_uid,
		"animation": animation,
		"start": start,
		"size": card_size,
		"rotation": float(source.get("rotation", 0.0)),
		"hit_time": hit_time,
		"delay": seed_value * 0.035,
		"phase": seed_value * TAU,
		"seed": seed_value,
		"turns": (1.35 + seed_value * 1.15) * (1.0 if index % 2 == 0 else -1.0),
		"departed": false,
	})


func _process(delta: float) -> void:
	if not _geometry.is_valid():
		queue_free()
		return
	var live_board: Dictionary = _geometry.call()
	if not live_board.is_empty():
		_board = live_board
	_elapsed += delta
	_update_victims()
	queue_redraw()
	if _elapsed >= DURATION + LINGER:
		for actor in _victims:
			if not bool(actor["departed"]):
				actor["departed"] = true
				_release_actor(actor)
		queue_free()


func _update_victims() -> void:
	if _board.is_empty():
		return
	var board_width := float(_board["size"].x)
	var unit := float(_board["unit"])
	for actor in _victims:
		if bool(actor["departed"]):
			continue
		var animation = actor["animation"]
		if not is_instance_valid(animation) or animation.is_queued_for_deletion():
			actor["departed"] = true
			continue
		var hit_time := float(actor["hit_time"])
		if _elapsed < hit_time + float(actor["delay"]):
			continue
		var p := clampf((_elapsed - hit_time - float(actor["delay"])) / SWEEP_TIME, 0.0, 1.0)
		if p <= 0.0:
			continue
		var start: Vector2 = actor["start"]
		var card_size: Vector2 = actor["size"]
		var seed_value := float(actor["seed"])
		var ease_out := 1.0 - pow(1.0 - p, 2.0)
		var center := start + Vector2(
			board_width * 0.11 * ease_out + sin(p * 8.0 + float(actor["phase"])) * unit * 0.012,
			-sin(p * PI) * unit * (0.32 + seed_value * 0.10) + p * p * unit * 0.20
		)
		var angle := float(actor["rotation"]) + float(actor["turns"]) * p
		var scale_factor := 1.0 - smoothstep(0.70, 1.0, p) * 0.18
		animation.call("set_held_pose", center, card_size * scale_factor, angle)
		if p >= 0.80:
			actor["departed"] = true
			_release_actor(actor)


func _release_actor(actor: Dictionary) -> void:
	var animation = actor["animation"]
	if is_instance_valid(animation):
		animation.modulate.a = 1.0
		if animation.has_meta("grave_sequence_controller") and animation.get_meta("grave_sequence_controller") == self:
			animation.call("set_tumble", float(actor["turns"]))
	departure_requested.emit(str(actor["uid"]), float(actor["turns"]))


func _front_board_x_at_time(time: float) -> float:
	if _board.is_empty():
		return 0.0
	var bounds := _board_bounds()
	var frame := clampf(float(SIM_FRAME_OFFSET) + time * FPS, 0.0, float(FRONT_SIM_X.size() - 1))
	var index := mini(int(floor(frame)), FRONT_SIM_X.size() - 2)
	var fraction := frame - float(index)
	var sim_x := lerpf(float(FRONT_SIM_X[index]), float(FRONT_SIM_X[index + 1]), fraction)
	var t := (sim_x - SIM_FRONT_START) / (SIM_FRONT_END - SIM_FRONT_START)
	return bounds.position.x + t * bounds.size.x


func _compute_hit_time(center_x: float, card_width: float) -> float:
	if _board.is_empty():
		return 0.0
	var bounds := _board_bounds()
	var target_x := center_x - card_width * 0.45
	for frame in range(SIM_FRAME_OFFSET, FRONT_SIM_X.size()):
		var sim_x := float(FRONT_SIM_X[frame])
		var t := clampf((sim_x - SIM_FRONT_START) / (SIM_FRONT_END - SIM_FRONT_START), 0.0, 1.0)
		if bounds.position.x + t * bounds.size.x >= target_x:
			return float(frame - SIM_FRAME_OFFSET) / FPS
	return 0.0


func _board_bounds() -> Rect2:
	var center: Vector2 = _board.get("center", Vector2.ZERO)
	var board_size: Vector2 = _board.get("size", Vector2.ZERO)
	return Rect2(center - board_size * 0.5, board_size)


func _draw() -> void:
	if _board.is_empty() or _elapsed >= DURATION:
		return
	var bounds := _board_bounds()
	if not bounds.has_area():
		return
	var frame := mini(int(_elapsed * FPS), FRAMES - 1)
	var region := Rect2(Vector2(float(frame % COLS), float(floori(float(frame) / float(COLS)))) * CELL, CELL)
	var cell_width := bounds.size.x * (OVERLAY_SIM_SPAN / (SIM_FRONT_END - SIM_FRONT_START))
	var cell_height := cell_width * (CELL.y / CELL.x)
	var cell_left := bounds.position.x - OVERLAY_FRONT_U * cell_width
	var cell_top := bounds.position.y + bounds.size.y * 0.52 - cell_height * 0.62
	var fade := 1.0 - smoothstep(DURATION - 0.22, DURATION - 0.01, _elapsed)
	# A translucent flood band follows the wave front across the board.
	var front_x := _front_board_x_at_time(_elapsed)
	if front_x > bounds.position.x:
		var flooded_width := clampf(front_x - bounds.position.x, 0.0, bounds.size.x)
		draw_rect(Rect2(bounds.position.x, bounds.position.y, flooded_width, bounds.size.y),
			Color(0.015, 0.13, 0.16, 0.17 * fade))
	draw_texture_rect_region(WAVE_SHEET, Rect2(cell_left, cell_top, cell_width, cell_height), region,
		Color(1.0, 1.0, 1.0, fade))
