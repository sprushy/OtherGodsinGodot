extends "res://scripts/ui/TournamentBracketPreview.gd"

signal watch_requested(room_id: String, has_bot: bool)

const RankBadgeScript = preload("res://scripts/ui/RankBadge.gd")
const LIVE_COLOR := Color("79e9dc")
const MUTED_INK := Color("a6b3c6")
const CARD_INK := Color("f5f1e9")

var _live_style: StyleBoxFlat
var _winner_style: StyleBoxFlat
var _round_style: StyleBoxFlat
var _view_data: Array = []
var _selected_entrant := ""


func _init() -> void:
	_card_width = 244.0
	_row_height = 41.0
	_card_header_height = 27.0
	_match_step = 126.0


func _ready() -> void:
	super._ready()
	_card_style = _make_card_style(Color("171e2b"), Color("3a475d"))
	_focused_style = _make_card_style(Color("252437"), PATH_COLOR)
	_live_style = _make_card_style(Color("142b32"), LIVE_COLOR.darkened(0.35))
	_winner_style = _make_card_style(Color("2b2630"), PATH_COLOR.darkened(0.22))
	_round_style = _make_card_style(Color("20293b"), Color("45495c"))
	for style: StyleBoxFlat in [_card_style, _focused_style, _live_style, _winner_style]:
		style.set_corner_radius_all(8)
		style.shadow_color = Color(0.01, 0.02, 0.04, 0.63)
		style.shadow_size = 3
		style.shadow_offset = Vector2(0, 2)


func set_bracket(snapshot: Dictionary, _allow_editing: bool = false) -> void:
	var data := [snapshot.get("id", snapshot.get("tournament_id", "")), snapshot.get("entrants", []), snapshot.get("matches", [])]
	if data == _view_data:
		return
	if _view_data.is_empty() or data[0] != _view_data[0]:
		_selected_entrant = str(snapshot.get("viewer_entrant_id", ""))
	_view_data = data
	super.set_bracket(snapshot)
	focus_entrant(_selected_entrant)


func final_rect() -> Rect2:
	return _match_rect(Vector2i(_round_count, 0)) if _round_count > 0 else Rect2()


func viewer_match_rect() -> Rect2:
	for cell: Vector2i in _matches:
		var pairing: Dictionary = _matches[cell]
		if pairing.get("viewer_is_participant", false) and pairing["state"] not in ["done", "void"]:
			return _match_rect(cell)
	return Rect2()


func _round_title(round_number: int) -> String:
	match _round_count - round_number:
		0:
			return "Grand Final"
		1:
			return "Semifinals"
		2:
			return "Quarterfinals"
		_:
			return super._round_title(round_number)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("101621"))
	for round_number in range(1, _round_count + 1):
		var x := _match_rect(Vector2i(round_number, 0)).position.x
		var lane := Rect2(x - 5.0, HEADER_HEIGHT, _card_width + 10.0, size.y - HEADER_HEIGHT)
		draw_rect(lane, Color("141c2b"))
		draw_style_box(_round_style, Rect2(x, 3, _card_width, HEADER_HEIGHT - 6.0))
	super._draw()


func focus_entrant(entrant_id: String) -> Rect2:
	var card := super.focus_entrant(entrant_id)
	var exit_round := _round_count
	for cell: Vector2i in _focus_path:
		var pairing: Dictionary = _matches[cell]
		var entrant_played: bool = entrant_id in [pairing["a_entrant_id"], pairing["b_entrant_id"]]
		if entrant_played and pairing["state"] in ["done", "void"] and pairing["winner_entrant_id"] != entrant_id:
			exit_round = mini(exit_round, cell.x)
	for cell: Vector2i in _focus_path.keys():
		if cell.x > exit_round:
			_focus_path.erase(cell)
	return card


func _draw_match_card(cell: Vector2i) -> void:
	var pairing: Dictionary = _matches[cell]
	var card := _match_rect(cell)
	var style := _card_style
	if _focus_path.has(cell):
		style = _focused_style
	elif pairing["state"] == "assigned":
		style = _live_style
	elif not str(pairing["winner_entrant_id"]).is_empty():
		style = _winner_style
	draw_style_box(style, card)
	var accent := style.border_color.lightened(0.14)
	draw_line(card.position + Vector2(10, 1), card.position + Vector2(_card_width - 10.0, 1), accent, 2.0, true)
	for y in [_card_header_height, _card_header_height + _row_height]:
		var start := card.position + Vector2(7, y)
		draw_line(start, start + Vector2(_card_width - 14.0, 0), style.border_color.darkened(0.26), 1.0)


func _connection_color(cell: Vector2i) -> Color:
	if _focus_path.has(cell) or not str(_matches[cell]["winner_entrant_id"]).is_empty():
		return PATH_COLOR
	return LINE_COLOR.darkened(0.07)


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		return
	for cell: Vector2i in _matches:
		var card := _match_rect(cell)
		if not card.has_point(event.position):
			continue
		var row_y: float = event.position.y - card.position.y - _card_header_height
		if row_y >= 0.0:
			var side := "a" if row_y < _row_height else "b"
			var entrant_id := str(_matches[cell][side + "_entrant_id"])
			if not entrant_id.is_empty():
				_selected_entrant = "" if _selected_entrant == entrant_id else entrant_id
				focus_entrant(_selected_entrant)
		return


func _add_match_labels(cell: Vector2i, entrants_by_id: Dictionary) -> void:
	var pairing: Dictionary = _matches[cell]
	var card := _match_rect(cell)
	var room_id := str(pairing.get("lobby_room_id", ""))
	var state := str(pairing.get("state", "pending"))
	var match_label := "MATCH %02d" % (cell.y + 1)
	if pairing.get("viewer_is_participant", false):
		match_label = "YOUR MATCH"
	_text(match_label, Rect2(card.position + Vector2(10, 0), Vector2(119, 27)), 11, MUTED_INK)
	var status_rect := Rect2(card.position + Vector2(_card_width - 112.0, 3), Vector2(104, 21))
	if state == "assigned" and not room_id.is_empty():
		var a: Dictionary = entrants_by_id.get(pairing["a_entrant_id"], {})
		var b: Dictionary = entrants_by_id.get(pairing["b_entrant_id"], {})
		_add_watch_button(status_rect, room_id, a.get("kind") == "bot" or b.get("kind") == "bot")
	else:
		var state_text := _match_status(pairing)
		var ink := PATH_COLOR if state == "done" else (LIVE_COLOR if state == "assigned" else MUTED_INK)
		var status := _text(state_text, status_rect, 11, ink)
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	for index in range(2):
		var side := "a" if index == 0 else "b"
		var entrant_id := str(pairing[side + "_entrant_id"])
		var entrant: Dictionary = entrants_by_id.get(entrant_id, {})
		var origin := card.position + Vector2(8.0, _card_header_height + _row_height * index)
		_add_entrant_row(pairing, side, entrant, origin, cell, index)


func _add_entrant_row(pairing: Dictionary, side: String, entrant: Dictionary, origin: Vector2, cell: Vector2i, index: int) -> void:
	var id := str(pairing[side + "_entrant_id"])
	var display_name := str(pairing[side + "_name"])
	if id.is_empty():
		var placeholder := "Bye" if cell.x == 1 else "Winner of R%d · M%02d" % [cell.x - 1, cell.y * 2 + index + 1]
		_text(placeholder, Rect2(origin + Vector2(7, 0), Vector2(215, _row_height)), 15, MUTED_INK)
		return
	var won: bool = not id.is_empty() and id == pairing["winner_entrant_id"]
	var eliminated: bool = not str(pairing["winner_entrant_id"]).is_empty() and not won
	var entrant_seed := int(entrant.get("seed", 0))
	var badge: Dictionary = entrant.get("rank_badge", {})
	var name_x := 34.0
	var seed_text := str(entrant_seed) if entrant_seed > 0 else "–"
	_add_chip(seed_text, Rect2(origin + Vector2(0, 10), Vector2(27, 21)), Color("333b51"), PATH_COLOR if won else CARD_INK)
	var rank_name := str(badge.get("rank_name", ""))
	if not rank_name.is_empty():
		var rank_badge := RankBadgeScript.new()
		rank_badge.mouse_filter = Control.MOUSE_FILTER_PASS
		add_child(rank_badge)
		rank_badge.position = origin + Vector2(31, 5)
		rank_badge.size = Vector2(31, 31)
		rank_badge.set_badge(rank_name, badge.get("portrait", {}))
		name_x = 67.0

	var right := _card_width - 16.0
	if pairing["state"] == "done" and pairing.get("note") != "Bye":
		var score: Dictionary = pairing.get("score", {})
		if score.has(side):
			right -= 25
			_add_chip(str(score[side]), Rect2(origin + Vector2(right, 9), Vector2(25, 23)), Color("353346"), PATH_COLOR if won else CARD_INK)
	if entrant.get("kind") == "bot":
		right -= 32
		_add_chip("BOT", Rect2(origin + Vector2(right, 12), Vector2(28, 17)), Color("243a43"), LIVE_COLOR)
	var ink := PATH_COLOR if won else (MUTED_INK if eliminated else CARD_INK)
	var title := _text(display_name, Rect2(origin + Vector2(name_x, 0), Vector2(right - name_x - 4.0, _row_height)), 16, ink)
	title.tooltip_text = display_name if rank_name.is_empty() else "%s · %s" % [display_name, rank_name]


func _match_status(pairing: Dictionary) -> String:
	if pairing.get("note") == "Bye":
		return "BYE"
	match str(pairing["state"]):
		"done":
			return "RESULT"
		"assigned":
			return "LIVE"
		"room_open":
			return "QUEUED"
		"waiting_for_players":
			return "CHECKING IN"
		"void":
			return "VOID"
		_:
			return "UPCOMING"


func _add_watch_button(rect: Rect2, room_id: String, has_bot: bool) -> void:
	var button := Button.new()
	button.text = "LIVE  ·  WATCH"
	button.tooltip_text = "Watch this live match"
	button.add_theme_font_size_override("font_size", 11)
	button.add_theme_color_override("font_color", LIVE_COLOR)
	button.add_theme_stylebox_override("normal", _make_card_style(Color("1c4448"), LIVE_COLOR.darkened(0.36)))
	button.add_theme_stylebox_override("hover", _make_card_style(Color("256166"), LIVE_COLOR))
	button.pressed.connect(func() -> void: watch_requested.emit(room_id, has_bot))
	add_child(button)
	button.position = rect.position
	button.size = rect.size


func _add_chip(text: String, rect: Rect2, fill: Color, ink: Color) -> void:
	var background := Panel.new()
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.add_theme_stylebox_override("panel", _make_card_style(fill, fill.lightened(0.12)))
	add_child(background)
	background.position = rect.position
	background.size = rect.size
	var label := _text(text, rect, 11, ink)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _text(text: String, rect: Rect2, font_size: int, ink: Color) -> Label:
	var label := _add_text(text, rect)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)
	return label
