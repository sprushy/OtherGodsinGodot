# DeckBuilderUI.gd
# Full deck builder screen built entirely in code.
extends Control
class_name DeckBuilderUI

const LocalProfileStoreScript = preload("res://scripts/core/LocalProfileStore.gd")
const DeckCatalogUtilsScript = preload("res://scripts/core/DeckCatalogUtils.gd")
const CardCatalogScript = preload("res://scripts/cards/CardCatalog.gd")
const DeckValidatorScript = preload("res://scripts/server/DeckValidator.gd")
const TiamatScript = preload("res://scripts/cards/Gods/TiamatThePrimordial.gd")
const CardArtVariantsScript = preload("res://scripts/core/CardArtVariants.gd")
const LevelSymbolRowScript = preload("res://scripts/ui/LevelSymbolRow.gd")
const ReinforcementCardTileScript = preload("res://scripts/ui/ReinforcementCardTile.gd")
const ReinforcementDropAreaScript = preload("res://scripts/ui/ReinforcementDropArea.gd")
const UIHoverSfxScript = preload("res://scripts/core/UIHoverSfx.gd")
const MANA_ORB_TEXTURE := preload("res://images/ui/ManaOrb.png")

signal back_pressed
signal account_deck_saved_locally(profile_id: String, deck: Dictionary)
signal account_deck_deleted_locally(deck_id: String)
signal send_deck_to_friend_requested(friend_username: String, deck: Dictionary)

# ── constants ──────────────────────────────────────────────────────
const CARD_W    := 140
const CARD_H    := 192
const MIN_REGULAR_CARDS := 40
const GUAN_YU_TACTIC_COUNTER_PICK_WEIGHT := 3.0
const DEFAULT_COLLECTION_ROWS := 3
const COLLECTION_GAP  := 8.0
const SAVED_DECK_COVER_MARGIN := 12
const PAGE_REPEAT_INTERVAL_MS := 90
const COLLECTION_MODE_CARDS := "cards"
const COLLECTION_MODE_SAVED_DECKS := "saved_decks"
const DECK_SHARE_PREFIX := "OGDECK1:"
const DECK_SHARE_FORMAT := "OtherGodsDeck"
const LEVEL_FILTER_ANY := "Any"
const USER_SETTINGS_PATH := "user://settings.cfg"
const DECK_BUILDER_SETTINGS_SECTION := "deck_builder"
const SHOW_ILLEGAL_CARDS_KEY := "show_illegal"
const ILLEGAL_CARD_FADE_DURATION := 0.14
const MAX_DECK_UNDO_STATES := 100
const MIN_DECK_PANEL_WIDTH := 260.0
const MAX_DECK_PANEL_WIDTH := 380.0
const NARROW_DECK_PANEL_WIDTH := 300.0
const COMPACT_PREVIEW_WIDTH_THRESHOLD := 300.0
const STACKED_LAYOUT_WIDTH_THRESHOLD := 900.0
const LAYOUT_EDGE_INSET := 8.0
const DECK_SCROLLBAR_CONTENT_CLEARANCE := 32
const DECK_SCROLL_BUTTON_STEP_MIN := 96.0
const DECK_SCROLL_BUTTON_STEP_RATIO := 0.72
const COLLECTION_ADD_FOOTER_HEIGHT := 30.0
const COLLECTION_DRAG_THRESHOLD := 8.0
const COLLECTION_GRID_TOP_INSET := 16.0
const COLLECTION_SELECTED_CARD_Z_INDEX := 100
const DRAG_GHOST_Z_INDEX := 4096
const CARD_VIEW_PRESETS := [
	{"label": "Tiny", "rows": 5},
	{"label": "Small", "rows": 4},
	{"label": "Medium", "rows": 3},
	{"label": "Large", "rows": 2},
	{"label": "XL", "rows": 1},
]

# ── state ──────────────────────────────────────────────────────────
var _all_cards: Array  = []        # template Card instances (read-only)
var _deck: Dictionary  = {}        # card_name (String) -> count (int)
var _reinforcements: Dictionary = {}
var _editing_reinforcements: bool = false
var _filters: Array         = []     # selected type tabs; empty means "All"
var _faction_filter: String = "All"
var _level_filter: String = LEVEL_FILTER_ANY
var _search_query: String = ""
var _collection_sort: String = "Default"
var _filtered_cards_cache: Array = []
var _current_page: int      = 0
var _grid_columns: int      = 1
var _page_grid_columns: int = 1
var _card_size: Vector2     = Vector2(CARD_W, CARD_H)
var _collection_rows: int   = DEFAULT_COLLECTION_ROWS
var _visible_collection_rows: int = DEFAULT_COLLECTION_ROWS
var _page_visible_collection_rows: int = DEFAULT_COLLECTION_ROWS
var _last_page_turn_ms: int = -PAGE_REPEAT_INTERVAL_MS
static var _art_cache: Dictionary = {}
var _collection_mode: String = COLLECTION_MODE_CARDS
var _saved_decks_cache: Array[Dictionary] = []
var _grid_refresh_queued: bool = false
var _collection_layout_refresh_queued: bool = false
var _responsive_layout_refresh_queued: bool = false

# ── major UI refs ──────────────────────────────────────────────────
var _grid:             HFlowContainer
var _body_scroll:      ScrollContainer
var _body_grid:        GridContainer
var _collection_panel: PanelContainer
var _collection_host:  Control
var _deck_scroll:      ScrollContainer
var _page_label:       Label
var _prev_page_btn:    Button
var _next_page_btn:    Button
var _card_view_label:       Label
var _card_overlays_toggle:  CheckBox
var _show_illegal_toggle:   CheckBox
var _deck_panel:       VBoxContainer
var _preview_outer:    PanelContainer
var _preview_layout:   HBoxContainer
var _preview_text_box: VBoxContainer
var _preview_details_scroll: ScrollContainer
var _deck_list:        VBoxContainer
var _deck_count_lbl:   Label
var _deck_status_box:  VBoxContainer
var _validation_lbl:   Label
var _status_flash_lbl: Label
var _status_flash_timer: Timer
var _profile_lbl:      Label
var _deck_name_edit:   LineEdit
var _reinforcements_mode_btn: Button
var _visual_deck_view_btn: Button
var _saved_decks_option: OptionButton
var _saved_decks_view_btn: Button
var _deck_scroll_nav_bar: HBoxContainer
var _deck_scroll_up_btn: Button
var _deck_scroll_down_btn: Button
var _deck_footer_buttons: HFlowContainer
var _autofill_deck_btn: Button
var _delete_confirm_dialog: ConfirmationDialog
var _exit_confirm_dialog: ConfirmationDialog
var _import_deck_dialog: ConfirmationDialog
var _import_deck_text_edit: TextEdit
var _send_friend_dialog: ConfirmationDialog
var _send_friend_option: OptionButton
var _submit_bot_button: Button
var _bot_submission_overlay: Control
var _bot_submission_status: Label
var _bot_submission_button: Button
var _bot_strategy_report_button: Button
var _search_edit:      LineEdit
var _tiamat_panel:     PanelContainer
var _tiamat_hint_lbl:  Label
var _tiamat_rows:      VBoxContainer
var _filter_buttons: Dictionary = {}
var _faction_buttons: Dictionary = {}
var _level_filter_buttons: Dictionary = {}
# preview
var _prev_art:         TextureRect
var _prev_name:        Label
var _prev_type:        Label
var _prev_stats:       RichTextLabel
var _prev_ability:     RichTextLabel
var _prev_flavor:      Label
# per-card count badge in collection (card_name -> Label)
var _count_badges: Dictionary = {}
var _local_profile_store = null
var _active_profile_id: String = ""
var _active_player_name: String = "Player"
var _selected_saved_deck_id: String = ""
var _online_lobby_client = null
var _remote_account_decks_cache: Array[Dictionary] = []
var _use_remote_account_decks: bool = false
var _remote_preferred_deck_id: String = ""
var _profile_configured: bool = false
var _account_decks_configured: bool = false
var _remote_account_decks_key: String = ""
var _friend_usernames := PackedStringArray()
var _pending_delete_deck_id: String = ""
var _tiamat_slots: Array = [[], [], []]
var _art_variant_selections: Dictionary = {}
var _preview_card_name: String = ""
var _tiamat_assignment_slot_index: int = -1
var _deck_undo_history: Array[Dictionary] = []
var _collection_card_roots: Dictionary = {}
var _selected_collection_card_name: String = ""
var _collection_drag_card: Card = null
var _collection_drag_start_pos: Vector2 = Vector2.ZERO
var _collection_drag_active: bool = false
var _collection_drag_was_selected: bool = false
var _collection_drag_offset: Vector2 = Vector2.ZERO
var _collection_drag_ghost: Control = null
var _deck_row_drag_card: Card = null
var _deck_row_drag_from_reinforcements: bool = false
var _deck_row_drag_start_pos: Vector2 = Vector2.ZERO
var _deck_row_drag_active: bool = false
var _deck_row_drag_offset: Vector2 = Vector2.ZERO
var _deck_row_drag_ghost: Control = null
var _main_deck_section_header: Label = null
var _reinforcement_section_header: Label = null
var _visual_deck_view_enabled: bool = false
var _deck_visual_board: HBoxContainer = null
var _deck_visual_main_grid: GridContainer = null
var _deck_visual_side_list: VBoxContainer = null
var _deck_visual_main_scroll: ScrollContainer = null
var _deck_visual_side_scroll: ScrollContainer = null
var _deck_visual_main_drop_area = null
var _deck_visual_side_drop_area = null
var _visual_deck_drag_card: Card = null
var _visual_deck_drag_source_zone: String = ""
var _visual_deck_drag_start_pos: Vector2 = Vector2.ZERO
var _visual_deck_drag_active: bool = false
var _visual_deck_drag_offset: Vector2 = Vector2.ZERO
var _visual_deck_drag_ghost: Control = null
var _show_collection_card_overlays: bool = false
var _show_illegal_cards: bool = false
var _saved_deck_state: Dictionary = {}

func _escape_preview_bbcode_text(text: String) -> String:
	return text.replace("[", "[lb]").replace("]", "[rb]")

func _apply_deckbuilder_scrollbar_style(scroll: ScrollContainer, force_visible: bool = false) -> void:
	CardDetailContentBuilder.apply_deckbuilder_scrollbar_style(scroll, force_visible)

	var bar := scroll.get_v_scroll_bar()
	if not is_instance_valid(bar):
		return

	bar.value_changed.connect(func(_value: float) -> void:
		_update_deck_scroll_nav_buttons()
	)

func _apply_hover_to_all_buttons(node: Control) -> void:
	if node is Button:
		var normal = node.get_theme_stylebox("normal")
		if normal and normal is StyleBoxFlat:
			var hover = normal.duplicate()
			# Darken by 20%
			hover.bg_color = normal.bg_color * Color(0.8, 0.8, 0.8, 1)
			node.add_theme_stylebox_override("hover", hover)
	# Recursively apply to children
	for child in node.get_children():
		if child is Control:
			_apply_hover_to_all_buttons(child)

# ── init ───────────────────────────────────────────────────────────
func _ready() -> void:
	add_to_group(UIHoverSfxScript.SUPPRESS_ALL_GROUP)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_queue_responsive_layout_refresh)
	_load_deck_builder_settings()
	_all_cards = _make_all_cards()
	_rebuild_filtered_cards_cache()
	_build_ui()
	_queue_responsive_layout_refresh()
	_ensure_local_profile_store()
	_load_profile_decks()
	_apply_default_collection_mode()
	_queue_collection_layout_refresh()
	# The rebuild_collection pass below builds the grid once, after decks are
	# loaded (the god-filter exclusion depends on the selected god).
	_refresh_deck_panel(true, false)
	_mark_current_deck_saved()

func configure_profile_store(profile_store, profile_id: String, player_name: String = "") -> bool:
	# Account-deck responses repeatedly configure the open builder. Reload only
	# when the profile changes, and report whether an update was applied.
	var clean_id := profile_id.strip_edges()
	var clean_name := player_name.strip_edges()
	if clean_name.is_empty():
		clean_name = "Player"
	if _profile_configured and _local_profile_store == profile_store \
			and _active_profile_id == clean_id:
		if _active_player_name == clean_name:
			return false
		# Display-name only change: refresh labels, keep decks loaded.
		_active_player_name = clean_name
		if is_inside_tree():
			_refresh_profile_labels()
		return false
	_profile_configured = true
	_local_profile_store = profile_store
	_active_profile_id = clean_id
	_active_player_name = clean_name
	if is_inside_tree():
		_ensure_local_profile_store()
		_load_profile_decks()
		_apply_default_collection_mode()
		_refresh_collection_grid_and_layout()
		_refresh_profile_labels()
	return true

func configure_online_sync(lobby_client) -> void:
	_online_lobby_client = lobby_client
	if _online_lobby_client != null and _online_lobby_client.has_signal("bot_proposal_result") \
			and not _online_lobby_client.bot_proposal_result.is_connected(_on_bot_proposal_result):
		_online_lobby_client.bot_proposal_result.connect(_on_bot_proposal_result)
	if _online_lobby_client != null and _online_lobby_client.has_signal("bot_deck_submission_result") \
			and not _online_lobby_client.bot_deck_submission_result.is_connected(_on_bot_deck_submission_result):
		_online_lobby_client.bot_deck_submission_result.connect(_on_bot_deck_submission_result)

func configure_account_decks(decks: Array, use_remote: bool = false, preferred_deck_id: String = "") -> bool:
	# Change-detection gate: identical account_deck_list responses (the common
	# case while connected) must not reload decks and rebuild the grid.
	var remote_key := JSON.stringify(decks)
	if remote_key.is_empty() and not decks.is_empty():
		# Stringify failed; treat the payload as always-changed rather than
		# wrongly skipping a real update.
		remote_key = "unserializable-%d" % Time.get_ticks_usec()
	var clean_preferred := preferred_deck_id.strip_edges()
	if _account_decks_configured and _remote_account_decks_key == remote_key \
			and _use_remote_account_decks == use_remote and _remote_preferred_deck_id == clean_preferred:
		return false
	var reset_collection_mode := not _account_decks_configured or _use_remote_account_decks != use_remote
	_account_decks_configured = true
	_remote_account_decks_key = remote_key
	_remote_account_decks_cache.clear()
	var visible_decks: Array[Dictionary] = []
	for entry in decks:
		if entry is Dictionary:
			visible_decks.append((entry as Dictionary).duplicate(true))
	visible_decks = DeckCatalogUtilsScript.dedupe_exact_copies(
		visible_decks,
		preferred_deck_id,
		_selected_saved_deck_id
	)
	for entry in visible_decks:
		_remote_account_decks_cache.append(entry.duplicate(true))
	_use_remote_account_decks = use_remote
	_remote_preferred_deck_id = clean_preferred
	if is_inside_tree():
		_load_profile_decks()
		if reset_collection_mode:
			_apply_default_collection_mode()
			_refresh_collection_grid_and_layout()
	return true

func configure_friends(friend_usernames: PackedStringArray) -> void:
	_friend_usernames = PackedStringArray()
	for username in friend_usernames:
		_friend_usernames.append(str(username))

func _make_all_cards() -> Array:
	# Shared read-only templates: skips the 225x duplicate(true) that
	# make_all_cards() pays for fresh per-match UIDs the builder never uses.
	return CardCatalogScript.get_cached_card_templates()

# ── UI construction ────────────────────────────────────────────────
func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.07, 0.10)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = LAYOUT_EDGE_INSET
	root.offset_right = -LAYOUT_EDGE_INSET
	root.offset_bottom = -LAYOUT_EDGE_INSET
	root.add_theme_constant_override("separation", 0)
	add_child(root)

	_build_top_bar(root)

	var body_scroll := ScrollContainer.new()
	_body_scroll = body_scroll
	body_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_scroll.follow_focus = true
	body_scroll.clip_contents = true
	body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_apply_deckbuilder_scrollbar_style(body_scroll)
	body_scroll.gui_input.connect(_on_deckbuilder_scroll_gui_input)
	body_scroll.resized.connect(_queue_responsive_layout_refresh)
	root.add_child(body_scroll)

	var body := GridContainer.new()
	_body_grid = body
	body.columns = 2
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	body_scroll.add_child(body)

	_build_collection_panel(body)
	_build_deck_panel(body)
	_build_delete_confirm_dialog()
	_build_exit_confirm_dialog()
	_build_import_deck_dialog()
	_build_send_friend_dialog()
	_apply_hover_to_all_buttons(self)

func _build_top_bar(parent: Control) -> void:
	var bar := PanelContainer.new()
	var bar_style := StyleBoxFlat.new()
	bar_style.bg_color = Color(0.10, 0.10, 0.16)
	bar.add_theme_stylebox_override("panel", bar_style)
	parent.add_child(bar)

	var inner := HFlowContainer.new()
	inner.add_theme_constant_override("separation", 8)
	bar.add_child(inner)

	var pad_l := Control.new()
	pad_l.custom_minimum_size.x = 8
	inner.add_child(pad_l)

	var title := Label.new()
	title.text = "DECK BUILDER"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.9, 0.8, 0.4))
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.custom_minimum_size.y = 44
	title.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner.add_child(title)

	var title_gap := Control.new()
	title_gap.custom_minimum_size.x = 16
	inner.add_child(title_gap)

	_add_faction_filter_controls(inner, 30)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_child(spacer)

	for label in ["All", "Gods", "Active Gods", "Powers", "Legendaries", "Creatures", "Equipment", "Charms", "Spells", "Structures", "Hexes"]:
		var btn := Button.new()
		btn.text = label
		btn.toggle_mode = true
		btn.button_pressed = _filters.is_empty() if label == "All" else _filters.has(label)
		btn.custom_minimum_size = Vector2(96 if label == "Legendaries" or label == "Active Gods" else 72, 32)
		var captured_label: String = label
		btn.pressed.connect(func() -> void: _toggle_filter(captured_label))
		_filter_buttons[label] = btn
		inner.add_child(btn)

	var gap := Control.new()
	gap.custom_minimum_size.x = 16
	inner.add_child(gap)

	_submit_bot_button = Button.new()
	_submit_bot_button.text = "Submit a Bot"
	_submit_bot_button.tooltip_text = "Send this deck and a strategy for a future bot."
	_submit_bot_button.custom_minimum_size.y = 32
	_submit_bot_button.pressed.connect(_open_bot_submission)
	inner.add_child(_submit_bot_button)

	var back_btn := Button.new()
	back_btn.text = "← Menu"
	back_btn.custom_minimum_size = Vector2(90, 32)
	back_btn.pressed.connect(request_exit)
	inner.add_child(back_btn)

	var pad_r := Control.new()
	pad_r.custom_minimum_size.x = 8
	inner.add_child(pad_r)

func _add_faction_filter_controls(parent: Control, button_height: float = 26.0) -> void:
	# Collect unique cultures from card pool, sorted.
	var cultures: Array = []
	for card in _all_cards:
		if card.culture != "" and card.culture not in cultures:
			cultures.append(card.culture)
	cultures.sort()

	var btn_group := ButtonGroup.new()
	for label in (["All"] as Array) + cultures:
		var btn := Button.new()
		btn.text = label
		btn.toggle_mode = true
		btn.button_group = btn_group
		btn.button_pressed = (label == _faction_filter)
		btn.custom_minimum_size = Vector2(72, button_height)
		var captured: String = label
		btn.pressed.connect(func() -> void: _set_faction_filter(captured))
		_faction_buttons[label] = btn
		parent.add_child(btn)

func _add_level_filter_controls(parent: Control) -> void:
	var level_group := ButtonGroup.new()
	for label in [LEVEL_FILTER_ANY, "0", "1", "2", "3", "4", "5+"]:
		var btn := Button.new()
		btn.text = label
		btn.toggle_mode = true
		btn.button_group = level_group
		btn.button_pressed = (label == _level_filter)
		btn.custom_minimum_size = Vector2(46 if label == LEVEL_FILTER_ANY else 36, 28)
		var captured_label: String = label
		btn.pressed.connect(func() -> void: _set_level_filter(captured_label))
		_level_filter_buttons[label] = btn
		parent.add_child(btn)

func _add_card_view_controls(parent: Control) -> void:
	var view_group := ButtonGroup.new()
	for preset: Dictionary in CARD_VIEW_PRESETS:
		var btn := Button.new()
		btn.text = str(preset["label"])
		btn.toggle_mode = true
		btn.button_group = view_group
		btn.button_pressed = int(preset["rows"]) == _collection_rows
		btn.custom_minimum_size = Vector2(64, 28)
		var captured_rows: int = int(preset["rows"])
		btn.pressed.connect(func() -> void: _set_collection_rows(captured_rows))
		parent.add_child(btn)

	var overlay_toggle := CheckBox.new()
	_card_overlays_toggle = overlay_toggle
	overlay_toggle.text = "Always Show Overlays"
	overlay_toggle.button_pressed = _show_collection_card_overlays
	overlay_toggle.custom_minimum_size = Vector2(164, 28)
	overlay_toggle.toggled.connect(_set_show_collection_card_overlays)
	parent.add_child(overlay_toggle)

	var illegal_toggle := CheckBox.new()
	_show_illegal_toggle = illegal_toggle
	illegal_toggle.text = "Show Illegal"
	illegal_toggle.tooltip_text = "Include cards that cannot be added to the current deck. Illegal cards fade with a red X while hovered."
	illegal_toggle.button_pressed = _show_illegal_cards
	illegal_toggle.custom_minimum_size = Vector2(112, 28)
	illegal_toggle.toggled.connect(_set_show_illegal_cards)
	parent.add_child(illegal_toggle)

func _build_collection_panel(parent: Control) -> void:
	var panel := PanelContainer.new()
	_collection_panel = panel
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical   = Control.SIZE_EXPAND_FILL
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.08, 0.09, 0.13)
	panel.add_theme_stylebox_override("panel", ps)
	parent.add_child(panel)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 4)
	panel.add_child(content)

	var view_bar := HFlowContainer.new()
	view_bar.add_theme_constant_override("h_separation", 6)
	view_bar.add_theme_constant_override("v_separation", 4)
	content.add_child(view_bar)

	var sort_lbl := Label.new()
	sort_lbl.text = "Sort:"
	sort_lbl.add_theme_font_size_override("font_size", 11)
	sort_lbl.modulate = Color(0.7, 0.7, 0.7)
	sort_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	view_bar.add_child(sort_lbl)

	var sort_group := ButtonGroup.new()
	for label in ["Default", "Alphabetical"]:
		var sort_btn := Button.new()
		sort_btn.text = label
		sort_btn.toggle_mode = true
		sort_btn.button_group = sort_group
		sort_btn.button_pressed = (label == _collection_sort)
		sort_btn.custom_minimum_size = Vector2(108, 28)
		var captured_sort: String = label
		sort_btn.pressed.connect(func() -> void: _set_collection_sort(captured_sort))
		view_bar.add_child(sort_btn)

	var level_lbl := Label.new()
	level_lbl.text = "Level:"
	level_lbl.add_theme_font_size_override("font_size", 11)
	level_lbl.modulate = Color(0.7, 0.7, 0.7)
	level_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	view_bar.add_child(level_lbl)

	_add_level_filter_controls(view_bar)

	var search_lbl := Label.new()
	search_lbl.text = "Search:"
	search_lbl.add_theme_font_size_override("font_size", 11)
	search_lbl.modulate = Color(0.7, 0.7, 0.7)
	search_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	view_bar.add_child(search_lbl)

	var search_edit := LineEdit.new()
	_search_edit = search_edit
	search_edit.placeholder_text = "Card names, keywords, or tags"
	search_edit.text = _search_query
	search_edit.clear_button_enabled = true
	search_edit.custom_minimum_size = Vector2(180, 28)
	search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search_edit.text_changed.connect(_set_search_query)
	view_bar.add_child(search_edit)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view_bar.add_child(spacer)

	var save_btn := Button.new()
	save_btn.text = "Save Deck"
	save_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	save_btn.pressed.connect(_save_profile_deck)
	view_bar.add_child(save_btn)

	var export_btn := Button.new()
	export_btn.text = "Export"
	export_btn.tooltip_text = "Copy a share code for the current deck"
	export_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	export_btn.pressed.connect(_export_current_deck)
	view_bar.add_child(export_btn)

	var send_friend_btn := Button.new()
	send_friend_btn.text = "Send"
	send_friend_btn.tooltip_text = "Send the current deck to a friend"
	send_friend_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	send_friend_btn.pressed.connect(_show_send_friend_dialog)
	view_bar.add_child(send_friend_btn)

	var import_btn := Button.new()
	import_btn.text = "Import"
	import_btn.tooltip_text = "Paste a shared deck code"
	import_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	import_btn.pressed.connect(_show_import_deck_dialog)
	view_bar.add_child(import_btn)

	var new_btn := Button.new()
	new_btn.text = "New Deck"
	new_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	new_btn.pressed.connect(_new_deck)
	view_bar.add_child(new_btn)

	_saved_decks_view_btn = Button.new()
	_saved_decks_view_btn.text = "Saved Decks"
	_saved_decks_view_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_saved_decks_view_btn.pressed.connect(_toggle_saved_decks_view)
	view_bar.add_child(_saved_decks_view_btn)

	_collection_host = Control.new()
	_collection_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_collection_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_collection_host.custom_minimum_size.y = 128.0
	_collection_host.clip_contents = false
	_collection_host.resized.connect(_queue_collection_layout_refresh)
	content.add_child(_collection_host)

	_grid = HFlowContainer.new()
	_grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_grid.offset_top = COLLECTION_GRID_TOP_INSET
	_grid.add_theme_constant_override("h_separation", int(COLLECTION_GAP))
	_grid.add_theme_constant_override("v_separation", int(COLLECTION_GAP))
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_collection_host.add_child(_grid)

	var page_bar := HFlowContainer.new()
	page_bar.add_theme_constant_override("h_separation", 6)
	page_bar.add_theme_constant_override("v_separation", 4)
	page_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(page_bar)

	_prev_page_btn = Button.new()
	_prev_page_btn.text = "Previous Page"
	_prev_page_btn.custom_minimum_size = Vector2(120, 28)
	_prev_page_btn.pressed.connect(_show_previous_page)
	page_bar.add_child(_prev_page_btn)

	_page_label = Label.new()
	_page_label.text = "Page 1 / 1"
	_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_page_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_label.add_theme_font_size_override("font_size", 12)
	page_bar.add_child(_page_label)

	_next_page_btn = Button.new()
	_next_page_btn.text = "Next Page"
	_next_page_btn.custom_minimum_size = Vector2(120, 28)
	_next_page_btn.pressed.connect(_show_next_page)

	var view_lbl := Label.new()
	_card_view_label = view_lbl
	view_lbl.text = "Card View:"
	view_lbl.add_theme_font_size_override("font_size", 11)
	view_lbl.modulate = Color(0.7, 0.7, 0.7)
	view_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	page_bar.add_child(view_lbl)

	_add_card_view_controls(page_bar)

	var page_spacer := Control.new()
	page_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_bar.add_child(page_spacer)

	page_bar.add_child(_next_page_btn)

func _build_deck_panel(parent: Control) -> void:
	var panel := VBoxContainer.new()
	_deck_panel = panel
	panel.custom_minimum_size.x = NARROW_DECK_PANEL_WIDTH
	panel.size_flags_horizontal = Control.SIZE_FILL
	panel.size_flags_vertical   = Control.SIZE_EXPAND_FILL
	panel.add_theme_constant_override("separation", 6)
	parent.add_child(panel)

	# ── preview ──────────────────────────────────────────
	var prev_outer := PanelContainer.new()
	_preview_outer = prev_outer
	prev_outer.custom_minimum_size.y = 220
	prev_outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prev_outer.clip_contents = true
	var prev_style := StyleBoxFlat.new()
	prev_style.bg_color = Color(0.10, 0.10, 0.16)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		prev_style.set_border_width(side as Side, 1)
	prev_style.border_color = Color(0.3, 0.3, 0.5)
	prev_outer.add_theme_stylebox_override("panel", prev_style)
	panel.add_child(prev_outer)

	var prev_hbox := HBoxContainer.new()
	_preview_layout = prev_hbox
	prev_hbox.add_theme_constant_override("separation", 6)
	prev_outer.add_child(prev_hbox)

	_prev_art = TextureRect.new()
	_prev_art.custom_minimum_size = Vector2(112, 150)
	_prev_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_prev_art.expand_mode  = TextureRect.EXPAND_IGNORE_SIZE
	_prev_art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prev_hbox.add_child(_prev_art)

	var prev_text := VBoxContainer.new()
	_preview_text_box = prev_text
	prev_text.custom_minimum_size.x = 0
	prev_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prev_text.size_flags_vertical   = Control.SIZE_EXPAND_FILL
	prev_text.add_theme_constant_override("separation", 5)
	prev_hbox.add_child(prev_text)

	_prev_name = Label.new()
	_prev_name.text = "Hover a card to preview"
	_prev_name.add_theme_font_size_override("font_size", 20)
	_prev_name.add_theme_color_override("font_color", Color(1.0, 0.95, 0.7))
	_prev_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prev_text.add_child(_prev_name)

	_prev_type = Label.new()
	_prev_type.text = ""
	_prev_type.add_theme_font_size_override("font_size", 13)
	_prev_type.modulate = Color(0.7, 0.85, 1.0)
	_prev_type.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prev_type.clip_text = false
	_prev_type.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var details_scroll := ScrollContainer.new()
	_preview_details_scroll = details_scroll
	details_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	details_scroll.custom_minimum_size.y = 0
	details_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	details_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	CardDetailContentBuilder.apply_deckbuilder_scrollbar_style(details_scroll, true)
	details_scroll.gui_input.connect(_on_deckbuilder_scroll_gui_input)
	prev_text.add_child(details_scroll)

	var details_scroll_content := MarginContainer.new()
	details_scroll_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details_scroll_content.add_theme_constant_override("margin_right", DECK_SCROLLBAR_CONTENT_CLEARANCE)
	details_scroll.add_child(details_scroll_content)

	var details_box := VBoxContainer.new()
	details_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details_box.add_theme_constant_override("separation", 5)
	details_scroll_content.add_child(details_box)

	details_box.add_child(_prev_type)

	_prev_stats = RichTextLabel.new()
	_prev_stats.bbcode_enabled = true
	_prev_stats.text = ""
	_prev_stats.fit_content = true
	_prev_stats.scroll_active = false
	_prev_stats.add_theme_font_size_override("normal_font_size", 16)
	_prev_stats.add_theme_color_override("default_color", Color.WHITE)
	details_box.add_child(_prev_stats)

	_prev_ability = preload("res://scripts/ui/KeywordHintLabel.gd").new()
	_prev_ability.bbcode_enabled  = true
	_prev_ability.text            = ""
	_prev_ability.autowrap_mode   = TextServer.AUTOWRAP_WORD_SMART
	_prev_ability.add_theme_font_size_override("normal_font_size", 15)
	_prev_ability.add_theme_font_size_override("bold_font_size", 15)
	_prev_ability.add_theme_color_override("default_color", Color(0.85, 0.8, 1.0))
	_prev_ability.scroll_active   = false
	_prev_ability.fit_content     = true
	_prev_ability.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_prev_ability.custom_minimum_size.y = 64
	_prev_ability.mouse_filter    = Control.MOUSE_FILTER_STOP
	details_box.add_child(_prev_ability)

	_prev_flavor = Label.new()
	_prev_flavor.text = ""
	_prev_flavor.add_theme_font_size_override("font_size", 14)
	_prev_flavor.add_theme_color_override("font_color", Color(0.5, 0.5, 0.55))
	_prev_flavor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prev_flavor.visible = false

	# ── deck header ──────────────────────────────────────

	# ── deck scroll list ─────────────────────────────────
	var deck_name_row := HFlowContainer.new()
	deck_name_row.add_theme_constant_override("h_separation", 4)
	deck_name_row.add_theme_constant_override("v_separation", 4)
	panel.add_child(deck_name_row)

	_deck_name_edit = LineEdit.new()
	_deck_name_edit.placeholder_text = "Default Deck"
	_deck_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_name_edit.custom_minimum_size.y = 28
	deck_name_row.add_child(_deck_name_edit)

	_reinforcements_mode_btn = Button.new()
	_reinforcements_mode_btn.text = "Adding: Main"
	_reinforcements_mode_btn.tooltip_text = "Toggle whether collection cards are added to the main deck or Reinforcements."
	_reinforcements_mode_btn.pressed.connect(_toggle_reinforcements_edit_mode)
	deck_name_row.add_child(_reinforcements_mode_btn)

	_visual_deck_view_btn = Button.new()
	_visual_deck_view_btn.text = "Visual View"
	_visual_deck_view_btn.tooltip_text = "Toggle a visual Main Deck + Reinforcements deck view."
	_visual_deck_view_btn.pressed.connect(_toggle_visual_deck_view)
	deck_name_row.add_child(_visual_deck_view_btn)

	_saved_decks_option = OptionButton.new()
	_saved_decks_option.visible = false
	_saved_decks_option.item_selected.connect(_on_saved_deck_selected)
	panel.add_child(_saved_decks_option)

	var tiamat_panel := PanelContainer.new()
	_tiamat_panel = tiamat_panel
	var tiamat_style := StyleBoxFlat.new()
	tiamat_style.bg_color = Color(0.12, 0.10, 0.08)
	tiamat_style.border_color = Color(0.44, 0.35, 0.24)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		tiamat_style.set_border_width(side as Side, 1)
	tiamat_panel.add_theme_stylebox_override("panel", tiamat_style)
	panel.add_child(tiamat_panel)

	var tiamat_box := VBoxContainer.new()
	tiamat_box.add_theme_constant_override("separation", 6)
	tiamat_panel.add_child(tiamat_box)

	var tiamat_title := Label.new()
	tiamat_title.text = "MATRIARCH SLOTS"
	tiamat_title.add_theme_font_size_override("font_size", 12)
	tiamat_title.add_theme_color_override("font_color", Color(0.92, 0.80, 0.58))
	tiamat_box.add_child(tiamat_title)

	_tiamat_hint_lbl = Label.new()
	_tiamat_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tiamat_hint_lbl.add_theme_font_size_override("font_size", 10)
	_tiamat_hint_lbl.modulate = Color(0.74, 0.74, 0.74)
	tiamat_box.add_child(_tiamat_hint_lbl)

	_tiamat_rows = VBoxContainer.new()
	_tiamat_rows.add_theme_constant_override("separation", 4)
	tiamat_box.add_child(_tiamat_rows)

	var deck_scroll := ScrollContainer.new()
	_deck_scroll = deck_scroll
	deck_scroll.size_flags_vertical   = Control.SIZE_EXPAND_FILL
	deck_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck_scroll.custom_minimum_size.y = 72
	deck_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	deck_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_apply_deckbuilder_scrollbar_style(deck_scroll, true)
	deck_scroll.gui_input.connect(_on_deckbuilder_scroll_gui_input)
	panel.add_child(deck_scroll)

	var deck_scroll_content := MarginContainer.new()
	deck_scroll_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck_scroll_content.add_theme_constant_override("margin_right", DECK_SCROLLBAR_CONTENT_CLEARANCE)
	deck_scroll.add_child(deck_scroll_content)

	_deck_list = VBoxContainer.new()
	_deck_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_list.add_theme_constant_override("separation", 4)
	deck_scroll_content.add_child(_deck_list)

	var deck_scroll_nav := HBoxContainer.new()
	_deck_scroll_nav_bar = deck_scroll_nav
	deck_scroll_nav.add_theme_constant_override("separation", 6)
	deck_scroll_nav.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(deck_scroll_nav)

	_deck_scroll_up_btn = Button.new()
	_deck_scroll_up_btn.text = "Scroll Up"
	_deck_scroll_up_btn.tooltip_text = "Scroll the deckbuilder upward"
	_deck_scroll_up_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_scroll_up_btn.custom_minimum_size.y = 28
	_deck_scroll_up_btn.pressed.connect(func() -> void: _scroll_deckbuilder_by(-1.0))
	deck_scroll_nav.add_child(_deck_scroll_up_btn)

	_deck_scroll_down_btn = Button.new()
	_deck_scroll_down_btn.text = "Scroll Down"
	_deck_scroll_down_btn.tooltip_text = "Scroll the deckbuilder downward"
	_deck_scroll_down_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_scroll_down_btn.custom_minimum_size.y = 28
	_deck_scroll_down_btn.pressed.connect(func() -> void: _scroll_deckbuilder_by(1.0))
	deck_scroll_nav.add_child(_deck_scroll_down_btn)


	# ── validation status ────────────────────────────────
	_deck_status_box = VBoxContainer.new()
	_deck_status_box.add_theme_constant_override("separation", 0)
	panel.add_child(_deck_status_box)

	_validation_lbl = Label.new()
	_validation_lbl.text = " \n "
	_validation_lbl.add_theme_font_size_override("font_size", 12)
	_validation_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_validation_lbl.clip_text = true
	_validation_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_flash_lbl = _validation_lbl.duplicate() as Label
	_status_flash_lbl.text = " "
	_deck_status_box.add_child(_status_flash_lbl)
	_deck_status_box.add_child(_validation_lbl)

	_status_flash_timer = Timer.new()
	_status_flash_timer.one_shot = true
	_status_flash_timer.wait_time = 2.0
	_status_flash_timer.timeout.connect(_set_status_flash.bind(""))
	add_child(_status_flash_timer)

	# ── action buttons ───────────────────────────────────
	var btns := HFlowContainer.new()
	_deck_footer_buttons = btns
	btns.add_theme_constant_override("separation", 6)
	panel.add_child(btns)

	var autofill_btn := Button.new()
	_autofill_deck_btn = autofill_btn
	autofill_btn.text = "Auto Fill"
	autofill_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	autofill_btn.pressed.connect(_autofill_deck_to_minimum)
	btns.add_child(autofill_btn)

	var clear_btn := Button.new()
	clear_btn.text = "Clear"
	clear_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear_btn.pressed.connect(_clear_deck)
	btns.add_child(clear_btn)

	var pad_bot := Control.new()
	pad_bot.custom_minimum_size.y = 4
	panel.add_child(pad_bot)

func _build_delete_confirm_dialog() -> void:
	if _delete_confirm_dialog != null and is_instance_valid(_delete_confirm_dialog):
		return
	var dialog := ConfirmationDialog.new()
	dialog.title = "Delete Saved Deck?"
	dialog.dialog_text = "Delete this saved deck?"
	dialog.initial_position = Window.WINDOW_INITIAL_POSITION_CENTER_PRIMARY_SCREEN
	dialog.exclusive = true
	dialog.get_ok_button().text = "Delete"
	dialog.get_ok_button().modulate = Color(1.0, 0.84, 0.84)
	dialog.canceled.connect(func() -> void:
		_pending_delete_deck_id = ""
	)
	dialog.confirmed.connect(_confirm_delete_saved_deck)
	add_child(dialog)
	_delete_confirm_dialog = dialog

func _build_exit_confirm_dialog() -> void:
	if _exit_confirm_dialog != null and is_instance_valid(_exit_confirm_dialog):
		return
	var dialog := ConfirmationDialog.new()
	dialog.title = "Save Deck Before Exiting?"
	dialog.dialog_text = "This deck has unsaved changes. Save them before returning to the menu?"
	dialog.initial_position = Window.WINDOW_INITIAL_POSITION_CENTER_PRIMARY_SCREEN
	dialog.exclusive = true
	dialog.get_ok_button().text = "Save and Exit"
	dialog.add_button("Discard", true, "discard")
	dialog.confirmed.connect(_save_and_exit)
	dialog.custom_action.connect(func(action: StringName) -> void:
		if action == &"discard":
			dialog.hide()
			back_pressed.emit()
	)
	add_child(dialog)
	_exit_confirm_dialog = dialog

func request_exit() -> void:
	if _close_bot_submission():
		return
	if not _has_unsaved_deck_changes():
		back_pressed.emit()
		return
	_build_exit_confirm_dialog()
	_exit_confirm_dialog.popup_centered()

func _save_and_exit() -> void:
	if _deck.is_empty():
		_set_status_flash("Nothing to save. Discard the empty deck or keep editing.")
		return
	if _save_profile_deck():
		back_pressed.emit()

func _build_import_deck_dialog() -> void:
	if _import_deck_dialog != null and is_instance_valid(_import_deck_dialog):
		return
	var dialog := ConfirmationDialog.new()
	dialog.title = "Import Deck"
	dialog.initial_position = Window.WINDOW_INITIAL_POSITION_CENTER_PRIMARY_SCREEN
	dialog.exclusive = true
	dialog.min_size = Vector2i(560, 340)
	dialog.get_ok_button().text = "Import Deck"
	dialog.confirmed.connect(_confirm_import_shared_deck)
	add_child(dialog)
	_import_deck_dialog = dialog

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 10)
	dialog.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)

	var instructions := Label.new()
	instructions.text = "Paste an Other Gods deck share code below."
	instructions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	instructions.add_theme_font_size_override("font_size", 12)
	instructions.modulate = Color(0.82, 0.84, 0.9)
	box.add_child(instructions)

	_import_deck_text_edit = TextEdit.new()
	_import_deck_text_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_import_deck_text_edit.custom_minimum_size = Vector2(520, 220)
	_import_deck_text_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_import_deck_text_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_import_deck_text_edit)

func _build_send_friend_dialog() -> void:
	if _send_friend_dialog != null and is_instance_valid(_send_friend_dialog):
		return
	var dialog := ConfirmationDialog.new()
	dialog.title = "Send Deck"
	dialog.initial_position = Window.WINDOW_INITIAL_POSITION_CENTER_PRIMARY_SCREEN
	dialog.exclusive = true
	dialog.min_size = Vector2i(420, 180)
	dialog.get_ok_button().text = "Send Deck"
	dialog.confirmed.connect(_confirm_send_deck_to_friend)
	add_child(dialog)
	_send_friend_dialog = dialog

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 10)
	dialog.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)

	var instructions := Label.new()
	instructions.text = "Choose a friend to receive this deck."
	instructions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(instructions)

	_send_friend_option = OptionButton.new()
	_send_friend_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(_send_friend_option)

# ── collection grid ────────────────────────────────────────────────
func _refresh_grid() -> void:
	# Account updates and layout changes can request several refreshes in one
	# frame. Build only the final state once those changes have been applied.
	if _grid_refresh_queued:
		return
	_grid_refresh_queued = true
	call_deferred("_rebuild_grid")

func _rebuild_grid() -> void:
	# Settle the tile dimensions before building; any layout-triggered rebuild
	# request is already covered by this pending refresh.
	_update_collection_layout()
	_grid_refresh_queued = false
	_count_badges.clear()
	_collection_card_roots.clear()
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()

	var total_items := _current_grid_total()
	var total_pages := _page_count(total_items)
	_current_page = clampi(_current_page, 0, total_pages - 1)

	var start_index := _current_page * _page_size()
	var end_index := mini(start_index + _page_size(), total_items)
	if _collection_mode == COLLECTION_MODE_SAVED_DECKS:
		for idx in range(start_index, end_index):
			if idx == 0:
				_grid.add_child(_make_new_deck_cover())
				continue
			var deck_idx := idx - 1
			if deck_idx >= 0 and deck_idx < _saved_decks_cache.size():
				_grid.add_child(_make_saved_deck_cover(_saved_decks_cache[deck_idx]))
	else:
		for idx in range(start_index, end_index):
			var card: Card = _filtered_cards_cache[idx]
			_grid.add_child(_make_card_item(card))

	_update_pagination_controls(total_items)
	if _collection_mode == COLLECTION_MODE_CARDS:
		_update_count_badges()

func _matches_filter(card: Card) -> bool:
	if card.is_single_player_card:
		return false
	if card is ActiveGodCard and not _filters.has("Active Gods"):
		return false

	if _faction_filter != "All" and card.culture != _faction_filter:
		return false
	if not _matches_level_filter(card):
		return false
	if not _matches_search_query(card):
		return false
	return _matches_type_filter(card)

func _matches_type_filter(card: Card) -> bool:
	if _filters.is_empty():
		return true
	for filter_name in _filters:
		match filter_name:
			"Gods":
				if card.is_god:
					return true
			"Active Gods":
				if card is ActiveGodCard:
					return true
			"Powers":
				if card.is_power and not card.is_god:
					return true
			"Legendaries":
				if card.is_legendary and not card.is_god:
					return true
			"Creatures":
				if card.card_type == Card.CardType.CREATURE and not card.is_god:
					return true
			"Equipment":
				if card.card_type == Card.CardType.EQUIPMENT:
					return true
			"Charms":
				if card.card_type == Card.CardType.CHARM:
					return true
			"Spells":
				if card.card_type == Card.CardType.SPELL:
					return true
			"Structures":
				if card.card_type == Card.CardType.STRUCTURE:
					return true
			"Hexes":
				if card.card_type == Card.CardType.HEX:
					return true
	return false

func _matches_level_filter(card: Card) -> bool:
	if _level_filter == LEVEL_FILTER_ANY:
		return true
	if _level_filter == "5+":
		return int(card.level) >= 5
	return int(card.level) == int(_level_filter)

func _matches_search_query(card: Card) -> bool:
	if _search_query.is_empty():
		return true

	var search_key := _to_search_key(_search_query)
	if search_key.is_empty():
		return true

	if _to_search_key(card.get_normalized_card_name()).contains(search_key):
		return true
	if _to_search_key(card.get_ascii_card_name()).contains(search_key):
		return true
	if _to_search_key(_get_type_label(card)).contains(search_key):
		return true
	if _to_search_key(card.culture).contains(search_key):
		return true

	for card_type: String in CardSubtypes.visible_subtypes(card.card_types):
		if _to_search_key(card_type).contains(search_key):
			return true

	if _to_search_key(card.ability_text).contains(search_key):
		return true

	return false

func _get_card_stat_summary_parts(card: Card, include_level: bool = true, include_cost: bool = true) -> Array[String]:
	var stat_parts: Array[String] = []
	if card == null:
		return stat_parts

	if include_level and not card.is_god and card.level > 0:
		stat_parts.append("LVL:%d" % card.level)

	if card.card_type == Card.CardType.CREATURE and not card.is_god:
		stat_parts.append("STR:%d" % card.strength)
		stat_parts.append("RES:%d" % card.resilience)
		stat_parts.append("SPD:%d" % card.speed)
	elif card.card_type == Card.CardType.STRUCTURE:
		stat_parts.append("RES:%d" % card.resilience)
	elif card.card_type == Card.CardType.EQUIPMENT:
		if card.strength_modifier != 0:
			stat_parts.append("STR %+d" % card.strength_modifier)
		if card.resilience_modifier != 0:
			stat_parts.append("RES %+d" % card.resilience_modifier)
		if card.speed_modifier != 0:
			stat_parts.append("SPD %+d" % card.speed_modifier)
	elif card.card_type in [Card.CardType.SPELL, Card.CardType.HEX, Card.CardType.CHARM]:
		stat_parts.append("SPD:%d" % card.speed)

	if include_cost and card.has_listed_play_costs():
		stat_parts.append("Cost: " + BaseCard.apply_cost_symbols(card.get_cost_shorthand(), 14))

	return stat_parts

func _make_collection_hover_stat_label(text: String, alignment: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.78))
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.82))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _make_collection_hover_stat_box(text: String) -> Control:
	if text == "":
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return spacer

	var box := PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box_style := StyleBoxFlat.new()
	box_style.bg_color = Color(0.03, 0.05, 0.09, 0.92)
	box_style.border_color = Color(0.92, 0.84, 0.52, 0.95)
	box_style.corner_radius_top_left = 4
	box_style.corner_radius_top_right = 4
	box_style.corner_radius_bottom_left = 4
	box_style.corner_radius_bottom_right = 4
	box_style.content_margin_left = 4
	box_style.content_margin_right = 4
	box_style.content_margin_top = 2
	box_style.content_margin_bottom = 2
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		box_style.set_border_width(side as Side, 1)
	box.add_theme_stylebox_override("panel", box_style)
	box.add_child(_make_collection_hover_stat_label(text, HORIZONTAL_ALIGNMENT_CENTER))
	return box

func _make_collection_hover_level_badge(card: Card) -> Control:
	var badge := _make_level_badge(card, 14.0, false)
	if badge == null:
		return null
	badge.name = "HoverLevelBadge"
	badge.visible = false
	badge.anchor_left = 0
	badge.anchor_right = 0
	badge.anchor_top = 0
	badge.anchor_bottom = 0
	badge.offset_left = 0
	badge.offset_top = 0
	badge.offset_right = badge.offset_left + badge.custom_minimum_size.x
	badge.offset_bottom = badge.offset_top + badge.custom_minimum_size.y
	return badge

func _make_collection_hover_stats_strip(card: Card) -> Control:
	if card == null:
		return null

	var left_text := ""
	var center_text := ""
	var right_text := ""
	match card.card_type:
		Card.CardType.CREATURE:
			if not card.is_god:
				left_text = "STR:%d" % card.strength
				center_text = "RES:%d" % card.resilience
				right_text = "SPD:%d" % card.speed
		Card.CardType.STRUCTURE:
			center_text = "RES:%d" % card.resilience
		Card.CardType.SPELL, Card.CardType.HEX, Card.CardType.CHARM:
			right_text = "SPD:%d" % card.speed
		Card.CardType.EQUIPMENT:
			if card.strength_modifier != 0:
				left_text = "STR %+d" % card.strength_modifier
			if card.resilience_modifier != 0:
				center_text = "RES %+d" % card.resilience_modifier
			if card.speed_modifier != 0:
				right_text = "SPD %+d" % card.speed_modifier

	if left_text == "" and center_text == "" and right_text == "":
		return null

	var strip := PanelContainer.new()
	strip.name = "HoverStatsStrip"
	strip.visible = false
	strip.anchor_left = 0
	strip.anchor_right = 1
	strip.anchor_top = 1
	strip.anchor_bottom = 1
	strip.offset_left = 6
	strip.offset_right = -6
	strip.offset_top = -64
	strip.offset_bottom = -42
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_theme_stylebox_override("panel", StyleBoxEmpty.new())

	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(row)
	row.add_child(_make_collection_hover_stat_box(left_text))
	row.add_child(_make_collection_hover_stat_box(center_text))
	row.add_child(_make_collection_hover_stat_box(right_text))
	return strip

func _to_search_key(value: String) -> String:
	return CardCatalogScript.to_lookup_key(str(value))

func _make_level_badge(card: Card, symbol_size: float = 12.0, compact: bool = false) -> Control:
	if card == null:
		return null
	var visible_level := maxi(1, int(card.level))
	var badge := PanelContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var horizontal_padding := 6.0 if compact else 8.0
	var vertical_padding := 4.0 if compact else 5.0
	badge.custom_minimum_size = Vector2(symbol_size * float(visible_level) + horizontal_padding * 2.0, symbol_size + vertical_padding * 2.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.14, 0.92)
	style.border_color = Color(0.72, 0.84, 1.0, 0.96)
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_left = 6
	style.corner_radius_bottom_right = 6
	style.content_margin_left = horizontal_padding
	style.content_margin_right = horizontal_padding
	style.content_margin_top = vertical_padding
	style.content_margin_bottom = vertical_padding
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		style.set_border_width(side, 1)
	badge.add_theme_stylebox_override("panel", style)
	badge.tooltip_text = "Level: %d" % card.level if int(card.level) > 0 else "Culture: %s" % str(card.culture)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	badge.add_child(center)

	var symbols := LevelSymbolRowScript.new()
	symbols.setup(
		visible_level,
		symbol_size,
		Color(1.0, 0.96, 0.78),
		LevelSymbolRowScript.get_symbol_texture_for_card(card)
	)
	symbols.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(symbols)
	return badge

func _refresh_preview_level_badge(card: Card) -> void:
	if _prev_art == null or not is_instance_valid(_prev_art):
		return
	for child in _prev_art.get_children():
		if child != null and child.name == "PreviewLevelBadge":
			_prev_art.remove_child(child)
			child.queue_free()
	var badge := _make_level_badge(card, 12.0, false)
	if badge == null:
		return
	badge.name = "PreviewLevelBadge"
	badge.anchor_left = 0
	badge.anchor_right = 0
	badge.anchor_top = 0
	badge.anchor_bottom = 0
	badge.offset_left = 0
	badge.offset_top = -badge.custom_minimum_size.y * 0.5
	badge.offset_right = badge.offset_left + badge.custom_minimum_size.x
	badge.offset_bottom = badge.offset_top + badge.custom_minimum_size.y
	_prev_art.add_child(badge)

func _make_card_item(card: Card) -> Control:
	var root := Control.new()
	root.custom_minimum_size = _card_size
	root.size = _card_size
	root.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	root.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	_collection_card_roots[card.card_name] = root
	var unavailable_reason := _get_card_unavailable_reason(card)
	var is_unavailable := not unavailable_reason.is_empty()
	root.set_meta("is_unavailable", is_unavailable)
	if is_unavailable:
		root.tooltip_text = unavailable_reason
		root.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN
	var unavailable_badge_text := _get_card_unavailable_badge_text(card)

	var selection_backlight := Panel.new()
	selection_backlight.name = "SelectionBacklight"
	selection_backlight.visible = false
	selection_backlight.anchor_left = 0
	selection_backlight.anchor_right = 1
	selection_backlight.anchor_top = 0
	selection_backlight.anchor_bottom = 1
	selection_backlight.offset_left = -4
	selection_backlight.offset_right = 4
	selection_backlight.offset_top = -4
	selection_backlight.offset_bottom = -COLLECTION_ADD_FOOTER_HEIGHT + 4
	selection_backlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var backlight_style := StyleBoxFlat.new()
	backlight_style.bg_color = Color(1.0, 0.86, 0.22, 0.18)
	backlight_style.border_color = Color(1.0, 0.86, 0.22, 0.0)
	backlight_style.shadow_color = Color(1.0, 0.82, 0.28, 0.85)
	backlight_style.shadow_size = 22
	backlight_style.shadow_offset = Vector2.ZERO
	backlight_style.corner_radius_top_left = 5
	backlight_style.corner_radius_top_right = 5
	backlight_style.corner_radius_bottom_left = 5
	backlight_style.corner_radius_bottom_right = 5
	selection_backlight.add_theme_stylebox_override("panel", backlight_style)
	root.add_child(selection_backlight)

	var card_body := Control.new()
	card_body.name = "CardBody"
	card_body.anchor_left = 0
	card_body.anchor_right = 1
	card_body.anchor_top = 0
	card_body.anchor_bottom = 1
	card_body.offset_bottom = -COLLECTION_ADD_FOOTER_HEIGHT
	card_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(card_body)

	# Border / background
	var bg := Panel.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tc := _get_type_color(card)
	var sty := StyleBoxFlat.new()
	sty.bg_color = tc.darkened(0.75)
	sty.border_color = tc
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		sty.set_border_width(side as Side, 2)
	sty.corner_radius_top_left    = 4; sty.corner_radius_top_right    = 4
	sty.corner_radius_bottom_left = 4; sty.corner_radius_bottom_right = 4
	bg.add_theme_stylebox_override("panel", sty)
	card_body.add_child(bg)

	# Art
	var selected_art_path := _get_selected_art_path(card)
	if selected_art_path != "":
		var tex := _get_card_art_texture(selected_art_path)
		if tex:
			var art := TextureRect.new()
			art.texture      = tex
			art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			art.expand_mode  = TextureRect.EXPAND_IGNORE_SIZE
			art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			art.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card_body.add_child(art)

	# Name bar (bottom 22%)
	var name_bg := ColorRect.new()
	name_bg.name = "NameBar"
	name_bg.color = Color(0.0, 0.0, 0.0, 0.80)
	name_bg.anchor_left = 0; name_bg.anchor_right = 1
	name_bg.anchor_top  = 1; name_bg.anchor_bottom = 1
	name_bg.offset_top  = -42; name_bg.offset_bottom = 0
	name_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_bg.visible = not card.is_god
	name_bg.set_meta("hover_only", card.is_god)

	var name_lbl := Label.new()
	name_lbl.name = "NameLabel"
	name_lbl.add_theme_font_size_override("font_size", 15 if card.is_god else 13)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.vertical_alignment   = VERTICAL_ALIGNMENT_CENTER
	name_lbl.autowrap_mode        = TextServer.AUTOWRAP_WORD_SMART
	name_lbl.anchor_left  = 0; name_lbl.anchor_right  = 1
	name_lbl.anchor_top   = 1; name_lbl.anchor_bottom = 1
	name_lbl.offset_top   = -42; name_lbl.offset_bottom = 0
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.text = card.get_display_name_for_control(name_lbl)
	name_lbl.visible = not card.is_god
	name_lbl.set_meta("hover_only", card.is_god)
	card_body.add_child(name_bg)
	card_body.add_child(name_lbl)

	# Type badge (top-left)
	var type_label := _get_type_label(card)
	if CardDetailContentBuilder.is_display_type_label(type_label):
		var type_lbl := Label.new()
		type_lbl.name = "TypeLabel"
		type_lbl.text = type_label
		type_lbl.add_theme_font_size_override("font_size", 10)
		type_lbl.add_theme_color_override("font_color", tc)
		type_lbl.offset_left = 4
		type_lbl.offset_top = 4
		type_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_body.add_child(type_lbl)

	# Cost badge (top-right)
	if card.has_listed_play_costs():
		card_body.add_child(_make_collection_cost_badge(card))

	var hover_level_badge := _make_collection_hover_level_badge(card)
	if hover_level_badge != null:
		card_body.add_child(hover_level_badge)

	var hover_stats_strip := _make_collection_hover_stats_strip(card)
	if hover_stats_strip != null:
		card_body.add_child(hover_stats_strip)

	# Count badge (bottom-right, overlaid on name bar)
	if not card.is_god:
		var count_lbl := Label.new()
		count_lbl.text = ""
		count_lbl.add_theme_font_size_override("font_size", 14)
		count_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.3))
		count_lbl.anchor_right  = 1; count_lbl.anchor_left  = 1
		count_lbl.anchor_bottom = 1; count_lbl.anchor_top   = 1
		count_lbl.offset_left   = -72; count_lbl.offset_right  = -4
		count_lbl.offset_top    = -36; count_lbl.offset_bottom = -4
		count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		count_lbl.clip_text = true
		count_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_body.add_child(count_lbl)
		_count_badges[card.card_name] = count_lbl

	# Dim overlay (filled when at max copies)
	var dim := ColorRect.new()
	dim.name  = "DimOverlay"
	dim.color = Color(0.0, 0.0, 0.0, 0.0)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_body.add_child(dim)

	var unavailable_overlay := ColorRect.new()
	unavailable_overlay.name = "UnavailableOverlay"
	unavailable_overlay.color = Color(0.05, 0.0, 0.0, 0.62) if is_unavailable else Color(0.0, 0.0, 0.0, 0.0)
	if is_unavailable:
		# Illegal cards look normal until hovered; the red wash fades in there.
		unavailable_overlay.modulate.a = 0.0
	unavailable_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	unavailable_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_body.add_child(unavailable_overlay)

	var selection_dim := ColorRect.new()
	selection_dim.name = "SelectionDimOverlay"
	selection_dim.color = Color(0.0, 0.0, 0.0, 0.0)
	selection_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	selection_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_body.add_child(selection_dim)

	var selection_glow := Panel.new()
	selection_glow.name = "SelectionGlow"
	selection_glow.visible = false
	selection_glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	selection_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glow_style := StyleBoxFlat.new()
	glow_style.bg_color = Color(1.0, 1.0, 1.0, 0.0)
	glow_style.border_color = Color(1.0, 0.94, 0.62, 1.0)
	glow_style.shadow_color = Color(1.0, 1.0, 1.0, 0.0)
	glow_style.shadow_size = 0
	glow_style.shadow_offset = Vector2.ZERO
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		glow_style.set_border_width(side as Side, 2)
	glow_style.corner_radius_top_left = 5
	glow_style.corner_radius_top_right = 5
	glow_style.corner_radius_bottom_left = 5
	glow_style.corner_radius_bottom_right = 5
	selection_glow.add_theme_stylebox_override("panel", glow_style)
	card_body.add_child(selection_glow)

	var art_variants := card.get_art_variant_paths()
	if art_variants.size() > 1:
		var art_variant_index := clampi(
			int(_art_variant_selections.get(card.card_name, 0)),
			0,
			art_variants.size() - 1
		)
		var art_btn := Button.new()
		art_btn.name = "ArtVariantButton"
		art_btn.text = "🖌"
		art_btn.tooltip_text = "Switch art (%d/%d)" % [art_variant_index + 1, art_variants.size()]
		art_btn.anchor_left = 1
		art_btn.anchor_right = 1
		art_btn.anchor_top = 1
		art_btn.anchor_bottom = 1
		art_btn.offset_left = -34
		art_btn.offset_right = -6
		art_btn.offset_top = -COLLECTION_ADD_FOOTER_HEIGHT - 34
		art_btn.offset_bottom = -COLLECTION_ADD_FOOTER_HEIGHT - 6
		art_btn.custom_minimum_size = Vector2(28, 28)
		art_btn.add_theme_font_size_override("font_size", 15)
		art_btn.pressed.connect(func() -> void:
			_cycle_card_art(card)
		)
		root.add_child(art_btn)

	var unavailable_mark := Label.new()
	unavailable_mark.name = "UnavailableMark"
	unavailable_mark.text = "X" if is_unavailable else ""
	unavailable_mark.visible = is_unavailable
	unavailable_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	unavailable_mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	unavailable_mark.add_theme_font_size_override("font_size", 72)
	unavailable_mark.add_theme_color_override("font_color", Color(1.0, 0.24, 0.24, 0.9))
	unavailable_mark.add_theme_color_override("font_shadow_color", Color(0.08, 0.0, 0.0, 0.85))
	unavailable_mark.add_theme_constant_override("shadow_offset_x", 2)
	unavailable_mark.add_theme_constant_override("shadow_offset_y", 2)
	unavailable_mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	unavailable_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_unavailable:
		unavailable_mark.modulate.a = 0.0
	card_body.add_child(unavailable_mark)

	if is_unavailable and not unavailable_badge_text.is_empty():
		var unavailable_band := ColorRect.new()
		unavailable_band.name = "UnavailableReasonBand"
		unavailable_band.color = Color(0.35, 0.0, 0.0, 0.88)
		unavailable_band.anchor_left = 0
		unavailable_band.anchor_right = 1
		unavailable_band.anchor_top = 1
		unavailable_band.anchor_bottom = 1
		unavailable_band.offset_left = 0
		unavailable_band.offset_right = 0
		unavailable_band.offset_top = -74
		unavailable_band.offset_bottom = -44
		unavailable_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
		unavailable_band.modulate.a = 0.0
		card_body.add_child(unavailable_band)

		var unavailable_reason_lbl := Label.new()
		unavailable_reason_lbl.name = "UnavailableReasonLabel"
		unavailable_reason_lbl.text = unavailable_badge_text
		unavailable_reason_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		unavailable_reason_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		unavailable_reason_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		unavailable_reason_lbl.add_theme_font_size_override("font_size", 10)
		unavailable_reason_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.86))
		unavailable_reason_lbl.anchor_left = 0
		unavailable_reason_lbl.anchor_right = 1
		unavailable_reason_lbl.anchor_top = 1
		unavailable_reason_lbl.anchor_bottom = 1
		unavailable_reason_lbl.offset_left = 6
		unavailable_reason_lbl.offset_right = -6
		unavailable_reason_lbl.offset_top = -74
		unavailable_reason_lbl.offset_bottom = -44
		unavailable_reason_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		unavailable_reason_lbl.modulate.a = 0.0
		card_body.add_child(unavailable_reason_lbl)

	# Active God tag
	if card.is_god:
		var active_candidate := _get_active_god_form(card)
		if active_candidate != null:
			var active_tag := PanelContainer.new()
			active_tag.mouse_filter = Control.MOUSE_FILTER_STOP
			
			active_tag.gui_input.connect(func(ev: InputEvent) -> void:
				if ev is InputEventMouseButton and ev.pressed:
					# Prevent clicking the tag from also clicking the card under it
					get_viewport().set_input_as_handled()
			)
			
			active_tag.anchor_left = 1; active_tag.anchor_right = 1
			active_tag.anchor_top = 1; active_tag.anchor_bottom = 1
			active_tag.offset_left = -64; active_tag.offset_right = -4
			active_tag.offset_top = -62; active_tag.offset_bottom = -46			
			var tag_style := StyleBoxFlat.new()
			tag_style.bg_color = Color(0.15, 0.45, 0.15, 0.9)
			tag_style.border_color = Color(0.6, 1.0, 0.6, 0.8)
			for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
				tag_style.set_border_width(side as Side, 1)
			tag_style.corner_radius_top_left = 4; tag_style.corner_radius_top_right = 4
			tag_style.corner_radius_bottom_left = 4; tag_style.corner_radius_bottom_right = 4
			active_tag.add_theme_stylebox_override("panel", tag_style)
			
			var tag_lbl := Label.new()
			tag_lbl.text = "ACTIVE GOD"
			tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tag_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			tag_lbl.add_theme_font_size_override("font_size", 8)
			tag_lbl.add_theme_color_override("font_color", Color(0.9, 1.0, 0.9))
			active_tag.add_child(tag_lbl)
			card_body.add_child(active_tag)
			
			active_tag.mouse_entered.connect(func() -> void: _show_preview(active_candidate))
			active_tag.mouse_exited.connect(func() -> void: _show_preview(card))

	var minus_btn := Button.new()
	minus_btn.name = "SelectionRemoveButton"
	minus_btn.text = "-"
	minus_btn.tooltip_text = "Remove selected card from deck"
	minus_btn.visible = false
	minus_btn.disabled = true
	minus_btn.anchor_left = 0.5
	minus_btn.anchor_right = 0.5
	minus_btn.anchor_top = 1
	minus_btn.anchor_bottom = 1
	minus_btn.offset_left = -40
	minus_btn.offset_right = -4
	minus_btn.offset_top = -28
	minus_btn.offset_bottom = -4
	minus_btn.custom_minimum_size = Vector2(36, 24)
	minus_btn.pressed.connect(func() -> void:
		if _editing_reinforcements:
			_remove_from_reinforcements(card.card_name)
		else:
			_remove_from_deck(card.card_name)
		_update_collection_selection_visuals()
	)
	root.add_child(minus_btn)

	var add_btn := Button.new()
	add_btn.name = "SelectionAddButton"
	add_btn.text = "+"
	add_btn.tooltip_text = "Add selected card to deck"
	add_btn.visible = false
	add_btn.disabled = true
	add_btn.anchor_left = 0.5
	add_btn.anchor_right = 0.5
	add_btn.anchor_top = 1
	add_btn.anchor_bottom = 1
	add_btn.offset_left = -18
	add_btn.offset_right = 18
	add_btn.offset_top = -28
	add_btn.offset_bottom = -4
	add_btn.custom_minimum_size = Vector2(36, 24)
	add_btn.pressed.connect(func() -> void:
		_handle_collection_card_confirm_add(card)
	)
	root.add_child(add_btn)

	var back_btn := Button.new()
	back_btn.name = "SelectionBackButton"
	back_btn.text = "Back"
	back_btn.tooltip_text = "Return deckbuilder to normal view"
	back_btn.visible = false
	back_btn.anchor_left = 0.5
	back_btn.anchor_right = 0.5
	back_btn.anchor_top = 1
	back_btn.anchor_bottom = 1
	back_btn.offset_left = 8
	back_btn.offset_right = 56
	back_btn.offset_top = -28
	back_btn.offset_bottom = -4
	back_btn.custom_minimum_size = Vector2(48, 24)
	back_btn.pressed.connect(func() -> void:
		_clear_selected_collection_card()
	)
	root.add_child(back_btn)

	# Input
	root.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			if ev.button_index == MOUSE_BUTTON_RIGHT and not _selected_collection_card_name.is_empty():
				_clear_selected_collection_card()
				get_viewport().set_input_as_handled()
				return
			if ev.button_index == MOUSE_BUTTON_LEFT \
					and not _selected_collection_card_name.is_empty() \
					and _selected_collection_card_name != card.card_name:
				_clear_selected_collection_card()
				get_viewport().set_input_as_handled()
				return
			if ev.button_index == MOUSE_BUTTON_LEFT:
				if is_unavailable:
					_set_status_flash(unavailable_reason)
					get_viewport().set_input_as_handled()
					return
				_handle_collection_card_primary_press(card, ev.global_position)
				get_viewport().set_input_as_handled()
			elif ev.button_index == MOUSE_BUTTON_RIGHT:
				if _editing_reinforcements:
					_remove_from_reinforcements(card.card_name)
				else:
					_remove_from_deck(card.card_name)
				get_viewport().set_input_as_handled()
	)
	root.mouse_entered.connect(func() -> void:
		_show_preview(card)
		_set_collection_card_overlay_state(root, true)
	)
	root.mouse_exited.connect(func() -> void:
		_set_collection_card_overlay_state(root, false)
	)
	_set_collection_card_overlay_state(root, false)
	_update_collection_card_selection_visual(root, card)

	return root

func _make_collection_cost_badge(card: Card) -> PanelContainer:
	var cost_parts := card.get_cost_shorthand_parts(0)
	var badge_width := 18
	if card.mana_cost > 0:
		badge_width += 25
	for part in cost_parts:
		badge_width += 6 + part.length() * 6
		if part.ends_with("S") or part.ends_with("D"):
			badge_width += 9
	badge_width = maxi(22, badge_width)

	var badge := PanelContainer.new()
	badge.custom_minimum_size = Vector2(badge_width, 22)
	badge.anchor_right  = 1; badge.anchor_left  = 1
	badge.anchor_top    = 0; badge.anchor_bottom = 0
	badge.offset_left   = -badge_width - 2; badge.offset_right  = -2
	badge.offset_top    = 2;   badge.offset_bottom = 24
	badge.mouse_filter  = Control.MOUSE_FILTER_IGNORE

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.25, 0.55, 0.85)
	style.content_margin_left = 4
	style.content_margin_right = 4
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	badge.add_theme_stylebox_override("panel", style)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 1)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(row)

	if card.mana_cost > 0:
		row.add_child(_make_collection_cost_label(str(card.mana_cost)))
		row.add_child(_make_collection_cost_icon(MANA_ORB_TEXTURE, 14.0))
	for part in cost_parts:
		if part.ends_with("S"):
			row.add_child(_make_collection_cost_label(part.trim_suffix("S")))
			row.add_child(_make_collection_cost_icon(BaseCard.get_sacrifice_cost_icon_texture(), 14.0))
		elif part.ends_with("D"):
			row.add_child(_make_collection_cost_label(part.trim_suffix("D")))
			row.add_child(_make_collection_cost_icon(BaseCard.get_discard_cost_icon_texture(), 14.0))
		else:
			row.add_child(_make_collection_cost_label(part))
	return badge

func _make_collection_cost_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 10 if text.length() > 3 else 11)
	label.add_theme_color_override("font_color", Color(0.6, 0.9, 1.0))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _make_collection_cost_icon(texture: Texture2D, icon_size: float) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = texture
	icon.custom_minimum_size = Vector2(icon_size, icon_size)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon

func _handle_collection_card_primary_press(card: Card, mouse_global_position: Vector2) -> void:
	_begin_collection_card_drag(card, mouse_global_position, _selected_collection_card_name == card.card_name)

func _select_collection_card(card: Card) -> void:
	if card == null:
		return
	_selected_collection_card_name = card.card_name
	_collection_drag_card = null
	_collection_drag_active = false
	_collection_drag_was_selected = false
	_cleanup_collection_card_drag_ghost()
	_show_preview(card, true)
	_update_collection_selection_visuals()

func _clear_selected_collection_card() -> void:
	if _selected_collection_card_name.is_empty():
		return
	_selected_collection_card_name = ""
	_collection_drag_card = null
	_collection_drag_active = false
	_collection_drag_was_selected = false
	_cleanup_collection_card_drag_ghost()
	_update_collection_selection_visuals()

func _get_selected_collection_card_root() -> Control:
	if _selected_collection_card_name.is_empty():
		return null
	var root := _collection_card_roots.get(_selected_collection_card_name, null) as Control
	if not is_instance_valid(root):
		return null
	return root

func _should_clear_selection_for_left_click(mouse_global_position: Vector2) -> bool:
	var selected_root := _get_selected_collection_card_root()
	if selected_root == null:
		return true
	return not Rect2(selected_root.global_position, selected_root.size).has_point(mouse_global_position)

func _begin_collection_card_drag(card: Card, mouse_global_position: Vector2, was_selected: bool) -> void:
	_collection_drag_card = card
	_collection_drag_start_pos = mouse_global_position
	_collection_drag_active = false
	_collection_drag_was_selected = was_selected
	var root := _collection_card_roots.get(card.card_name, null) as Control
	if is_instance_valid(root):
		_collection_drag_offset = mouse_global_position - root.global_position
	else:
		_collection_drag_offset = _card_size / 2.0

func _finish_collection_card_drag(mouse_global_position: Vector2) -> void:
	var card := _collection_drag_card
	var was_dragging := _collection_drag_active
	var was_selected := _collection_drag_was_selected
	_collection_drag_card = null
	_collection_drag_active = false
	_collection_drag_was_selected = false
	_cleanup_collection_card_drag_ghost()
	if card == null:
		return
	if was_dragging:
		if _is_point_in_decklist(mouse_global_position):
			var drop_zone := _get_decklist_drop_zone(mouse_global_position)
			if drop_zone == "reinforcements":
				_add_to_reinforcements(card)
			else:
				_add_to_deck(card)
			_update_collection_selection_visuals()
		return
	if was_selected:
		_handle_collection_card_confirm_add(card)
	else:
		_select_collection_card(card)

func _ensure_collection_card_drag_ghost(mouse_global_position: Vector2) -> void:
	if _collection_drag_card == null:
		return
	if is_instance_valid(_collection_drag_ghost):
		_update_collection_card_drag_ghost_position(mouse_global_position)
		return

	var root := _collection_card_roots.get(_collection_drag_card.card_name, null) as Control
	var ghost := Control.new()
	ghost.name = "CollectionCardDragGhost"
	ghost.top_level = true
	ghost.z_index = DRAG_GHOST_Z_INDEX
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.custom_minimum_size = _card_size
	ghost.size = _card_size
	ghost.modulate = Color(1.0, 1.0, 1.0, 0.88)

	if is_instance_valid(root):
		var source_body := root.get_node_or_null("CardBody") as Control
		if source_body != null:
			var body_copy := source_body.duplicate(0) as Control
			if body_copy != null:
				body_copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
				body_copy.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				ghost.add_child(body_copy)

	if ghost.get_child_count() == 0:
		var fallback := Panel.new()
		fallback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.10, 0.11, 0.16, 0.92)
		style.border_color = Color(0.95, 0.82, 0.38, 1.0)
		for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
			style.set_border_width(side as Side, 2)
		fallback.add_theme_stylebox_override("panel", style)
		ghost.add_child(fallback)

		var label := Label.new()
		label.text = _collection_drag_card.get_display_name_for_control(label)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ghost.add_child(label)

	add_child(ghost)
	_collection_drag_ghost = ghost
	_update_collection_card_drag_ghost_position(mouse_global_position)

func _update_collection_card_drag_ghost_position(mouse_global_position: Vector2) -> void:
	if not is_instance_valid(_collection_drag_ghost):
		return
	_collection_drag_ghost.global_position = mouse_global_position - _collection_drag_offset

func _cleanup_collection_card_drag_ghost() -> void:
	if is_instance_valid(_collection_drag_ghost):
		_collection_drag_ghost.queue_free()
	_collection_drag_ghost = null

func _handle_collection_card_confirm_add(card: Card) -> void:
	if card == null:
		return
	if _selected_collection_card_name != card.card_name:
		_select_collection_card(card)
		return
	_handle_collection_card_add(card)
	_update_collection_selection_visuals()

func _is_point_in_decklist(mouse_global_position: Vector2) -> bool:
	if is_instance_valid(_deck_panel) and _deck_panel.get_global_rect().has_point(mouse_global_position):
		return true
	if is_instance_valid(_deck_scroll) and _deck_scroll.get_global_rect().has_point(mouse_global_position):
		return true
	if is_instance_valid(_deck_list) and _deck_list.get_global_rect().has_point(mouse_global_position):
		return true
	return false

func _get_decklist_drop_zone(mouse_global_position: Vector2) -> String:
	if not _is_point_in_decklist(mouse_global_position):
		return ""
	if is_instance_valid(_reinforcement_section_header) \
			and mouse_global_position.y >= _reinforcement_section_header.global_position.y:
		return "reinforcements"
	return "main"

func _update_collection_selection_visuals() -> void:
	for card_name: String in _collection_card_roots:
		var root := _collection_card_roots[card_name] as Control
		if not is_instance_valid(root):
			continue
		var card := _find_template(card_name)
		if card != null:
			_update_collection_card_selection_visual(root, card)

func _update_collection_card_selection_visual(root: Control, card: Card) -> void:
	if not is_instance_valid(root) or card == null:
		return
	var selected := _selected_collection_card_name == card.card_name
	var has_selection := not _selected_collection_card_name.is_empty()
	var is_clickable := _get_card_unavailable_reason(card).is_empty()
	var active_bucket := _reinforcements if _editing_reinforcements else _deck
	var deck_count := int(active_bucket.get(card.card_name, 0))
	var combined_count := int(_deck.get(card.card_name, 0)) + int(_reinforcements.get(card.card_name, 0))
	var at_max := combined_count >= _max_copies(card)
	var can_remove := selected and deck_count > 0
	root.z_index = COLLECTION_SELECTED_CARD_Z_INDEX if selected else 0
	var card_body := root.get_node_or_null("CardBody")
	if card_body is Control:
		var selection_dim := (card_body as Control).get_node_or_null("SelectionDimOverlay")
		if selection_dim is ColorRect:
			(selection_dim as ColorRect).color = Color(0.0, 0.0, 0.0, 0.42) if has_selection and is_clickable and not selected else Color(0.0, 0.0, 0.0, 0.0)
		var selection_glow := (card_body as Control).get_node_or_null("SelectionGlow")
		if selection_glow is Panel:
			(selection_glow as Panel).visible = selected
	var selection_backlight := root.get_node_or_null("SelectionBacklight")
	if selection_backlight is Panel:
		(selection_backlight as Panel).visible = selected
	var minus_btn := root.get_node_or_null("SelectionRemoveButton")
	if minus_btn is Button:
		(minus_btn as Button).visible = can_remove
		(minus_btn as Button).disabled = not can_remove
		(minus_btn as Button).offset_left = -60
		(minus_btn as Button).offset_right = -24
	var add_btn := root.get_node_or_null("SelectionAddButton")
	if add_btn is Button:
		(add_btn as Button).visible = selected
		(add_btn as Button).disabled = not selected or not is_clickable or at_max
		if can_remove:
			(add_btn as Button).offset_left = -20
			(add_btn as Button).offset_right = 16
		else:
			(add_btn as Button).offset_left = -44
			(add_btn as Button).offset_right = -8
	var back_btn := root.get_node_or_null("SelectionBackButton")
	if back_btn is Button:
		(back_btn as Button).visible = selected
		(back_btn as Button).disabled = not selected
		if can_remove:
			(back_btn as Button).offset_left = 20
			(back_btn as Button).offset_right = 68
		else:
			(back_btn as Button).offset_left = 0
			(back_btn as Button).offset_right = 48

# ── deck panel refresh ─────────────────────────────────────────────
func _set_collection_card_overlay_state(root: Control, hovered: bool) -> void:
	if root == null or not is_instance_valid(root):
		return
	var overlays_visible := hovered or _show_collection_card_overlays
	var type_node := root.find_child("TypeLabel", true, false)
	if type_node is Control:
		(type_node as Control).visible = not overlays_visible
	var hover_level_badge := root.find_child("HoverLevelBadge", true, false)
	if hover_level_badge is Control:
		(hover_level_badge as Control).visible = overlays_visible
	var hover_stats_strip := root.find_child("HoverStatsStrip", true, false)
	if hover_stats_strip is Control:
		(hover_stats_strip as Control).visible = overlays_visible
	var name_bar := root.find_child("NameBar", true, false)
	if name_bar is Control:
		var hover_only := bool((name_bar as Control).get_meta("hover_only", false))
		(name_bar as Control).visible = hovered if hover_only else true
	var name_label := root.find_child("NameLabel", true, false)
	if name_label is Control:
		var hover_only := bool((name_label as Control).get_meta("hover_only", false))
		(name_label as Control).visible = hovered if hover_only else true
	if bool(root.get_meta("is_unavailable", false)):
		_fade_illegal_card_hover_state(root, hovered)

func _fade_illegal_card_hover_state(root: Control, hovered: bool) -> void:
	if root.has_meta("illegal_hover_tween"):
		var previous_tween := root.get_meta("illegal_hover_tween") as Tween
		previous_tween.kill()
		root.remove_meta("illegal_hover_tween")
	var overlay_alpha := 1.0 if hovered else 0.0
	var body_alpha := 0.55 if hovered else 1.0
	var targets: Array[CanvasItem] = []
	for node_name in ["UnavailableOverlay", "UnavailableMark", "UnavailableReasonBand", "UnavailableReasonLabel"]:
		var node := root.find_child(node_name, true, false)
		if node is CanvasItem and not is_equal_approx((node as CanvasItem).modulate.a, overlay_alpha):
			targets.append(node as CanvasItem)
	var card_body := root.get_node_or_null("CardBody")
	var fade_body := card_body is CanvasItem and not is_equal_approx((card_body as CanvasItem).modulate.a, body_alpha)
	if targets.is_empty() and not fade_body:
		return

	var tween := root.create_tween()
	tween.set_parallel(true)
	for target in targets:
		tween.tween_property(target, "modulate:a", overlay_alpha, ILLEGAL_CARD_FADE_DURATION)
	if fade_body:
		tween.tween_property(card_body, "modulate:a", body_alpha, ILLEGAL_CARD_FADE_DURATION)
	root.set_meta("illegal_hover_tween", tween)

func _set_show_collection_card_overlays(enabled: bool) -> void:
	if _show_collection_card_overlays == enabled:
		return
	_show_collection_card_overlays = enabled
	for root in _collection_card_roots.values():
		if root is Control and is_instance_valid(root):
			var control_root := root as Control
			var hovered := control_root.get_global_rect().has_point(get_viewport().get_mouse_position())
			_set_collection_card_overlay_state(control_root, hovered)

func _load_deck_builder_settings() -> void:
	var config := ConfigFile.new()
	if config.load(USER_SETTINGS_PATH) != OK:
		return
	_show_illegal_cards = bool(config.get_value(DECK_BUILDER_SETTINGS_SECTION, SHOW_ILLEGAL_CARDS_KEY, false))

func _save_show_illegal_cards_setting() -> void:
	var config := ConfigFile.new()
	config.load(USER_SETTINGS_PATH)
	config.set_value(DECK_BUILDER_SETTINGS_SECTION, SHOW_ILLEGAL_CARDS_KEY, _show_illegal_cards)
	var error := config.save(USER_SETTINGS_PATH)
	if error != OK:
		push_warning("Could not save deck builder show-illegal setting: %s" % str(error))

func _set_show_illegal_cards(enabled: bool) -> void:
	if _show_illegal_cards == enabled:
		return
	_show_illegal_cards = enabled
	_save_show_illegal_cards_setting()
	if not enabled and not _selected_collection_card_name.is_empty():
		var selected_card := _find_template(_selected_collection_card_name)
		if selected_card != null and not _get_card_unavailable_reason(selected_card).is_empty():
			_clear_selected_collection_card()
	_current_page = 0
	_rebuild_filtered_cards_cache()
	_refresh_collection_grid_and_layout()

func _refresh_deck_panel(rebuild_collection: bool = false, refresh_layout: bool = false) -> void:
	_submit_bot_button.disabled = _deck.is_empty()
	var reuse_visual_board := _visual_deck_view_enabled and is_instance_valid(_deck_visual_board)
	if not reuse_visual_board:
		for child in _deck_list.get_children():
			_deck_list.remove_child(child)
			child.queue_free()
		_deck_visual_board = null
		_main_deck_section_header = null
		_reinforcement_section_header = null

	var total := 0
	for card_name in _deck:
		var card := _find_template(card_name)
		if card != null:
			total += int(_deck[card_name])
	var reinforcement_total := _count_cards_in_dictionary(_reinforcements)
	if _deck_count_lbl != null:
		_deck_count_lbl.text = "%d main + %d Reinforcements" % [total, reinforcement_total]
	if _visual_deck_view_enabled:
		if reuse_visual_board:
			_main_deck_section_header.text = _get_visual_main_header_text()
			_reinforcement_section_header.text = _get_visual_reinforcement_header_text()
			_populate_visual_deck_tiles()
		else:
			_build_visual_deck_panel_contents()
		_refresh_tiamat_panel()
		_update_validation()
		if rebuild_collection:
			_rebuild_filtered_cards_cache()
			_refresh_grid()
		_update_count_badges()
		if refresh_layout:
			_queue_responsive_layout_refresh()
		call_deferred("_update_deck_scroll_nav_buttons")
		call_deferred("_layout_visual_deck_view")
		return

	# Sort: gods → creatures → spells → structures → hexes, then alphabetical
	var in_deck_filter := func(c: Card) -> bool:
		if not _deck.has(c.card_name) or _deck[c.card_name] <= 0:
			return false
		return true
	var in_deck: Array = _all_cards.filter(in_deck_filter)
	var in_deck_sort := func(a: Card, b: Card) -> bool:
		var oa := _type_order(a)
		var ob := _type_order(b)
		if oa != ob:
			return oa < ob
		return _alphabetical_card_less(a, b)
	in_deck.sort_custom(in_deck_sort)

	var main_header := Label.new()
	_main_deck_section_header = main_header
	main_header.text = "MAIN DECK"
	main_header.add_theme_font_size_override("font_size", 12)
	main_header.add_theme_color_override("font_color", Color(0.95, 0.82, 0.38))
	_deck_list.add_child(main_header)
	var last_section := ""
	for card: Card in in_deck:
		var sec := _section_name(card)
		if sec != last_section:
			last_section = sec
			var sep_lbl := Label.new()
			sep_lbl.text = sec
			sep_lbl.add_theme_font_size_override("font_size", 11)
			sep_lbl.add_theme_color_override("font_color", _get_type_color(card).lerp(Color.WHITE, 0.3))
			_deck_list.add_child(sep_lbl)
		_deck_list.add_child(_make_deck_row(card, false))

	var reinforcement_header := Label.new()
	_reinforcement_section_header = reinforcement_header
	reinforcement_header.text = "REINFORCEMENTS"
	reinforcement_header.add_theme_font_size_override("font_size", 12)
	reinforcement_header.add_theme_color_override("font_color", Color(0.48, 0.78, 1.0))
	_deck_list.add_child(reinforcement_header)
	var reinforcement_cards: Array = _all_cards.filter(func(card: Card) -> bool:
		return int(_reinforcements.get(card.card_name, 0)) > 0
	)
	reinforcement_cards.sort_custom(in_deck_sort)
	if reinforcement_cards.is_empty():
		var empty_label := Label.new()
		empty_label.text = "None"
		empty_label.modulate = Color(0.65, 0.68, 0.74)
		_deck_list.add_child(empty_label)
	else:
		last_section = ""
		for card: Card in reinforcement_cards:
			var sec := _section_name(card)
			if sec != last_section:
				last_section = sec
				var sep_lbl := Label.new()
				sep_lbl.text = sec
				sep_lbl.add_theme_font_size_override("font_size", 11)
				sep_lbl.add_theme_color_override("font_color", _get_type_color(card).lerp(Color.WHITE, 0.3))
				_deck_list.add_child(sep_lbl)
			_deck_list.add_child(_make_deck_row(card, true))

	_refresh_tiamat_panel()
	_update_validation()
	if rebuild_collection:
		_rebuild_filtered_cards_cache()
		_refresh_grid()
	_update_count_badges()
	if refresh_layout:
		_queue_responsive_layout_refresh()
	call_deferred("_update_deck_scroll_nav_buttons")

func _build_visual_deck_panel_contents() -> void:
	_deck_visual_board = null
	_deck_visual_main_grid = null
	_deck_visual_side_list = null
	_deck_visual_main_scroll = null
	_deck_visual_side_scroll = null
	_deck_visual_main_drop_area = null
	_deck_visual_side_drop_area = null

	var board := HBoxContainer.new()
	_deck_visual_board = board
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.custom_minimum_size.y = 520.0
	board.add_theme_constant_override("separation", 16)
	_deck_list.add_child(board)

	_deck_visual_main_drop_area = ReinforcementDropAreaScript.new()
	_deck_visual_main_drop_area.setup("main")
	_deck_visual_main_drop_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_visual_main_drop_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_deck_visual_main_drop_area.card_dropped.connect(_on_visual_deck_card_dropped)
	_deck_visual_main_drop_area.resized.connect(_queue_visual_deck_layout_refresh)
	board.add_child(_deck_visual_main_drop_area)

	var main_box := VBoxContainer.new()
	main_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_box.add_theme_constant_override("separation", 8)
	_deck_visual_main_drop_area.add_child(main_box)

	var main_header := Label.new()
	_main_deck_section_header = main_header
	main_header.text = _get_visual_main_header_text()
	main_header.add_theme_font_size_override("font_size", 22)
	main_header.add_theme_color_override("font_color", Color(0.95, 0.82, 0.38))
	main_box.add_child(main_header)

	var main_scroll := ScrollContainer.new()
	_deck_visual_main_scroll = main_scroll
	main_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Let the scroll area shrink before recalculating the grid's column count.
	main_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	main_scroll.resized.connect(_queue_visual_deck_layout_refresh)
	main_box.add_child(main_scroll)

	_deck_visual_main_grid = GridContainer.new()
	_deck_visual_main_grid.columns = 5
	_deck_visual_main_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_visual_main_grid.add_theme_constant_override("h_separation", 10)
	_deck_visual_main_grid.add_theme_constant_override("v_separation", 12)
	main_scroll.add_child(_deck_visual_main_grid)

	_deck_visual_side_drop_area = ReinforcementDropAreaScript.new()
	_deck_visual_side_drop_area.setup("side")
	_deck_visual_side_drop_area.custom_minimum_size = Vector2(315, 0)
	_deck_visual_side_drop_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_deck_visual_side_drop_area.card_dropped.connect(_on_visual_deck_card_dropped)
	_deck_visual_side_drop_area.resized.connect(_queue_visual_deck_layout_refresh)
	board.add_child(_deck_visual_side_drop_area)

	var side_box := VBoxContainer.new()
	side_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_box.add_theme_constant_override("separation", 8)
	_deck_visual_side_drop_area.add_child(side_box)

	var side_header := Label.new()
	_reinforcement_section_header = side_header
	side_header.text = _get_visual_reinforcement_header_text()
	side_header.add_theme_font_size_override("font_size", 22)
	side_header.add_theme_color_override("font_color", Color(0.48, 0.78, 1.0))
	side_box.add_child(side_header)

	var side_scroll := ScrollContainer.new()
	_deck_visual_side_scroll = side_scroll
	side_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_box.add_child(side_scroll)

	_deck_visual_side_list = VBoxContainer.new()
	_deck_visual_side_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_visual_side_list.add_theme_constant_override("separation", 8)
	side_scroll.add_child(_deck_visual_side_list)

	_populate_visual_deck_tiles()
	_queue_visual_deck_layout_refresh()

func _queue_visual_deck_layout_refresh() -> void:
	call_deferred("_layout_visual_deck_view")

func _get_visual_main_header_text() -> String:
	return "Main Deck  %d / %d regular" % [
		_count_regular_cards_in_current_deck(),
		MIN_REGULAR_CARDS,
	]

func _get_visual_reinforcement_header_text() -> String:
	var regular_count := _count_regular_cards_in_current_deck()
	var power_count := _count_powers_in_current_deck()
	return "Reinforcements  %d / %d" % [
		_count_cards_in_dictionary(_reinforcements),
		DeckValidatorScript.get_reinforcement_limit(regular_count, power_count),
	]

func _populate_visual_deck_tiles() -> void:
	if _deck_visual_main_grid == null or _deck_visual_side_list == null:
		return
	for child in _deck_visual_main_grid.get_children():
		_deck_visual_main_grid.remove_child(child)
		child.queue_free()
	for child in _deck_visual_side_list.get_children():
		_deck_visual_side_list.remove_child(child)
		child.queue_free()
	for card in _get_sorted_cards_in_bucket(_deck):
		var card_name := str(card.card_name)
		var tile = ReinforcementCardTileScript.new()
		tile.custom_drag_signal_enabled = true
		tile.adjust_moves_between_zones = false
		var can_add_to_main := 1 if _can_add_copy_to_visual_deck_zone(card, "main") else 0
		tile.setup(card, int(_deck.get(card_name, 0)), "main", false, can_add_to_main)
		tile.card_dropped.connect(_on_visual_deck_card_dropped)
		tile.card_adjust_requested.connect(_on_visual_deck_card_adjust_requested)
		tile.card_drag_started.connect(_on_visual_deck_card_drag_started)
		tile.mouse_entered.connect(func() -> void: _show_preview(card))
		_deck_visual_main_grid.add_child(tile)
	for card in _get_sorted_cards_in_bucket(_reinforcements):
		var card_name := str(card.card_name)
		var tile = ReinforcementCardTileScript.new()
		tile.custom_drag_signal_enabled = true
		tile.adjust_moves_between_zones = false
		var can_add_to_reinforcements := 1 if _can_add_copy_to_visual_deck_zone(card, "side") else 0
		tile.setup(card, int(_reinforcements.get(card_name, 0)), "side", true, can_add_to_reinforcements)
		tile.card_dropped.connect(_on_visual_deck_card_dropped)
		tile.card_adjust_requested.connect(_on_visual_deck_card_adjust_requested)
		tile.card_drag_started.connect(_on_visual_deck_card_drag_started)
		tile.mouse_entered.connect(func() -> void: _show_preview(card))
		_deck_visual_side_list.add_child(tile)

func _get_sorted_cards_in_bucket(bucket: Dictionary) -> Array:
	var cards: Array = _all_cards.filter(func(card: Card) -> bool:
		return int(bucket.get(card.card_name, 0)) > 0
	)
	cards.sort_custom(func(a: Card, b: Card) -> bool:
		var oa := _type_order(a)
		var ob := _type_order(b)
		if oa != ob:
			return oa < ob
		return _alphabetical_card_less(a, b)
	)
	return cards

func _can_add_copy_to_visual_deck_zone(card: Card, zone: String) -> bool:
	if card == null:
		return false
	if zone == "side" and card.is_god:
		return false
	var combined_count := int(_deck.get(card.card_name, 0)) + int(_reinforcements.get(card.card_name, 0))
	if combined_count >= _max_copies(card):
		return false
	var god := _get_selected_god_template() as GodCard
	if card is ActiveGodCard:
		return god != null and god.get_active_god_deck_role(card as ActiveGodCard) == GodCard.ACTIVE_GOD_DECK_ROLE_ALLOWED
	if god != null and not card.is_god and not _is_card_compatible_with_selected_god(card, god):
		return false
	if zone == "main":
		if card.is_god:
			return _can_add_god_to_current_deck(card)
		if card.is_power:
			return _can_add_power_to_current_deck(card)
	return true

func _on_visual_deck_card_dropped(card_name: String, from_zone: String, to_zone: String) -> void:
	card_name = card_name.strip_edges()
	if card_name.is_empty() or from_zone == to_zone:
		return
	var card := _find_template(card_name)
	if card == null:
		return
	_move_one_card_between_deck_sections(card, from_zone == "side", to_zone == "side")

func _on_visual_deck_card_adjust_requested(card_name: String, source_zone: String, direction: int) -> void:
	var card := _find_template(card_name)
	if direction < 0:
		if source_zone == "side":
			_remove_from_reinforcements(card_name)
		else:
			_remove_from_deck(card_name)
		return
	if card == null:
		return
	if source_zone == "side":
		_add_to_reinforcements(card)
	else:
		_add_to_deck(card)

func _on_visual_deck_card_drag_started(card_name: String, source_zone: String, mouse_global_position: Vector2) -> void:
	var card := _find_template(card_name)
	if card == null:
		return
	_visual_deck_drag_card = card
	_visual_deck_drag_source_zone = source_zone
	_visual_deck_drag_start_pos = mouse_global_position
	_visual_deck_drag_active = false
	_visual_deck_drag_offset = Vector2(86, 118) if source_zone == "main" else Vector2(125, 31)

func _try_handle_visual_deck_card_drag_input(event: InputEvent) -> bool:
	if _visual_deck_drag_card == null:
		return false
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if motion.global_position.distance_to(_visual_deck_drag_start_pos) >= COLLECTION_DRAG_THRESHOLD:
			_visual_deck_drag_active = true
		if _visual_deck_drag_active:
			_ensure_visual_deck_drag_ghost(motion.global_position)
			return true
		return false
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_LEFT and not mouse_event.pressed:
			_finish_visual_deck_card_drag(mouse_event.global_position)
			return true
	return false

func _finish_visual_deck_card_drag(mouse_global_position: Vector2) -> void:
	var card := _visual_deck_drag_card
	var source_zone := _visual_deck_drag_source_zone
	var was_dragging := _visual_deck_drag_active
	_visual_deck_drag_card = null
	_visual_deck_drag_source_zone = ""
	_visual_deck_drag_active = false
	_cleanup_visual_deck_drag_ghost()
	if card == null or not was_dragging:
		return
	var target_zone := _get_visual_deck_drop_zone(mouse_global_position)
	if target_zone.is_empty() or target_zone == source_zone:
		return
	_on_visual_deck_card_dropped(card.card_name, source_zone, target_zone)

func _get_visual_deck_drop_zone(mouse_global_position: Vector2) -> String:
	if _deck_visual_main_drop_area != null \
			and is_instance_valid(_deck_visual_main_drop_area) \
			and (_deck_visual_main_drop_area as Control).get_global_rect().has_point(mouse_global_position):
		return "main"
	if _deck_visual_side_drop_area != null \
			and is_instance_valid(_deck_visual_side_drop_area) \
			and (_deck_visual_side_drop_area as Control).get_global_rect().has_point(mouse_global_position):
		return "side"
	return ""

func _ensure_visual_deck_drag_ghost(mouse_global_position: Vector2) -> void:
	if _visual_deck_drag_card == null:
		return
	if is_instance_valid(_visual_deck_drag_ghost):
		_update_visual_deck_drag_ghost_position(mouse_global_position)
		return
	var compact := _visual_deck_drag_source_zone == "side"
	var ghost := PanelContainer.new()
	ghost.name = "VisualDeckCardDragGhost"
	ghost.top_level = true
	ghost.z_index = DRAG_GHOST_Z_INDEX
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.modulate = Color(1.0, 1.0, 1.0, 0.88)
	ghost.custom_minimum_size = Vector2(172, 236) if not compact else Vector2(250, 62)
	ghost.size = ghost.custom_minimum_size
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.065, 0.08, 0.96)
	style.border_color = Color(0.38, 0.58, 0.82, 1.0) if not compact else Color(0.78, 0.62, 0.30, 1.0)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		style.set_border_width(side as Side, 2)
	ghost.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	ghost.add_child(box)
	var title := Label.new()
	title.text = _visual_deck_drag_card.get_display_name_for_control(title)
	title.clip_text = true
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var art := TextureRect.new()
	art.custom_minimum_size = Vector2(154, 172) if not compact else Vector2(220, 38)
	art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var art_path := _get_selected_art_path(_visual_deck_drag_card)
	if not art_path.is_empty():
		art.texture = _get_card_art_texture(art_path)
	box.add_child(art)
	add_child(ghost)
	_visual_deck_drag_ghost = ghost
	_update_visual_deck_drag_ghost_position(mouse_global_position)

func _update_visual_deck_drag_ghost_position(mouse_global_position: Vector2) -> void:
	if not is_instance_valid(_visual_deck_drag_ghost):
		return
	_visual_deck_drag_ghost.global_position = mouse_global_position - _visual_deck_drag_offset

func _cleanup_visual_deck_drag_ghost() -> void:
	if is_instance_valid(_visual_deck_drag_ghost):
		_visual_deck_drag_ghost.queue_free()
	_visual_deck_drag_ghost = null

func _layout_visual_deck_view() -> void:
	if not is_instance_valid(_deck_visual_board):
		return
	var available_height := 520.0
	if is_instance_valid(_deck_scroll) and _deck_scroll.size.y > 0.0:
		available_height = maxf(360.0, _deck_scroll.size.y - 28.0)
	if _deck_visual_board != null and is_instance_valid(_deck_visual_board):
		_deck_visual_board.custom_minimum_size.y = available_height
	if _deck_visual_main_drop_area != null and is_instance_valid(_deck_visual_main_drop_area):
		(_deck_visual_main_drop_area as Control).custom_minimum_size.y = available_height
	if _deck_visual_side_drop_area != null and is_instance_valid(_deck_visual_side_drop_area):
		(_deck_visual_side_drop_area as Control).custom_minimum_size.y = available_height
	if _deck_visual_main_scroll != null and is_instance_valid(_deck_visual_main_scroll):
		_deck_visual_main_scroll.custom_minimum_size.y = maxf(260.0, available_height - 54.0)
	if _deck_visual_side_scroll != null and is_instance_valid(_deck_visual_side_scroll):
		_deck_visual_side_scroll.custom_minimum_size.y = maxf(260.0, available_height - 54.0)
	var available_width := 0.0
	if _deck_visual_main_scroll != null and is_instance_valid(_deck_visual_main_scroll):
		available_width = _deck_visual_main_scroll.size.x
		available_width -= _deck_visual_main_scroll.get_v_scroll_bar().get_combined_minimum_size().x
	if available_width <= 0.0 and _deck_visual_main_drop_area != null and is_instance_valid(_deck_visual_main_drop_area):
		available_width = _deck_visual_main_drop_area.size.x
	if available_width <= 0.0 and is_instance_valid(_deck_scroll):
		var side_width := 315.0
		if _deck_visual_side_drop_area != null and is_instance_valid(_deck_visual_side_drop_area):
			side_width = maxf(side_width, (_deck_visual_side_drop_area as Control).get_combined_minimum_size().x)
		available_width = maxf(0.0, _deck_scroll.size.x - side_width - 32.0)
	if available_width <= 0.0:
		return
	var tile_width := 182.0
	var desired_columns := clampi(int(floor((available_width + 10.0) / tile_width)), 1, 12)
	_deck_visual_main_grid.columns = desired_columns

func _refresh_tiamat_panel() -> void:
	if _tiamat_panel == null or _tiamat_rows == null or _tiamat_hint_lbl == null:
		return
	var show_panel := _deck_uses_tiamat() or _has_any_tiamat_slot_cards()
	_tiamat_panel.visible = show_panel
	if not show_panel:
		return

	for child in _tiamat_rows.get_children():
		_tiamat_rows.remove_child(child)
		child.queue_free()

	if _deck_uses_tiamat():
		if _tiamat_assignment_slot_index >= 0:
			_tiamat_hint_lbl.text = "Slot %d selected. Click Ancient Demon or Dragon cards in the collection to assign them here." % [_tiamat_assignment_slot_index + 1]
		else:
			_tiamat_hint_lbl.text = "Select a slot, then click Ancient Demon or Dragon cards in the collection to add them. Each slot may hold up to 6 total levels."
	else:
		_tiamat_hint_lbl.text = "These saved Matriarch slots only apply while Tiamat is your god."

	for slot_index in range(_tiamat_slots.size()):
		var slot_cards: Array = _tiamat_slots[slot_index]
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 2)
		_tiamat_rows.add_child(row)

		var header := HBoxContainer.new()
		header.add_theme_constant_override("separation", 4)
		row.add_child(header)

		var slot_label := Label.new()
		slot_label.text = "Slot %d  Lv %d/%d" % [
			slot_index + 1,
			_get_tiamat_slot_level_total(slot_index),
			TiamatScript.MAX_SLOT_LEVEL_TOTAL
		]
		slot_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot_label.add_theme_font_size_override("font_size", 10)
		header.add_child(slot_label)

		var select_btn := Button.new()
		select_btn.text = "Selected" if _tiamat_assignment_slot_index == slot_index else "Select"
		select_btn.custom_minimum_size = Vector2(64, 22)
		select_btn.disabled = not _deck_uses_tiamat()
		select_btn.pressed.connect(func() -> void:
			_tiamat_assignment_slot_index = -1 if _tiamat_assignment_slot_index == slot_index else slot_index
			_refresh_deck_panel(false, false)
		)
		header.add_child(select_btn)

		var clear_btn := Button.new()
		clear_btn.text = "Clear"
		clear_btn.custom_minimum_size = Vector2(52, 22)
		clear_btn.disabled = slot_cards.is_empty()
		clear_btn.pressed.connect(func() -> void:
			_tiamat_slots[slot_index].clear()
			if _tiamat_assignment_slot_index == slot_index and _tiamat_slots[slot_index].is_empty():
				_tiamat_assignment_slot_index = -1
			_refresh_deck_panel(false, false)
		)
		header.add_child(clear_btn)

		if slot_cards.is_empty():
			var empty_label := Label.new()
			empty_label.text = "Empty"
			empty_label.add_theme_font_size_override("font_size", 10)
			empty_label.modulate = Color(0.7, 0.7, 0.7)
			row.add_child(empty_label)
			continue

		for card_name in slot_cards:
			var entry := HBoxContainer.new()
			entry.add_theme_constant_override("separation", 4)
			row.add_child(entry)

			var entry_label := Label.new()
			entry_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			entry_label.add_theme_font_size_override("font_size", 10)
			var card := _find_template(card_name)
			var card_level := card.level if card != null else 0
			entry_label.text = "%s (Lv %d)" % [card_name, card_level]
			entry.add_child(entry_label)

			var remove_btn := Button.new()
			remove_btn.text = "-"
			remove_btn.custom_minimum_size = Vector2(24, 20)
			remove_btn.pressed.connect(func() -> void:
				_remove_tiamat_slot_card(slot_index, card_name)
			)
			entry.add_child(remove_btn)

func _make_deck_row(card: Card, is_reinforcement: bool = false) -> Control:
	var card_bucket := _reinforcements if is_reinforcement else _deck
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.custom_minimum_size.y = 34.0
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.gui_input.connect(func(event: InputEvent) -> void:
		_on_deck_row_gui_input(event, card, is_reinforcement, row)
	)

	var dot := ColorRect.new()
	dot.custom_minimum_size = Vector2(11, 11)
	dot.color = _get_type_color(card)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(dot)

	var name_lbl := Label.new()
	name_lbl.add_theme_font_size_override("font_size", 16)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.clip_text = true
	name_lbl.text = card.get_display_name_for_control(name_lbl)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(name_lbl)

	var legendary_lbl := Label.new()
	legendary_lbl.text = "L" if card.is_legendary else ""
	legendary_lbl.add_theme_font_size_override("font_size", 14)
	legendary_lbl.add_theme_color_override("font_color", Color(0.95, 0.82, 0.28))
	legendary_lbl.custom_minimum_size.x = 18
	legendary_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	legendary_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(legendary_lbl)

	var cnt_lbl := Label.new()
	cnt_lbl.text = "×%d" % int(card_bucket.get(card.card_name, 0))
	cnt_lbl.add_theme_font_size_override("font_size", 14)
	cnt_lbl.add_theme_color_override("font_color", Color(0.9, 0.9, 0.4))
	cnt_lbl.custom_minimum_size.x = 42
	cnt_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cnt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(cnt_lbl)

	var minus := Button.new()
	minus.text = "−"
	minus.custom_minimum_size = Vector2(32, 28)
	minus.pressed.connect(func() -> void:
		if is_reinforcement:
			_remove_from_reinforcements(card.card_name)
		else:
			_remove_from_deck(card.card_name)
	)
	row.add_child(minus)

	var plus := Button.new()
	plus.text = "+"
	plus.custom_minimum_size = Vector2(32, 28)
	plus.pressed.connect(func() -> void:
		if is_reinforcement:
			_add_to_reinforcements(card)
		else:
			_add_to_deck(card)
	)
	row.add_child(plus)

	row.mouse_entered.connect(func() -> void: _show_preview(card))

	return row

func _on_deck_row_gui_input(event: InputEvent, card: Card, is_reinforcement: bool, row: Control) -> void:
	if card == null:
		return
	var mouse_event := event as InputEventMouseButton
	if mouse_event != null and mouse_event.button_index == MOUSE_BUTTON_LEFT:
		if mouse_event.pressed:
			_begin_deck_row_drag(card, is_reinforcement, mouse_event.global_position, row)
			accept_event()
		else:
			_finish_deck_row_drag(mouse_event.global_position)
			accept_event()

func _begin_deck_row_drag(card: Card, from_reinforcements: bool, mouse_global_position: Vector2, row: Control) -> void:
	_deck_row_drag_card = card
	_deck_row_drag_from_reinforcements = from_reinforcements
	_deck_row_drag_start_pos = mouse_global_position
	_deck_row_drag_active = false
	_deck_row_drag_offset = mouse_global_position - row.global_position if is_instance_valid(row) else Vector2(16, 16)

func _finish_deck_row_drag(mouse_global_position: Vector2) -> void:
	var card := _deck_row_drag_card
	var was_dragging := _deck_row_drag_active
	var from_reinforcements := _deck_row_drag_from_reinforcements
	_deck_row_drag_card = null
	_deck_row_drag_active = false
	_deck_row_drag_from_reinforcements = false
	_cleanup_deck_row_drag_ghost()
	if card == null or not was_dragging:
		return
	var drop_zone := _get_decklist_drop_zone(mouse_global_position)
	if drop_zone == "":
		return
	var to_reinforcements := drop_zone == "reinforcements"
	if to_reinforcements == from_reinforcements:
		return
	_move_one_card_between_deck_sections(card, from_reinforcements, to_reinforcements)

func _move_one_card_between_deck_sections(card: Card, from_reinforcements: bool, to_reinforcements: bool) -> void:
	if card == null or from_reinforcements == to_reinforcements:
		return
	if to_reinforcements:
		if card.is_god:
			_set_status_flash("Gods cannot be moved to Reinforcements.")
			return
		if int(_deck.get(card.card_name, 0)) <= 0:
			return
		_push_current_deck_undo_state()
		_deck[card.card_name] = int(_deck.get(card.card_name, 0)) - 1
		if int(_deck[card.card_name]) <= 0:
			_deck.erase(card.card_name)
		_reinforcements[card.card_name] = int(_reinforcements.get(card.card_name, 0)) + 1
		if not _deck_uses_tiamat():
			_clear_tiamat_slots()
		_refresh_deck_panel(_deck_change_needs_collection_rebuild(card), false)
		return
	if int(_reinforcements.get(card.card_name, 0)) <= 0:
		return
	_push_current_deck_undo_state()
	_reinforcements[card.card_name] = int(_reinforcements.get(card.card_name, 0)) - 1
	if int(_reinforcements[card.card_name]) <= 0:
		_reinforcements.erase(card.card_name)
	_deck[card.card_name] = int(_deck.get(card.card_name, 0)) + 1
	_refresh_deck_panel(_deck_change_needs_collection_rebuild(card), false)

func _ensure_deck_row_drag_ghost(mouse_global_position: Vector2) -> void:
	if _deck_row_drag_card == null:
		return
	if is_instance_valid(_deck_row_drag_ghost):
		_update_deck_row_drag_ghost_position(mouse_global_position)
		return
	var ghost := PanelContainer.new()
	ghost.name = "DeckRowDragGhost"
	ghost.top_level = true
	ghost.z_index = DRAG_GHOST_Z_INDEX
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.modulate = Color(1.0, 1.0, 1.0, 0.88)
	ghost.custom_minimum_size = Vector2(260, 36)
	ghost.size = Vector2(260, 36)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.10, 0.14, 0.94)
	style.border_color = Color(0.48, 0.78, 1.0, 1.0) if _deck_row_drag_from_reinforcements else Color(0.95, 0.82, 0.38, 1.0)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		style.set_border_width(side as Side, 2)
	ghost.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.text = _deck_row_drag_card.get_display_name_for_control(label)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	ghost.add_child(label)
	add_child(ghost)
	_deck_row_drag_ghost = ghost
	_update_deck_row_drag_ghost_position(mouse_global_position)

func _update_deck_row_drag_ghost_position(mouse_global_position: Vector2) -> void:
	if not is_instance_valid(_deck_row_drag_ghost):
		return
	_deck_row_drag_ghost.global_position = mouse_global_position - _deck_row_drag_offset

func _cleanup_deck_row_drag_ghost() -> void:
	if is_instance_valid(_deck_row_drag_ghost):
		_deck_row_drag_ghost.queue_free()
	_deck_row_drag_ghost = null

func _get_scroll_container_max_scroll(scroll: ScrollContainer) -> float:
	if not is_instance_valid(scroll):
		return 0.0
	var bar := scroll.get_v_scroll_bar()
	if not is_instance_valid(bar):
		return 0.0
	return maxf(0.0, float(bar.max_value) - float(bar.page))

func _can_scroll_container_in_direction(scroll: ScrollContainer, direction: float) -> bool:
	var max_scroll := _get_scroll_container_max_scroll(scroll)
	if max_scroll <= 1.0:
		return false
	var current := clampf(float(scroll.scroll_vertical), 0.0, max_scroll)
	if direction < 0.0:
		return current > 1.0
	return current < max_scroll - 1.0

func _get_deckbuilder_scroll_target(direction: float) -> ScrollContainer:
	if _can_scroll_container_in_direction(_deck_scroll, direction):
		return _deck_scroll
	if _can_scroll_container_in_direction(_body_scroll, direction):
		return _body_scroll
	return null

func _scroll_container_by(scroll: ScrollContainer, direction: float) -> void:
	if scroll == null:
		return
	var max_scroll := _get_scroll_container_max_scroll(scroll)
	var scroll_step := maxf(DECK_SCROLL_BUTTON_STEP_MIN, scroll.size.y * DECK_SCROLL_BUTTON_STEP_RATIO)
	var next_scroll := clampf(float(scroll.scroll_vertical) + direction * scroll_step, 0.0, max_scroll)
	scroll.scroll_vertical = int(round(next_scroll))

func _handle_deckbuilder_wheel_button(button_index: MouseButton) -> bool:
	if button_index != MOUSE_BUTTON_WHEEL_UP and button_index != MOUSE_BUTTON_WHEEL_DOWN:
		return false
	var direction := -1.0 if button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
	if not _selected_collection_card_name.is_empty():
		if _can_scroll_container_in_direction(_preview_details_scroll, direction):
			_scroll_container_by(_preview_details_scroll, direction)
		_update_deck_scroll_nav_buttons()
		return true
	if _can_scroll_container_in_direction(_deck_scroll, direction):
		_scroll_container_by(_deck_scroll, direction)
		_update_deck_scroll_nav_buttons()
		return true
	return false

func _on_deckbuilder_scroll_gui_input(event: InputEvent) -> void:
	if event is not InputEventMouseButton:
		return
	var mouse_event := event as InputEventMouseButton
	if not mouse_event.pressed:
		return
	if _handle_deckbuilder_wheel_button(mouse_event.button_index):
		get_viewport().set_input_as_handled()

func _scroll_deckbuilder_by(direction: float) -> void:
	var target := _get_deckbuilder_scroll_target(direction)
	if target == null:
		_update_deck_scroll_nav_buttons()
		return

	_scroll_container_by(target, direction)
	_update_deck_scroll_nav_buttons()

func _update_deck_scroll_nav_buttons() -> void:
	if not is_instance_valid(_deck_scroll_up_btn) or not is_instance_valid(_deck_scroll_down_btn):
		return
	_deck_scroll_up_btn.disabled = _get_deckbuilder_scroll_target(-1.0) == null
	_deck_scroll_down_btn.disabled = _get_deckbuilder_scroll_target(1.0) == null

func _handle_collection_card_add(card: Card) -> void:
	if _try_assign_card_to_tiamat_slot(card):
		return
	if _editing_reinforcements:
		_add_to_reinforcements(card)
	else:
		_add_to_deck(card)

func _toggle_reinforcements_edit_mode() -> void:
	_editing_reinforcements = not _editing_reinforcements
	if _reinforcements_mode_btn != null:
		_reinforcements_mode_btn.text = "Adding: Reinforcements" if _editing_reinforcements else "Adding: Main"
		_reinforcements_mode_btn.modulate = Color(0.68, 0.88, 1.0) if _editing_reinforcements else Color.WHITE
	_update_collection_selection_visuals()
	_set_status_flash("Collection cards now add to %s." % ("Reinforcements" if _editing_reinforcements else "the main deck"))

func _toggle_visual_deck_view() -> void:
	_visual_deck_view_enabled = not _visual_deck_view_enabled
	if _visual_deck_view_btn != null:
		_visual_deck_view_btn.text = "List View" if _visual_deck_view_enabled else "Visual View"
		_visual_deck_view_btn.modulate = Color(0.68, 0.88, 1.0) if _visual_deck_view_enabled else Color.WHITE
	if _visual_deck_view_enabled:
		_clear_selected_collection_card()
		_set_status_flash("Visual deck view enabled. Drag or use +/- between Main Deck and Reinforcements.")
	else:
		_set_status_flash("List deck view enabled.")
	_body_scroll.scroll_vertical = 0
	_refresh_deck_panel(false, true)

func _deck_uses_tiamat() -> bool:
	return TiamatScript.is_tiamat_god(_get_selected_god_template())

func _has_any_tiamat_slot_cards() -> bool:
	for slot_cards in _tiamat_slots:
		if not slot_cards.is_empty():
			return true
	return false

func _get_deck_special_setup() -> Dictionary:
	return CardArtVariantsScript.build_special_setup(_tiamat_slots, _art_variant_selections)

func _clear_tiamat_slots() -> void:
	_tiamat_slots = [[], [], []]
	_tiamat_assignment_slot_index = -1

func _count_tiamat_occupied_slots() -> int:
	var occupied := 0
	for slot_cards in _tiamat_slots:
		if not slot_cards.is_empty():
			occupied += 1
	return occupied

func _get_tiamat_slot_level_total(slot_index: int) -> int:
	if slot_index < 0 or slot_index >= _tiamat_slots.size():
		return 0
	var total := 0
	for card_name in _tiamat_slots[slot_index]:
		var card := _find_template(card_name)
		if card != null:
			total += int(card.level)
	return total

func _find_tiamat_slot_for_card(card_name: String) -> int:
	for slot_index in range(_tiamat_slots.size()):
		if card_name in _tiamat_slots[slot_index]:
			return slot_index
	return -1

func _get_tiamat_assignment_error(card: Card, slot_index: int) -> String:
	if card == null:
		return "No card selected for Matriarch Rule."
	if not _deck_uses_tiamat():
		return "Choose Tiamat as your god before assigning Matriarch slot creatures."
	if slot_index < 0 or slot_index >= _tiamat_slots.size():
		return "Select a Matriarch slot first."
	if not TiamatScript.is_valid_slot_creature(card):
		return "Only Ancient Demons or Dragons can be assigned to Matriarch slots."
	var existing_slot := _find_tiamat_slot_for_card(card.card_name)
	if existing_slot >= 0:
		return "%s is already assigned to slot %d." % [card.card_name, existing_slot + 1]
	var new_slot_total := _get_tiamat_slot_level_total(slot_index) + int(card.level)
	if new_slot_total > TiamatScript.MAX_SLOT_LEVEL_TOTAL:
		return "Slot %d would exceed %d total levels." % [slot_index + 1, TiamatScript.MAX_SLOT_LEVEL_TOTAL]
	var occupied_slots := _count_tiamat_occupied_slots()
	if _tiamat_slots[slot_index].is_empty():
		occupied_slots += 1
	if _count_powers_in_current_deck() + occupied_slots > 3:
		return "Powers and Matriarch slots together can occupy at most 3 power slots."
	return ""

func _try_assign_card_to_tiamat_slot(card: Card) -> bool:
	if _tiamat_assignment_slot_index < 0 or card == null or not TiamatScript.is_valid_slot_creature(card):
		return false
	var error := _get_tiamat_assignment_error(card, _tiamat_assignment_slot_index)
	if not error.is_empty():
		_set_status_flash(error)
		return true
	_push_current_deck_undo_state()
	_tiamat_slots[_tiamat_assignment_slot_index].append(card.card_name)
	_refresh_deck_panel(false, false)
	_set_status_flash("%s assigned to Matriarch slot %d." % [card.card_name, _tiamat_assignment_slot_index + 1])
	return true

func _remove_tiamat_slot_card(slot_index: int, card_name: String) -> void:
	if slot_index < 0 or slot_index >= _tiamat_slots.size():
		return
	_push_current_deck_undo_state()
	_tiamat_slots[slot_index] = _tiamat_slots[slot_index].filter(func(existing_name: String) -> bool:
		return existing_name != card_name
	)
	if _tiamat_assignment_slot_index == slot_index and _tiamat_slots[slot_index].is_empty():
		_tiamat_assignment_slot_index = -1
	_refresh_deck_panel(false, false)

func _make_deck_undo_state() -> Dictionary:
	return {
		"deck": _deck.duplicate(true),
		"reinforcements": _reinforcements.duplicate(true),
		"tiamat_slots": _tiamat_slots.duplicate(true),
		"art_variant_selections": _art_variant_selections.duplicate(true),
		"deck_name": _deck_name_edit.text if _deck_name_edit != null else "",
		"selected_saved_deck_id": _selected_saved_deck_id,
	}

func _deck_undo_states_equal(a: Dictionary, b: Dictionary) -> bool:
	return (
		a.get("deck", {}) == b.get("deck", {})
		and a.get("reinforcements", {}) == b.get("reinforcements", {})
		and a.get("tiamat_slots", []) == b.get("tiamat_slots", [])
		and a.get("art_variant_selections", {}) == b.get("art_variant_selections", {})
		and str(a.get("deck_name", "")) == str(b.get("deck_name", ""))
		and str(a.get("selected_saved_deck_id", "")) == str(b.get("selected_saved_deck_id", ""))
	)

func _make_saved_deck_state() -> Dictionary:
	return {
		"deck": _deck.duplicate(true),
		"reinforcements": _reinforcements.duplicate(true),
		"tiamat_slots": _tiamat_slots.duplicate(true),
		"art_variant_selections": _art_variant_selections.duplicate(true),
		"deck_name": _deck_name_edit.text if _deck_name_edit != null else "",
	}

func _mark_current_deck_saved() -> void:
	_saved_deck_state = _make_saved_deck_state()

func _has_unsaved_deck_changes() -> bool:
	return _saved_deck_state != _make_saved_deck_state()

func _push_current_deck_undo_state() -> void:
	var snapshot := _make_deck_undo_state()
	if not _deck_undo_history.is_empty():
		var last_snapshot: Dictionary = _deck_undo_history[_deck_undo_history.size() - 1]
		if _deck_undo_states_equal(last_snapshot, snapshot):
			return
	_deck_undo_history.append(snapshot)
	if _deck_undo_history.size() > MAX_DECK_UNDO_STATES:
		_deck_undo_history.remove_at(0)

func _restore_deck_undo_state(state: Dictionary) -> void:
	_deck = (state.get("deck", {}) as Dictionary).duplicate(true)
	_reinforcements = (state.get("reinforcements", {}) as Dictionary).duplicate(true)
	_tiamat_slots = (state.get("tiamat_slots", []) as Array).duplicate(true)
	_art_variant_selections = (state.get("art_variant_selections", {}) as Dictionary).duplicate(true)
	_selected_saved_deck_id = str(state.get("selected_saved_deck_id", "")).strip_edges()
	if _deck_name_edit != null:
		_deck_name_edit.text = str(state.get("deck_name", LocalProfileStoreScript.DEFAULT_DECK_NAME))
	_select_saved_deck(_selected_saved_deck_id)
	_refresh_saved_deck_gallery(_get_saved_decks())
	_refresh_deck_panel(true, false)

func _undo_last_deck_change() -> bool:
	if _deck_undo_history.is_empty():
		return false
	var previous_state: Dictionary = _deck_undo_history[_deck_undo_history.size() - 1]
	_deck_undo_history.remove_at(_deck_undo_history.size() - 1)
	_restore_deck_undo_state(previous_state)
	_set_status_flash("Undid deck change.")
	return true

func _is_text_input_focused() -> bool:
	var focus_owner := get_viewport().gui_get_focus_owner()
	return focus_owner is LineEdit or focus_owner is TextEdit or focus_owner is CodeEdit

func _get_active_god_form(god: Card) -> ActiveGodCard:
	if god == null or not god.is_god:
		return null
	var god_card := god as GodCard
	if god_card == null:
		return null
	for card in _all_cards:
		var active_god := card as ActiveGodCard
		if active_god != null and god_card.is_own_active_god_card(active_god):
			return active_god
	return null

# ── deck mutation ──────────────────────────────────────────────────
func _add_to_deck(card: Card) -> void:
	var current: int = _deck.get(card.card_name, 0)
	if current + int(_reinforcements.get(card.card_name, 0)) >= _max_copies(card):
		return
	var unavailable_reason := _get_card_unavailable_reason(card)
	if not unavailable_reason.is_empty():
		_set_status_flash(unavailable_reason)
		return
	# Only one god allowed total
	if card.is_god:
		if not _can_add_god_to_current_deck(card):
			return

		for deck_card_name in _deck:
			var tmpl := _find_template(deck_card_name)
			if tmpl and tmpl.is_god and _deck[deck_card_name] > 0:
				return

		_push_current_deck_undo_state()

	elif card.is_power and not _can_add_power_to_current_deck(card):
		return
	elif not card.is_power:
		_push_current_deck_undo_state()

	if card.is_power:
		_push_current_deck_undo_state()
	_deck[card.card_name] = current + 1
	if card.is_god and not TiamatScript.is_tiamat_god(card):
		_clear_tiamat_slots()
	_refresh_deck_panel(_deck_change_needs_collection_rebuild(card), false)
	if card.is_god:
		_focus_power_selection()

func _add_to_reinforcements(card: Card) -> void:
	if card == null:
		return
	if card.is_god:
		_set_status_flash("Gods cannot be added to Reinforcements.")
		return
	var combined_count := int(_deck.get(card.card_name, 0)) + int(_reinforcements.get(card.card_name, 0))
	if combined_count >= _max_copies(card):
		_set_status_flash("%s has reached its combined copy limit." % card.get_display_name_for_control())
		return
	var unavailable_reason := _get_card_unavailable_reason(card)
	if not unavailable_reason.is_empty():
		_set_status_flash(unavailable_reason)
		return
	_push_current_deck_undo_state()
	_reinforcements[card.card_name] = int(_reinforcements.get(card.card_name, 0)) + 1
	_refresh_deck_panel(false, false)

func _remove_from_reinforcements(card_name: String) -> void:
	if int(_reinforcements.get(card_name, 0)) <= 0:
		return
	_push_current_deck_undo_state()
	_reinforcements[card_name] = int(_reinforcements[card_name]) - 1
	if int(_reinforcements[card_name]) <= 0:
		_reinforcements.erase(card_name)
	_refresh_deck_panel(false, false)

func _remove_from_deck(card_name: String) -> void:
	if not _deck.has(card_name) or _deck[card_name] <= 0:
		return

	var removed_card := _find_template(card_name)
	_push_current_deck_undo_state()
	_deck[card_name] -= 1
	if _deck[card_name] == 0:
		_deck.erase(card_name)
	if not _deck_uses_tiamat():
		_clear_tiamat_slots()
	_refresh_deck_panel(_deck_change_needs_collection_rebuild(removed_card), false)

func _deck_change_needs_collection_rebuild(card: Card) -> bool:
	if card == null:
		return false
	if card.is_god or card is ActiveGodCard:
		return true
	if _get_selected_god_template() == null:
		return true
	return false

func _clear_deck() -> void:
	if _deck.is_empty() and _reinforcements.is_empty() and not _has_any_tiamat_slot_cards():
		return
	_push_current_deck_undo_state()
	_deck.clear()
	_reinforcements.clear()
	_clear_tiamat_slots()
	_art_variant_selections.clear()
	_refresh_deck_panel(true, false)

func _autofill_deck_to_minimum() -> void:
	var current_regular_count := _count_regular_cards_in_current_deck()
	var cards_needed := maxi(0, MIN_REGULAR_CARDS - current_regular_count)
	var current_power_count := _count_powers_in_current_deck()
	var powers_needed := maxi(0, 3 - current_power_count)
	if cards_needed <= 0 and powers_needed <= 0:
		_set_status_flash("Deck already meets the auto-fill targets.")
		return

	var target_legendary_total := mini(int(MIN_REGULAR_CARDS / 10.0), _count_regular_legendary_cards_in_current_deck() + cards_needed)
	var rng := RandomNumberGenerator.new()
	rng.randomize()

	var undo_history_size_before := _deck_undo_history.size()
	_push_current_deck_undo_state()
	var regular_added := 0
	regular_added += _add_preferred_autofill_regular_cards(rng, mini(cards_needed, 7), target_legendary_total)
	var legendary_cards_needed := maxi(0, target_legendary_total - _count_regular_legendary_cards_in_current_deck())
	regular_added += _add_random_regular_cards(rng, mini(legendary_cards_needed, cards_needed - regular_added), true)
	regular_added += _add_random_regular_cards(rng, cards_needed - regular_added, false)
	var powers_added := _add_random_powers(rng, powers_needed)
	var added_count := regular_added + powers_added

	if added_count <= 0:
		if _deck_undo_history.size() > undo_history_size_before:
			_deck_undo_history.remove_at(_deck_undo_history.size() - 1)
		_set_status_flash("No legal cards were available to auto-fill this deck.")
		return

	_refresh_deck_panel(true, false)
	if regular_added < cards_needed:
		_set_status_flash(
			"Auto-filled %d regular cards and %d powers, but there were not enough legal cards to reach %d regular cards."
			% [regular_added, powers_added, MIN_REGULAR_CARDS]
		)
		return
	if powers_added < powers_needed:
		_set_status_flash(
			"Auto-filled %d regular cards and %d powers. Regular cards reached %d, but fewer than 3 legal powers were available."
			% [regular_added, powers_added, MIN_REGULAR_CARDS]
		)
		return
	_set_status_flash("Auto-filled %d regular cards and %d powers." % [regular_added, powers_added])

func _add_random_regular_cards(rng: RandomNumberGenerator, count: int, legendary_only: bool) -> int:
	var added := 0
	var god := _get_selected_god_template() as GodCard
	while added < count:
		var candidates := _get_autofill_candidates(legendary_only)
		if candidates.is_empty():
			break
		var chosen: Card = _pick_autofill_card(rng, candidates, god)
		var copies_to_add := _get_autofill_regular_copy_count(chosen)
		if copies_to_add <= 0:
			break
		_deck[chosen.card_name] = int(_deck.get(chosen.card_name, 0)) + copies_to_add
		added += copies_to_add
		if chosen.card_name == "Celestial Mischief":
			var snowball_template := _find_template("Celestial Snowball")
			if snowball_template != null:
				var current_snowballs := int(_deck.get("Celestial Snowball", 0)) + int(_reinforcements.get("Celestial Snowball", 0))
				var snowballs_to_add := mini(3 - current_snowballs, 40 - added)
				if snowballs_to_add > 0:
					_deck["Celestial Snowball"] = int(_deck.get("Celestial Snowball", 0)) + snowballs_to_add
					added += snowballs_to_add
	return added

func _add_preferred_autofill_regular_cards(rng: RandomNumberGenerator, count: int, legendary_limit: int) -> int:
	var added := 0
	var god := _get_selected_god_template() as GodCard
	while added < count:
		var candidates := _get_preferred_autofill_regular_candidates()
		if _count_regular_legendary_cards_in_current_deck() >= legendary_limit:
			candidates = candidates.filter(func(card: Card) -> bool: return not card.is_legendary)
		if candidates.is_empty():
			break
		var chosen: Card = _pick_autofill_card(rng, candidates, god)
		var copies_to_add := mini(_get_autofill_regular_copy_count(chosen), count - added)
		if copies_to_add <= 0:
			break
		_deck[chosen.card_name] = int(_deck.get(chosen.card_name, 0)) + copies_to_add
		added += copies_to_add
		if chosen.card_name == "Celestial Mischief":
			var snowballs_to_add := maxi(0, 3 - int(_deck.get("Celestial Snowball", 0)))
			if snowballs_to_add > 0:
				_deck["Celestial Snowball"] = int(_deck.get("Celestial Snowball", 0)) + snowballs_to_add
				added += snowballs_to_add
	return added

func _pick_autofill_card(rng: RandomNumberGenerator, candidates: Array[Card], god: GodCard) -> Card:
	if candidates.is_empty():
		return null
	var total_weight := 0.0
	for card in candidates:
		total_weight += _get_autofill_card_weight(card, god)
	if total_weight <= 0.0:
		return candidates[rng.randi_range(0, candidates.size() - 1)]
	var roll := rng.randf() * total_weight
	for card in candidates:
		roll -= _get_autofill_card_weight(card, god)
		if roll <= 0.0:
			return card
	return candidates[candidates.size() - 1]

func _get_autofill_card_weight(card: Card, god: GodCard) -> float:
	if card != null and god != null and god.card_name == "Guan Yu" and _is_tactic_counter_card(card):
		return GUAN_YU_TACTIC_COUNTER_PICK_WEIGHT
	return 1.0

func _is_tactic_counter_card(card: Card) -> bool:
	return card != null and not card.is_god and "tactic_counters" in card

func _get_autofill_regular_copy_count(card: Card) -> int:
	if card == null:
		return 0
	var current_count := int(_deck.get(card.card_name, 0))
	var remaining_copies := maxi(0, _max_copies(card) - current_count)
	if remaining_copies <= 0:
		return 0
	if card.card_name == "Hyena Pack" or card.card_name == "Pictish Beast":
		return remaining_copies
	return 1

func _add_random_powers(rng: RandomNumberGenerator, count: int) -> int:
	var added := 0
	var god := _get_selected_god_template() as GodCard
	while added < count and _count_powers_in_current_deck() < 3:
		var candidates := _get_autofill_power_candidates()
		if candidates.is_empty():
			break
		var chosen: Card = _pick_autofill_card(rng, candidates, god)
		_deck[chosen.card_name] = int(_deck.get(chosen.card_name, 0)) + 1
		added += 1
	return added

func _save_deck() -> void:
	if _deck.is_empty():
		print("DeckBuilder: nothing to save.")
		return
	var file := FileAccess.open("user://saved_deck.json", FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(_deck, "\t"))
		file.close()
		print("DeckBuilder: saved to user://saved_deck.json")
		_set_status_flash("✓ Deck saved!")
	else:
		print("DeckBuilder: save failed.")

# ── validation ─────────────────────────────────────────────────────
func _save_profile_deck() -> bool:
	if _deck.is_empty():
		_set_status_flash("Nothing to save.")
		return false
	var deck_name := _deck_name_edit.text if _deck_name_edit != null else ""
	_ensure_local_profile_store()
	var saved_deck: Dictionary = _local_profile_store.save_deck(
		_active_profile_id,
		deck_name,
		_deck,
		_selected_saved_deck_id,
		_get_deck_special_setup(),
		_reinforcements
	)
	if saved_deck.is_empty():
		_set_status_flash("Could not save the deck on this device.")
		return false
	_selected_saved_deck_id = str(saved_deck.get("deck_id", _selected_saved_deck_id)).strip_edges()
	if _deck_name_edit != null:
		_deck_name_edit.text = str(saved_deck.get("name", _deck_name_edit.text))
	_mark_current_deck_saved()
	_finish_local_deck_save(saved_deck, "Deck saved for %s." % _active_player_name)
	return true

func _finish_local_deck_save(saved_deck: Dictionary, message: String) -> void:
	if bool(saved_deck.get("pending_account_sync", false)):
		if not _can_sync_account_decks():
			message += " It will sync when you reconnect."
		account_deck_saved_locally.emit(_active_profile_id, saved_deck)
	_load_profile_decks()
	_set_status_flash(message)

func _export_current_deck() -> void:
	if _deck.is_empty():
		_set_status_flash("Nothing to export.")
		return
	var deck_name := _deck_name_edit.text if _deck_name_edit != null else ""
	var shareable_deck := _make_shareable_deck(deck_name, _deck, _get_deck_special_setup(), _reinforcements)
	_copy_deck_share_code(shareable_deck, "Deck share code copied.")

func _open_bot_submission() -> void:
	if _deck.is_empty() or is_instance_valid(_bot_submission_overlay):
		return
	var deck := _make_shareable_deck(_deck_name_edit.text, _deck, _get_deck_special_setup(), _reinforcements)
	var deck_list := _format_bot_submission_deck(deck)
	var overlay := ColorRect.new()
	overlay.color = Color(0.01, 0.02, 0.05, 0.86)
	overlay.z_index = 2250
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	_bot_submission_overlay = overlay

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = minf(640.0, get_viewport_rect().size.x - 32.0)
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	panel.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	margin.add_child(content)

	var title := Label.new()
	title.text = "Submit a Bot"
	title.add_theme_font_size_override("font_size", 22)
	content.add_child(title)
	var instructions := Label.new()
	instructions.text = "Submit this created bot directly to the community bot pool. Strategy suggestions are a separate report and do not submit the bot."
	instructions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(instructions)
	var preview := TextEdit.new()
	preview.text = deck_list
	preview.editable = false
	preview.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	preview.custom_minimum_size.y = 132
	content.add_child(preview)
	var strategy := TextEdit.new()
	strategy.placeholder_text = "Describe the game plan, key combos, and when the bot should use them."
	strategy.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	strategy.custom_minimum_size.y = 132
	strategy.hide()
	content.add_child(strategy)

	_bot_submission_status = Label.new()
	_bot_submission_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bot_submission_status.hide()
	content.add_child(_bot_submission_status)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	content.add_child(actions)
	var close_button := Button.new()
	close_button.text = "Close"
	close_button.pressed.connect(_close_bot_submission)
	actions.add_child(close_button)
	_bot_submission_button = Button.new()
	_bot_submission_button.text = "Submit Bot to Pool"
	_bot_submission_button.pressed.connect(func() -> void:
		if _online_lobby_client == null or not _online_lobby_client.is_authenticated():
			_set_bot_submission_status("Connect to the lobby and sign in before submitting a bot.")
			return
		_bot_submission_button.disabled = true
		_bot_submission_button.text = "Submitting..."
		_set_bot_submission_status("Submitting bot...")
		_online_lobby_client.submit_bot_deck(deck)
	)
	actions.add_child(_bot_submission_button)
	_bot_strategy_report_button = Button.new()
	_bot_strategy_report_button.text = "Report Bot Strategy"
	_bot_strategy_report_button.pressed.connect(func() -> void:
		strategy.show()
		_bot_strategy_report_button.hide()
		_bot_submission_button.hide()
		_set_bot_submission_status("Send the team a separate strategy report for this deck.")
		strategy.grab_focus()
	)
	actions.add_child(_bot_strategy_report_button)
	var send_report_button := Button.new()
	send_report_button.text = "Send Strategy Report"
	send_report_button.hide()
	send_report_button.pressed.connect(func() -> void:
		if _online_lobby_client == null or not _online_lobby_client.is_authenticated():
			_set_bot_submission_status("Connect to the lobby and sign in before sending a strategy report.")
			return
		if strategy.text.strip_edges().is_empty():
			_set_bot_submission_status("Describe the strategy before sending the report.")
			return
		send_report_button.disabled = true
		send_report_button.text = "Sending..."
		_online_lobby_client.submit_bot_proposal(strategy.text.strip_edges(), deck_list, _encode_deck_share_code(deck))
	)
	actions.add_child(send_report_button)
	_bot_strategy_report_button.pressed.connect(func() -> void: send_report_button.show())
	_apply_hover_to_all_buttons(overlay)
	_bot_submission_button.grab_focus()

func _close_bot_submission() -> bool:
	if not is_instance_valid(_bot_submission_overlay):
		return false
	_bot_submission_overlay.hide()
	_bot_submission_overlay.queue_free()
	_bot_submission_overlay = null
	_submit_bot_button.grab_focus()
	return true

func _set_bot_submission_status(message: String) -> void:
	if not is_instance_valid(_bot_submission_status):
		return
	_bot_submission_status.text = message
	_bot_submission_status.show()

func _on_bot_proposal_result(_success: bool, message: String) -> void:
	_set_bot_submission_status(message)

func _on_bot_deck_submission_result(success: bool, message: String, _bot: Dictionary) -> void:
	_set_bot_submission_status(message)
	if is_instance_valid(_bot_submission_button):
		_bot_submission_button.disabled = success
		_bot_submission_button.text = "Bot Submitted" if success else "Submit Bot to Pool"

func _format_bot_submission_deck(deck: Dictionary) -> String:
	var lines := PackedStringArray([str(deck["name"])])
	var templates_by_name := {}
	for card in _all_cards:
		templates_by_name[str(card.card_name)] = card
	for section in ["cards", "reinforcements"]:
		var cards: Dictionary = deck[section]
		if cards.is_empty():
			continue
		lines.append_array(["", "Main Deck" if section == "cards" else "Reinforcements"])
		var card_names := cards.keys()
		card_names.sort_custom(func(a: String, b: String) -> bool:
			var template_a: Card = templates_by_name.get(a, null)
			var template_b: Card = templates_by_name.get(b, null)
			var order_a := 8 if template_a == null else _type_order(template_a)
			var order_b := 8 if template_b == null else _type_order(template_b)
			if order_a != order_b:
				return order_a < order_b
			return a.to_lower() < b.to_lower()
		)
		for card_name in card_names:
			lines.append("%d x %s" % [cards[card_name], card_name])
	# Saved Matriarch slots only apply to Tiamat decks, so skip them otherwise.
	if (deck["cards"] as Dictionary).has(TiamatScript.TIAMAT_CARD_NAME):
		var matriarch_slots := TiamatScript.get_slot_card_names_from_setup(deck["special_setup"])
		for slot_index in range(matriarch_slots.size()):
			var slot_cards: Array = matriarch_slots[slot_index]
			if not slot_cards.is_empty():
				lines.append("Matriarch slot %d: %s" % [slot_index + 1, ", ".join(slot_cards)])
	return "\n".join(lines)

func _show_send_friend_dialog() -> void:
	if _deck.is_empty():
		_set_status_flash("Nothing to send.")
		return
	if _friend_usernames.is_empty():
		_set_status_flash("Add friends from the main menu before sending decks.")
		return
	if _send_friend_dialog == null or not is_instance_valid(_send_friend_dialog):
		_build_send_friend_dialog()
	if _send_friend_option == null:
		return
	_send_friend_option.clear()
	for username in _friend_usernames:
		_send_friend_option.add_item(str(username))
	_send_friend_dialog.popup_centered(Vector2i(420, 180))

func _confirm_send_deck_to_friend() -> void:
	if _send_friend_option == null or _send_friend_option.item_count <= 0:
		_set_status_flash("Choose a friend first.")
		return
	var friend_username := _send_friend_option.get_item_text(_send_friend_option.selected).strip_edges()
	if friend_username.is_empty():
		_set_status_flash("Choose a friend first.")
		return
	var deck_name := _deck_name_edit.text if _deck_name_edit != null else ""
	var shareable_deck := _make_shareable_deck(deck_name, _deck, _get_deck_special_setup(), _reinforcements)
	send_deck_to_friend_requested.emit(friend_username, shareable_deck)
	_set_status_flash("Sending deck to %s..." % friend_username)

func _export_saved_deck(deck_id: String) -> void:
	var saved_deck := _get_saved_deck_by_id(deck_id)
	if saved_deck.is_empty():
		_set_status_flash("Saved deck not found.")
		return
	var shareable_deck := _make_shareable_deck(
		str(saved_deck.get("name", LocalProfileStoreScript.DEFAULT_DECK_NAME)),
		saved_deck.get("cards", {}),
		saved_deck.get("special_setup", {}),
		saved_deck.get("reinforcements", {})
	)
	_copy_deck_share_code(shareable_deck, "Saved deck share code copied.")

func _show_import_deck_dialog() -> void:
	if _import_deck_dialog == null or not is_instance_valid(_import_deck_dialog):
		_build_import_deck_dialog()
	if _import_deck_text_edit != null:
		var clipboard_text := DisplayServer.clipboard_get().strip_edges()
		_import_deck_text_edit.text = clipboard_text if clipboard_text.begins_with(DECK_SHARE_PREFIX) else ""
		_import_deck_text_edit.grab_focus()
	_import_deck_dialog.popup_centered(Vector2i(640, 380))

func _confirm_import_shared_deck() -> void:
	if _import_deck_text_edit == null:
		return
	var decoded := _decode_shared_deck_text(_import_deck_text_edit.text)
	if not bool(decoded.get("is_valid", false)):
		_set_status_flash(str(decoded.get("error", "Could not import deck.")))
		return
	var imported_deck = decoded.get("deck", {})
	if not (imported_deck is Dictionary):
		_set_status_flash("Could not import deck.")
		return
	_import_shared_deck(imported_deck as Dictionary)

func _make_shareable_deck(deck_name: String, cards, special_setup, reinforcements = {}) -> Dictionary:
	var resolved_name := deck_name.strip_edges()
	if resolved_name.is_empty():
		resolved_name = LocalProfileStoreScript.DEFAULT_DECK_NAME
	var payload := {
		"format": DECK_SHARE_FORMAT,
		"version": 1,
		"app_version": str(ProjectSettings.get_setting("application/config/version", "")),
		"name": resolved_name,
		"cards": _sanitize_export_cards(cards),
		"reinforcements": _sanitize_export_cards(reinforcements),
		"special_setup": _sanitize_export_special_setup(special_setup),
	}
	return payload

func _encode_deck_share_code(shareable_deck: Dictionary) -> String:
	var json_text := JSON.stringify(shareable_deck)
	return DECK_SHARE_PREFIX + Marshalls.raw_to_base64(json_text.to_utf8_buffer())

func _copy_deck_share_code(shareable_deck: Dictionary, status_message: String) -> void:
	DisplayServer.clipboard_set(_encode_deck_share_code(shareable_deck))
	_set_status_flash(status_message)

func _decode_shared_deck_text(raw_text: String) -> Dictionary:
	var clean_text := raw_text.strip_edges()
	if clean_text.is_empty():
		return _share_import_error("Paste a deck share code first.")

	var json_text := clean_text
	if clean_text.begins_with(DECK_SHARE_PREFIX):
		var encoded := clean_text.substr(DECK_SHARE_PREFIX.length()).strip_edges()
		encoded = encoded.replace("\n", "").replace("\r", "").replace("\t", "").replace(" ", "")
		var decoded_bytes := Marshalls.base64_to_raw(encoded)
		json_text = decoded_bytes.get_string_from_utf8().strip_edges()
		if json_text.is_empty():
			return _share_import_error("That deck share code could not be decoded.")

	var parsed = JSON.parse_string(json_text)
	if not (parsed is Dictionary):
		return _share_import_error("That deck share code is not valid deck data.")

	var parsed_deck := parsed as Dictionary
	var format_name := str(parsed_deck.get("format", "")).strip_edges()
	if not format_name.is_empty() and format_name != DECK_SHARE_FORMAT:
		return _share_import_error("That deck share code uses an unsupported format.")
	var version := int(parsed_deck.get("version", 1))
	if version > 1:
		return _share_import_error("That deck share code is from a newer version of Other Gods.")

	var cards_result := _sanitize_imported_share_cards(parsed_deck.get("cards", parsed_deck))
	if not bool(cards_result.get("is_valid", false)):
		return cards_result
	var special_result := _sanitize_imported_special_setup(parsed_deck.get("special_setup", {}))
	if not bool(special_result.get("is_valid", false)):
		return special_result
	var reinforcements_result := _sanitize_imported_share_cards(
		parsed_deck.get("reinforcements", {}),
		true
	)
	if not bool(reinforcements_result.get("is_valid", false)):
		return reinforcements_result

	var imported_name := str(parsed_deck.get("name", "Imported Deck")).strip_edges()
	if imported_name.is_empty():
		imported_name = "Imported Deck"
	return {
		"is_valid": true,
		"deck": {
			"name": imported_name,
			"cards": cards_result.get("cards", {}),
			"reinforcements": reinforcements_result.get("cards", {}),
			"special_setup": special_result.get("special_setup", {}),
		}
	}

func _sanitize_export_cards(cards) -> Dictionary:
	var sanitized: Dictionary = {}
	if not (cards is Dictionary):
		return sanitized
	for raw_card_name in (cards as Dictionary).keys():
		var card := _resolve_card_template_for_share(str(raw_card_name))
		var count := int((cards as Dictionary)[raw_card_name])
		if card == null or count <= 0:
			continue
		sanitized[card.card_name] = count
	return sanitized

func _sanitize_export_special_setup(special_setup) -> Dictionary:
	return CardArtVariantsScript.sanitize_special_setup(special_setup)

func _sanitize_imported_share_cards(cards, allow_empty: bool = false) -> Dictionary:
	if not (cards is Dictionary):
		return _share_import_error("The deck code is missing its card list.")
	var sanitized: Dictionary = {}
	for raw_card_name in (cards as Dictionary).keys():
		var requested_name := str(raw_card_name).strip_edges()
		var count := int((cards as Dictionary)[raw_card_name])
		if requested_name.is_empty() or count <= 0:
			continue
		var card := _resolve_card_template_for_share(requested_name)
		if card == null:
			return _share_import_error("Unknown card in shared deck: %s." % requested_name)
		var next_count := int(sanitized.get(card.card_name, 0)) + count
		var max_count := _max_copies(card)
		if next_count > max_count:
			return _share_import_error("%s exceeds the copy limit (%d)." % [card.card_name, max_count])
		sanitized[card.card_name] = next_count
	if sanitized.is_empty() and not allow_empty:
		return _share_import_error("The deck code has no cards.")
	return {
		"is_valid": true,
		"cards": sanitized,
	}

func _sanitize_imported_special_setup(special_setup) -> Dictionary:
	if special_setup == null:
		return {"is_valid": true, "special_setup": {}}
	if not (special_setup is Dictionary):
		return _share_import_error("The deck code has invalid special setup data.")
	var raw_slots := TiamatScript.get_slot_card_names_from_setup(special_setup)
	var sanitized_slots: Array = [[], [], []]
	var seen_cards: Dictionary = {}
	for slot_index in range(mini(raw_slots.size(), TiamatScript.POWER_SLOT_COUNT)):
		var slot_level_total := 0
		for raw_card_name in raw_slots[slot_index]:
			var requested_name := str(raw_card_name).strip_edges()
			if requested_name.is_empty():
				continue
			var card := _resolve_card_template_for_share(requested_name)
			if card == null:
				return _share_import_error("Unknown Matriarch slot card: %s." % requested_name)
			if not TiamatScript.is_valid_slot_creature(card):
				return _share_import_error("%s is not a valid Matriarch slot creature." % card.card_name)
			if seen_cards.has(card.card_name):
				return _share_import_error("Matriarch slot creatures must all be different. %s appears more than once." % card.card_name)
			seen_cards[card.card_name] = true
			slot_level_total += int(card.level)
			if slot_level_total > TiamatScript.MAX_SLOT_LEVEL_TOTAL:
				return _share_import_error("Matriarch slot %d exceeds %d total levels." % [slot_index + 1, TiamatScript.MAX_SLOT_LEVEL_TOTAL])
			sanitized_slots[slot_index].append(card.card_name)
	return {
		"is_valid": true,
		"special_setup": CardArtVariantsScript.build_special_setup(
			sanitized_slots,
			CardArtVariantsScript.get_selections_from_setup(special_setup)
		),
	}

func _share_import_error(message: String) -> Dictionary:
	return {
		"is_valid": false,
		"error": message,
	}

func _resolve_card_template_for_share(card_name: String) -> Card:
	var exact := _find_template(card_name.strip_edges())
	if exact != null:
		return exact
	var lookup_key := CardCatalogScript.to_lookup_key(card_name)
	for card: Card in _all_cards:
		if CardCatalogScript.to_lookup_key(card.card_name) == lookup_key:
			return card
		if card.has_method("get_normalized_card_name") and CardCatalogScript.to_lookup_key(card.get_normalized_card_name()) == lookup_key:
			return card
		if card.has_method("get_ascii_card_name") and CardCatalogScript.to_lookup_key(card.get_ascii_card_name()) == lookup_key:
			return card
	return null

func _import_shared_deck(shared_deck: Dictionary) -> void:
	var deck_name := str(shared_deck.get("name", "Imported Deck")).strip_edges()
	if deck_name.is_empty():
		deck_name = "Imported Deck"
	_push_current_deck_undo_state()

	_ensure_local_profile_store()
	var saved_deck: Dictionary = _local_profile_store.save_deck(
		_active_profile_id,
		deck_name,
		shared_deck.get("cards", {}),
		"",
		shared_deck.get("special_setup", {}),
		shared_deck.get("reinforcements", {})
	)
	if saved_deck.is_empty():
		_set_status_flash("Could not save the imported deck on this device.")
		return
	_apply_saved_deck(saved_deck)
	_finish_local_deck_save(saved_deck, "Imported %s." % str(saved_deck.get("name", deck_name)))
	_set_collection_mode(COLLECTION_MODE_SAVED_DECKS, false)

func _load_selected_deck() -> void:
	if _selected_saved_deck_id.is_empty():
		return
	var saved_deck: Dictionary = _get_saved_deck_by_id(_selected_saved_deck_id)
	if saved_deck.is_empty():
		return
	_push_current_deck_undo_state()
	_apply_saved_deck(saved_deck)
	_set_collection_mode(COLLECTION_MODE_CARDS, false)
	_set_status_flash("Loaded %s." % str(saved_deck.get("name", "deck")))

func _delete_selected_deck() -> void:
	_request_delete_saved_deck(_selected_saved_deck_id)

func _request_delete_saved_deck(deck_id: String) -> void:
	var resolved_deck_id := deck_id.strip_edges()
	if resolved_deck_id.is_empty():
		return
	var saved_deck := _get_saved_deck_by_id(resolved_deck_id)
	if saved_deck.is_empty():
		return
	_pending_delete_deck_id = resolved_deck_id
	if _delete_confirm_dialog != null and is_instance_valid(_delete_confirm_dialog):
		_delete_confirm_dialog.dialog_text = "Delete \"%s\"? This can't be undone." % str(saved_deck.get("name", "Deck"))
		_delete_confirm_dialog.popup_centered()

func _confirm_delete_saved_deck() -> void:
	var resolved_deck_id := _pending_delete_deck_id.strip_edges()
	_pending_delete_deck_id = ""
	if resolved_deck_id.is_empty():
		return
	_delete_saved_deck(resolved_deck_id)

func _delete_saved_deck(deck_id: String) -> void:
	var deleted_deck_id: String = deck_id.strip_edges()
	if deleted_deck_id.is_empty():
		return
	var deleted_selected_deck := deleted_deck_id == _selected_saved_deck_id
	if _uses_remote_account_decks():
		var should_request_remote_delete := _is_synced_account_deck_id(deleted_deck_id)
		if should_request_remote_delete and not _can_sync_account_decks():
			_set_status_flash("Connect to the lobby to delete account decks.")
			return
		if deleted_selected_deck:
			_selected_saved_deck_id = ""
		if deleted_selected_deck and _deck_name_edit != null:
			_deck_name_edit.text = LocalProfileStoreScript.DEFAULT_DECK_NAME
		_remove_account_deck_locally(deleted_deck_id)
		_remove_remote_account_deck_from_cache(deleted_deck_id)
		account_deck_deleted_locally.emit(deleted_deck_id)
		_load_profile_decks()
		if should_request_remote_delete:
			_online_lobby_client.delete_account_deck(deleted_deck_id)
			_set_status_flash("Deleting saved deck...")
		else:
			_set_status_flash("Saved deck deleted.")
		return
	_ensure_local_profile_store()
	if _local_profile_store == null:
		return
	if deleted_selected_deck:
		_selected_saved_deck_id = ""
	if deleted_selected_deck and _deck_name_edit != null:
		_deck_name_edit.text = LocalProfileStoreScript.DEFAULT_DECK_NAME
	_local_profile_store.delete_deck(_active_profile_id, deleted_deck_id)
	_load_profile_decks()
	_set_status_flash("Saved deck deleted.")

func _copy_saved_deck(deck_id: String) -> void:
	var source_deck := _get_saved_deck_by_id(deck_id)
	if source_deck.is_empty():
		return
	var copied_deck_name := _make_copied_deck_name(str(source_deck.get("name", LocalProfileStoreScript.DEFAULT_DECK_NAME)))
	_ensure_local_profile_store()
	var copied_deck: Dictionary = _local_profile_store.save_deck(
		_active_profile_id,
		copied_deck_name,
		source_deck.get("cards", {}),
		"",
		source_deck.get("special_setup", {}),
		source_deck.get("reinforcements", {})
	)
	if copied_deck.is_empty():
		_set_status_flash("Could not save the copy on this device.")
		return
	_apply_saved_deck(copied_deck)
	_finish_local_deck_save(copied_deck, "Saved deck copied.")

func _make_copied_deck_name(source_name: String) -> String:
	var resolved_name := source_name.strip_edges()
	if resolved_name.is_empty():
		resolved_name = LocalProfileStoreScript.DEFAULT_DECK_NAME
	return "%s Copy" % resolved_name

func _apply_saved_deck_action_button_style(button: Button, accent_color: Color) -> void:
	var normal_style := StyleBoxFlat.new()
	normal_style.bg_color = Color(0.10, 0.12, 0.18, 0.92)
	normal_style.border_color = Color(0.42, 0.46, 0.56, 0.92)
	normal_style.corner_radius_top_left = 7
	normal_style.corner_radius_top_right = 7
	normal_style.corner_radius_bottom_left = 7
	normal_style.corner_radius_bottom_right = 7
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		normal_style.set_border_width(side as Side, 1)
	button.add_theme_stylebox_override("normal", normal_style)

	var hover_style := normal_style.duplicate() as StyleBoxFlat
	hover_style.bg_color = Color(
		clampf(accent_color.r * 0.35, 0.0, 1.0),
		clampf(accent_color.g * 0.35, 0.0, 1.0),
		clampf(accent_color.b * 0.35, 0.0, 1.0),
		0.98
	)
	hover_style.border_color = accent_color
	hover_style.shadow_color = accent_color
	hover_style.shadow_size = 8
	hover_style.shadow_offset = Vector2.ZERO
	button.add_theme_stylebox_override("hover", hover_style)
	button.add_theme_stylebox_override("pressed", hover_style)
	button.modulate = Color(0.86, 0.90, 0.97, 0.96)
	button.mouse_entered.connect(func() -> void:
		button.modulate = accent_color.lightened(0.25)
	)
	button.mouse_exited.connect(func() -> void:
		button.modulate = Color(0.86, 0.90, 0.97, 0.96)
	)

func _is_synced_account_deck_id(deck_id: String) -> bool:
	_ensure_local_profile_store()
	var resolved_deck_id := deck_id.strip_edges()
	if _local_profile_store == null or _active_profile_id.is_empty() or resolved_deck_id.is_empty():
		return false
	for synced_deck_id in _local_profile_store.get_synced_account_deck_ids(_active_profile_id):
		if str(synced_deck_id).strip_edges() == resolved_deck_id:
			return true
	return false

func _remove_account_deck_locally(deck_id: String) -> void:
	_ensure_local_profile_store()
	var resolved_deck_id := deck_id.strip_edges()
	if _local_profile_store == null or _active_profile_id.is_empty() or resolved_deck_id.is_empty():
		return
	_local_profile_store.mark_account_decks_deleted(_active_profile_id, [resolved_deck_id])
	_local_profile_store.delete_deck(_active_profile_id, resolved_deck_id)

func _remove_remote_account_deck_from_cache(deck_id: String) -> void:
	var resolved_deck_id := deck_id.strip_edges()
	if resolved_deck_id.is_empty():
		return
	for index in range(_remote_account_decks_cache.size() - 1, -1, -1):
		if str(_remote_account_decks_cache[index].get("deck_id", "")).strip_edges() == resolved_deck_id:
			_remote_account_decks_cache.remove_at(index)

func _new_deck() -> void:
	_push_current_deck_undo_state()
	_selected_saved_deck_id = ""
	_deck.clear()
	_reinforcements.clear()
	_clear_tiamat_slots()
	_art_variant_selections.clear()
	if _deck_name_edit != null:
		_deck_name_edit.text = LocalProfileStoreScript.DEFAULT_DECK_NAME
		_deck_name_edit.grab_focus()
		_deck_name_edit.select_all()
	_select_saved_deck("")
	_refresh_saved_deck_gallery(_get_saved_decks())
	_focus_god_selection()
	_refresh_deck_panel(true, false)
	_set_status_flash("Started a new deck.")

func _on_saved_deck_selected(index: int) -> void:
	if _saved_decks_option == null:
		return
	var metadata = _saved_decks_option.get_item_metadata(index)
	if metadata == null:
		_selected_saved_deck_id = ""
		return
	_selected_saved_deck_id = str(metadata).strip_edges()
	if not _selected_saved_deck_id.is_empty():
		_load_selected_deck()

func _ensure_local_profile_store() -> void:
	if _local_profile_store == null:
		_local_profile_store = LocalProfileStoreScript.new()
	if _active_profile_id.is_empty():
		var restored_profile: Dictionary = _local_profile_store.restore_last_profile("Player")
		_active_profile_id = str(restored_profile.get("profile_id", _active_profile_id)).strip_edges()
	var resolved_profile_name := _get_resolved_profile_name("Player")
	var profile: Dictionary = _local_profile_store.get_profile(_active_profile_id)
	if profile.is_empty():
		profile = _local_profile_store.ensure_profile(_active_profile_id, resolved_profile_name, false)
		_active_profile_id = str(profile.get("profile_id", _active_profile_id)).strip_edges()
	_active_player_name = _local_profile_store.get_profile_display_name(_active_profile_id, resolved_profile_name)

func _uses_remote_account_decks() -> bool:
	return _use_remote_account_decks

func _get_saved_decks() -> Array[Dictionary]:
	if _uses_remote_account_decks():
		var decks: Array[Dictionary] = []
		for entry in _remote_account_decks_cache:
			decks.append(entry.duplicate(true))
		return decks
	_ensure_local_profile_store()
	if _local_profile_store == null or _active_profile_id.is_empty():
		return []
	return _local_profile_store.list_decks(_active_profile_id)

func _get_saved_deck_by_id(deck_id: String) -> Dictionary:
	var resolved_deck_id := deck_id.strip_edges()
	if resolved_deck_id.is_empty():
		return {}
	for saved_deck in _get_saved_decks():
		if str(saved_deck.get("deck_id", "")).strip_edges() == resolved_deck_id:
			return saved_deck.duplicate(true)
	return {}

func _get_last_selected_saved_deck_id() -> String:
	if _uses_remote_account_decks():
		var resolved_selected_deck_id := _selected_saved_deck_id.strip_edges()
		if not resolved_selected_deck_id.is_empty():
			for saved_deck in _remote_account_decks_cache:
				if str(saved_deck.get("deck_id", "")).strip_edges() == resolved_selected_deck_id:
					return resolved_selected_deck_id
		return _remote_preferred_deck_id.strip_edges()
	_ensure_local_profile_store()
	if _local_profile_store == null:
		return ""
	return str(_local_profile_store.get_last_selected_deck_id(_active_profile_id)).strip_edges()

func _remember_selected_saved_deck(deck_id: String) -> void:
	_selected_saved_deck_id = deck_id.strip_edges()
	if _uses_remote_account_decks():
		return
	_ensure_local_profile_store()
	if _local_profile_store == null or _active_profile_id.is_empty() or _selected_saved_deck_id.is_empty():
		return
	_local_profile_store.remember_last_selected_deck(_active_profile_id, _selected_saved_deck_id)

func _get_resolved_profile_name(default_name: String = "Player") -> String:
	var resolved_default := default_name.strip_edges()
	if resolved_default.is_empty():
		resolved_default = "Player"
	if _local_profile_store != null and not _active_profile_id.is_empty():
		var existing_profile: Dictionary = _local_profile_store.get_profile(_active_profile_id)
		var existing_name := str(existing_profile.get("display_name", "")).strip_edges()
		if not existing_name.is_empty():
			return existing_name
	var resolved_name := _active_player_name.strip_edges()
	if resolved_name.is_empty():
		return resolved_default
	return resolved_name

func _load_profile_decks() -> void:
	_refresh_profile_labels()
	if _saved_decks_option == null:
		return
	_saved_decks_option.clear()
	_saved_decks_option.add_item("Saved Decks")
	_saved_decks_option.set_item_metadata(0, "")
	var decks: Array[Dictionary] = _get_saved_decks()
	for deck in decks:
		var saved_deck_name := str(deck.get("name", "Deck"))
		_saved_decks_option.add_item(saved_deck_name)
		_saved_decks_option.set_item_metadata(_saved_decks_option.get_item_count() - 1, str(deck.get("deck_id", "")))

	# A catalog refresh during reconnect must keep the open deck's identity.
	var preferred_deck_id := _selected_saved_deck_id
	var should_load_deck := _deck.is_empty() and (_saved_deck_state.is_empty() or not _has_unsaved_deck_changes())
	if should_load_deck:
		preferred_deck_id = _get_last_selected_saved_deck_id()
		if preferred_deck_id.is_empty() and not decks.is_empty():
			preferred_deck_id = str(decks[0].get("deck_id", "")).strip_edges()
	_select_saved_deck(preferred_deck_id)
	_refresh_saved_deck_gallery(decks)
	if not preferred_deck_id.is_empty() and should_load_deck:
		var saved_deck: Dictionary = _get_saved_deck_by_id(preferred_deck_id)
		if not saved_deck.is_empty():
			_apply_saved_deck(saved_deck)
	elif _deck_name_edit != null and _deck_name_edit.text.strip_edges().is_empty():
		_deck_name_edit.text = LocalProfileStoreScript.DEFAULT_DECK_NAME

func _apply_default_collection_mode() -> void:
	_collection_mode = COLLECTION_MODE_SAVED_DECKS if not _saved_decks_cache.is_empty() else COLLECTION_MODE_CARDS
	_current_page = 0
	_refresh_saved_decks_view_button()

func reload_saved_decks_from_store() -> void:
	_load_profile_decks()

func _refresh_profile_labels() -> void:
	if _profile_lbl != null:
		_profile_lbl.text = _active_player_name
	if _deck_name_edit != null and _deck_name_edit.text.strip_edges().is_empty():
		_deck_name_edit.text = LocalProfileStoreScript.DEFAULT_DECK_NAME
	_refresh_saved_decks_view_button()

func _select_saved_deck(deck_id: String) -> void:
	_selected_saved_deck_id = deck_id.strip_edges()
	if _saved_decks_option == null:
		return
	for index in _saved_decks_option.get_item_count():
		var metadata = _saved_decks_option.get_item_metadata(index)
		if str(metadata).strip_edges() != _selected_saved_deck_id:
			continue
		_saved_decks_option.select(index)
		return
	_saved_decks_option.select(0)

func _apply_saved_deck(saved_deck: Dictionary) -> void:
	_selected_saved_deck_id = str(saved_deck.get("deck_id", _selected_saved_deck_id)).strip_edges()
	if _deck_name_edit != null:
		_deck_name_edit.text = str(saved_deck.get("name", LocalProfileStoreScript.DEFAULT_DECK_NAME))
	_deck = {}
	_reinforcements = {}
	var cards = saved_deck.get("cards", {})
	if cards is Dictionary:
		for raw_card_name in (cards as Dictionary).keys():
			var count := int((cards as Dictionary)[raw_card_name])
			if count > 0:
				_deck[str(raw_card_name)] = count
	var reinforcements = saved_deck.get("reinforcements", {})
	if reinforcements is Dictionary:
		for raw_card_name in (reinforcements as Dictionary).keys():
			var count := int((reinforcements as Dictionary)[raw_card_name])
			if count > 0:
				_reinforcements[str(raw_card_name)] = count
	var special_setup = saved_deck.get("special_setup", {})
	_tiamat_slots = TiamatScript.get_slot_card_names_from_setup(special_setup)
	_art_variant_selections = CardArtVariantsScript.get_selections_from_setup(special_setup)
	if not _deck_uses_tiamat():
		_clear_tiamat_slots()
	_remember_selected_saved_deck(_selected_saved_deck_id)
	_select_saved_deck(_selected_saved_deck_id)
	_refresh_saved_deck_gallery(_get_saved_decks())
	_refresh_deck_panel(true, false)
	_mark_current_deck_saved()

func _refresh_saved_deck_gallery(decks: Array[Dictionary]) -> void:
	_saved_decks_cache.clear()
	_saved_decks_cache.append_array(decks)
	if _collection_mode == COLLECTION_MODE_SAVED_DECKS:
		_refresh_grid()
		_queue_collection_layout_refresh()

func _make_saved_deck_cover(saved_deck: Dictionary) -> Control:
	var deck_id := str(saved_deck.get("deck_id", "")).strip_edges()
	var saved_deck_name := str(saved_deck.get("name", "Deck")).strip_edges()
	if saved_deck_name.is_empty():
		saved_deck_name = "Deck"
	var glow_margin := SAVED_DECK_COVER_MARGIN
	var wrapper := MarginContainer.new()
	wrapper.add_theme_constant_override("margin_left", glow_margin)
	wrapper.add_theme_constant_override("margin_top", glow_margin)
	wrapper.add_theme_constant_override("margin_right", glow_margin)
	wrapper.add_theme_constant_override("margin_bottom", glow_margin)
	wrapper.custom_minimum_size = _card_size + Vector2(glow_margin * 2, glow_margin * 2)
	var cover := Button.new()
	cover.flat = false
	cover.custom_minimum_size = _card_size
	cover.focus_mode = Control.FOCUS_NONE
	cover.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cover.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cover.pressed.connect(func() -> void:
		_on_saved_deck_cover_pressed(deck_id)
	)
	wrapper.add_child(cover)

	var actions := VBoxContainer.new()
	actions.anchor_left = 1.0
	actions.anchor_right = 1.0
	actions.anchor_top = 0.0
	actions.anchor_bottom = 0.0
	actions.offset_left = -40
	actions.offset_right = -6
	actions.offset_top = 8
	actions.offset_bottom = 108
	actions.add_theme_constant_override("separation", 6)
	actions.visible = false
	actions.z_index = 10
	actions.mouse_filter = Control.MOUSE_FILTER_PASS
	cover.add_child(actions)

	var copy_btn := Button.new()
	copy_btn.text = "⎘"
	copy_btn.tooltip_text = "Copy Deck"
	copy_btn.custom_minimum_size = Vector2(32, 28)
	copy_btn.focus_mode = Control.FOCUS_NONE
	_apply_saved_deck_action_button_style(copy_btn, Color(0.92, 0.82, 0.32, 1.0))
	copy_btn.pressed.connect(func() -> void:
		_copy_saved_deck(deck_id)
	)
	copy_btn.mouse_entered.connect(func() -> void:
		actions.visible = true
	)
	copy_btn.mouse_exited.connect(func() -> void:
		_queue_saved_deck_actions_visibility_update(cover, actions)
	)
	actions.add_child(copy_btn)

	var export_btn := Button.new()
	export_btn.text = "Ex"
	export_btn.tooltip_text = "Export Deck"
	export_btn.custom_minimum_size = Vector2(32, 28)
	export_btn.focus_mode = Control.FOCUS_NONE
	_apply_saved_deck_action_button_style(export_btn, Color(0.55, 0.82, 1.0, 1.0))
	export_btn.pressed.connect(func() -> void:
		_export_saved_deck(deck_id)
	)
	export_btn.mouse_entered.connect(func() -> void:
		actions.visible = true
	)
	export_btn.mouse_exited.connect(func() -> void:
		_queue_saved_deck_actions_visibility_update(cover, actions)
	)
	actions.add_child(export_btn)

	var delete_btn := Button.new()
	delete_btn.text = "🗑"
	delete_btn.tooltip_text = "Delete Deck"
	delete_btn.custom_minimum_size = Vector2(32, 28)
	delete_btn.focus_mode = Control.FOCUS_NONE
	_apply_saved_deck_action_button_style(delete_btn, Color(1.0, 0.46, 0.40, 1.0))
	delete_btn.pressed.connect(func() -> void:
		_request_delete_saved_deck(deck_id)
	)
	delete_btn.mouse_entered.connect(func() -> void:
		actions.visible = true
	)
	delete_btn.mouse_exited.connect(func() -> void:
		_queue_saved_deck_actions_visibility_update(cover, actions)
	)
	actions.add_child(delete_btn)

	var panel_style := StyleBoxFlat.new()
	var cards = saved_deck.get("cards", {})
	var god := _get_saved_deck_god_template(saved_deck)
	var glow_color := _get_saved_deck_glow_color(god)
	panel_style = _make_saved_deck_cover_style(deck_id == _selected_saved_deck_id, glow_color, false)
	cover.add_theme_stylebox_override("normal", panel_style)
	cover.add_theme_stylebox_override("hover", _make_saved_deck_cover_style(deck_id == _selected_saved_deck_id, glow_color, true))
	cover.add_theme_stylebox_override("pressed", _make_saved_deck_cover_style(deck_id == _selected_saved_deck_id, glow_color, true))
	if god != null and god.art_path != "":
		var art := TextureRect.new()
		art.texture = _get_card_art_texture(god.art_path)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cover.add_child(art)
		cover.mouse_entered.connect(func() -> void:
			actions.visible = true
			_show_preview(god)
		)
	else:
		var fallback := ColorRect.new()
		fallback.color = Color(0.18, 0.21, 0.28)
		fallback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cover.add_child(fallback)
		cover.mouse_entered.connect(func() -> void:
			actions.visible = true
		)
	actions.mouse_entered.connect(func() -> void:
		actions.visible = true
	)
	actions.mouse_exited.connect(func() -> void:
		_queue_saved_deck_actions_visibility_update(cover, actions)
	)
	cover.mouse_exited.connect(func() -> void:
		_queue_saved_deck_actions_visibility_update(cover, actions)
	)

	var text_band := ColorRect.new()
	text_band.color = Color(0.0, 0.0, 0.0, 0.74)
	text_band.anchor_left = 0
	text_band.anchor_right = 1
	text_band.anchor_top = 1
	text_band.anchor_bottom = 1
	text_band.offset_top = -48
	text_band.offset_bottom = 0
	text_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.add_child(text_band)

	var info := VBoxContainer.new()
	info.anchor_left = 0
	info.anchor_right = 1
	info.anchor_top = 1
	info.anchor_bottom = 1
	info.offset_left = 8
	info.offset_right = -8
	info.offset_top = -46
	info.offset_bottom = -6
	info.add_theme_constant_override("separation", 2)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.add_child(info)

	var name_lbl := Label.new()
	name_lbl.text = saved_deck_name
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_lbl.add_theme_font_size_override("font_size", 12)
	name_lbl.add_theme_color_override("font_color", Color(1.0, 0.97, 0.82))
	info.add_child(name_lbl)

	var god_lbl := Label.new()
	god_lbl.text = _get_saved_deck_god_name(saved_deck)
	god_lbl.add_theme_font_size_override("font_size", 10)
	god_lbl.modulate = Color(0.72, 0.82, 0.96)
	info.add_child(god_lbl)

	var count_lbl := Label.new()
	count_lbl.text = "%d cards" % _count_cards_in_dictionary(cards)
	count_lbl.add_theme_font_size_override("font_size", 10)
	count_lbl.modulate = Color(0.82, 0.82, 0.82)
	info.add_child(count_lbl)

	return wrapper

func _make_new_deck_cover() -> Control:
	var glow_margin := SAVED_DECK_COVER_MARGIN
	var wrapper := MarginContainer.new()
	wrapper.add_theme_constant_override("margin_left", glow_margin)
	wrapper.add_theme_constant_override("margin_top", glow_margin)
	wrapper.add_theme_constant_override("margin_right", glow_margin)
	wrapper.add_theme_constant_override("margin_bottom", glow_margin)
	wrapper.custom_minimum_size = _card_size + Vector2(glow_margin * 2, glow_margin * 2)

	var cover := Button.new()
	cover.flat = false
	cover.custom_minimum_size = _card_size
	cover.focus_mode = Control.FOCUS_NONE
	cover.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cover.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cover.pressed.connect(_new_deck)
	wrapper.add_child(cover)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.11, 0.16)
	style.border_color = Color(0.28, 0.32, 0.42)
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		style.set_border_width(side as Side, 2)
	cover.add_theme_stylebox_override("normal", style)

	var hover_style := style.duplicate() as StyleBoxFlat
	hover_style.border_color = Color(0.95, 0.82, 0.38)
	cover.add_theme_stylebox_override("hover", hover_style)
	cover.add_theme_stylebox_override("pressed", hover_style)

	var plus_label := Label.new()
	plus_label.text = "+"
	plus_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plus_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	plus_label.add_theme_font_size_override("font_size", 56)
	plus_label.add_theme_color_override("font_color", Color(0.95, 0.82, 0.38))
	plus_label.anchor_left = 0
	plus_label.anchor_right = 1
	plus_label.anchor_top = 0
	plus_label.anchor_bottom = 1
	plus_label.offset_top = -20
	plus_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.add_child(plus_label)

	var caption := Label.new()
	caption.text = "New Deck"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 16)
	caption.add_theme_color_override("font_color", Color(0.95, 0.95, 0.95))
	caption.anchor_left = 0
	caption.anchor_right = 1
	caption.anchor_top = 1
	caption.anchor_bottom = 1
	caption.offset_top = -42
	caption.offset_bottom = -10
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.add_child(caption)

	return wrapper

func _make_saved_deck_cover_style(is_selected: bool, glow_color: Color, hovered: bool) -> StyleBoxFlat:
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.12, 0.13, 0.18)
	panel_style.border_color = Color(0.95, 0.82, 0.38) if is_selected else Color(0.28, 0.32, 0.42)
	panel_style.corner_radius_top_left = 8
	panel_style.corner_radius_top_right = 8
	panel_style.corner_radius_bottom_left = 8
	panel_style.corner_radius_bottom_right = 8
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		panel_style.set_border_width(side as Side, 2)
	if hovered and glow_color.a > 0.0:
		panel_style.shadow_color = glow_color
		panel_style.shadow_size = 24
		panel_style.shadow_offset = Vector2.ZERO
		if not is_selected:
			panel_style.border_color = Color(0.28, 0.32, 0.42)
	return panel_style

func _get_saved_deck_glow_color(god: Card) -> Color:
	if god == null:
		return Color(0.0, 0.0, 0.0, 0.0)
	match god.culture:
		"Triskelion":
			return Color(0.25, 0.56, 1.0, 0.95)
		"Norse":
			return Color(0.28, 0.92, 0.50, 0.95)
		"Ancient":
			return Color(0.02, 0.02, 0.02, 0.95)
		"Tian":
			return Color(1.0, 0.88, 0.24, 0.95)
		"Nahutl", "Nahuatl":
			return Color(0.94, 0.24, 0.18, 0.95)
		"Olympic":
			return Color(0.66, 0.34, 0.98, 0.95)
	return Color(0.0, 0.0, 0.0, 0.0)

func _on_saved_deck_cover_pressed(deck_id: String) -> void:
	if deck_id.is_empty():
		return
	_select_saved_deck(deck_id)
	_load_selected_deck()

func _queue_saved_deck_actions_visibility_update(cover: Control, actions: Control) -> void:
	if cover == null or actions == null or not cover.is_inside_tree() or cover.is_queued_for_deletion():
		return
	if not is_instance_valid(cover) or not is_instance_valid(actions):
		return
	call_deferred("_update_saved_deck_actions_visibility", cover.get_instance_id(), actions.get_instance_id())

func _update_saved_deck_actions_visibility(cover_id: int, actions_id: int) -> void:
	var cover := instance_from_id(cover_id) as Control
	var actions := instance_from_id(actions_id) as Control
	# A grid rebuild can detach the cover before the deferred call runs.
	if cover == null or actions == null or cover.get_viewport() == null:
		return
	var mouse_position := cover.get_global_mouse_position()
	var cover_rect := Rect2(cover.global_position, cover.size)
	actions.visible = cover_rect.has_point(mouse_position)

func _make_saved_decks_empty_state() -> Control:
	var empty_state := PanelContainer.new()
	empty_state.custom_minimum_size = Vector2(maxf(260.0, _card_size.x * 1.8), maxf(160.0, _card_size.y * 0.8))
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.11, 0.16)
	style.border_color = Color(0.22, 0.26, 0.34)
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_left = 10
	style.corner_radius_bottom_right = 10
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		style.set_border_width(side as Side, 1)
	empty_state.add_theme_stylebox_override("panel", style)

	var label := Label.new()
	label.text = "No saved decks yet.\nBuild a deck and press Save Deck."
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 14)
	label.modulate = Color(0.82, 0.82, 0.86)
	empty_state.add_child(label)
	return empty_state

func _get_saved_deck_god_template(saved_deck: Dictionary) -> Card:
	var cards = saved_deck.get("cards", {})
	if not (cards is Dictionary):
		return null
	for raw_card_name in (cards as Dictionary).keys():
		if int((cards as Dictionary)[raw_card_name]) <= 0:
			continue
		var card := _find_template(str(raw_card_name))
		if card != null and card.is_god:
			return card
	return null

func _get_saved_deck_god_name(saved_deck: Dictionary) -> String:
	var god := _get_saved_deck_god_template(saved_deck)
	if god == null:
		return "No god selected"
	return god.get_display_name_for_control(null)

func _count_cards_in_dictionary(cards) -> int:
	if not (cards is Dictionary):
		return 0
	var total := 0
	for value in (cards as Dictionary).values():
		total += int(value)
	return total

func _can_sync_account_decks() -> bool:
	if _online_lobby_client == null or not is_instance_valid(_online_lobby_client):
		return false
	if str(_online_lobby_client.current_account_id).strip_edges().is_empty():
		return false
	return _online_lobby_client.is_authenticated()

func _set_status_flash(message: String) -> void:
	if _status_flash_lbl == null:
		return
	_status_flash_lbl.text = " " if message.is_empty() else message
	if not message.is_empty():
		_status_flash_timer.start()

func _update_validation() -> void:
	var validation := DeckValidatorScript.new().validate_deck(
		_deck,
		_get_deck_special_setup(),
		_reinforcements
	)
	var regular_count := int(validation.get("regular_count", _count_regular_cards_in_current_deck()))
	var power_count := int(validation.get("power_count", _count_powers_in_current_deck()))
	var reinforcement_count := _count_cards_in_dictionary(_reinforcements)
	var reinforcement_limit := DeckValidatorScript.get_reinforcement_limit(regular_count, power_count)
	var summary := "Main: %d / %d regular      Reinforcements: %d / %d" % [
		regular_count,
		MIN_REGULAR_CARDS,
		reinforcement_count,
		reinforcement_limit
	]
	var is_valid := bool(validation.get("is_valid", false))
	var error := str(validation.get("error", "")).strip_edges()
	# Keep the status and validation area the same height as messages change.
	var error_line := " " if error.is_empty() else error
	_validation_lbl.text = "%s\n%s" % [summary, error_line]
	_validation_lbl.modulate = Color(0.5, 1.0, 0.55) if is_valid else Color(1.0, 0.72, 0.42)
	_validation_lbl.tooltip_text = error

func _legacy_validation_details() -> void:
	var total := 0
	var god_count := 0
	var power_count := 0
	var regular_count := 0
	var legendary_count := 0
	var tiamat_slot_count := _count_tiamat_occupied_slots()
	var invalid_culture_cards: PackedStringArray = []
	var illegal_active_gods: PackedStringArray = []
	var duplicate_powers: PackedStringArray = []
	var god_culture := ""
	var god_name := ""
	var god_template: GodCard = null

	for card_name: String in _deck:
		var cnt: int = _deck[card_name]
		var card := _find_template(card_name)
		if card == null:
			continue
		total += cnt
		if card.is_god:
			god_count += cnt
			if god_name == "":
				god_name = card.card_name
				god_culture = card.culture
				god_template = card as GodCard
		elif card.is_power and not card.is_god:
			power_count += cnt
			if cnt > 1:
				duplicate_powers.append(card.card_name)
		else:
			regular_count += cnt
			if card.is_legendary:
				legendary_count += cnt

	if god_culture != "":
		for card_name: String in _deck:
			var card := _find_template(card_name)
			if card == null or card.is_god:
				continue
			if card is ActiveGodCard:
				if _is_illegal_active_god_for_god(card, god_template):
					illegal_active_gods.append(card.card_name)
					var illegal_count := int(_deck.get(card_name, 0))
					regular_count -= illegal_count
					if card.is_legendary:
						legendary_count -= illegal_count
				continue
			if god_template != null and god_template.uses_culture_locked_deckbuilding():
				if not god_template.can_include_card_in_culture_locked_deck(card):
					invalid_culture_cards.append(card.card_name)
			elif card.is_power and not _is_power_compatible_with_culture(card, god_culture):
				invalid_culture_cards.append(card.card_name)

	var max_legends := int(regular_count / 10.0)
	var lines: PackedStringArray = []
	var ok := true
	var occupied_power_slots := power_count + tiamat_slot_count

	if god_count == 0:
		lines.append("✗ God: none required");   ok = false
	elif god_count == 1:
		lines.append("✓ God: present")
	else:
		lines.append("✗ God: max 1");           ok = false

	if power_count <= 3:
		lines.append("✓ Powers: %d / 3" % power_count)
	else:
		lines.append("✗ Powers: %d / 3" % power_count); ok = false

	if occupied_power_slots <= 3:
		lines.append("✓ Occupied Power Slots: %d / 3" % occupied_power_slots)
	else:
		lines.append("✗ Occupied Power Slots: %d / 3" % occupied_power_slots); ok = false

	if duplicate_powers.is_empty():
		lines.append("✓ Power copies: unique")
	else:
		lines.append("✗ Power copies: %s" % ", ".join(duplicate_powers)); ok = false

	if invalid_culture_cards.is_empty():
		if god_template != null and god_template.uses_culture_locked_deckbuilding():
			lines.append("✓ Deck culture: Neutral or %s" % god_culture)
		elif god_culture != "":
			lines.append("✓ Power culture: Neutral or %s" % god_culture)
	elif god_name != "":
		if god_template != null and god_template.uses_culture_locked_deckbuilding():
			lines.append("✗ Deck culture: %s" % ", ".join(invalid_culture_cards)); ok = false
		else:
			lines.append("✗ Power culture: %s" % ", ".join(invalid_culture_cards)); ok = false

	if legendary_count <= max_legends:
		lines.append("✓ Legendaries: %d / %d" % [legendary_count, max_legends])
	else:
		lines.append("✗ Legendaries: %d / %d" % [legendary_count, max_legends]); ok = false

	if regular_count < MIN_REGULAR_CARDS:
		lines.append("✗ Regular Cards: %d (min %d, God/Powers excluded)" % [regular_count, MIN_REGULAR_CARDS]); ok = false
	else:
		lines.append("✓ Regular Cards: %d / %d" % [regular_count, MIN_REGULAR_CARDS])

	if _deck_uses_tiamat() or tiamat_slot_count > 0:
		if _deck_uses_tiamat():
			lines.append("✓ Matriarch Rule: enabled")
		else:
			lines.append("✗ Matriarch Rule: requires Tiamat as your god"); ok = false
		lines.append("  Matriarch Slots: %d / %d" % [tiamat_slot_count, TiamatScript.POWER_SLOT_COUNT])
		for slot_index in range(TiamatScript.POWER_SLOT_COUNT):
			var slot_total := _get_tiamat_slot_level_total(slot_index)
			if slot_total <= TiamatScript.MAX_SLOT_LEVEL_TOTAL:
				lines.append("  Slot %d Levels: %d / %d" % [slot_index + 1, slot_total, TiamatScript.MAX_SLOT_LEVEL_TOTAL])
			else:
				lines.append("✗ Slot %d Levels: %d / %d" % [slot_index + 1, slot_total, TiamatScript.MAX_SLOT_LEVEL_TOTAL]); ok = false

	if illegal_active_gods.is_empty():
		if god_template != null:
			lines.append("✓ Active Gods: own form excluded")
	else:
		lines.append("✗ Active Gods: illegal in main deck: %s" % ", ".join(illegal_active_gods)); ok = false

	lines.append("  Total Cards: %d" % total)

	_validation_lbl.text = "\n".join(lines)
	_validation_lbl.modulate = Color(0.5, 1.0, 0.55) if ok else Color(1.0, 0.85, 0.45)

func _update_count_badges() -> void:
	for card_name: String in _count_badges:
		var lbl: Label = _count_badges[card_name]
		if not is_instance_valid(lbl):
			continue
		var main_count := int(_deck.get(card_name, 0))
		var reinforcement_count := int(_reinforcements.get(card_name, 0))
		var count := main_count + reinforcement_count
		if main_count > 0 and reinforcement_count > 0:
			lbl.text = "×%d +%dR" % [main_count, reinforcement_count]
			lbl.add_theme_font_size_override("font_size", 12)
		elif reinforcement_count > 0:
			lbl.text = "×%dR" % reinforcement_count
			lbl.add_theme_font_size_override("font_size", 14)
		else:
			lbl.text = "×%d" % main_count if main_count > 0 else ""
			lbl.add_theme_font_size_override("font_size", 14)

		# Dim card when at max copies
		var card := _find_template(card_name)
		var is_max := card != null and count >= _max_copies(card)
		# Dim overlay is the last child of the card root
		var card_root := lbl.get_parent()
		if card_root:
			var dim_node := card_root.get_node_or_null("DimOverlay")
			if dim_node is ColorRect:
				dim_node.color = Color(0.0, 0.0, 0.0, 0.5) if is_max else Color(0.0, 0.0, 0.0, 0.0)
	_update_collection_selection_visuals()

# ── preview ────────────────────────────────────────────────────────
func _show_preview(card: Card, force: bool = false) -> void:
	if not force and not _selected_collection_card_name.is_empty() and card != null and card.card_name != _selected_collection_card_name:
		return
	_preview_card_name = card.card_name
	var preview_art_path := _get_selected_art_path(card)
	if preview_art_path != "":
		_prev_art.texture = _get_card_art_texture(preview_art_path)
	else:
		_prev_art.texture = null
	_refresh_preview_level_badge(card)

	_prev_name.text = card.get_display_name_for_control(_prev_name)

	var type_parts := PackedStringArray()
	var primary_type := _get_type_label(card)
	if CardDetailContentBuilder.is_display_type_label(primary_type):
		type_parts.append(primary_type)
	if card.culture != "":
		type_parts.append(card.culture)
	var subtypes := CardDetailContentBuilder.display_type_tags(card.card_types)
	if not subtypes.is_empty():
		type_parts.append(" / ".join(subtypes))
	_prev_type.text = " · ".join(type_parts)
	_prev_type.tooltip_text = _prev_type.text
	_prev_type.add_theme_color_override("font_color", _get_type_color(card))

	var stat_parts := _get_card_stat_summary_parts(card, false, true)
	_prev_stats.text = "  ".join(stat_parts)

	var preview_sections: Array[String] = []
	if card.has_type("Shapeshifter"):
		var hover_detail_lines := card.get_hover_detail_lines()
		if hover_detail_lines.size() > 0:
			preview_sections.append("\n".join(hover_detail_lines))

	if card.ability_text != "":
		preview_sections.append(
			BaseCard.apply_keyword_hints(BaseCard.apply_action_cost_symbols(card.get_display_ability_bbcode_text(), card))
		)
	if card.should_show_flavor_text_in_hover():
		var escaped_flavor := _escape_preview_bbcode_text(card.flavor_text)
		preview_sections.append("[color=#7f7f89][i]%s[/i][/color]" % escaped_flavor)
	var preview_body := "\n\n".join(preview_sections)
	_prev_ability.text = preview_body
	_prev_ability.custom_minimum_size.y = 64 if not preview_body.is_empty() else 0
	_prev_flavor.text = ""

func _get_selected_art_path(card: Card) -> String:
	if card == null:
		return ""
	var variants := card.get_art_variant_paths()
	var variant_index := int(_art_variant_selections.get(card.card_name, 0))
	if variant_index >= 0 and variant_index < variants.size():
		return variants[variant_index]
	return card.art_path

func _cycle_card_art(card: Card) -> void:
	var variants := card.get_art_variant_paths()
	if variants.size() <= 1:
		return
	_push_current_deck_undo_state()
	var next_index := (int(_art_variant_selections.get(card.card_name, 0)) + 1) % variants.size()
	if next_index == 0:
		_art_variant_selections.erase(card.card_name)
	else:
		_art_variant_selections[card.card_name] = next_index
	_refresh_grid()
	if _preview_card_name == card.card_name:
		_show_preview(card, true)

# ── filter ─────────────────────────────────────────────────────────
func _input(event: InputEvent) -> void:
	if not visible or is_instance_valid(_bot_submission_overlay):
		return
	if _try_handle_visual_deck_card_drag_input(event):
		get_viewport().set_input_as_handled()
		return
	if _try_handle_deck_row_drag_input(event):
		get_viewport().set_input_as_handled()
		return
	if _try_handle_collection_card_drag_input(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.pressed and not _selected_collection_card_name.is_empty():
			if mouse_event.button_index == MOUSE_BUTTON_RIGHT:
				_clear_selected_collection_card()
				get_viewport().set_input_as_handled()
				return
			if mouse_event.button_index == MOUSE_BUTTON_LEFT \
					and _should_clear_selection_for_left_click(mouse_event.global_position):
				_clear_selected_collection_card()
				get_viewport().set_input_as_handled()
				return
	if event is not InputEventKey:
		return
	var key_event := event as InputEventKey
	if not key_event.pressed:
		return
	if _try_handle_deck_undo_shortcut(key_event):
		get_viewport().set_input_as_handled()
		return
	if _try_handle_page_key(key_event.keycode, key_event.echo):
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if not visible or is_instance_valid(_bot_submission_overlay):
		return
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.pressed and _handle_deckbuilder_wheel_button(mouse_event.button_index):
			get_viewport().set_input_as_handled()
			return
		if mouse_event.pressed \
				and (mouse_event.button_index == MOUSE_BUTTON_LEFT or mouse_event.button_index == MOUSE_BUTTON_RIGHT) \
				and _selected_collection_card_name != "":
			_clear_selected_collection_card()
		return
	if event is not InputEventKey:
		return
	var key_event := event as InputEventKey
	if not key_event.pressed:
		return
	if _try_handle_deck_undo_shortcut(key_event):
		get_viewport().set_input_as_handled()
		return
	if _try_handle_page_key(key_event.keycode, key_event.echo):
		get_viewport().set_input_as_handled()

func _try_handle_collection_card_drag_input(event: InputEvent) -> bool:
	if _collection_drag_card == null:
		return false
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if motion.global_position.distance_to(_collection_drag_start_pos) >= COLLECTION_DRAG_THRESHOLD:
			_collection_drag_active = true
		if _collection_drag_active:
			_ensure_collection_card_drag_ghost(motion.global_position)
			return true
		return false
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_LEFT and not mouse_event.pressed:
			_finish_collection_card_drag(mouse_event.global_position)
			return true
	return false

func _try_handle_deck_row_drag_input(event: InputEvent) -> bool:
	if _deck_row_drag_card == null:
		return false
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if motion.global_position.distance_to(_deck_row_drag_start_pos) >= COLLECTION_DRAG_THRESHOLD:
			_deck_row_drag_active = true
		if _deck_row_drag_active:
			_ensure_deck_row_drag_ghost(motion.global_position)
			return true
		return false
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_LEFT and not mouse_event.pressed:
			_finish_deck_row_drag(mouse_event.global_position)
			return true
	return false

func _toggle_filter(filter_label: String) -> void:
	_clear_selected_collection_card()
	_set_collection_mode(COLLECTION_MODE_CARDS, false)
	if filter_label == "All":
		_filters.clear()
	elif _filters.has(filter_label):
		_filters.erase(filter_label)
	else:
		_filters.append(filter_label)
	_current_page = 0
	_refresh_filter_button_states()
	_rebuild_filtered_cards_cache()
	_refresh_collection_grid_and_layout()

func _set_faction_filter(new_faction: String) -> void:
	_clear_selected_collection_card()
	_set_collection_mode(COLLECTION_MODE_CARDS, false)
	_faction_filter = new_faction
	_current_page = 0
	_refresh_faction_button_states()
	_rebuild_filtered_cards_cache()
	_refresh_collection_grid_and_layout()

func _set_level_filter(new_filter: String) -> void:
	_clear_selected_collection_card()
	_set_collection_mode(COLLECTION_MODE_CARDS, false)
	_level_filter = new_filter
	_current_page = 0
	_refresh_level_filter_button_states()
	_rebuild_filtered_cards_cache()
	_refresh_collection_grid_and_layout()

func _set_search_query(new_query: String) -> void:
	_clear_selected_collection_card()
	_set_collection_mode(COLLECTION_MODE_CARDS, false)
	var normalized_query := new_query.strip_edges()
	if normalized_query == _search_query:
		return
	_search_query = normalized_query
	_current_page = 0
	_rebuild_filtered_cards_cache()
	_refresh_collection_grid_and_layout()

func _set_collection_rows(rows: int) -> void:
	if rows == _collection_rows:
		return
	_clear_selected_collection_card()
	_collection_rows = max(1, rows)
	_current_page = 0
	_refresh_collection_grid_and_layout()

func _set_collection_sort(new_sort: String) -> void:
	if new_sort == _collection_sort:
		return
	_clear_selected_collection_card()
	_set_collection_mode(COLLECTION_MODE_CARDS, false)
	_collection_sort = new_sort
	_current_page = 0
	_rebuild_filtered_cards_cache()
	_refresh_collection_grid_and_layout()

# helpers
func _refresh_collection_grid_and_layout() -> void:
	_refresh_grid()
	_update_count_badges()
	if is_instance_valid(_collection_host) and is_instance_valid(_grid) and _collection_host.size.x > 0.0 and _collection_host.size.y > 0.0:
		_update_collection_layout()
	else:
		_queue_collection_layout_refresh()

func _show_previous_page() -> void:
	if _current_page <= 0:
		return
	_clear_selected_collection_card()
	_current_page -= 1
	_refresh_grid()

func _show_next_page() -> void:
	var total_pages := _page_count(_current_grid_total())
	if _current_page >= total_pages - 1:
		return
	_clear_selected_collection_card()
	_current_page += 1
	_refresh_grid()

func _try_handle_page_key(keycode: Key, is_echo: bool) -> bool:
	if keycode != KEY_LEFT and keycode != KEY_RIGHT:
		return false

	if is_echo:
		var now := Time.get_ticks_msec()
		if now - _last_page_turn_ms < PAGE_REPEAT_INTERVAL_MS:
			return true
		_last_page_turn_ms = now
	else:
		_last_page_turn_ms = Time.get_ticks_msec()

	if keycode == KEY_LEFT:
		_show_previous_page()
	else:
		_show_next_page()
	return true

func _try_handle_deck_undo_shortcut(key_event: InputEventKey) -> bool:
	if key_event.echo:
		return false
	if _is_text_input_focused():
		return false
	if key_event.alt_pressed or key_event.shift_pressed:
		return false
	if key_event.keycode != KEY_Z:
		return false
	if not key_event.ctrl_pressed and not key_event.meta_pressed:
		return false
	return _undo_last_deck_change()

func _queue_collection_layout_refresh() -> void:
	if _collection_layout_refresh_queued:
		return
	_collection_layout_refresh_queued = true
	call_deferred("_flush_collection_layout_refresh")

func _flush_collection_layout_refresh() -> void:
	_collection_layout_refresh_queued = false
	_update_collection_layout()

func _queue_responsive_layout_refresh() -> void:
	if _responsive_layout_refresh_queued:
		return
	_responsive_layout_refresh_queued = true
	call_deferred("_update_responsive_layout")

func _update_responsive_layout() -> void:
	_responsive_layout_refresh_queued = false
	if not is_instance_valid(_deck_panel) or not is_instance_valid(_body_grid):
		return

	var viewport_width := size.x
	var viewport_height := size.y
	if viewport_width <= 0.0:
		return

	var use_visual_deck_layout := _visual_deck_view_enabled
	var use_stacked_layout := not use_visual_deck_layout and viewport_width < STACKED_LAYOUT_WIDTH_THRESHOLD
	var use_two_columns := not use_stacked_layout and not use_visual_deck_layout
	_body_grid.columns = 2 if use_two_columns else 1
	# In the side-by-side layout, let the containers allocate the remaining
	# viewport height after the toolbars and footers take their actual space.
	var column_min_height := _body_scroll.size.y if use_stacked_layout else 0.0

	var target_panel_width := clampf(floor(viewport_width * 0.34), MIN_DECK_PANEL_WIDTH, MAX_DECK_PANEL_WIDTH)
	if not use_two_columns:
		target_panel_width = _body_scroll.size.x
	elif viewport_width < 1100.0:
		target_panel_width = minf(target_panel_width, NARROW_DECK_PANEL_WIDTH)

	_deck_panel.custom_minimum_size = Vector2(target_panel_width if use_two_columns else 0.0, column_min_height)
	_deck_panel.size_flags_horizontal = Control.SIZE_FILL if use_two_columns else Control.SIZE_EXPAND_FILL
	if is_instance_valid(_collection_panel):
		_collection_panel.visible = not use_visual_deck_layout
		_collection_panel.custom_minimum_size.y = column_min_height
	if is_instance_valid(_preview_outer):
		_preview_outer.visible = not use_visual_deck_layout
	if is_instance_valid(_deck_scroll_nav_bar):
		_deck_scroll_nav_bar.visible = not use_visual_deck_layout
	if is_instance_valid(_deck_footer_buttons):
		_deck_footer_buttons.visible = not use_visual_deck_layout
	if is_instance_valid(_autofill_deck_btn):
		_autofill_deck_btn.visible = not use_visual_deck_layout
	if is_instance_valid(_deck_status_box):
		_deck_status_box.visible = not use_visual_deck_layout

	var preview_height := 252.0
	if is_instance_valid(_preview_outer) and _preview_outer.visible:
		if target_panel_width <= COMPACT_PREVIEW_WIDTH_THRESHOLD:
			preview_height = 212.0
		if viewport_height < 1200.0:
			preview_height = min(preview_height, 228.0)
		if viewport_height < 900.0:
			preview_height = min(preview_height, 204.0)
		if viewport_height < 800.0:
			preview_height = min(preview_height, 184.0)
		if viewport_height < 720.0:
			preview_height = min(preview_height, 164.0)
		_preview_outer.custom_minimum_size.y = preview_height

	if is_instance_valid(_preview_layout):
		_preview_layout.add_theme_constant_override("separation", 4 if target_panel_width <= COMPACT_PREVIEW_WIDTH_THRESHOLD else 6)

	if is_instance_valid(_prev_art):
		if target_panel_width <= COMPACT_PREVIEW_WIDTH_THRESHOLD:
			_prev_art.custom_minimum_size = Vector2(80, 108)
		else:
			_prev_art.custom_minimum_size = Vector2(104, 140)

	if is_instance_valid(_preview_text_box):
		_preview_text_box.custom_minimum_size.x = 0

	if is_instance_valid(_deck_scroll):
		_deck_scroll.custom_minimum_size.y = 420.0 if use_visual_deck_layout else 72.0
		call_deferred("_update_deck_scroll_nav_buttons")
		call_deferred("_layout_visual_deck_view")

	if is_instance_valid(_prev_page_btn):
		var page_button_width := 96.0 if viewport_width < 1100.0 else 120.0
		_prev_page_btn.custom_minimum_size.x = page_button_width
	if is_instance_valid(_next_page_btn):
		var next_button_width := 96.0 if viewport_width < 1100.0 else 120.0
		_next_page_btn.custom_minimum_size.x = next_button_width

func _update_collection_layout() -> void:
	if not is_instance_valid(_collection_host) or not is_instance_valid(_grid):
		return

	var available: Vector2 = _collection_host.size
	available.y = maxf(1.0, available.y - COLLECTION_GRID_TOP_INSET)
	if available.x <= 0.0 or available.y <= 0.0:
		return

	var aspect: float = CARD_W / float(CARD_H)
	var previous_page_grid_columns := _page_grid_columns
	var previous_page_visible_rows := _page_visible_collection_rows
	var columns := 1
	var next_size := Vector2(CARD_W, CARD_H)
	var visible_rows := 1

	# Size and paginate using the full tile footprint, including the saved
	# deck's glow margins. _card_size itself is the inner cover size.
	var cover_padding := float(SAVED_DECK_COVER_MARGIN * 2) if _collection_mode == COLLECTION_MODE_SAVED_DECKS else 0.0
	var footer_height := COLLECTION_ADD_FOOTER_HEIGHT if _collection_mode == COLLECTION_MODE_CARDS else 0.0
	var base_max_card_height = floor((available.y - COLLECTION_GAP * float(_collection_rows - 1)) / float(_collection_rows))
	base_max_card_height = max(base_max_card_height, cover_padding + footer_height + 1.0)
	var base_visual_height = maxf(1.0, base_max_card_height - cover_padding - footer_height)
	var base_estimated_width = floor(base_visual_height * aspect) + cover_padding
	var base_columns = max(1, int(floor((available.x + COLLECTION_GAP) / max(1.0, base_estimated_width + COLLECTION_GAP))))
	var base_width_limited = floor((available.x - COLLECTION_GAP * float(base_columns - 1)) / float(base_columns))
	var base_height_from_width = floor(maxf(1.0, base_width_limited - cover_padding) / aspect) + footer_height + cover_padding

	if base_height_from_width < base_max_card_height:
		base_max_card_height = base_height_from_width
		base_estimated_width = base_width_limited
	else:
		base_estimated_width = floor(maxf(1.0, base_max_card_height - cover_padding - footer_height) * aspect) + cover_padding

	var base_card_size := Vector2(max(1.0, base_estimated_width - cover_padding), max(1.0, base_max_card_height - cover_padding))
	var tile_height: float = base_card_size.y + cover_padding
	var base_visible_rows := maxi(1, mini(_collection_rows, int(floor((available.y + COLLECTION_GAP) / max(1.0, tile_height + COLLECTION_GAP)))))
	next_size = base_card_size
	columns = base_columns
	visible_rows = base_visible_rows
	_page_grid_columns = columns
	_page_visible_collection_rows = visible_rows

	_grid.custom_minimum_size.y = visible_rows * tile_height + COLLECTION_GAP * float(visible_rows - 1)

	if columns != _grid_columns \
			or next_size != _card_size \
			or visible_rows != _visible_collection_rows \
			or previous_page_grid_columns != _page_grid_columns \
			or previous_page_visible_rows != _page_visible_collection_rows:
		_grid_columns = columns
		_card_size = next_size
		_visible_collection_rows = visible_rows
		_refresh_grid()
		return

	_update_pagination_controls(_current_grid_total())

func _filtered_cards() -> Array:
	return _filtered_cards_cache

func _rebuild_filtered_cards_cache() -> void:
	_filtered_cards_cache.clear()
	var selected_god := _get_selected_god_template()
	for card in _all_cards:
		if selected_god != null and card.is_god and not _filters.has("Gods"):
			continue
		if not _matches_filter(card):
			continue
		if not _show_illegal_cards and not _get_card_unavailable_reason(card).is_empty():
			continue
		_filtered_cards_cache.append(card)
	if _collection_sort == "Alphabetical":
		_filtered_cards_cache.sort_custom(_alphabetical_card_less)

func _alphabetical_card_less(a: Card, b: Card) -> bool:
	var a_name := a.get_normalized_card_name().to_lower()
	var b_name := b.get_normalized_card_name().to_lower()
	if a_name == b_name:
		return a.card_name < b.card_name
	return a_name < b_name

func _get_card_art_texture(art_path: String) -> Texture2D:
	if art_path == "":
		return null
	if _art_cache.has(art_path):
		return _art_cache[art_path] as Texture2D
	var tex := load(art_path) as Texture2D
	_art_cache[art_path] = tex
	return tex

func _page_size() -> int:
	return max(1, _page_grid_columns * _page_visible_collection_rows)

func _page_count(total_cards: int) -> int:
	if total_cards <= 0:
		return 1
	return max(1, int(ceil(total_cards / float(_page_size()))))

func _update_pagination_controls(total_cards: int) -> void:
	if not is_instance_valid(_page_label):
		return

	var total_pages := _page_count(total_cards)
	var shown_start := 0
	var shown_end := 0
	if total_cards > 0:
		shown_start = _current_page * _page_size() + 1
		shown_end = mini((_current_page + 1) * _page_size(), total_cards)

	var item_label := "cards" if _collection_mode == COLLECTION_MODE_CARDS else "saved decks"
	_page_label.text = "Page %d / %d    %d-%d of %d %s" % [_current_page + 1, total_pages, shown_start, shown_end, total_cards, item_label]
	_prev_page_btn.disabled = (_current_page <= 0)
	_next_page_btn.disabled = (_current_page >= total_pages - 1)

func _current_grid_total() -> int:
	if _collection_mode == COLLECTION_MODE_SAVED_DECKS:
		return _saved_decks_cache.size() + 1
	return _filtered_cards_cache.size()

func _toggle_saved_decks_view() -> void:
	if _collection_mode == COLLECTION_MODE_SAVED_DECKS:
		_set_collection_mode(COLLECTION_MODE_CARDS)
	else:
		_set_collection_mode(COLLECTION_MODE_SAVED_DECKS)

func _set_collection_mode(mode: String, reset_page: bool = true) -> void:
	if mode != COLLECTION_MODE_CARDS and mode != COLLECTION_MODE_SAVED_DECKS:
		return
	if _collection_mode == mode:
		_refresh_saved_decks_view_button()
		_queue_collection_layout_refresh()
		return
	_clear_selected_collection_card()
	_collection_mode = mode
	if reset_page:
		_current_page = 0
	_refresh_saved_decks_view_button()
	_refresh_grid()
	_queue_collection_layout_refresh()

func _refresh_saved_decks_view_button() -> void:
	if _saved_decks_view_btn == null:
		return
	var saved_decks_mode := _collection_mode == COLLECTION_MODE_SAVED_DECKS
	_saved_decks_view_btn.text = "Back to Cards" if saved_decks_mode else "Saved Decks"
	if _card_view_label != null:
		_card_view_label.text = "Deck Size:" if saved_decks_mode else "Card View:"
	if _card_overlays_toggle != null:
		_card_overlays_toggle.visible = not saved_decks_mode
	if _show_illegal_toggle != null:
		_show_illegal_toggle.visible = not saved_decks_mode

func _max_copies(card: Card) -> int:
	if card.is_god:       return 1
	if card.is_power:     return 1
	if card is ActiveGodCard: return 1
	if card.is_legendary: return 1
	return 3

func _get_autofill_candidates(legendary_only: bool) -> Array[Card]:
	var candidates: Array[Card] = []
	var god := _get_selected_god_template() as GodCard
	for card: Card in _all_cards:
		if not _can_autofill_regular_card(card, god, legendary_only):
			continue
		candidates.append(card)
	return candidates

func _get_preferred_autofill_regular_candidates() -> Array[Card]:
	var candidates: Array[Card] = []
	var god := _get_selected_god_template() as GodCard
	if god == null:
		return candidates
	for card: Card in _all_cards:
		if not _is_regular_card(card) or card.is_single_player_card:
			continue
		if int(_deck.get(card.card_name, 0)) + int(_reinforcements.get(card.card_name, 0)) >= _max_copies(card):
			continue
		if not _is_card_compatible_with_selected_god(card, god):
			continue
		if _is_preferred_autofill_card_for_god(card, god):
			candidates.append(card)
	return candidates

func _is_preferred_autofill_card_for_god(card: Card, god: GodCard) -> bool:
	if card == null or god == null:
		return false
	match god.card_name:
		"Thor", "Freyja":
			return card.has_type("Warrior") and card.culture == "Norse"
		"Tezcatlipoca, the Smoking Mirror":
			return card.has_type("Shapeshifter")
		"Guan Yu":
			return _is_tactic_counter_card(card)
		_:
			return false

func _get_autofill_power_candidates() -> Array[Card]:
	var candidates: Array[Card] = []
	var god := _get_selected_god_template() as GodCard
	for card: Card in _all_cards:
		if not _can_autofill_power_card(card, god):
			continue
		candidates.append(card)
	return candidates

func _count_regular_cards_in_current_deck() -> int:
	var total := 0
	var god := _get_selected_god_template() as GodCard
	for card_name: String in _deck:
		var card := _find_template(card_name)
		if not _is_regular_card(card):
			continue
		if _is_illegal_active_god_for_god(card, god):
			continue
		total += int(_deck.get(card_name, 0))
	return total

func _count_powers_in_current_deck() -> int:
	var total := 0
	for card_name: String in _deck:
		var card := _find_template(card_name)
		if card == null or not card.is_power or card.is_god:
			continue
		total += int(_deck.get(card_name, 0))
	return total

func _count_regular_legendary_cards_in_current_deck() -> int:
	var total := 0
	var god := _get_selected_god_template() as GodCard
	for card_name: String in _deck:
		var card := _find_template(card_name)
		if not _is_regular_card(card) or not card.is_legendary:
			continue
		if _is_illegal_active_god_for_god(card, god):
			continue
		total += int(_deck.get(card_name, 0))
	return total

func _is_regular_card(card: Card) -> bool:
	return card != null and not card.is_god and not card.is_power

func _can_autofill_regular_card(card: Card, god: GodCard, legendary_only: bool) -> bool:
	if not _is_regular_card(card) or card.is_single_player_card:
		return false
	if legendary_only and not card.is_legendary:
		return false
	if not legendary_only and card.is_legendary:
		return false
	if int(_deck.get(card.card_name, 0)) + int(_reinforcements.get(card.card_name, 0)) >= _max_copies(card):
		return false
	if god == null:
		return card is not ActiveGodCard
	return _is_card_compatible_with_selected_god(card, god)

func _can_autofill_power_card(card: Card, god: GodCard) -> bool:
	if card == null or not card.is_power or card.is_god or card.is_single_player_card:
		return false
	if int(_deck.get(card.card_name, 0)) + int(_reinforcements.get(card.card_name, 0)) >= _max_copies(card):
		return false
	if god == null:
		return str(card.culture).strip_edges() == "Neutral"
	if card.card_name == "Take the Field" and not god.can_autofill_take_the_field():
		return false
	return _is_card_compatible_with_selected_god(card, god)

func _find_template(card_name: String) -> Card:
	for card: Card in _all_cards:
		if card.card_name == card_name:
			return card
	return null

func _get_selected_god_template() -> Card:
	for card_name: String in _deck:
		var card := _find_template(card_name)
		if card != null and card.is_god and _deck.get(card_name, 0) > 0:
			return card
	return null

func _get_card_unavailable_badge_text(card: Card) -> String:
	if card == null:
		return ""
	var god := _get_selected_god_template() as GodCard
	if card is ActiveGodCard:
		if god == null:
			return "Pick God First"
		var active_god := card as ActiveGodCard
		if god.get_active_god_deck_role(active_god) == GodCard.ACTIVE_GOD_DECK_ROLE_ALLOWED:
			return ""
		return "Own Active God" if god.is_own_active_god_card(active_god) else "Unavailable"
	if god != null and not card.is_god and not _is_card_compatible_with_selected_god(card, god):
		return "Needs %s or Neutral" % god.culture
	if card.is_god and not _can_add_god_to_current_deck(card):
		var god_card := card as GodCard
		return "Conflicts with deck" if god_card != null and god_card.uses_culture_locked_deckbuilding() else "Conflicts with powers"
	return ""

func _get_card_unavailable_reason(card: Card) -> String:
	if card == null:
		return ""
	if _editing_reinforcements and card.is_god:
		return "Unavailable: Gods cannot be added to Reinforcements."
	var god := _get_selected_god_template() as GodCard
	if card is ActiveGodCard:
		if god == null:
			return "Unavailable: choose a god before adding Active God cards."
		var active_god := card as ActiveGodCard
		match god.get_active_god_deck_role(active_god):
			GodCard.ACTIVE_GOD_DECK_ROLE_ALLOWED:
				return ""
			GodCard.ACTIVE_GOD_DECK_ROLE_RESERVED:
				return "Unavailable: %s summons its own Active God separately; it cannot go in the main deck." % god.get_display_name_for_control()
			_:
				if god.uses_culture_locked_deckbuilding():
					return "Unavailable: %s decks can only include off-god Active Gods from %s or Neutral." % [
						god.get_display_name_for_control(),
						god.culture
					]
				return "Unavailable: only Patriarch and Matriarch decks can include off-god Active Gods."
	if god != null and not card.is_god and not _is_card_compatible_with_selected_god(card, god):
		if god.uses_culture_locked_deckbuilding():
			return "Unavailable: %s decks can only use %s or Neutral cards. %s is %s." % [
				god.get_display_name_for_control(),
				god.culture,
				card.get_display_name_for_control(),
				card.culture
			]
		return "Unavailable: %s decks can only use %s or Neutral powers. %s is %s." % [
			god.get_display_name_for_control(),
			god.culture,
			card.get_display_name_for_control(),
			card.culture
		]
	if card.is_god and not _can_add_god_to_current_deck(card):
		var god_card := card as GodCard
		if god_card != null and god_card.uses_culture_locked_deckbuilding():
			return "Unavailable: this god conflicts with cards already in the deck. Patriarch and Matriarch decks can only use matching-culture or Neutral cards."
		return "Unavailable: this god conflicts with powers already in the deck. Powers must match your god's culture or be Neutral."
	return ""

func _is_power_compatible_with_culture(power: Card, culture: String) -> bool:
	if power == null or not power.is_power or power.is_god:
		return true
	return power.culture == "Neutral" or culture == "" or power.culture == culture

func _is_card_compatible_with_selected_god(card: Card, god: GodCard) -> bool:
	if card == null or god == null or card.is_god:
		return true

	var active_god := card as ActiveGodCard
	if active_god != null:
		return god.get_active_god_deck_role(active_god) == GodCard.ACTIVE_GOD_DECK_ROLE_ALLOWED

	if god.uses_culture_locked_deckbuilding():
		return god.can_include_card_in_culture_locked_deck(card)
	if card.is_power and not card.is_god:
		return _is_power_compatible_with_culture(card, god.culture)
	return true

func _is_illegal_active_god_for_god(card: Card, god: GodCard) -> bool:
	var active_god := card as ActiveGodCard
	if active_god == null:
		return false
	return god == null or god.get_active_god_deck_role(active_god) != GodCard.ACTIVE_GOD_DECK_ROLE_ALLOWED

func _can_add_power_to_current_deck(power: Card) -> bool:
	var god := _get_selected_god_template() as GodCard
	if god == null:
		return true
	return _is_card_compatible_with_selected_god(power, god)

func _can_add_god_to_current_deck(god: Card) -> bool:
	var god_card := god as GodCard
	if god_card == null or not god.is_god:
		return false
	var combined_cards := _deck.duplicate(true)
	for reinforcement_name in _reinforcements.keys():
		combined_cards[reinforcement_name] = int(combined_cards.get(reinforcement_name, 0)) + int(_reinforcements[reinforcement_name])
	for card_name: String in combined_cards:
		var card := _find_template(card_name)
		if card == null or card.is_god or int(combined_cards.get(card_name, 0)) <= 0:
			continue
		if not _is_card_compatible_with_selected_god(card, god_card):
			return false
	return true

func _refresh_filter_button_states() -> void:
	for label in _filter_buttons.keys():
		var button = _filter_buttons.get(label)
		if button is Button:
			(button as Button).button_pressed = _filters.is_empty() if str(label) == "All" else _filters.has(str(label))

func _refresh_faction_button_states() -> void:
	for label in _faction_buttons.keys():
		var button = _faction_buttons.get(label)
		if button is Button:
			(button as Button).button_pressed = str(label) == _faction_filter

func _refresh_level_filter_button_states() -> void:
	for label in _level_filter_buttons.keys():
		var button = _level_filter_buttons.get(label)
		if button is Button:
			(button as Button).button_pressed = str(label) == _level_filter

func _apply_guided_collection_view(filter_name: String) -> void:
	_collection_mode = COLLECTION_MODE_CARDS
	_filters = [] if filter_name == "All" else [filter_name]
	_faction_filter = "All"
	_level_filter = LEVEL_FILTER_ANY
	_current_page = 0
	_search_query = ""
	if _search_edit != null:
		_search_edit.text = ""
	_refresh_saved_decks_view_button()
	_refresh_filter_button_states()
	_refresh_faction_button_states()
	_refresh_level_filter_button_states()
	_rebuild_filtered_cards_cache()
	_refresh_collection_grid_and_layout()

func _focus_god_selection() -> void:
	_apply_guided_collection_view("Gods")

func _focus_power_selection() -> void:
	_apply_guided_collection_view("Powers")

func _get_type_color(card: Card) -> Color:
	if card.is_god: return Color(0.9, 0.75, 0.2)
	if card.is_power: return Color(0.85, 0.55, 0.18)
	match card.card_type:
		Card.CardType.CREATURE:  return Color(0.3, 0.55, 0.95)
		Card.CardType.EQUIPMENT: return Color(0.78, 0.78, 0.82)
		Card.CardType.CHARM:     return Color(0.95, 0.6, 0.3)
		Card.CardType.SPELL:     return Color(0.7, 0.35, 0.95)
		Card.CardType.STRUCTURE: return Color(0.7, 0.5, 0.2)
		Card.CardType.HEX:       return Color(0.2, 0.82, 0.72)
	return Color(0.55, 0.55, 0.55)

func _get_type_label(card: Card) -> String:
	if card.is_god: return "God"
	if card.is_power: return "Power"
	match card.card_type:
		Card.CardType.CREATURE:  return "Creature"
		Card.CardType.EQUIPMENT: return "Equipment"
		Card.CardType.CHARM:     return "Charm"
		Card.CardType.SPELL:     return "Spell"
		Card.CardType.STRUCTURE: return "Structure"
		Card.CardType.HEX:       return "Hex"
	return "Card"

func _type_order(card: Card) -> int:
	if card.is_god: return 0
	if card.is_power: return 1
	match card.card_type:
		Card.CardType.CREATURE:  return 2
		Card.CardType.EQUIPMENT: return 3
		Card.CardType.CHARM:     return 4
		Card.CardType.SPELL:     return 5
		Card.CardType.STRUCTURE: return 6
		Card.CardType.HEX:       return 7
	return 8

func _section_name(card: Card) -> String:
	if card.is_god: return "— Gods —"
	if card.is_power: return "— Powers —"
	match card.card_type:
		Card.CardType.CREATURE:  return "— Creatures —"
		Card.CardType.EQUIPMENT: return "— Equipment —"
		Card.CardType.CHARM:     return "— Charms —"
		Card.CardType.SPELL:     return "— Spells —"
		Card.CardType.STRUCTURE: return "— Structures —"
		Card.CardType.HEX:       return "— Hexes —"
	return "— Other —"
