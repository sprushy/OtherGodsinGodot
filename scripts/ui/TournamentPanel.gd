extends BoxContainer

## In-client tournament browser and admin controls.
##
## This panel only drives LobbyClient's public tournament API. Every mutation
## remains authorized server-side; can_run_tournaments is only used to show or
## hide the admin section.

signal observe_requested(room_id: String, has_bot: bool)
signal notice_changed(message: String)
signal volunteer_work_requested

const LobbyProtocolScript = preload("res://scripts/network/LobbyProtocol.gd")
const TournamentScript = preload("res://scripts/server/Tournament.gd")
const TournamentBracketPreviewScript = preload("res://scripts/ui/TournamentBracketPreview.gd")
const TournamentBracketViewScript = preload("res://scripts/ui/TournamentBracketView.gd")
const RankBadgeScript = preload("res://scripts/ui/RankBadge.gd")


## ItemList with optional drag-source / drop-target support for tournament entrants.
class EntrantDragList extends ItemList:
	var owner_panel: Node = null
	var allow_drag := false
	var allow_drop := false


	func configure(panel_node: Node, drag_source: bool, drop_target: bool) -> void:
		owner_panel = panel_node
		allow_drag = drag_source
		allow_drop = drop_target


	func _get_drag_data(at_position: Vector2) -> Variant:
		if not allow_drag or owner_panel == null:
			return null
		var index := get_item_at_position(at_position)
		if index < 0:
			var selected := get_selected_items()
			if selected.is_empty():
				return null
			index = selected[0]
		if index < 0 or index >= item_count or is_item_disabled(index):
			return null
		var entrant_key := str(get_item_metadata(index)).strip_edges()
		if entrant_key.is_empty():
			return null
		set_drag_preview(_create_preview(get_item_text(index)))
		return {
			"kind": "ladder_entrant",
			"owner_panel": owner_panel,
			"source_list": self,
			"key": entrant_key,
		}


	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		if not allow_drop or owner_panel == null or not _is_entrant_drag(data):
			return false
		return bool(owner_panel.call("_can_add_ladder_key", str(data["key"])))


	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		if not _can_drop_data(_at_position, data):
			return
		owner_panel.call("_add_ladder_key", str(data["key"]))


	func _is_entrant_drag(data: Variant) -> bool:
		if not data is Dictionary:
			return false
		var payload := data as Dictionary
		return payload.get("kind") == "ladder_entrant" \
			and payload.get("owner_panel") == owner_panel \
			and not str(payload.get("key", "")).strip_edges().is_empty()


	func _create_preview(text: String) -> Control:
		var preview := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.bg_color = Color("1b2333")
		style.border_color = Color("75644c")
		style.set_border_width_all(1)
		style.set_corner_radius_all(5)
		style.set_content_margin_all(8)
		preview.add_theme_stylebox_override("panel", style)
		var label := Label.new()
		label.text = text
		label.custom_minimum_size.x = clampf(size.x, 120.0, 320.0)
		preview.add_child(label)
		return preview


var _lobby_client: LobbyClient = null
var _configured_client: LobbyClient = null
var _decks_provider: Callable = Callable()
var _pending_host_tournament_id: String = ""

var _tournaments: Array[Dictionary] = []
var _snapshot: Dictionary = {}
var _selected_tournament_id: String = ""
var _pending_select_id: String = ""
var _selected_deck_id: String = ""

var _notice_message := ""
var _tournament_sidebar: VBoxContainer
var _tournament_list: ItemList = null
var _deck_option: OptionButton = null
var _player_bracket: TournamentBracketViewScript
var _player_bracket_scroll: ScrollContainer
var _overview_title: Label
var _overview_detail: Label
var _champion_callout: HBoxContainer
var _champion_name: Label
var _champion_badge: Control
var _champion_emblem: TextureRect
var _your_match_button: Button
var _final_button: Button
var _watch_option: OptionButton = null
var _watch_button: Button = null
var _register_button: Button = null
var _leave_button: Button = null

var _pages: TabContainer
var _entrants_page: VBoxContainer
var _entrants_columns: BoxContainer
var _roster_column: VBoxContainer
var _entrant_actions: VBoxContainer
var _ladder_column: VBoxContainer
var _roster: Label
var _roster_list: EntrantDragList
var _remove_entrant_button: Button
var _username_input: LineEdit
var _add_user_button: Button
var _ladder_search: LineEdit
var _ladder_list: EntrantDragList
var _ladder_status: Label
var _previous_ladder_button: Button
var _next_ladder_button: Button
var _add_ladder_entrant_button: Button
var _ladder_filter := LobbyProtocolScript.LADDER_FILTER_BOTS
var _ladder_page := 0
var _ladder_last_page := 0
var _ladder_best_of := 0
var _ladder_query := ""
var _ladder_request_id := 0
var _ladder_loading := false
var _can_add_entrants := false
var _can_remove_entrants := false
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
var _seeding_page: VBoxContainer
var _seeding_list: ItemList
var _seed_position: SpinBox
var _move_seed_button: Button
var _shuffle_seeds_button: Button
var _save_seeds_button: Button
var _seeding_preview: TournamentBracketPreviewScript
var _seeding_scroll: ScrollContainer
var _seed_drag_hint: Label
var _seed_order: Array[String] = []
var _seed_order_dirty := false
var _start_button: Button = null
var _pause_button: Button = null
var _resume_button: Button = null
var _retry_void_matches_button: Button = null
var _advance_button: Button = null
var _cancel_button: Button = null
var _expand_row: HBoxContainer
var _capacity_label: Label
var _expand_size_option: OptionButton
var _expand_button: Button
var _expand_status: Label
var _match_key_line_edit: LineEdit = null
var _winner_option: OptionButton = null
var _report_result_button: Button = null


func _ready() -> void:
	name = "TournamentSection"
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 18)
	_build_ui()
	_rebuild_roster()
	_rebuild_brackets()
	_clear_watch_options()
	_refresh_player_controls()
	_refresh_admin_controls()


func configure(client: LobbyClient, decks_provider: Callable) -> void:
	if client == null:
		return
	if is_instance_valid(_configured_client) and _configured_client != client:
		_disconnect_client_signals(_configured_client)
	if not is_instance_valid(_configured_client) or _configured_client != client:
		_ladder_best_of = 0
		_pending_host_tournament_id = ""
	_lobby_client = client
	_configured_client = client
	_decks_provider = decks_provider
	_connect_client_signals(client)
	refresh_admin_state()
	_refresh_deck_options()


func refresh() -> void:
	set_notice("Refreshing tournaments...")
	_refresh_all()


func set_notice(message: String) -> void:
	_notice_message = message
	notice_changed.emit(message)


func refresh_admin_state() -> void:
	var admin := is_instance_valid(_lobby_client) and _lobby_client.is_authenticated() and _lobby_client.can_run_tournaments
	if not admin and _pages.current_tab > 1:
		_pages.current_tab = 0
	_entrant_actions.visible = admin
	_ladder_column.visible = admin
	_remove_entrant_button.visible = admin
	_roster_column.size_flags_horizontal = Control.SIZE_FILL if admin else Control.SIZE_EXPAND_FILL
	_roster_column.size_flags_vertical = Control.SIZE_FILL if admin else Control.SIZE_EXPAND_FILL
	for index in range(2, _pages.get_tab_count()):
		_pages.set_tab_hidden(index, not admin)
	_refresh_admin_controls()


func _build_ui() -> void:
	_tournament_sidebar = VBoxContainer.new()
	_tournament_sidebar.add_theme_constant_override("separation", 10)
	add_child(_tournament_sidebar)
	_make_label(_tournament_sidebar, "Choose a tournament", true)
	_tournament_list = ItemList.new()
	_tournament_list.name = "TournamentList"
	_tournament_list.custom_minimum_size.y = 86
	_tournament_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tournament_list.item_selected.connect(_on_tournament_selected)
	_tournament_sidebar.add_child(_tournament_list)

	_pages = TabContainer.new()
	_pages.name = "TournamentTabs"
	_pages.use_hidden_tabs_for_min_size = false
	_pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_pages)
	var player_page := _add_page("Play & Watch")
	_build_tournament_overview(player_page)
	_make_label(player_page, "Register with a saved deck", true)
	var deck_row := _add_row(player_page)
	_deck_option = OptionButton.new()
	_deck_option.name = "TournamentDeckOption"
	_deck_option.fit_to_longest_item = false
	_deck_option.clip_text = true
	_deck_option.custom_minimum_size.x = 100
	_deck_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_option.item_selected.connect(_on_deck_selected)
	deck_row.add_child(_deck_option)
	_register_button = _make_button(deck_row, "Register", _on_register_pressed)
	_leave_button = _make_button(deck_row, "Leave", _on_leave_pressed)

	_make_label(player_page, "Watch a live match", true)
	var watch_row := _add_row(player_page)
	_watch_option = OptionButton.new()
	_watch_option.name = "TournamentWatchOption"
	_watch_option.fit_to_longest_item = false
	_watch_option.clip_text = true
	_watch_option.custom_minimum_size.x = 100
	_watch_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	watch_row.add_child(_watch_option)
	_watch_button = _make_button(watch_row, "Watch Match", _on_watch_pressed)
	_watch_button.disabled = true

	var bracket_header := _add_row(player_page)
	var bracket_title := _make_label(bracket_header, "Tournament bracket", true)
	bracket_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_your_match_button = _make_button(bracket_header, "Your Match", _on_jump_to_your_match)
	_final_button = _make_button(bracket_header, "Grand Final", _on_jump_to_final)
	_player_bracket_scroll = ScrollContainer.new()
	_player_bracket_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	player_page.add_child(_player_bracket_scroll)
	_player_bracket = TournamentBracketViewScript.new()
	_player_bracket.name = "TournamentPlayerBracket"
	_player_bracket.mouse_filter = Control.MOUSE_FILTER_STOP
	_player_bracket.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_player_bracket.watch_requested.connect(_on_bracket_watch_requested)
	_player_bracket.match_winner_requested.connect(_on_bracket_set_winner)
	_player_bracket_scroll.add_child(_player_bracket)

	_entrants_page = _add_page("Entrants")
	_build_entrants_page()
	_build_run_page(_add_page("Run Bracket"))
	_seeding_page = _add_page("Seeding")
	_build_seeding_page()
	_build_create_page(_add_page("Create"))
	for index in range(2, _pages.get_tab_count()):
		_pages.set_tab_hidden(index, true)
	_pages.tab_changed.connect(_on_page_changed)


func _build_tournament_overview(parent: VBoxContainer) -> void:
	var panel := PanelContainer.new()
	panel.name = "TournamentOverview"
	var style := StyleBoxFlat.new()
	style.bg_color = Color("1b2333")
	style.border_color = Color("75644c")
	style.set_border_width_all(1)
	style.border_width_left = 3
	style.set_corner_radius_all(8)
	style.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	var row := _add_row(panel)
	var title_block := VBoxContainer.new()
	title_block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title_block)
	_overview_title = _make_label(title_block, "Tournaments", false)
	_overview_title.add_theme_font_size_override("font_size", 32)
	_overview_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_overview_detail = _make_label(title_block, "", false)
	_overview_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_overview_detail.add_theme_font_size_override("font_size", 16)
	_overview_detail.add_theme_color_override("font_color", Color("b3c1d4"))
	_champion_callout = _add_row(row)
	_champion_callout.add_theme_constant_override("separation", 10)
	_champion_callout.hide()
	_champion_badge = RankBadgeScript.new()
	_champion_badge.custom_minimum_size = Vector2(51, 51)
	_champion_callout.add_child(_champion_badge)
	_champion_emblem = TextureRect.new()
	_champion_emblem.texture = preload("res://images/Champion's Call Horn Badge.png")
	_champion_emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_champion_emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_champion_emblem.custom_minimum_size = Vector2(51, 51)
	_champion_callout.add_child(_champion_emblem)
	var champion_text := VBoxContainer.new()
	champion_text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_champion_callout.add_child(champion_text)
	var caption := _make_label(champion_text, "TOURNAMENT CHAMPION", true)
	caption.add_theme_font_size_override("font_size", 12)
	_champion_name = _make_label(champion_text, "", false)
	_champion_name.custom_minimum_size.x = 180
	_champion_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_champion_name.add_theme_font_size_override("font_size", 22)


func fit_to_width(width: float) -> void:
	vertical = width < 1120.0
	var sidebar_width := 0.0 if vertical else clampf(width * 0.24, 300.0, 440.0)
	_tournament_sidebar.custom_minimum_size.x = sidebar_width
	var tab_width := width if vertical else width - sidebar_width - get_theme_constant("separation")
	_entrants_columns.vertical = tab_width < 900.0
	_roster_column.custom_minimum_size.x = 0.0 if _entrants_columns.vertical else clampf(tab_width * 0.36, 320.0, 460.0)


func _add_page(title: String) -> VBoxContainer:
	var page := MarginContainer.new()
	page.name = title
	for side in ["left", "top", "right", "bottom"]:
		page.add_theme_constant_override("margin_" + side, 12)
	_pages.add_child(page)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	page.add_child(content)
	return content


func _build_create_page(parent: VBoxContainer) -> void:
	_make_label(parent, "Tournament setup", true)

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
	for size_option: int in LobbyProtocolScript.TOURNAMENT_SIZES:
		_size_option.add_item("%d players" % size_option, size_option)
	format_row.add_child(_size_option)
	_make_label(format_row, "Format", false)
	_best_of_option = OptionButton.new()
	_best_of_option.add_item("Bo1")
	_best_of_option.add_item("Bo3")
	format_row.add_child(_best_of_option)

	var policy_row := _add_row(parent)
	_make_label(policy_row, "Deck", false)
	_deck_policy_option = OptionButton.new()
	_deck_policy_option.add_item("Locked at registration")
	_deck_policy_option.add_item("Per round")
	policy_row.add_child(_deck_policy_option)
	var timing_row := _add_row(parent)
	_auto_advance_check = CheckButton.new()
	_auto_advance_check.text = "Auto-advance"
	_auto_advance_check.button_pressed = true
	timing_row.add_child(_auto_advance_check)
	_make_label(timing_row, "Concurrent matches", false)
	_max_concurrent_spin = SpinBox.new()
	_max_concurrent_spin.min_value = 1
	_max_concurrent_spin.max_value = 16
	_max_concurrent_spin.step = 1
	_max_concurrent_spin.value = 2
	timing_row.add_child(_max_concurrent_spin)
	_make_button(parent, "Create Tournament", _on_create_pressed)


func _build_entrants_page() -> void:
	_entrants_columns = BoxContainer.new()
	_entrants_columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_entrants_columns.add_theme_constant_override("separation", 20)
	_entrants_page.add_child(_entrants_columns)
	_roster_column = VBoxContainer.new()
	_roster_column.add_theme_constant_override("separation", 10)
	_entrants_columns.add_child(_roster_column)
	_entrant_actions = VBoxContainer.new()
	_entrant_actions.add_theme_constant_override("separation", 10)
	_entrant_actions.hide()
	_roster_column.add_child(_entrant_actions)
	var parent := _entrant_actions
	_make_label(parent, "Add a user", true)
	var user_row := _add_row(parent)
	_username_input = LineEdit.new()
	_username_input.placeholder_text = "Public username"
	_username_input.max_length = 24
	_username_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_username_input.text_changed.connect(_on_username_changed)
	_username_input.text_submitted.connect(_on_username_submitted)
	user_row.add_child(_username_input)
	_add_user_button = _make_button(user_row, "Add User", _on_add_user_pressed)

	_build_generate_bots_controls(parent)
	_add_separator_to(_roster_column)
	var roster_header := _add_row(_roster_column)
	var roster_title := _make_label(roster_header, "Roster", true)
	roster_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roster_title.tooltip_text = "Drop ladder entrants here to add them."
	_remove_entrant_button = _make_button(roster_header, "Remove", _on_remove_entrant_pressed)
	_remove_entrant_button.tooltip_text = "Remove the selected entrant before the bracket starts."
	_remove_entrant_button.hide()
	_roster = _make_label(_roster_column, "", false)
	_roster_list = EntrantDragList.new()
	_roster_list.configure(self, false, true)
	_roster_list.custom_minimum_size.y = 72
	_roster_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_roster_list.mouse_default_cursor_shape = Control.CURSOR_ARROW
	_roster_list.tooltip_text = "Drop ladder entrants here to add them to the tournament."
	_roster_list.item_selected.connect(_on_roster_item_selected)
	_roster_column.add_child(_roster_list)
	# Let the whole roster column accept drops, not just the list's rows.
	_roster_column.set_drag_forwarding(
		Callable(),
		Callable(_roster_list, "can_drop_data"),
		Callable(_roster_list, "drop_data"),
	)

	_ladder_column = VBoxContainer.new()
	_ladder_column.add_theme_constant_override("separation", 10)
	_ladder_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ladder_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ladder_column.hide()
	_entrants_columns.add_child(_ladder_column)
	var ladder_header := _add_row(_ladder_column)
	var ladder_title := _make_label(ladder_header, "Add from the ladder", true)
	ladder_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ladder_title.tooltip_text = "Drag a ladder entry onto the Roster list to add it."
	var ladder_filter := OptionButton.new()
	ladder_filter.add_item("Bots")
	ladder_filter.add_item("Players")
	ladder_filter.item_selected.connect(_on_ladder_filter_selected)
	ladder_header.add_child(ladder_filter)
	var search_row := _add_row(_ladder_column)
	_ladder_search = LineEdit.new()
	_ladder_search.placeholder_text = "Search by bot name or owner"
	_ladder_search.max_length = 64
	_ladder_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ladder_search.text_submitted.connect(_on_ladder_search_submitted)
	search_row.add_child(_ladder_search)
	_make_button(search_row, "Search", _on_ladder_search_pressed)

	_ladder_list = EntrantDragList.new()
	_ladder_list.configure(self, true, false)
	_ladder_list.custom_minimum_size.y = 86
	_ladder_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ladder_list.mouse_default_cursor_shape = Control.CURSOR_ARROW
	_ladder_list.tooltip_text = "Drag an entry onto the Roster list to add it."
	_ladder_list.item_selected.connect(_on_ladder_item_selected)
	_ladder_column.add_child(_ladder_list)
	_ladder_status = _make_label(_ladder_column, "", false)
	var ladder_actions := _add_row(_ladder_column)
	_previous_ladder_button = _make_button(ladder_actions, "Previous", _on_previous_ladder_pressed)
	_next_ladder_button = _make_button(ladder_actions, "Next", _on_next_ladder_pressed)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ladder_actions.add_child(spacer)
	_add_ladder_entrant_button = _make_button(ladder_actions, "Add Selected Bot", _on_add_ladder_entrant_pressed)


func _build_generate_bots_controls(parent: VBoxContainer) -> void:
	_add_separator_to(parent)
	_make_label(parent, "Generate new bots", true)
	var bots_row := _add_row(parent)
	_make_label(bots_row, "Count", false)
	_bot_count_spin = SpinBox.new()
	_bot_count_spin.min_value = 1
	_bot_count_spin.max_value = LobbyProtocolScript.MAX_TOURNAMENT_SIZE
	_bot_count_spin.step = 1
	_bot_count_spin.value = 1
	bots_row.add_child(_bot_count_spin)
	_make_label(bots_row, "God (optional)", false)
	_bot_god_line_edit = LineEdit.new()
	_bot_god_line_edit.name = "TournamentBotGodLineEdit"
	_bot_god_line_edit.placeholder_text = "Any legal god"
	_bot_god_line_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bots_row.add_child(_bot_god_line_edit)
	var generate_actions := _add_row(parent)
	_add_bots_button = _make_button(generate_actions, "Generate", _on_add_bots_pressed)
	_fill_bots_button = _make_button(generate_actions, "Fill Open Seats", _on_fill_bots_pressed)


func _build_run_page(parent: VBoxContainer) -> void:
	_make_label(parent, "Start and advance", true)
	var status_row_one := _add_row(parent)
	_open_registration_button = _make_button(status_row_one, "Open Registration", _on_open_registration_pressed)
	_seed_button = _make_button(status_row_one, "Set Seeding", _on_seed_pressed)
	_start_button = _make_button(status_row_one, "Start", _on_start_pressed)
	_pause_button = _make_button(status_row_one, "Pause", _on_pause_pressed)
	var status_row_two := _add_row(parent)
	_resume_button = _make_button(status_row_two, "Resume", _on_resume_pressed)
	_advance_button = _make_button(status_row_two, "Advance Round", _on_advance_pressed)
	_cancel_button = _make_button(status_row_two, "Cancel Tournament", _on_cancel_pressed)
	_retry_void_matches_button = _make_button(parent, "Retry Void Matches", _on_retry_void_matches_pressed)
	_retry_void_matches_button.tooltip_text = "Requeue eligible void matches and resume the current round."
	_retry_void_matches_button.hide()

	_expand_row = _add_row(parent)
	_capacity_label = _make_label(_expand_row, "", false)
	_expand_size_option = OptionButton.new()
	_expand_row.add_child(_expand_size_option)
	_expand_button = _make_button(_expand_row, "Expand Tournament", _on_expand_pressed)
	_expand_status = _make_label(parent, "This lobby server needs an update to expand tournaments.", false)
	_expand_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_expand_status.add_theme_color_override("font_color", Color("eacb91"))

	_add_separator_to(parent)
	_make_label(parent, "Override a match result", true)
	var result_row := _add_row(parent)
	_match_key_line_edit = LineEdit.new()
	_match_key_line_edit.name = "TournamentMatchKeyLineEdit"
	_match_key_line_edit.placeholder_text = "Match ID (e.g. r1m1)"
	_match_key_line_edit.custom_minimum_size.x = 150
	result_row.add_child(_match_key_line_edit)
	_winner_option = OptionButton.new()
	_winner_option.name = "TournamentWinnerOption"
	_winner_option.fit_to_longest_item = false
	_winner_option.clip_text = true
	_winner_option.custom_minimum_size.x = 100
	_winner_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result_row.add_child(_winner_option)
	_report_result_button = _make_button(result_row, "Set Winner", _on_report_result_pressed)


func _build_seeding_page() -> void:
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 20)
	_seeding_page.add_child(columns)
	var order := VBoxContainer.new()
	order.custom_minimum_size.x = 300
	order.add_theme_constant_override("separation", 10)
	columns.add_child(order)
	_make_label(order, "Seed order", true)
	_seeding_list = ItemList.new()
	_seeding_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_seeding_list.custom_minimum_size.y = 100
	_seeding_list.item_selected.connect(_on_seed_entrant_selected)
	order.add_child(_seeding_list)

	var move_row := _add_row(order)
	_make_label(move_row, "Seed #", false)
	_seed_position = SpinBox.new()
	_seed_position.min_value = 1
	_seed_position.step = 1
	move_row.add_child(_seed_position)
	_move_seed_button = _make_button(move_row, "Move Selected", _on_move_seed_pressed)

	var actions := _add_row(order)
	_shuffle_seeds_button = _make_button(actions, "Shuffle", _on_shuffle_seeds_pressed)
	_save_seeds_button = _make_button(actions, "Save Seeding", _on_save_seeds_pressed)

	var preview := VBoxContainer.new()
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.add_theme_constant_override("separation", 10)
	columns.add_child(preview)
	_make_label(preview, "Bracket preview", true)
	_seed_drag_hint = _make_label(preview, "Drag one Round 1 entrant onto another to swap their seeds.", false)
	_seed_drag_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_seeding_scroll = ScrollContainer.new()
	_seeding_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.add_child(_seeding_scroll)
	_seeding_preview = TournamentBracketPreviewScript.new()
	_seeding_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seeding_scroll.add_child(_seeding_preview)
	_seeding_preview.entrant_selected.connect(_on_bracket_entrant_selected)
	_seeding_preview.match_winner_requested.connect(_on_bracket_set_winner)
	_seeding_preview.seed_swap_requested.connect(_on_bracket_seed_swap_requested, CONNECT_DEFERRED)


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
	if not client.bot_ladder_received.is_connected(_on_ladder_received):
		client.bot_ladder_received.connect(_on_ladder_received)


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
	if client.bot_ladder_received.is_connected(_on_ladder_received):
		client.bot_ladder_received.disconnect(_on_ladder_received)


func _refresh_all() -> void:
	_refresh_deck_options()
	if not is_instance_valid(_lobby_client) or not _lobby_client.is_authenticated():
		_emit_notice("Connect and sign in to the lobby before using tournaments.")
		return
	_lobby_client.list_tournaments()
	if not _selected_tournament_id.is_empty():
		_lobby_client.request_tournament(_selected_tournament_id)
	refresh_admin_state()


func _on_tournament_selected(index: int) -> void:
	if not _require_client():
		return
	var tournament_id := str(_tournament_list.get_item_metadata(index)).strip_edges()
	if tournament_id.is_empty():
		return
	_selected_tournament_id = tournament_id
	_pending_host_tournament_id = ""
	_snapshot.clear()
	_lobby_client.request_tournament(tournament_id)
	_refresh_player_controls()
	_refresh_admin_controls()
	_rebuild_brackets()
	_rebuild_roster()
	_clear_watch_options()


func _on_tournament_list_received(tournaments: Array) -> void:
	if _notice_message == "Refreshing tournaments...":
		set_notice("")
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
	# Keep the tournament browser list in sync with a live snapshot so a finished
	# tournament stops showing as live without waiting for a manual refresh.
	for entry in _tournaments:
		var entry_id := str(entry.get("id", entry.get("tournament_id", ""))).strip_edges()
		if entry_id != incoming_id:
			continue
		entry["status"] = str(snapshot.get("status", entry.get("status", "")))
		entry["round"] = int(snapshot.get("round", entry.get("round", 0)))
		entry["entrant_count"] = int(snapshot.get("entrant_count", entry.get("entrant_count", 0)))
		entry["bot_count"] = int(snapshot.get("bot_count", entry.get("bot_count", 0)))
		entry["size"] = int(snapshot.get("size", entry.get("size", 0)))
		break
	var list_row := _find_tournament_row(incoming_id)
	if list_row >= 0:
		for entry in _tournaments:
			var entry_id := str(entry.get("id", entry.get("tournament_id", ""))).strip_edges()
			if entry_id != incoming_id:
				continue
			var label := "%s  [%s]  %d/%d entrants, %d bots  Round %d" % [
				str(entry.get("name", incoming_id)),
				str(entry.get("status", "draft")),
				int(entry.get("entrant_count", 0)),
				int(entry.get("size", 0)),
				int(entry.get("bot_count", 0)),
				int(entry.get("round", 0)),
			]
			var your_status := str(entry.get("your_status", "")).strip_edges()
			if not your_status.is_empty():
				label += "  You: %s" % your_status
			_tournament_list.set_item_text(list_row, label)
			_tournament_list.set_item_tooltip(list_row, label)
			break
	var viewer_deck_id := ""
	var viewer_id := str(_snapshot.get("viewer_entrant_id", "")).strip_edges()
	for entrant_variant in _snapshot.get("entrants", []):
		if not (entrant_variant is Dictionary):
			continue
		var entrant := entrant_variant as Dictionary
		if str(entrant.get("entrant_id", "")).strip_edges() == viewer_id:
			viewer_deck_id = str(entrant.get("deck_id", "")).strip_edges()
			break
	if not viewer_deck_id.is_empty():
		_selected_deck_id = viewer_deck_id
	_refresh_deck_options()
	_refresh_player_controls()
	_rebuild_brackets()
	_rebuild_watch_options()
	_rebuild_winner_options()
	_rebuild_roster()
	_refresh_admin_controls()
	_maybe_request_ladder()
	if incoming_id == _pending_host_tournament_id:
		_pending_host_tournament_id = ""
		if _has_queued_bot_pairing():
			volunteer_work_requested.emit()


func _has_queued_bot_pairing() -> bool:
	if _snapshot.get("status") != TournamentScript.STATUS_LIVE:
		return false
	var bot_ids: Dictionary = {}
	for entrant: Dictionary in _snapshot.get("entrants", []):
		if entrant.get("kind") == "bot":
			bot_ids[entrant.get("entrant_id", "")] = true
	for pairing: Dictionary in _snapshot.get("matches", []):
		if pairing.get("state") == TournamentScript.MATCH_ROOM_OPEN and pairing.get("round") == _snapshot.get("round") \
				and bot_ids.has(pairing.get("a_entrant_id")) and bot_ids.has(pairing.get("b_entrant_id")):
			return true
	return false


func _on_tournament_result_received(success: bool, message: String, tournament_id: String, action: String) -> void:
	_emit_notice("%s: %s" % ["OK" if success else "Error", message])
	if not success:
		return
	if action == "create" and not tournament_id.strip_edges().is_empty():
		_pending_select_id = tournament_id.strip_edges()
	if action == "add_user" and tournament_id == _selected_tournament_id:
		_username_input.clear()
	if action == "seed" and tournament_id == _selected_tournament_id:
		_seed_order_dirty = false
	if tournament_id == _selected_tournament_id and action in [
		"start", "resume", "retry_void_matches", "retry_void_bot_matches", "advance_round",
	]:
		_pending_host_tournament_id = tournament_id
	_refresh_all()


func _on_account_decks_changed(_decks: Array, _preferred_deck_id: String) -> void:
	_refresh_deck_options()


func _on_login_succeeded(_session_id: String, _reconnect_token: String, _player_name: String) -> void:
	_ladder_best_of = 0
	refresh()


func _on_reconnect_succeeded(
	_session_id: String,
	_reconnect_token: String,
	_player_name: String,
	_room: Dictionary,
	_active_match_info: Dictionary
) -> void:
	_ladder_best_of = 0
	refresh()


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
		_tournament_list.set_item_tooltip(index, label)

	var select_index := -1
	var created_selected := false
	if not _pending_select_id.is_empty():
		select_index = _find_tournament_row(_pending_select_id)
		if select_index >= 0:
			created_selected = true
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
			_rebuild_brackets()
			_rebuild_roster()
			_clear_watch_options()
		if is_instance_valid(_lobby_client) and _lobby_client.is_authenticated():
			_lobby_client.request_tournament(_selected_tournament_id)
			if created_selected and _lobby_client.can_run_tournaments:
				_pages.current_tab = _entrants_page.get_parent().get_index()
	_refresh_player_controls()
	_refresh_admin_controls()
	if _tournament_list.item_count == 0:
		var empty_row := _tournament_list.add_item("No tournaments available.")
		_tournament_list.set_item_disabled(empty_row, true)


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
		_deck_option.disabled = false
	else:
		_selected_deck_id = ""
		_deck_option.add_item("No saved decks")
		_deck_option.disabled = true
	_refresh_player_controls()


func _on_deck_selected(index: int) -> void:
	_selected_deck_id = str(_deck_option.get_item_metadata(index)).strip_edges()


func _refresh_player_controls() -> void:
	var has_tournament := not _selected_tournament_id.is_empty()
	var viewer_entrant_id := ""
	if not _snapshot.is_empty():
		viewer_entrant_id = str(_snapshot.get("viewer_entrant_id", "")).strip_edges()
	var registered := not viewer_entrant_id.is_empty()
	var can_edit_roster := true
	if not _snapshot.is_empty():
		can_edit_roster = bool(_snapshot.get("can_edit_roster", false))
	var is_live := (not _snapshot.is_empty()) and str(_snapshot.get("status", "")).strip_edges() == "live"
	if _register_button != null:
		var can_register := true
		if not _snapshot.is_empty():
			can_register = bool(_snapshot.get("can_register", false))
		var can_update_deck := registered and (can_edit_roster or is_live)
		var button_enabled := has_tournament and (can_register or can_update_deck)
		if is_live and registered:
			button_enabled = button_enabled and not _selected_deck_id.is_empty()
		_register_button.disabled = not button_enabled
		if is_live and registered:
			_register_button.text = "Choose Deck"
		else:
			_register_button.text = "Update Deck" if registered else "Register"
	if _leave_button != null:
		var can_unregister := false
		if not _snapshot.is_empty():
			can_unregister = bool(_snapshot.get("can_unregister", false))
		_leave_button.disabled = not has_tournament or not can_unregister


func _rebuild_brackets() -> void:
	_player_bracket.set_bracket(_snapshot)
	_your_match_button.visible = _player_bracket.viewer_match_rect().has_area()
	_final_button.visible = _player_bracket.final_rect().has_area()
	_refresh_tournament_overview()
	_sync_seed_order()


func _refresh_tournament_overview() -> void:
	_overview_title.text = str(_snapshot.get("name", "Tournaments"))
	_overview_title.tooltip_text = _overview_title.text
	_overview_detail.visible = not _snapshot.is_empty()
	_champion_callout.hide()
	if _snapshot.is_empty():
		return
	var status := str(_snapshot.get("status", "draft")).capitalize()
	if bool(_snapshot.get("registration_open", false)):
		status = "Registration open"
	elif int(_snapshot.get("round", 0)) > 0 and status in ["Live", "Paused"]:
		status += " · Round %d" % int(_snapshot["round"])
	_overview_detail.text = "%s  •  %d of %d entrants  •  Best of %d  •  %s" % [
		status, int(_snapshot.get("entrant_count", 0)), int(_snapshot.get("size", 0)),
		int(_snapshot.get("best_of", 1)),
		"Decks locked at entry" if _snapshot.get("deck_policy") == "locked" else "Decks per round",
	]
	var champion_id := str(_snapshot.get("champion_entrant_id", ""))
	if champion_id.is_empty() or _snapshot.get("status") != "finished":
		return
	for entrant: Dictionary in _snapshot.get("entrants", []):
		if entrant.get("entrant_id") != champion_id:
			continue
		_champion_name.text = str(entrant.get("player_name", ""))
		_champion_name.tooltip_text = _champion_name.text
		var badge: Dictionary = entrant.get("rank_badge", {})
		var rank_name := str(badge.get("rank_name", ""))
		_champion_badge.visible = not rank_name.is_empty()
		_champion_emblem.visible = rank_name.is_empty()
		_champion_badge.set_badge(rank_name, badge.get("portrait", {}))
		_champion_callout.show()
		return


func _on_jump_to_your_match() -> void:
	_scroll_player_bracket_to(_player_bracket.viewer_match_rect())


func _on_jump_to_final() -> void:
	_scroll_player_bracket_to(_player_bracket.final_rect())


func _scroll_player_bracket_to(card: Rect2) -> void:
	if not card.has_area():
		return
	_player_bracket_scroll.scroll_horizontal = int(card.get_center().x - _player_bracket_scroll.get_h_scroll_bar().page * 0.5)
	_player_bracket_scroll.scroll_vertical = int(card.get_center().y - _player_bracket_scroll.get_v_scroll_bar().page * 0.5)


func _on_bracket_watch_requested(room_id: String, has_bot: bool) -> void:
	if _require_client():
		observe_requested.emit(room_id, has_bot)


func _entrant_name(snapshot: Dictionary, entrant_id: String) -> String:
	var entrants = snapshot.get("entrants", [])
	if entrants is Array:
		for entrant_variant in entrants as Array:
			if not entrant_variant is Dictionary:
				continue
			var entrant := entrant_variant as Dictionary
			if str(entrant.get("entrant_id", "")).strip_edges() == entrant_id:
				return str(entrant.get("player_name", entrant_id))
	return entrant_id


func _sync_seed_order() -> void:
	var selected := _seeding_list.get_selected_items()
	var selected_id := str(_seeding_list.get_item_metadata(selected[0])) if not selected.is_empty() else ""
	var entrants: Array = _snapshot.get("entrants", [])
	var entries_by_id := {}
	for entrant: Dictionary in entrants:
		entries_by_id[str(entrant.get("entrant_id", ""))] = entrant
	if _seed_order_dirty:
		if _seed_order.size() != entries_by_id.size():
			_seed_order_dirty = false
		else:
			for entrant_id in _seed_order:
				if not entries_by_id.has(entrant_id):
					_seed_order_dirty = false
					break
	if not _seed_order_dirty:
		var ordered := entrants.duplicate()
		ordered.sort_custom(_seed_entry_before)
		_seed_order.clear()
		for entrant: Dictionary in ordered:
			var entrant_id := str(entrant.get("entrant_id", ""))
			if not entrant_id.is_empty():
				_seed_order.append(entrant_id)
	_render_seeding(selected_id)


func _seed_entry_before(a: Dictionary, b: Dictionary) -> bool:
	var a_seed := int(a.get("seed", 0))
	var b_seed := int(b.get("seed", 0))
	if a_seed != b_seed:
		if a_seed == 0 or b_seed == 0:
			return a_seed > 0
		return a_seed < b_seed
	# Unseeded entrants default to the lobby's ladder order, so the admin can
	# save the rank seeding unchanged.
	if a_seed == 0 and b_seed == 0:
		var a_rating := float(a.get("rating", 0.0))
		var b_rating := float(b.get("rating", 0.0))
		if a_rating != b_rating:
			return a_rating > b_rating
	return str(a.get("player_name", "")).nocasecmp_to(str(b.get("player_name", ""))) < 0


func _render_seeding(entrant_to_select: String = "") -> void:
	_seeding_list.clear()
	var selected_index := -1
	for index in range(_seed_order.size()):
		var entrant_id := _seed_order[index]
		var row := _seeding_list.add_item("%d. %s" % [index + 1, _entrant_name(_snapshot, entrant_id)])
		_seeding_list.set_item_metadata(row, entrant_id)
		if entrant_id == entrant_to_select:
			_seeding_list.select(row)
			_seeding_list.ensure_current_is_visible()
			selected_index = row
	_seed_position.max_value = maxi(1, _seed_order.size())
	if selected_index >= 0:
		_seed_position.value = selected_index + 1
	var can_seed := _can_seed_tournament()
	_seed_position.editable = can_seed
	_move_seed_button.disabled = not can_seed or selected_index < 0
	_shuffle_seeds_button.disabled = not can_seed
	_save_seeds_button.disabled = not can_seed
	_seed_drag_hint.visible = can_seed
	if not can_seed:
		_seeding_preview.set_bracket(_snapshot)
		_seeding_preview.focus_entrant(entrant_to_select)
		return
	# Run the same pairing code as the lobby using only public snapshot fields.
	var preview := TournamentScript.from_dict(_snapshot)
	preview.seed_entrants(TournamentScript.SEED_MANUAL, _seed_order)
	preview.build_bracket()
	_seeding_preview.set_bracket(preview.to_snapshot(), true)
	_seeding_preview.focus_entrant(entrant_to_select)


func _can_seed_tournament() -> bool:
	return _seed_order.size() >= 2 and _snapshot.get("status") in ["draft", "registration", "seeded"]


func _on_seed_entrant_selected(index: int) -> void:
	_seed_position.value = index + 1
	_move_seed_button.disabled = not _can_seed_tournament()
	_focus_seeding_match(_seed_order[index])


func _on_bracket_entrant_selected(entrant_id: String) -> void:
	var index := _seed_order.find(entrant_id)
	if index < 0:
		return
	_seeding_list.select(index)
	_seeding_list.ensure_current_is_visible()
	_seed_position.value = index + 1
	_move_seed_button.disabled = not _can_seed_tournament()
	_seeding_preview.focus_entrant(entrant_id)


func _on_bracket_seed_swap_requested(tournament_id: String, source_id: String, target_id: String) -> void:
	if _selected_tournament_id != tournament_id or not _can_seed_tournament() or not _seeding_page.is_visible_in_tree():
		return
	var source_index := _seed_order.find(source_id)
	var target_index := _seed_order.find(target_id)
	if source_index < 0 or target_index < 0 or source_index == target_index:
		return
	_seed_order[source_index] = target_id
	_seed_order[target_index] = source_id
	_seed_order_dirty = true
	_render_seeding(source_id)
	_focus_seeding_match(source_id)


func _focus_seeding_match(entrant_id: String) -> void:
	var card: Rect2 = _seeding_preview.focus_entrant(entrant_id)
	if not card.has_area():
		return
	var visible_width := _seeding_scroll.get_h_scroll_bar().page
	var left := float(_seeding_scroll.scroll_horizontal)
	if card.position.x < left or card.end.x > left + visible_width:
		_seeding_scroll.scroll_horizontal = int(card.get_center().x - visible_width * 0.5)
	var visible_height := _seeding_scroll.get_v_scroll_bar().page
	var top := float(_seeding_scroll.scroll_vertical)
	if card.position.y < top or card.end.y > top + visible_height:
		_seeding_scroll.scroll_vertical = int(card.get_center().y - visible_height * 0.5)


func _on_move_seed_pressed() -> void:
	if _move_seed_button.disabled:
		return
	var selected := _seeding_list.get_selected_items()[0]
	var target := int(_seed_position.value) - 1
	if selected == target:
		return
	var entrant_id := _seed_order[selected]
	_seed_order.remove_at(selected)
	_seed_order.insert(target, entrant_id)
	_seed_order_dirty = true
	_render_seeding(entrant_id)
	_focus_seeding_match(entrant_id)


func _on_shuffle_seeds_pressed() -> void:
	if not _can_seed_tournament():
		return
	_seed_order.shuffle()
	_seed_order_dirty = true
	_render_seeding()


func _on_save_seeds_pressed() -> void:
	if not _can_seed_tournament() or not _require_client():
		return
	_lobby_client.admin_set_tournament_status(_selected_tournament_id, "seed", {
		"seeds": _seed_order.duplicate(),
		"seed_mode": TournamentScript.SEED_MANUAL,
		"require_current_roster": true,
	})


func _clear_watch_options() -> void:
	if _watch_option != null:
		_watch_option.clear()
		_watch_option.add_item("No live matches")
		_watch_option.disabled = true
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
			if room_id.is_empty() or state != "assigned":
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
	if _watch_option.item_count == 0:
		_clear_watch_options()
	else:
		_watch_option.disabled = false
		_watch_button.disabled = false


func _on_watch_pressed() -> void:
	if not _require_client():
		return
	if _watch_option.disabled or _watch_option.item_count == 0:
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
	var match_key := _match_key_line_edit.text.strip_edges()
	if match_key.is_empty():
		match_key = _first_unresolved_match_key()
	var bracket_match: Dictionary = {}
	var matches = _snapshot.get("matches", [])
	if matches is Array:
		for match_variant in matches as Array:
			if not match_variant is Dictionary:
				continue
			var candidate := match_variant as Dictionary
			if str(candidate.get("key", "")).strip_edges() == match_key:
				bracket_match = candidate
				break
	var allowed_ids: Array[String] = []
	if not bracket_match.is_empty():
		var a_id := str(bracket_match.get("a_entrant_id", "")).strip_edges()
		var b_id := str(bracket_match.get("b_entrant_id", "")).strip_edges()
		if not a_id.is_empty():
			allowed_ids.append(a_id)
		if not b_id.is_empty():
			allowed_ids.append(b_id)
	var entrants = _snapshot.get("entrants", [])
	if entrants is Array:
		for entrant_variant in entrants as Array:
			if not entrant_variant is Dictionary:
				continue
			var entrant := entrant_variant as Dictionary
			var entrant_id := str(entrant.get("entrant_id", "")).strip_edges()
			if entrant_id.is_empty():
				continue
			if not allowed_ids.is_empty() and not allowed_ids.has(entrant_id):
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
	var status := str(_snapshot.get("status", "draft")).strip_edges().to_lower()
	var entrant_count := int(_snapshot.get("entrant_count", 0))
	var bracket_size := int(_snapshot.get("size", 0))
	var pre_start := status in ["draft", "registration", "seeded"]
	var closed := status in ["finished", "cancelled"]
	_can_add_entrants = pre_start and entrant_count < bracket_size
	_can_remove_entrants = pre_start and entrant_count > 0
	_refresh_entrant_buttons()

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
	if _retry_void_matches_button != null:
		var retry_count := int(_snapshot.get("retryable_void_matches", _snapshot.get("retryable_void_bot_matches", 0)))
		_retry_void_matches_button.visible = retry_count > 0
		_retry_void_matches_button.text = "Retry Void Matches" if _snapshot.has("retryable_void_matches") else "Retry Void Bot Matches"
	if _advance_button != null:
		_advance_button.disabled = status != "live"
	if _cancel_button != null:
		_cancel_button.text = "End Tournament" if status in [TournamentScript.STATUS_LIVE, TournamentScript.STATUS_PAUSED] else "Cancel Tournament"
		_cancel_button.disabled = closed or _snapshot.is_empty()
	_refresh_expansion_options(bracket_size, pre_start)
	if _add_bots_button != null:
		_add_bots_button.disabled = not _can_add_entrants
	if _fill_bots_button != null:
		_fill_bots_button.disabled = not _can_add_entrants
	if _report_result_button != null:
		_report_result_button.disabled = _winner_option == null or _winner_option.item_count == 0


func _refresh_expansion_options(current_size: int, pre_start: bool) -> void:
	_expand_row.visible = pre_start and current_size > 0
	_expand_status.hide()
	if not _expand_row.visible:
		return
	var previously_selected := _expand_size_option.get_selected_id()
	_expand_size_option.clear()
	for size_option: int in LobbyProtocolScript.TOURNAMENT_SIZES:
		if size_option > current_size:
			_expand_size_option.add_item("%d seats" % size_option, size_option)
	var can_expand := _expand_size_option.item_count > 0
	_expand_size_option.visible = can_expand
	_expand_button.visible = can_expand
	var lobby_supports_expansion := is_instance_valid(_lobby_client) and _lobby_client.supports_tournament_expansion
	_expand_size_option.disabled = not lobby_supports_expansion
	_expand_button.disabled = not lobby_supports_expansion
	var connected := is_instance_valid(_lobby_client) and _lobby_client.is_authenticated()
	_expand_status.visible = can_expand and connected and not lobby_supports_expansion
	_capacity_label.text = "%d seats now" % current_size if can_expand else "%d seats (maximum)" % current_size
	var selected_index := _expand_size_option.get_item_index(previously_selected)
	if selected_index >= 0:
		_expand_size_option.select(selected_index)


func _on_expand_pressed() -> void:
	if not _expand_row.visible or not _expand_button.visible or _expand_button.disabled:
		return
	if not _require_client() or not _require_tournament():
		return
	_lobby_client.admin_update_tournament(_selected_tournament_id, {"size": _expand_size_option.get_selected_id()})


func _rebuild_roster() -> void:
	var selected_id := _selected_roster_entrant_id()
	_roster_list.clear()
	if _snapshot.is_empty():
		_roster.text = "Select a tournament to see its entrants."
		return
	for entrant in _snapshot.get("entrants", []):
		var entrant_name := str(entrant.get("player_name", "Player"))
		if entrant.get("kind") == "bot":
			entrant_name += " (bot)"
		var entrant_seed := int(entrant.get("seed", 0))
		if entrant_seed > 0:
			entrant_name = "#%d %s" % [entrant_seed, entrant_name]
		var status := str(entrant.get("status", "registered"))
		if status != "registered":
			entrant_name += " · " + status.capitalize()
		var index := _roster_list.add_item(entrant_name)
		var entrant_id := str(entrant.get("entrant_id", ""))
		_roster_list.set_item_metadata(index, entrant_id)
		_roster_list.set_item_selectable(index, not entrant_id.is_empty())
		_roster_list.set_item_tooltip(index, name)
		if not selected_id.is_empty() and entrant_id == selected_id:
			_roster_list.select(index)
	_roster.text = "%d of %d seats filled" % [_roster_list.item_count, int(_snapshot.get("size", 0))]


func _refresh_entrant_buttons() -> void:
	_add_user_button.disabled = not _can_add_entrants or _username_input.text.strip_edges().is_empty()
	_remove_entrant_button.disabled = not _can_remove_entrants or _selected_roster_entrant_id().is_empty()
	var format_matches := _ladder_best_of == int(_snapshot.get("best_of", 0)) and not _snapshot.is_empty()
	_previous_ladder_button.disabled = not format_matches or _ladder_loading or _ladder_page <= 0
	_next_ladder_button.disabled = not format_matches or _ladder_loading or _ladder_page >= _ladder_last_page
	_add_ladder_entrant_button.disabled = true
	var selected := _ladder_list.get_selected_items()
	if selected.is_empty():
		return
	_add_ladder_entrant_button.disabled = not _can_add_ladder_key(str(_ladder_list.get_item_metadata(selected[0])))


func _can_add_ladder_key(entrant_key: String) -> bool:
	var key := entrant_key.strip_edges()
	if key.is_empty() or _selected_tournament_id.is_empty():
		return false
	if not _can_add_entrants or not is_instance_valid(_lobby_client) or not _lobby_client.is_authenticated():
		return false
	var format_matches := _ladder_best_of == int(_snapshot.get("best_of", 0)) and not _snapshot.is_empty()
	if not format_matches or _ladder_loading:
		return false
	if _ladder_filter == LobbyProtocolScript.LADDER_FILTER_BOTS:
		for entrant in _snapshot.get("entrants", []):
			var bot: Dictionary = entrant.get("bot", {})
			if str(bot.get("list_id", "")) == key:
				return false
	return true


func _add_ladder_key(entrant_key: String) -> void:
	var key := entrant_key.strip_edges()
	if key.is_empty() or not _can_add_ladder_key(key) or not _require_client():
		return
	if _ladder_filter == LobbyProtocolScript.LADDER_FILTER_BOTS:
		_lobby_client.admin_add_tournament_bot(_selected_tournament_id, 1, "", key)
	else:
		_lobby_client.admin_add_tournament_user(_selected_tournament_id, key)


func _selected_roster_entrant_id() -> String:
	var selected := _roster_list.get_selected_items()
	return "" if selected.is_empty() else str(_roster_list.get_item_metadata(selected[0]))


func _on_roster_item_selected(_index: int) -> void:
	_refresh_entrant_buttons()


func _on_remove_entrant_pressed() -> void:
	if _remove_entrant_button.disabled or not _require_client() or not _require_tournament():
		return
	_lobby_client.admin_remove_tournament_entrant(_selected_tournament_id, _selected_roster_entrant_id())


func _on_page_changed(_index: int) -> void:
	_maybe_request_ladder()


func _maybe_request_ladder() -> void:
	if _entrant_actions.visible and _pages.get_current_tab_control() == _entrants_page.get_parent() and not _snapshot.is_empty() \
			and _ladder_best_of != int(_snapshot.get("best_of", 1)):
		_request_ladder(0)


func _on_ladder_filter_selected(index: int) -> void:
	var players := index == 1
	_ladder_filter = LobbyProtocolScript.LADDER_FILTER_PLAYERS if players else LobbyProtocolScript.LADDER_FILTER_BOTS
	_ladder_search.placeholder_text = "Search by public username" if players else "Search by bot name or owner"
	_add_ladder_entrant_button.text = "Add Selected Player" if players else "Add Selected Bot"
	_ladder_best_of = 0
	_ladder_loading = false
	_ladder_list.clear()
	_ladder_status.text = ""
	_refresh_entrant_buttons()
	if not _snapshot.is_empty():
		_on_ladder_search_pressed()


func _on_ladder_search_submitted(_query: String) -> void:
	_on_ladder_search_pressed()


func _on_ladder_search_pressed() -> void:
	_ladder_query = _ladder_search.text.strip_edges()
	_request_ladder(0)


func _on_previous_ladder_pressed() -> void:
	_request_ladder(_ladder_page - 1)


func _on_next_ladder_pressed() -> void:
	_request_ladder(_ladder_page + 1)


func _request_ladder(page: int) -> void:
	if not _require_client() or not _require_tournament() or _snapshot.is_empty():
		return
	if not _lobby_client.supports_ladder_pages or not _lobby_client.supports_ladder_filter:
		_ladder_status.text = "Ladder search unavailable"
		return
	# The standalone ladder uses positive request IDs on the same signal.
	_ladder_request_id -= 1
	var request_id := _ladder_request_id
	_ladder_best_of = int(_snapshot.get("best_of", 1))
	_ladder_loading = true
	_ladder_list.clear()
	_ladder_status.text = "Loading Bo%d…" % _ladder_best_of
	_refresh_entrant_buttons()
	_lobby_client.request_ladder(_ladder_best_of, page, request_id, _ladder_query, _ladder_filter)
	await get_tree().create_timer(10).timeout
	if _ladder_loading and request_id == _ladder_request_id:
		_ladder_loading = false
		_ladder_status.text = "Search timed out. Try again."
		_refresh_entrant_buttons()


func _on_ladder_received(summary: Dictionary) -> void:
	if not _ladder_loading or int(summary.get("request_id", 0)) != _ladder_request_id:
		return
	_ladder_loading = false
	_ladder_page = int(summary.get("page", 0))
	_ladder_last_page = int(summary.get("last_page", 0))
	var bots := _ladder_filter == LobbyProtocolScript.LADDER_FILTER_BOTS
	for row in summary.get("ladder", []):
		if bool(row.get("is_bot", false)) != bots:
			continue
		var row_name := str(row.get("name", "")).strip_edges()
		var entrant_key := str(row.get("list_id", "")) if bots else row_name
		if entrant_key.is_empty():
			continue
		var label := "%s  ·  %s" % [row_name, str(row.get("rank", ""))]
		var row_owner := str(row.get("owner_name", ""))
		if not row_owner.is_empty():
			label += "  ·  " + row_owner
		var index := _ladder_list.add_item(label)
		_ladder_list.set_item_metadata(index, entrant_key)
	if _ladder_list.item_count == 0:
		_ladder_status.text = "No matching bots" if bots else "No matching players"
	else:
		_ladder_status.text = "Bo%d  ·  %d / %d" % [_ladder_best_of, _ladder_page + 1, _ladder_last_page + 1]
	_refresh_entrant_buttons()


func _on_ladder_item_selected(_index: int) -> void:
	_refresh_entrant_buttons()


func _on_add_ladder_entrant_pressed() -> void:
	if _add_ladder_entrant_button.disabled:
		return
	var selected := _ladder_list.get_selected_items()
	if selected.is_empty():
		return
	_add_ladder_key(str(_ladder_list.get_item_metadata(selected[0])))


func _on_username_changed(_username: String) -> void:
	_refresh_entrant_buttons()


func _on_username_submitted(_username: String) -> void:
	_on_add_user_pressed()


func _on_add_user_pressed() -> void:
	if _add_user_button.disabled or not _require_client():
		return
	_lobby_client.admin_add_tournament_user(_selected_tournament_id, _username_input.text)


func _require_client() -> bool:
	if not is_instance_valid(_lobby_client) or not _lobby_client.is_authenticated():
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
	var tournament_name := _name_line_edit.text.strip_edges()
	if tournament_name.is_empty():
		tournament_name = "Tournament"
	var tournament_size := _size_option.get_selected_id()
	var best_of := 3 if _best_of_option.selected == 1 else 1
	var deck_policy := "per_round" if _deck_policy_option.selected == 1 else "locked"
	_lobby_client.admin_create_tournament(
		tournament_name,
		tournament_size,
		best_of,
		deck_policy,
		_auto_advance_check.button_pressed,
		int(_max_concurrent_spin.value)
	)


func _on_register_pressed() -> void:
	if not _require_client() or not _require_tournament():
		return
	var viewer_entrant_id := ""
	if not _snapshot.is_empty():
		viewer_entrant_id = str(_snapshot.get("viewer_entrant_id", "")).strip_edges()
	var is_live := (not _snapshot.is_empty()) and str(_snapshot.get("status", "")).strip_edges() == "live"
	if not viewer_entrant_id.is_empty() and is_live:
		if _selected_deck_id.is_empty():
			_emit_notice("Save a legal deck before choosing.")
			return
		_lobby_client.submit_tournament_deck(_selected_tournament_id, _selected_deck_id)
		return
	_lobby_client.register_tournament(_selected_tournament_id, _selected_deck_id)


func _on_leave_pressed() -> void:
	if not _require_client() or not _require_tournament():
		return
	_lobby_client.unregister_tournament(_selected_tournament_id)


func _on_add_bots_pressed() -> void:
	if not _require_client() or not _require_tournament():
		return
	var count := int(_bot_count_spin.value)
	_emit_notice("Generating bots…")
	_lobby_client.admin_add_tournament_bot(
		_selected_tournament_id,
		count,
		_bot_god_line_edit.text.strip_edges()
	)


func _on_fill_bots_pressed() -> void:
	if not _require_client() or not _require_tournament():
		return
	var remaining := int(_snapshot.get("size", 0)) - int(_snapshot.get("entrant_count", 0))
	if remaining <= 0:
		_emit_notice("The bracket is already full.")
		return
	_emit_notice("Generating bots for %d open seats…" % remaining)
	_lobby_client.admin_add_tournament_bot(
		_selected_tournament_id,
		remaining,
		_bot_god_line_edit.text.strip_edges()
	)


func _on_open_registration_pressed() -> void:
	_admin_status_action("open_registration")


func _on_seed_pressed() -> void:
	_pages.current_tab = _seeding_page.get_parent().get_index()


func _on_start_pressed() -> void:
	_admin_status_action("start")


func _on_pause_pressed() -> void:
	_admin_status_action("pause")


func _on_resume_pressed() -> void:
	_admin_status_action("resume")


func _on_retry_void_matches_pressed() -> void:
	_admin_status_action("retry_void_matches" if _snapshot.has("retryable_void_matches") else "retry_void_bot_matches")


func _on_cancel_pressed() -> void:
	if _cancel_button.disabled or not _require_client() or not _lobby_client.can_run_tournaments or not _require_tournament():
		return
	var client := _lobby_client
	var tournament_id := _selected_tournament_id
	var action_label := _cancel_button.text
	var dialog := ConfirmationDialog.new()
	dialog.title = action_label
	dialog.dialog_text = "This will close %s and cancel any unfinished matches." % _snapshot.get("name", "this tournament")
	dialog.get_ok_button().text = action_label
	dialog.get_cancel_button().text = "Go Back"
	dialog.exclusive = true
	dialog.confirmed.connect(func() -> void:
		if is_instance_valid(client) and client == _lobby_client:
			client.admin_set_tournament_status(tournament_id, "cancel")
	)
	dialog.visibility_changed.connect(func() -> void:
		if not dialog.visible:
			dialog.queue_free()
	)
	add_child(dialog)
	dialog.popup_centered()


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


func _on_bracket_set_winner(match_key: String, entrant_id: String) -> void:
	if not _require_client():
		_emit_notice("Not connected to the lobby.")
		return
	if not _require_tournament():
		_emit_notice("No tournament selected.")
		return
	print("BRACKET SET WINNER requested: ", match_key, " ", entrant_id)
	var resolved_key := match_key.strip_edges()
	if resolved_key.is_empty():
		resolved_key = _first_unresolved_match_key()
	if resolved_key.is_empty():
		_emit_notice("No unresolved bracket match is available.")
		return
	var resolved_entrant_id := entrant_id.strip_edges()
	if resolved_entrant_id.is_empty():
		_emit_notice("Choose the winning entrant.")
		return
	_lobby_client.admin_report_tournament_result(_selected_tournament_id, resolved_key, resolved_entrant_id)


func _first_unresolved_match_key() -> String:
	var matches = _snapshot.get("matches", [])
	if matches is Array:
		for match_variant in matches as Array:
			if not match_variant is Dictionary:
				continue
			var bracket_match := match_variant as Dictionary
			var state := str(bracket_match.get("state", "")).strip_edges()
			if state in ["done", "pending"]:
				continue
			return str(bracket_match.get("key", "")).strip_edges()
	return ""


func _emit_notice(message: String) -> void:
	var text := message.strip_edges()
	if text.is_empty():
		return
	set_notice(text)


func _add_row(parent: Node) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	return row


func _make_label(parent: Node, text: String, bold: bool) -> Label:
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if bold:
		label.add_theme_font_size_override("font_size", 16)
		label.add_theme_color_override("font_color", Color("eacb91"))
	parent.add_child(label)
	return label


func _make_button(parent: Node, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	if callback.is_valid():
		button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _add_separator_to(parent: Node) -> void:
	var separator := HSeparator.new()
	parent.add_child(separator)
