extends VBoxContainer

## In-client tournament browser and admin controls.
##
## This panel only drives LobbyClient's public tournament API. Every mutation
## remains authorized server-side; can_run_tournaments is only used to show or
## hide the admin section.

signal notice(message: String)
signal observe_requested(room_id: String, has_bot: bool)

var _lobby_client: LobbyClient = null
var _configured_client: LobbyClient = null
var _decks_provider: Callable = Callable()

var _tournaments: Array[Dictionary] = []
var _snapshot: Dictionary = {}
var _selected_tournament_id: String = ""
var _pending_select_id: String = ""
var _selected_deck_id: String = ""

var _notice_label: Label = null
var _tournament_list: ItemList = null
var _deck_option: OptionButton = null
var _bracket_label: Label = null
var _watch_option: OptionButton = null
var _watch_button: Button = null
var _register_button: Button = null
var _leave_button: Button = null

var _admin_section: VBoxContainer = null
var _name_line_edit: LineEdit = null
var _size_option: OptionButton = null
var _best_of_option: OptionButton = null
var _deck_policy_option: OptionButton = null
var _auto_advance_check: CheckButton = null
var _max_concurrent_spin: SpinBox = null
var _bot_count_spin: SpinBox = null
var _bot_god_line_edit: LineEdit = null
var _add_bots_button: Button = null
var _fill_bots_button: Button = null
var _open_registration_button: Button = null
var _seed_button: Button = null
var _start_button: Button = null
var _pause_button: Button = null
var _resume_button: Button = null
var _advance_button: Button = null
var _cancel_button: Button = null
var _match_key_line_edit: LineEdit = null
var _winner_option: OptionButton = null
var _report_result_button: Button = null


func _ready() -> void:
	name = "TournamentSection"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(0, 360)
	_build_ui()


func configure(client: LobbyClient, decks_provider: Callable) -> void:
	if client == null:
		return
	if _configured_client != null and _configured_client != client:
		_disconnect_client_signals(_configured_client)
	_lobby_client = client
	_configured_client = client
	_decks_provider = decks_provider
	_connect_client_signals(client)
	refresh_admin_state()
	_refresh_deck_options()


func open() -> void:
	show()
	_refresh_all()
	_emit_notice("Tournament list refreshed.")


func refresh_admin_state() -> void:
	var admin := _lobby_client != null and bool(_lobby_client.can_run_tournaments)
	if _admin_section != null:
		_admin_section.visible = admin
	_refresh_admin_controls()


func _build_ui() -> void:
	var header := _add_row(self)
	var title := _make_label(header, "Tournaments", true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_make_button(header, "Refresh", _on_refresh_pressed)

	_notice_label = _make_label(self, "Connect to the lobby to browse tournaments.", false)
	_notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_make_label(self, "Open And Live Tournaments", true)
	_tournament_list = ItemList.new()
	_tournament_list.name = "TournamentList"
	_tournament_list.custom_minimum_size = Vector2(0, 150)
	_tournament_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tournament_list.item_selected.connect(_on_tournament_selected)
	add_child(_tournament_list)

	var deck_row := _add_row(self)
	_make_label(deck_row, "Deck", false)
	_deck_option = OptionButton.new()
	_deck_option.name = "TournamentDeckOption"
	_deck_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_option.item_selected.connect(_on_deck_selected)
	deck_row.add_child(_deck_option)
	_register_button = _make_button(deck_row, "Register", _on_register_pressed)
	_leave_button = _make_button(deck_row, "Leave", _on_leave_pressed)

	_make_label(self, "Bracket", true)
	_bracket_label = _make_label(self, "Select a tournament to view its bracket.", false)
	_bracket_label.name = "BracketLabel"
	_bracket_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bracket_label.custom_minimum_size = Vector2(0, 100)

	var watch_row := _add_row(self)
	_make_label(watch_row, "Watch", false)
	_watch_option = OptionButton.new()
	_watch_option.name = "TournamentWatchOption"
	_watch_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	watch_row.add_child(_watch_option)
	_watch_button = _make_button(watch_row, "Watch Match", _on_watch_pressed)
	_watch_button.disabled = true

	_add_separator()
	_admin_section = VBoxContainer.new()
	_admin_section.name = "TournamentAdminSection"
	_admin_section.visible = false
	_admin_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_admin_section)
	_build_admin_ui(_admin_section)


func _build_admin_ui(parent: VBoxContainer) -> void:
	_make_label(parent, "Admin - Create Tournament", true)

	var name_row := _add_row(parent)
	_name_line_edit = LineEdit.new()
	_name_line_edit.name = "TournamentNameLineEdit"
	_name_line_edit.placeholder_text = "Tournament name"
	_name_line_edit.text = "Tournament"
	_name_line_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(_name_line_edit)

	var format_row := _add_row(parent)
	_make_label(format_row, "Size", false)
	_size_option = OptionButton.new()
	_size_option.add_item("4 players")
	_size_option.add_item("8 players")
	_size_option.add_item("16 players")
	format_row.add_child(_size_option)
	_make_label(format_row, "Format", false)
	_best_of_option = OptionButton.new()
	_best_of_option.add_item("Bo1")
	_best_of_option.add_item("Bo3")
	format_row.add_child(_best_of_option)
	_make_button(format_row, "Create", _on_create_pressed)

	var policy_row := _add_row(parent)
	_make_label(policy_row, "Deck", false)
	_deck_policy_option = OptionButton.new()
	_deck_policy_option.add_item("Locked at registration")
	_deck_policy_option.add_item("Per round")
	policy_row.add_child(_deck_policy_option)
	_auto_advance_check = CheckButton.new()
	_auto_advance_check.text = "Auto-advance"
	_auto_advance_check.button_pressed = true
	policy_row.add_child(_auto_advance_check)
	_make_label(policy_row, "Concurrent", false)
	_max_concurrent_spin = SpinBox.new()
	_max_concurrent_spin.min_value = 1
	_max_concurrent_spin.max_value = 16
	_max_concurrent_spin.step = 1
	_max_concurrent_spin.value = 2
	policy_row.add_child(_max_concurrent_spin)

	_add_separator_to(parent)
	_make_label(parent, "Admin - Bots", true)
	var bots_row := _add_row(parent)
	_make_label(bots_row, "Add", false)
	_bot_count_spin = SpinBox.new()
	_bot_count_spin.min_value = 1
	_bot_count_spin.max_value = 16
	_bot_count_spin.step = 1
	_bot_count_spin.value = 1
	bots_row.add_child(_bot_count_spin)
	_make_label(bots_row, "God (optional)", false)
	_bot_god_line_edit = LineEdit.new()
	_bot_god_line_edit.name = "TournamentBotGodLineEdit"
	_bot_god_line_edit.placeholder_text = "Any legal god"
	_bot_god_line_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bots_row.add_child(_bot_god_line_edit)
	_add_bots_button = _make_button(bots_row, "Add Bots", _on_add_bots_pressed)
	_fill_bots_button = _make_button(bots_row, "Fill Bracket", _on_fill_bots_pressed)

	_add_separator_to(parent)
	_make_label(parent, "Admin - Bracket Control", true)
	var status_row_one := _add_row(parent)
	_open_registration_button = _make_button(status_row_one, "Open Registration", _on_open_registration_pressed)
	_seed_button = _make_button(status_row_one, "Seed", _on_seed_pressed)
	_start_button = _make_button(status_row_one, "Start", _on_start_pressed)
	_pause_button = _make_button(status_row_one, "Pause", _on_pause_pressed)
	var status_row_two := _add_row(parent)
	_resume_button = _make_button(status_row_two, "Resume", _on_resume_pressed)
	_advance_button = _make_button(status_row_two, "Advance Round", _on_advance_pressed)
	_cancel_button = _make_button(status_row_two, "Cancel", _on_cancel_pressed)

	var result_row := _add_row(parent)
	_make_label(result_row, "Override", false)
	_match_key_line_edit = LineEdit.new()
	_match_key_line_edit.name = "TournamentMatchKeyLineEdit"
	_match_key_line_edit.placeholder_text = "r1m1"
	_match_key_line_edit.custom_minimum_size = Vector2(70, 0)
	result_row.add_child(_match_key_line_edit)
	_winner_option = OptionButton.new()
	_winner_option.name = "TournamentWinnerOption"
	_winner_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result_row.add_child(_winner_option)
	_report_result_button = _make_button(result_row, "Set Winner", _on_report_result_pressed)


func _connect_client_signals(client: LobbyClient) -> void:
	if not client.tournament_list_received.is_connected(_on_tournament_list_received):
		client.tournament_list_received.connect(_on_tournament_list_received)
	if not client.tournament_snapshot_received.is_connected(_on_tournament_snapshot_received):
		client.tournament_snapshot_received.connect(_on_tournament_snapshot_received)
	if not client.tournament_result_received.is_connected(_on_tournament_result_received):
		client.tournament_result_received.connect(_on_tournament_result_received)
	if not client.account_deck_list_received.is_connected(_on_account_decks_changed):
		client.account_deck_list_received.connect(_on_account_decks_changed)
	if not client.login_succeeded.is_connected(_on_login_succeeded):
		client.login_succeeded.connect(_on_login_succeeded)
	if not client.reconnect_succeeded.is_connected(_on_reconnect_succeeded):
		client.reconnect_succeeded.connect(_on_reconnect_succeeded)


func _disconnect_client_signals(client: LobbyClient) -> void:
	if client.tournament_list_received.is_connected(_on_tournament_list_received):
		client.tournament_list_received.disconnect(_on_tournament_list_received)
	if client.tournament_snapshot_received.is_connected(_on_tournament_snapshot_received):
		client.tournament_snapshot_received.disconnect(_on_tournament_snapshot_received)
	if client.tournament_result_received.is_connected(_on_tournament_result_received):
		client.tournament_result_received.disconnect(_on_tournament_result_received)
	if client.account_deck_list_received.is_connected(_on_account_decks_changed):
		client.account_deck_list_received.disconnect(_on_account_decks_changed)
	if client.login_succeeded.is_connected(_on_login_succeeded):
		client.login_succeeded.disconnect(_on_login_succeeded)
	if client.reconnect_succeeded.is_connected(_on_reconnect_succeeded):
		client.reconnect_succeeded.disconnect(_on_reconnect_succeeded)


func _refresh_all() -> void:
	_refresh_deck_options()
	if _lobby_client == null or not _lobby_client.is_authenticated():
		_emit_notice("Connect and sign in to the lobby before using tournaments.")
		return
	_lobby_client.list_tournaments()
	if not _selected_tournament_id.is_empty():
		_lobby_client.request_tournament(_selected_tournament_id)
	refresh_admin_state()


func _on_refresh_pressed() -> void:
	_refresh_all()
	_emit_notice("Tournament list refreshed.")


func _on_tournament_selected(index: int) -> void:
	var tournament_id := str(_tournament_list.get_item_metadata(index)).strip_edges()
	if tournament_id.is_empty():
		return
	_selected_tournament_id = tournament_id
	_snapshot.clear()
	_lobby_client.request_tournament(tournament_id)
	_refresh_player_controls()
	_refresh_admin_controls()
	_rebuild_bracket_text()
	_clear_watch_options()


func _on_tournament_list_received(tournaments: Array) -> void:
	_tournaments.clear()
	for entry_variant in tournaments:
		if not entry_variant is Dictionary:
			continue
		_tournaments.append((entry_variant as Dictionary).duplicate(true))
	_rebuild_tournament_list()


func _on_tournament_snapshot_received(snapshot: Dictionary) -> void:
	var incoming_id := str(snapshot.get("tournament_id", snapshot.get("id", ""))).strip_edges()
	if incoming_id.is_empty():
		return
	if not _selected_tournament_id.is_empty() and incoming_id != _selected_tournament_id:
		return
	_selected_tournament_id = incoming_id
	_snapshot = snapshot.duplicate(true)
	_refresh_player_controls()
	_rebuild_bracket_text()
	_rebuild_watch_options()
	_rebuild_winner_options()
	_refresh_admin_controls()


func _on_tournament_result_received(success: bool, message: String, tournament_id: String, action: String) -> void:
	_emit_notice("%s: %s" % ["OK" if success else "Error", message])
	if not success:
		return
	if action == "create" and not tournament_id.strip_edges().is_empty():
		_pending_select_id = tournament_id.strip_edges()
	_refresh_all()


func _on_account_decks_changed(_decks: Array, _preferred_deck_id: String) -> void:
	_refresh_deck_options()


func _on_login_succeeded(_session_id: String, _reconnect_token: String, _player_name: String) -> void:
	refresh_admin_state()
	_refresh_all()


func _on_reconnect_succeeded(
	_session_id: String,
	_reconnect_token: String,
	_player_name: String,
	_room: Dictionary,
	_active_match_info: Dictionary
) -> void:
	refresh_admin_state()
	_refresh_all()


func _rebuild_tournament_list() -> void:
	if _tournament_list == null:
		return
	_tournament_list.clear()
	for entry in _tournaments:
		var tournament_id := str(entry.get("id", entry.get("tournament_id", ""))).strip_edges()
		var label := "%s  [%s]  %d/%d entrants, %d bots  Round %d" % [
			str(entry.get("name", tournament_id)),
			str(entry.get("status", "draft")),
			int(entry.get("entrant_count", 0)),
			int(entry.get("size", 0)),
			int(entry.get("bot_count", 0)),
			int(entry.get("round", 0)),
		]
		var your_status := str(entry.get("your_status", "")).strip_edges()
		if not your_status.is_empty():
			label += "  You: %s" % your_status
		var index := _tournament_list.add_item(label)
		_tournament_list.set_item_metadata(index, tournament_id)

	var select_index := -1
	if not _pending_select_id.is_empty():
		select_index = _find_tournament_row(_pending_select_id)
		_pending_select_id = ""
	if select_index < 0 and not _selected_tournament_id.is_empty():
		select_index = _find_tournament_row(_selected_tournament_id)
	if select_index < 0 and _tournament_list.item_count > 0:
		select_index = 0
	if select_index >= 0:
		_tournament_list.select(select_index)
		var selected_id := str(_tournament_list.get_item_metadata(select_index)).strip_edges()
		if selected_id != _selected_tournament_id:
			_selected_tournament_id = selected_id
			_snapshot.clear()
		if not _selected_tournament_id.is_empty() and _lobby_client != null and _lobby_client.is_authenticated():
			_lobby_client.request_tournament(_selected_tournament_id)
	_refresh_player_controls()
	_refresh_admin_controls()


func _find_tournament_row(tournament_id: String) -> int:
	for index in range(_tournament_list.item_count):
		if str(_tournament_list.get_item_metadata(index)).strip_edges() == tournament_id:
			return index
	return -1


func _refresh_deck_options() -> void:
	if _deck_option == null:
		return
	var previous_id := _selected_deck_id
	_deck_option.clear()
	var decks: Array = []
	if _decks_provider.is_valid():
		var provided = _decks_provider.call()
		if provided is Array:
			decks = provided as Array
	var selected_index := -1
	for entry_variant in decks:
		if not entry_variant is Dictionary:
			continue
		var entry := entry_variant as Dictionary
		var deck_id := str(entry.get("deck_id", "")).strip_edges()
		if deck_id.is_empty():
			continue
		var deck_name := str(entry.get("deck_name", deck_id))
		if not bool(entry.get("is_legal", false)):
			deck_name += " (invalid)"
		_deck_option.add_item(deck_name)
		var index := _deck_option.item_count - 1
		_deck_option.set_item_metadata(index, deck_id)
		if deck_id == previous_id:
			selected_index = index
	if selected_index < 0 and _deck_option.item_count > 0:
		selected_index = 0
	if selected_index >= 0:
		_deck_option.select(selected_index)
		_selected_deck_id = str(_deck_option.get_item_metadata(selected_index))
	else:
		_selected_deck_id = ""
	if _register_button != null:
		_register_button.disabled = _deck_option.item_count == 0


func _on_deck_selected(index: int) -> void:
	_selected_deck_id = str(_deck_option.get_item_metadata(index)).strip_edges()


func _refresh_player_controls() -> void:
	var has_tournament := not _selected_tournament_id.is_empty()
	if _register_button != null:
		var can_register := true
		if not _snapshot.is_empty():
			can_register = bool(_snapshot.get("can_register", false))
		_register_button.disabled = not has_tournament or not can_register or _selected_deck_id.is_empty()
	if _leave_button != null:
		var can_unregister := false
		if not _snapshot.is_empty():
			can_unregister = bool(_snapshot.get("can_unregister", false))
		_leave_button.disabled = not has_tournament or not can_unregister


func _rebuild_bracket_text() -> void:
	if _bracket_label == null:
		return
	if _snapshot.is_empty():
		_bracket_label.text = "Select a tournament to view its bracket."
		return
	var lines: Array[String] = []
	lines.append("%s  -  %s" % [
		str(_snapshot.get("name", _selected_tournament_id)),
		str(_snapshot.get("status", "draft")),
	])
	lines.append("Size %d  |  Bo%d  |  Deck policy: %s  |  Round %d" % [
		int(_snapshot.get("size", 0)),
		int(_snapshot.get("best_of", 1)),
		str(_snapshot.get("deck_policy", "locked")),
		int(_snapshot.get("round", 0)),
	])
	var champion_name := str(_snapshot.get("champion_name", "")).strip_edges()
	if not champion_name.is_empty():
		lines.append("Champion: %s" % champion_name)

	var entrants = _snapshot.get("entrants", [])
	if entrants is Array:
		lines.append("Entrants:")
		for entrant_variant in entrants as Array:
			if not entrant_variant is Dictionary:
				continue
			var entrant := entrant_variant as Dictionary
			var marker := "BOT" if str(entrant.get("kind", "")) == "bot" else "HUMAN"
			lines.append("  %s [%s] seed %d - %s" % [
				str(entrant.get("player_name", "?")),
				marker,
				int(entrant.get("seed", 0)),
				str(entrant.get("status", "registered")),
			])

	var matches = _snapshot.get("matches", [])
	if matches is Array:
		lines.append("Matches:")
		for match_variant in matches as Array:
			if not match_variant is Dictionary:
				continue
			var bracket_match := match_variant as Dictionary
			var score: Dictionary = bracket_match.get("score", {}) if bracket_match.get("score", {}) is Dictionary else {}
			var winner_id := str(bracket_match.get("winner_entrant_id", "")).strip_edges()
			var suffix := ""
			if not winner_id.is_empty():
				suffix = "  winner=%s" % _entrant_name(winner_id)
			elif bool(bracket_match.get("viewer_is_participant", false)):
				suffix = "  (your match)"
			lines.append("  %s R%d: %s vs %s  [%s %s-%s]%s" % [
				str(bracket_match.get("key", "?")),
				int(bracket_match.get("round", 0)),
				str(bracket_match.get("a_name", "?")),
				str(bracket_match.get("b_name", "?")),
				str(bracket_match.get("state", "pending")),
				str(score.get("a", 0)),
				str(score.get("b", 0)),
				suffix,
			])
	_bracket_label.text = "\n".join(lines)


func _entrant_name(entrant_id: String) -> String:
	var entrants = _snapshot.get("entrants", [])
	if entrants is Array:
		for entrant_variant in entrants as Array:
			if not entrant_variant is Dictionary:
				continue
			var entrant := entrant_variant as Dictionary
			if str(entrant.get("entrant_id", "")).strip_edges() == entrant_id:
				return str(entrant.get("player_name", entrant_id))
	return entrant_id


func _clear_watch_options() -> void:
	if _watch_option != null:
		_watch_option.clear()
	if _watch_button != null:
		_watch_button.disabled = true


func _rebuild_watch_options() -> void:
	if _watch_option == null:
		return
	_watch_option.clear()
	var bot_ids: Dictionary = {}
	var entrants = _snapshot.get("entrants", [])
	if entrants is Array:
		for entrant_variant in entrants as Array:
			if not entrant_variant is Dictionary:
				continue
			var entrant := entrant_variant as Dictionary
			if str(entrant.get("kind", "")) == "bot":
				bot_ids[str(entrant.get("entrant_id", ""))] = true
	var matches = _snapshot.get("matches", [])
	if matches is Array:
		for match_variant in matches as Array:
			if not match_variant is Dictionary:
				continue
			var bracket_match := match_variant as Dictionary
			var room_id := str(bracket_match.get("lobby_room_id", "")).strip_edges()
			var state := str(bracket_match.get("state", "")).strip_edges()
			if room_id.is_empty() or state in ["done", "void"]:
				continue
			var a_id := str(bracket_match.get("a_entrant_id", ""))
			var b_id := str(bracket_match.get("b_entrant_id", ""))
			var has_bot := bot_ids.has(a_id) or bot_ids.has(b_id)
			_watch_option.add_item("%s: %s vs %s" % [
				str(bracket_match.get("key", "?")),
				str(bracket_match.get("a_name", "?")),
				str(bracket_match.get("b_name", "?")),
			])
			var index := _watch_option.item_count - 1
			_watch_option.set_item_metadata(index, {"room_id": room_id, "has_bot": has_bot})
	if _watch_button != null:
		_watch_button.disabled = _watch_option.item_count == 0


func _on_watch_pressed() -> void:
	if _watch_option == null or _watch_option.item_count == 0:
		return
	var metadata: Dictionary = _watch_option.get_item_metadata(_watch_option.selected)
	var room_id := str(metadata.get("room_id", "")).strip_edges()
	if room_id.is_empty():
		return
	observe_requested.emit(room_id, bool(metadata.get("has_bot", false)))


func _rebuild_winner_options() -> void:
	if _winner_option == null:
		return
	_winner_option.clear()
	var entrants = _snapshot.get("entrants", [])
	if entrants is Array:
		for entrant_variant in entrants as Array:
			if not entrant_variant is Dictionary:
				continue
			var entrant := entrant_variant as Dictionary
			var entrant_id := str(entrant.get("entrant_id", "")).strip_edges()
			if entrant_id.is_empty():
				continue
			_winner_option.add_item("%s (%s)" % [
				str(entrant.get("player_name", entrant_id)),
				str(entrant.get("status", "registered")),
			])
			var index := _winner_option.item_count - 1
			_winner_option.set_item_metadata(index, entrant_id)
	if _report_result_button != null:
		_report_result_button.disabled = _winner_option.item_count == 0


func _refresh_admin_controls() -> void:
	if _admin_section == null or not _admin_section.visible:
		return
	var status := str(_snapshot.get("status", "draft")).strip_edges().to_lower()
	var entrant_count := int(_snapshot.get("entrant_count", 0))
	var bracket_size := int(_snapshot.get("size", 0))
	var pre_start := status in ["draft", "registration", "seeded"]
	var closed := status in ["finished", "cancelled"]

	if _open_registration_button != null:
		_open_registration_button.disabled = not pre_start
	if _seed_button != null:
		_seed_button.disabled = entrant_count < 2 or closed or status in ["live", "paused"]
	if _start_button != null:
		_start_button.disabled = entrant_count < 2 or closed or status in ["live", "paused"]
	if _pause_button != null:
		_pause_button.disabled = status != "live"
	if _resume_button != null:
		_resume_button.disabled = status != "paused"
	if _advance_button != null:
		_advance_button.disabled = status != "live"
	if _cancel_button != null:
		_cancel_button.disabled = closed
	if _add_bots_button != null:
		_add_bots_button.disabled = not pre_start or entrant_count >= bracket_size
	if _fill_bots_button != null:
		_fill_bots_button.disabled = not pre_start or entrant_count >= bracket_size
	if _report_result_button != null:
		_report_result_button.disabled = _winner_option == null or _winner_option.item_count == 0


func _require_client() -> bool:
	if _lobby_client == null or not _lobby_client.is_authenticated():
		_emit_notice("Connect and sign in to the lobby first.")
		return false
	return true


func _require_tournament() -> bool:
	if _selected_tournament_id.is_empty():
		_emit_notice("Select a tournament first.")
		return false
	return true


func _on_create_pressed() -> void:
	if not _require_client():
		return
	var name := _name_line_edit.text.strip_edges()
	if name.is_empty():
		name = "Tournament"
	var size := 4
	match _size_option.selected:
		1:
			size = 8
		2:
			size = 16
	var best_of := 3 if _best_of_option.selected == 1 else 1
	var deck_policy := "per_round" if _deck_policy_option.selected == 1 else "locked"
	_lobby_client.admin_create_tournament(
		name,
		size,
		best_of,
		deck_policy,
		_auto_advance_check.button_pressed,
		int(_max_concurrent_spin.value)
	)


func _on_register_pressed() -> void:
	if not _require_client() or not _require_tournament():
		return
	if _selected_deck_id.is_empty():
		_emit_notice("Save a legal deck before registering.")
		return
	_lobby_client.register_tournament(_selected_tournament_id, _selected_deck_id)


func _on_leave_pressed() -> void:
	if not _require_client() or not _require_tournament():
		return
	_lobby_client.unregister_tournament(_selected_tournament_id)


func _on_add_bots_pressed() -> void:
	if not _require_client() or not _require_tournament():
		return
	_lobby_client.admin_add_tournament_bot(
		_selected_tournament_id,
		int(_bot_count_spin.value),
		_bot_god_line_edit.text.strip_edges()
	)


func _on_fill_bots_pressed() -> void:
	if not _require_client() or not _require_tournament():
		return
	var remaining := int(_snapshot.get("size", 0)) - int(_snapshot.get("entrant_count", 0))
	if remaining <= 0:
		_emit_notice("The bracket is already full.")
		return
	_lobby_client.admin_add_tournament_bot(
		_selected_tournament_id,
		remaining,
		_bot_god_line_edit.text.strip_edges()
	)


func _on_open_registration_pressed() -> void:
	_admin_status_action("open_registration")


func _on_seed_pressed() -> void:
	_admin_status_action("seed")


func _on_start_pressed() -> void:
	_admin_status_action("start")


func _on_pause_pressed() -> void:
	_admin_status_action("pause")


func _on_resume_pressed() -> void:
	_admin_status_action("resume")


func _on_cancel_pressed() -> void:
	_admin_status_action("cancel")


func _admin_status_action(action: String) -> void:
	if not _require_client() or not _require_tournament():
		return
	_lobby_client.admin_set_tournament_status(_selected_tournament_id, action)


func _on_advance_pressed() -> void:
	if not _require_client() or not _require_tournament():
		return
	_lobby_client.admin_advance_tournament_round(_selected_tournament_id)


func _on_report_result_pressed() -> void:
	if not _require_client() or not _require_tournament():
		return
	var match_key := _match_key_line_edit.text.strip_edges()
	if match_key.is_empty():
		match_key = _first_unresolved_match_key()
	if match_key.is_empty():
		_emit_notice("No unresolved bracket match is available.")
		return
	if _winner_option == null or _winner_option.selected < 0:
		_emit_notice("Choose the winning entrant.")
		return
	var winner_id := str(_winner_option.get_item_metadata(_winner_option.selected)).strip_edges()
	if winner_id.is_empty():
		_emit_notice("Choose the winning entrant.")
		return
	_lobby_client.admin_report_tournament_result(_selected_tournament_id, match_key, winner_id)


func _first_unresolved_match_key() -> String:
	var matches = _snapshot.get("matches", [])
	if matches is Array:
		for match_variant in matches as Array:
			if not match_variant is Dictionary:
				continue
			var bracket_match := match_variant as Dictionary
			var state := str(bracket_match.get("state", "")).strip_edges()
			if state in ["void", "done", "pending"]:
				continue
			return str(bracket_match.get("key", "")).strip_edges()
	return ""


func _emit_notice(message: String) -> void:
	var text := message.strip_edges()
	if text.is_empty():
		return
	if _notice_label != null:
		_notice_label.text = text
	notice.emit(text)


func _add_row(parent: Node) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(row)
	return row


func _make_label(parent: Node, text: String, bold: bool) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if bold:
		label.add_theme_font_size_override("font_size", 16)
	parent.add_child(label)
	return label


func _make_button(parent: Node, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	if callback.is_valid():
		button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _add_separator() -> void:
	_add_separator_to(self)


func _add_separator_to(parent: Node) -> void:
	var separator := HSeparator.new()
	parent.add_child(separator)
