extends Control

signal entrant_selected(entrant_id: String)
signal match_winner_requested(match_key: String, entrant_id: String)
signal seed_swap_requested(tournament_id: String, source_id: String, target_id: String)

const CARD_WIDTH := 184.0
const ROW_HEIGHT := 30.0
const CARD_HEIGHT := ROW_HEIGHT * 2.0
const COLUMN_GAP := 34.0
const MATCH_STEP := 76.0
const PADDING := 12.0
const HEADER_HEIGHT := 42.0
const PATH_COLOR := Color("eacb91")
const LINE_COLOR := Color("697788")

var _matches: Dictionary = {}
var _round_count := 0
var _focus_path: Dictionary = {}
var _card_style: StyleBoxFlat
var _focused_style: StyleBoxFlat
var _tournament_id := ""
var _editable := false
var _drop_seat := -1
var _card_width := CARD_WIDTH
var _row_height := ROW_HEIGHT
var _card_header_height := 0.0
var _match_step := MATCH_STEP


func _ready() -> void:
	_card_style = _make_card_style(Color("293545"), LINE_COLOR)
	_focused_style = _make_card_style(Color("383342"), PATH_COLOR)
	mouse_exited.connect(_clear_drop_seat)


func set_bracket(snapshot: Dictionary, editable: bool = false) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_matches.clear()
	_focus_path.clear()
	_round_count = 0
	_tournament_id = str(snapshot.get("tournament_id", snapshot.get("id", "")))
	_editable = editable
	_drop_seat = -1
	var entrants_by_id: Dictionary = {}
	for entrant: Dictionary in snapshot.get("entrants", []):
		entrants_by_id[str(entrant.get("entrant_id", ""))] = entrant
	for bracket_match: Dictionary in snapshot.get("matches", []):
		var cell := Vector2i(int(bracket_match["round"]), int(bracket_match["slot"]))
		_matches[cell] = bracket_match
		_round_count = maxi(_round_count, cell.x)

	if _matches.is_empty():
		custom_minimum_size = Vector2(0.0, 48.0)
		var empty_label := _add_text(_empty_bracket_message(snapshot), Rect2())
		empty_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		empty_label.offset_left = PADDING
		empty_label.offset_bottom = 40.0
	else:
		var first_round_slots := 1 << (_round_count - 1)
		custom_minimum_size = Vector2(
			PADDING * 2.0 + _round_count * _card_width + (_round_count - 1) * COLUMN_GAP,
			HEADER_HEIGHT + first_round_slots * _match_step + PADDING
		)
		for round_number in range(1, _round_count + 1):
			var header := _add_text(_round_title(round_number), Rect2(_match_rect(Vector2i(round_number, 0)).position.x, 0.0, _card_width, HEADER_HEIGHT))
			header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			header.add_theme_color_override("font_color", PATH_COLOR)
		for cell: Vector2i in _matches:
			_add_match_labels(cell, entrants_by_id)
	queue_redraw()


func _empty_bracket_message(snapshot: Dictionary) -> String:
	if snapshot.is_empty():
		return "Select a tournament to view its bracket."
	if snapshot.get("status") == "cancelled":
		return "The tournament was cancelled before pairings were published."
	return "Pairings will appear when the organizer publishes the seeding."


func _round_title(round_number: int) -> String:
	return "Final" if round_number == _round_count else "Round %d" % round_number


func focus_entrant(entrant_id: String) -> Rect2:
	_focus_path.clear()
	var first := Vector2i.ZERO
	if not entrant_id.is_empty():
		for cell: Vector2i in _matches:
			var bracket_match: Dictionary = _matches[cell]
			if entrant_id in [bracket_match["a_entrant_id"], bracket_match["b_entrant_id"]] \
					and (first == Vector2i.ZERO or cell.x < first.x):
				first = cell
	var cell := first
	while _matches.has(cell):
		_focus_path[cell] = true
		cell = _next_match(cell)
	queue_redraw()
	return _match_rect(first) if first != Vector2i.ZERO else Rect2()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			var entrant := _entrant_at_seat(_seat_at(event.position))
			if not entrant.is_empty():
				entrant_selected.emit(entrant["id"])
			return
		if event.button_index == MOUSE_BUTTON_RIGHT:
			print("BRACKET RIGHT CLICK at ", event.position, " seat=", _seat_at(event.position))
			var seat := _seat_at(event.position)
			if seat < 0:
				return
			var bracket_match: Dictionary = _matches.get(Vector2i(1, seat >> 1), {})
			if bracket_match.is_empty():
				return
			var state := str(bracket_match.get("state", "")).strip_edges()
			if state in ["done"]:
				return
			var side := "a" if seat % 2 == 0 else "b"
			var entrant_id := str(bracket_match.get(side + "_entrant_id", "")).strip_edges()
			if entrant_id.is_empty():
				return
			var match_key := str(bracket_match.get("key", "")).strip_edges()
			if match_key.is_empty():
				return
			match_winner_requested.emit(match_key, entrant_id)
			return


func _get_drag_data(at_position: Vector2) -> Variant:
	if not _editable:
		return null
	var entrant := _entrant_at_seat(_seat_at(at_position))
	if entrant.is_empty():
		return null
	var preview := PanelContainer.new()
	var style := _focused_style.duplicate() as StyleBoxFlat
	style.set_content_margin_all(7)
	preview.add_theme_stylebox_override("panel", style)
	var name_label := Label.new()
	name_label.text = entrant["name"]
	preview.add_child(name_label)
	set_drag_preview(preview)
	return {"preview": self, "tournament_id": _tournament_id, "entrant_id": entrant["id"]}


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	var seat := _seat_at(at_position)
	var target := _entrant_at_seat(seat)
	var allowed: bool = _editable and data is Dictionary and data.get("preview") == self \
		and data.get("tournament_id") == _tournament_id and not target.is_empty() \
		and data.get("entrant_id", "") != "" and data.get("entrant_id") != target["id"]
	_set_drop_seat(seat if allowed else -1)
	return allowed


func _drop_data(at_position: Vector2, data: Variant) -> void:
	if not _can_drop_data(at_position, data):
		return
	var target := _entrant_at_seat(_drop_seat)
	_clear_drop_seat()
	seed_swap_requested.emit(_tournament_id, data["entrant_id"], target["id"])


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		_clear_drop_seat()


func _seat_at(at_position: Vector2) -> int:
	if at_position.x < PADDING or at_position.x >= PADDING + CARD_WIDTH or at_position.y < HEADER_HEIGHT:
		return -1
	var slot := int((at_position.y - HEADER_HEIGHT) / MATCH_STEP)
	var cell := Vector2i(1, slot)
	if not _matches.has(cell):
		return -1
	var card := _match_rect(cell)
	if not card.has_point(at_position):
		return -1
	return slot * 2 + int(at_position.y >= card.position.y + ROW_HEIGHT)


func _entrant_at_seat(seat: int) -> Dictionary:
	if seat < 0:
		return {}
	var bracket_match: Dictionary = _matches.get(Vector2i(1, seat >> 1), {})
	var side := "a" if seat % 2 == 0 else "b"
	var id := str(bracket_match.get(side + "_entrant_id", ""))
	return {} if id.is_empty() else {"id": id, "name": str(bracket_match.get(side + "_name", ""))}


func _set_drop_seat(seat: int) -> void:
	if _drop_seat != seat:
		_drop_seat = seat
		queue_redraw()


func _clear_drop_seat() -> void:
	_set_drop_seat(-1)


func _draw() -> void:
	for cell: Vector2i in _matches:
		var next := _next_match(cell)
		if not _matches.has(next):
			continue
		draw_polyline(_connection_points(cell, next), _connection_color(cell), 2.0, true)
	for cell: Vector2i in _matches:
		_draw_match_card(cell)
	if _drop_seat >= 0:
		var card := _match_rect(Vector2i(1, _drop_seat >> 1))
		var row := Rect2(card.position + Vector2(1.0, ROW_HEIGHT * (_drop_seat % 2) + 1.0), Vector2(CARD_WIDTH - 2.0, ROW_HEIGHT - 2.0))
		draw_rect(row, Color(0.92, 0.80, 0.57, 0.24))
		draw_rect(row, PATH_COLOR, false, 2.0)


func _connection_color(cell: Vector2i) -> Color:
	return PATH_COLOR if _focus_path.has(cell) else LINE_COLOR


func _draw_match_card(cell: Vector2i) -> void:
	var card := _match_rect(cell)
	draw_style_box(_focused_style if _focus_path.has(cell) else _card_style, card)
	var divider := card.position + Vector2(1.0, _card_header_height + _row_height)
	draw_line(divider, divider + Vector2(_card_width - 2.0, 0.0), LINE_COLOR, 1.0)


func _match_rect(cell: Vector2i) -> Rect2:
	var spacing := _match_step * float(1 << (cell.x - 1))
	var card_height := _card_header_height + _row_height * 2.0
	return Rect2(
		PADDING + (cell.x - 1) * (_card_width + COLUMN_GAP),
		HEADER_HEIGHT + (cell.y + 0.5) * spacing - card_height * 0.5,
		_card_width, card_height
	)


func _next_match(cell: Vector2i) -> Vector2i:
	return Vector2i(cell.x + 1, cell.y >> 1)


func _connection_points(cell: Vector2i, next: Vector2i) -> PackedVector2Array:
	var source := _match_rect(cell)
	var destination := _match_rect(next)
	var start := Vector2(source.end.x, source.get_center().y)
	var end := destination.position + Vector2(0.0, _card_header_height + _row_height * (float(cell.y % 2) + 0.5))
	var elbow := start.x + COLUMN_GAP * 0.5
	return PackedVector2Array([start, Vector2(elbow, start.y), Vector2(elbow, end.y), end])


func _add_match_labels(cell: Vector2i, entrants_by_id: Dictionary) -> void:
	var bracket_match: Dictionary = _matches[cell]
	var card := _match_rect(cell)
	var winner := str(bracket_match.get("winner_entrant_id", ""))
	var score: Dictionary = bracket_match.get("score", {})
	for index in range(2):
		var side := "a" if index == 0 else "b"
		var entrant_id := str(bracket_match[side + "_entrant_id"])
		var entrant_name := str(bracket_match[side + "_name"])
		var entrant_seed := int(entrants_by_id.get(entrant_id, {}).get("seed", 0))
		var text := entrant_name
		if entrant_id.is_empty():
			text = "Bye" if cell.x == 1 else "Winner of R%d M%d" % [cell.x - 1, cell.y * 2 + index + 1]
		elif entrant_seed > 0:
			text = "#%d  %s" % [entrant_seed, entrant_name]
		var row := Rect2(card.position + Vector2(9.0, ROW_HEIGHT * index), Vector2(CARD_WIDTH - 18.0, ROW_HEIGHT))
		if bracket_match.get("state") == "done" and bracket_match.get("note") != "Bye" and score.has(side):
			row.size.x -= 24.0
			_add_text(str(score[side]), Rect2(row.end.x + 5.0, row.position.y, 19.0, ROW_HEIGHT))
		var label := _add_text(text, row)
		label.tooltip_text = "%s · %s" % [text, str(bracket_match["key"]).to_upper()]
		if _editable and cell.x == 1 and not entrant_id.is_empty():
			label.mouse_default_cursor_shape = Control.CURSOR_DRAG
		if entrant_id.is_empty() or (not winner.is_empty() and entrant_id != winner):
			label.add_theme_color_override("font_color", Color("b3bdc9"))
		elif entrant_id == winner:
			label.add_theme_color_override("font_color", PATH_COLOR)


func _add_text(text: String, rect: Rect2) -> Label:
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_font_size_override("font_size", 16)
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(label)
	label.position = rect.position
	label.size = rect.size
	return label


func _make_card_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	return style
