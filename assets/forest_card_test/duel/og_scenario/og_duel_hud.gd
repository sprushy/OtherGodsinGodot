extends CanvasLayer
## HUD for the Forest compact Other Gods scenario: follower/mana panels,
## 2D hand cards, action log, inspector, prompts, and game-over overlay.

signal end_turn_requested
signal restart_requested
signal back_requested
signal destruction_changed(index: int)
signal choice_selected(choice_id: StringName, context: StringName)
signal hand_clicked(uid: int)
signal hand_drag_started(uid: int, screen_pos: Vector2)
signal hand_drag_moved(uid: int, screen_pos: Vector2)
signal hand_drag_ended(uid: int, screen_pos: Vector2)
signal hand_right_clicked(uid: int, screen_pos: Vector2)
signal hand_hovered(uid: int, entered: bool)
signal inspector_dismissed
signal follower_display_changed(side: int, value: int, animated: bool)

const FOREST_CARD_PREVIEW := preload("res://assets/forest_card_test/duel/card_preview_overlay.gd")
const FOREST_CARD_PREVIEW_SHADER := preload("res://assets/forest_card_test/duel/card_preview.gdshader")
const OTHER_GODS_CARD := preload("res://assets/forest_card_test/duel/other_gods_card/other_gods_card.gd")
const HAND_CARD := preload("res://assets/forest_card_test/duel/og_scenario/og_hand_card.gd")
const DRAW_ANIM := preload("res://assets/forest_card_test/duel/og_scenario/og_draw_animation.gd")
const CATALOG := preload("res://assets/forest_card_test/duel/og_scenario/og_catalog.gd")

const GOLDEN := 1.61803398875
const INK := Color(0.055, 0.086, 0.074, 0.96)
const PANEL_INK := Color(0.050, 0.076, 0.068, 0.94)
const IVORY := Color(0.94, 0.94, 0.83)
const MUTED := Color(0.72, 0.78, 0.72)
const COPPER := Color(0.93, 0.72, 0.43)
const JADE := Color(0.53, 0.88, 0.79)
const GLOW := Color(0.48, 0.74, 0.98)
const POSITIVE := Color(0.55, 0.94, 0.70)
const NEGATIVE := Color(1.0, 0.54, 0.42)
const INSPECTOR_WIDTH := 296.0
const INSPECTOR_RESOLUTION := Vector2i(512, 828)
const HAND_DOCK_HEIGHT := 118.0
const HAND_OVERLAY_TOP_BLEED := 28.0
const HAND_OVERLAY_SIDE_PADDING := 18.0
const HAND_OVERLAY_BOTTOM_PADDING := -2.0
const FAN_ROT_MAX := 12.0
const FAN_ARC_HEIGHT := 22.0
const FAN_CARD_SPACING := 92.0
const DEFAULT_HINT := "Drag a hand card to an empty lane to summon, or click a card and then a lane. Drag board creatures to move or attack."
const DESTRUCTION_OPTIONS := ["Other Gods", "Glass crack", "MDPro4 Grave 1", "MDPro4 Grave 2",
	"MDPro4 Grave 3", "MDPro4 Grave 4", "MDPro4 Grave 5"]

var live_mode := false
var live_back_style := "keyhole"
var live_opponent_panel: Control
var live_hand_interactive := false
var _live_face_configs: Dictionary = {}
var _live_details: Dictionary = {}
var _surface: Control
var _top_panels: Array[PanelContainer] = []
var _title_labels: Array[Label] = []
var _f_labels: Array[Label] = []
var _m_labels: Array[Label] = []
var _count_labels: Array[Label] = []
var _center_panel: PanelContainer
var _turn_label: Label
var _phase_label: Label
var _end_turn_button: Button
var _destruction_button: Button
var _destruction_index := 0
var _hint: Label
var _callout: Label
var _callout_tween: Tween

var _log_panel: PanelContainer
var _log_label: Label
var _log_lines: Array[String] = []

var _fan_container: Control
var _hand_cards: Dictionary = {}
var _hand_uids: Array[int] = []
var _hand_list: Array = []
var _previous_hand_poses: Dictionary = {}
var _drag_ghost: Control
var _selected_hand_uid := -1
var _dragging_hand_uid := -1

var _live_preview_art: TextureRect
var _live_preview_overlay: Control
var _preview_card: Node3D
var _preview_viewport: SubViewport
var _preview_signature := ""
var _live_log_toggle: Button
var _inspector: PanelContainer
var _inspector_face_holder: Control
var _inspector_pinned := false
var _inspector_key := ""
var _inspector_dock_right := false

var _prompt_layer: Control
var _prompt_dim: ColorRect
var _prompt_center: CenterContainer
var _prompt_panel: PanelContainer
var _prompt_title: Label
var _prompt_message: Label
var _prompt_buttons: VBoxContainer
var _prompt_context := &""
var _prompt_open := false
var _draw_anim_layer: Control
var _active_draw_anims: Dictionary = {}

var _game_over_layer: Control
var _result_title: Label
var _result_sub: Label
var _restart_button: Button
var _game_over := false

var _busy := false
var _human_turn := true
var _can_end_turn := false

var _last_followers: Array[int] = [-1, -1]
var _last_mana: Array[int] = [-1, -1]
var _suppress_delta := true
var _live_profiles: Array = [null, null]
var _displayed_followers: Array[int] = [-1, -1]
var _expected_follower_total: Array[int] = [-1, -1]
var _follower_damage: Array = [{}, {}]
var _follower_pulse_tweens: Array = [null, null]


func _ready() -> void:
	layer = 2
	_surface = Control.new()
	_surface.name = "Surface"
	_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_surface)
	_build_top_bar()
	_build_hint()
	_build_log()
	_build_hand()
	_build_inspector()
	_build_callout()
	_build_prompt()
	_build_game_over()
	_draw_anim_layer = Control.new()
	_draw_anim_layer.name = "DrawAnimations"
	_draw_anim_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw_anim_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_draw_anim_layer.z_index = 12
	_surface.add_child(_draw_anim_layer)
	get_viewport().size_changed.connect(_layout)
	call_deferred("_layout")
	_refresh_interaction()


# --- Construction -----------------------------------------------------------

func _build_top_bar() -> void:
	# Opponent panel (side 1).
	_top_panels.append(_build_side_panel(1))
	# Player panel (side 0).
	_top_panels.append(_build_side_panel(0))
	if live_mode:
		for panel in _top_panels:
			panel.hide()
	# Center panel with turn/phase info and End Turn.
	_center_panel = PanelContainer.new()
	_center_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center_panel.add_theme_stylebox_override("panel", _box(PANEL_INK, Color(0.61, 0.70, 0.55, 0.62), 14, 12, 6, 6))
	_surface.add_child(_center_panel)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	_center_panel.add_child(row)
	var info := VBoxContainer.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 0)
	row.add_child(info)
	_turn_label = _label("TURN 1  ·  YOUR TURN", 21, IVORY, HORIZONTAL_ALIGNMENT_LEFT)
	info.add_child(_turn_label)
	_phase_label = _label("UPKEEP", 14, JADE, HORIZONTAL_ALIGNMENT_LEFT)
	info.add_child(_phase_label)
	_end_turn_button = _make_button("End Turn", func() -> void: end_turn_requested.emit())
	_end_turn_button.custom_minimum_size = Vector2(118, 40)
	_end_turn_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_end_turn_button.tooltip_text = "Finish your turn"
	row.add_child(_end_turn_button)
	_destruction_button = _make_button(DESTRUCTION_OPTIONS[0], _cycle_destruction)
	_destruction_button.tooltip_text = "Cycle the destruction animation"
	_destruction_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_destruction_button)
	_destruction_button.visible = not live_mode
	var back_button := _make_button("Forfeit" if live_mode else "Card Test", func() -> void: back_requested.emit())
	back_button.custom_minimum_size = Vector2(100, 40)
	back_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back_button.tooltip_text = "Forfeit the current match" if live_mode else "Return to the Card Test picker"
	row.add_child(back_button)


func _cycle_destruction() -> void:
	_destruction_index = (_destruction_index + 1) % DESTRUCTION_OPTIONS.size()
	_destruction_button.text = DESTRUCTION_OPTIONS[_destruction_index]
	destruction_changed.emit(_destruction_index)


func _build_side_panel(side: int) -> PanelContainer:
	var accent := _side_color(side)
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _box(PANEL_INK, Color(accent, 0.72), 14, 12, 5, 5))
	_surface.add_child(panel)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 0)
	panel.add_child(column)
	var name_text := "YOU  ·  NEAR SIDE" if side == 0 else "OPPONENT  ·  FAR SIDE"
	var title := _label(name_text, 13, accent, HORIZONTAL_ALIGNMENT_LEFT)
	column.add_child(title)
	_title_labels.append(title)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 8)
	column.add_child(line)
	var followers := _label("Followers 100", 23, IVORY, HORIZONTAL_ALIGNMENT_LEFT)
	followers.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(followers)
	var mana := _label("Mana 0", 16, GLOW, HORIZONTAL_ALIGNMENT_RIGHT)
	mana.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(mana)
	var counts := _label("Hand 0  ·  Deck 40  ·  Board 0", 12, MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	column.add_child(counts)
	# Arrays are indexed by side; slots for both sides are allocated below.
	_ensure_side_slots()
	_f_labels[side] = followers
	_m_labels[side] = mana
	_count_labels[side] = counts
	return panel


func _ensure_side_slots() -> void:
	while _f_labels.size() < 2:
		_f_labels.append(null)
		_m_labels.append(null)
		_count_labels.append(null)


func _build_hint() -> void:
	_hint = _label(DEFAULT_HINT, 14, Color(0.90, 0.93, 0.86), HORIZONTAL_ALIGNMENT_CENTER)
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.add_theme_color_override("font_outline_color", Color(0.035, 0.055, 0.048, 0.92))
	_surface.add_child(_hint)


func _build_log() -> void:
	_log_panel = PanelContainer.new()
	_log_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_log_panel.add_theme_stylebox_override("panel", _box(Color(0.030, 0.048, 0.044, 0.82), Color(0.50, 0.60, 0.54, 0.55), 12, 10, 7, 7))
	_surface.add_child(_log_panel)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 3)
	_log_panel.add_child(column)
	var title := _label("ACTION LOG", 12, COPPER, HORIZONTAL_ALIGNMENT_LEFT)
	column.add_child(title)
	_log_label = _label("", 12, Color(0.86, 0.90, 0.86), HORIZONTAL_ALIGNMENT_LEFT)
	_log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_log_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_label.clip_text = true
	column.add_child(_log_label)
	if live_mode:
		_log_panel.hide()
		_live_log_toggle = _make_button("Log", func(): _log_panel.visible = not _log_panel.visible)
		_surface.add_child(_live_log_toggle)


func _build_hand() -> void:
	_fan_container = Control.new()
	_fan_container.name = "Hand"
	_fan_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fan_container.z_index = 4
	_surface.add_child(_fan_container)


func _build_inspector() -> void:
	_inspector = PanelContainer.new()
	_inspector.name = "Inspector"
	_inspector.mouse_filter = Control.MOUSE_FILTER_STOP
	# The rendered 3D card supplies its own rounded silhouette; an opaque
	# backing or shadow here would show as an extra frame around it.
	_inspector.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_surface.add_child(_inspector)
	_inspector.z_index = 12
	_inspector.gui_input.connect(_on_inspector_input)
	_inspector_face_holder = Control.new()
	_inspector_face_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspector.add_child(_inspector_face_holder)
	_live_preview_art = TextureRect.new()
	_live_preview_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_live_preview_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_live_preview_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := ShaderMaterial.new()
	shader.shader = FOREST_CARD_PREVIEW_SHADER
	_live_preview_art.material = shader
	_inspector_face_holder.add_child(_live_preview_art)
	_live_preview_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_live_preview_overlay = FOREST_CARD_PREVIEW.new()
	_inspector_face_holder.add_child(_live_preview_overlay)
	_live_preview_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_live_preview_overlay.torch_updated.connect(func(uv: Vector2, strength: float):
		shader.set_shader_parameter("torch_uv", uv)
		shader.set_shader_parameter("torch_strength", strength))
	_inspector.hide()


func _build_callout() -> void:
	_callout = _label("", 40, IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	_callout.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_callout.add_theme_constant_override("outline_size", 10)
	_callout.add_theme_color_override("font_outline_color", INK)
	_callout.z_index = 5
	_callout.hide()
	_surface.add_child(_callout)


func _build_prompt() -> void:
	_prompt_layer = Control.new()
	_prompt_layer.name = "PromptLayer"
	_prompt_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_prompt_layer.hide()
	_surface.add_child(_prompt_layer)
	_prompt_dim = ColorRect.new()
	_prompt_dim.color = Color(0.01, 0.02, 0.018, 0.46)
	_prompt_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_prompt_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_prompt_layer.add_child(_prompt_dim)
	_prompt_center = CenterContainer.new()
	_prompt_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_prompt_layer.add_child(_prompt_center)
	_prompt_panel = PanelContainer.new()
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_prompt_panel.custom_minimum_size = Vector2(520.0, 0.0)
	_prompt_panel.add_theme_stylebox_override("panel", _box(Color(0.045, 0.070, 0.062, 0.98), Color(0.76, 0.66, 0.44, 0.90), 24, 22, 14, 14))
	_prompt_center.add_child(_prompt_panel)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 10)
	_prompt_panel.add_child(column)
	_prompt_title = _label("", 24, IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	_prompt_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_prompt_title)
	_prompt_message = _label("", 15, Color(0.88, 0.90, 0.85), HORIZONTAL_ALIGNMENT_CENTER)
	_prompt_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_prompt_message)
	_prompt_buttons = VBoxContainer.new()
	_prompt_buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_buttons.add_theme_constant_override("separation", 8)
	column.add_child(_prompt_buttons)


func _build_game_over() -> void:
	_game_over_layer = Control.new()
	_game_over_layer.name = "GameOver"
	_game_over_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_game_over_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_game_over_layer.hide()
	_surface.add_child(_game_over_layer)
	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.026, 0.022, 0.74)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_game_over_layer.add_child(dim)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_game_over_layer.add_child(center)
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.custom_minimum_size = Vector2(460.0, 0.0)
	panel.add_theme_stylebox_override("panel", _box(Color(0.045, 0.070, 0.062, 0.98), Color(0.86, 0.70, 0.40, 0.92), 32, 28, 22, 22))
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)
	_result_title = _label("", 46, COPPER, HORIZONTAL_ALIGNMENT_CENTER)
	column.add_child(_result_title)
	_result_sub = _label("", 17, IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	_result_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_result_sub)
	_restart_button = _make_button("Restart Match", func() -> void: restart_requested.emit())
	_restart_button.custom_minimum_size = Vector2(200, 46)
	_restart_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(_restart_button)


# --- Styling helpers --------------------------------------------------------

func _side_color(side: int) -> Color:
	return JADE if side == 0 else COPPER


func _box(fill: Color, border: Color, margin_x: float = 12.0, margin_y: float = 7.0, radius: int = 7, border_width: int = 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(radius)
	box.content_margin_left = margin_x
	box.content_margin_right = margin_x
	box.content_margin_top = margin_y
	box.content_margin_bottom = margin_y
	return box


func _label(words: String, font_size: int, color: Color, alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = words
	label.horizontal_alignment = alignment
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _make_button(title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", IVORY)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", JADE)
	button.add_theme_color_override("font_disabled_color", Color(0.62, 0.66, 0.60))
	button.add_theme_stylebox_override("normal", _box(INK, Color(0.53, 0.64, 0.55), 12, 5, 7))
	button.add_theme_stylebox_override("hover", _box(Color(0.12, 0.20, 0.16), COPPER, 12, 5, 7))
	button.add_theme_stylebox_override("pressed", _box(Color(0.08, 0.22, 0.17), JADE, 12, 5, 7))
	button.add_theme_stylebox_override("disabled", _box(Color(0.045, 0.065, 0.058), Color(0.33, 0.40, 0.35), 12, 5, 7))
	button.pressed.connect(func() -> void:
		button.release_focus()
		if action.is_valid():
			action.call()
	)
	return button


# --- Layout -----------------------------------------------------------------

func _layout() -> void:
	if _surface == null:
		return
	var view := _surface.size
	if view.x <= 1.0 or view.y <= 1.0:
		return
	var panel_height := 76.0
	var side_width := clampf(view.x * 0.21, 180.0, 390.0)
	_top_panels[0].position = Vector2(12.0, 8.0)
	_top_panels[0].size = Vector2(side_width, panel_height)
	_top_panels[1].position = Vector2(view.x - 12.0 - side_width, 8.0)
	_top_panels[1].size = Vector2(side_width, panel_height)
	var center_x := 24.0 + side_width
	var center_width := maxf(260.0, view.x - center_x * 2.0)
	_center_panel.position = Vector2(center_x, 8.0)
	_center_panel.size = Vector2(center_width, panel_height)
	_hint.position = Vector2(120.0, 88.0)
	_hint.size = Vector2(view.x - 240.0, 22.0)
	var overlay_height := HAND_DOCK_HEIGHT + HAND_OVERLAY_TOP_BLEED
	var hand_top := view.y - HAND_DOCK_HEIGHT - HAND_OVERLAY_TOP_BLEED - HAND_OVERLAY_BOTTOM_PADDING
	_fan_container.position = Vector2(HAND_OVERLAY_SIDE_PADDING, hand_top)
	_fan_container.size = Vector2(maxf(180.0, view.x - HAND_OVERLAY_SIDE_PADDING * 2.0), overlay_height)
	_layout_fan()
	var log_height := 148.0
	_log_panel.position = Vector2(12.0, view.y - HAND_DOCK_HEIGHT - 28.0 - log_height)
	_log_panel.size = Vector2(332.0, log_height)
	_callout.position = Vector2(view.x * 0.5 - 320.0, view.y * 0.24)
	_callout.size = Vector2(640.0, 58.0)
	if live_mode:
		var min_center := _center_panel.get_combined_minimum_size()
		_center_panel.size = min_center
		_center_panel.position = Vector2((view.x - min_center.x) * 0.5, 6)
		_hint.position.y = min_center.y + 10
		_log_panel.position = Vector2(12, 62)
		_log_panel.z_index = 11
		if _live_log_toggle != null:
			_live_log_toggle.position = Vector2(12, 10)

	_place_inspector()


func _place_inspector() -> void:
	if _inspector == null or not _inspector.visible:
		return
	var view := _surface.size
	if live_mode:
		var h := minf(clampf(view.y * 0.54, 280.0, 650.0), view.y - 100.0)
		var w := h / GOLDEN
		_inspector_face_holder.custom_minimum_size = Vector2(w, h)
		_inspector.size = Vector2(w, h)
		var top := 58.0
		if _center_panel != null:
			top = maxf(top, _center_panel.position.y + _center_panel.size.y + 12.0)
		_inspector.position = Vector2(16, clampf(top, 58.0, maxf(58.0, view.y - h - 58.0)))
		return
	var panel_size := Vector2(INSPECTOR_WIDTH, INSPECTOR_WIDTH * GOLDEN)
	_inspector_face_holder.custom_minimum_size = panel_size
	_inspector.size = panel_size
	var x := view.x - 12.0 - panel_size.x if _inspector_dock_right else 12.0
	_inspector.position = Vector2(x, 86.0)


# --- Public state API -------------------------------------------------------

func update_state(data: Dictionary) -> void:
	var followers: Array = data.get("followers", [100, 100])
	var mana: Array = data.get("mana", [0, 0])
	var hands: Array = data.get("hand", [0, 0])
	var decks: Array = data.get("deck", [0, 0])
	var boards: Array = data.get("board", [0, 0])
	var animate := not _suppress_delta
	for side in range(2):
		var f := int(followers[side])
		var m := int(mana[side])
		_sync_follower_state(side, f, animate)
		_m_labels[side].text = "Mana %d" % m
		_count_labels[side].text = "Hand %d  ·  Deck %d  ·  Board %d" % [int(hands[side]), int(decks[side]), int(boards[side])]
		if animate:
			if _last_mana[side] >= 0 and m != _last_mana[side]:
				var diff_mana := m - _last_mana[side]
				var mana_words := ("+%d Mana" % diff_mana) if diff_mana > 0 else ("%d Mana" % diff_mana)
				_show_floating_near(_m_labels[side], mana_words, GLOW if diff_mana > 0 else Color(0.85, 0.82, 0.72))
				_pop_control(_m_labels[side])
		_last_mana[side] = m
	_suppress_delta = false


func set_turn_state(turn_number: int, side: int, phase_text: String, can_end_turn: bool) -> void:
	_turn_label.text = "TURN %d  ·  %s" % [turn_number, "YOUR TURN" if side == 0 else ("OPPONENT TURN" if live_mode else "BOT TURN")]
	_turn_label.add_theme_color_override("font_color", JADE if side == 0 else Color(0.97, 0.84, 0.63))
	_phase_label.text = phase_text
	_human_turn = side == 0
	_can_end_turn = can_end_turn
	_refresh_interaction()


func set_busy(busy: bool) -> void:
	_busy = busy
	_refresh_interaction()


func set_hint(text: String) -> void:
	if _hint != null:
		_hint.text = text


func add_log(text: String) -> void:
	_log_lines.append(text)
	while _log_lines.size() > 7:
		_log_lines.pop_front()
	if _log_label != null:
		_log_label.text = "\n".join(_log_lines)


func clear_log() -> void:
	_log_lines.clear()
	if _log_label != null:
		_log_label.text = ""


func set_hand_cards(cards: Array) -> void:
	_capture_hand_poses()
	_clear_drag_ghost()
	for child in _fan_container.get_children():
		_fan_container.remove_child(child)
		child.queue_free()
	_hand_cards.clear()
	_live_face_configs.clear()
	_live_details.clear()
	_hand_uids.clear()
	_hand_list.clear()
	_selected_hand_uid = -1
	_dragging_hand_uid = -1
	for item in cards:
		var card = item
		var uid := int(card.uid)
		var def_id := str(card.def_id)
		var config: Dictionary = card.get("face_config", {}) if live_mode else CATALOG.face_config(def_id)
		var details: Resource = card.get("details", null)
		if details == null and not live_mode:
			details = CATALOG.make_details(def_id)
		_live_face_configs[uid] = config
		_live_details[uid] = details
		var hand_card = HAND_CARD.new()
		hand_card.setup(uid, def_id, config, details)
		hand_card.clicked.connect(_on_hand_card_clicked)
		hand_card.drag_started.connect(_on_hand_card_drag_started)
		hand_card.drag_moved.connect(_on_hand_card_drag_moved)
		hand_card.drag_ended.connect(_on_hand_card_drag_ended)
		hand_card.right_clicked.connect(_on_hand_card_right_clicked)
		hand_card.hover_changed.connect(_on_hand_card_hover_changed)
		_fan_container.add_child(hand_card)
		_hand_cards[uid] = hand_card
		_hand_uids.append(uid)
		_hand_list.append(hand_card)
	_layout_fan()
	_refresh_interaction()


func update_hand_details(uid: int, details: Resource) -> void:
	_live_details[uid] = details
	var hand_card = _hand_cards.get(uid)
	if is_instance_valid(hand_card):
		hand_card.update_details(details)


func _capture_hand_poses() -> void:
	_previous_hand_poses.clear()
	for card_uid in _hand_cards.keys():
		var hand_card := _hand_cards[card_uid] as Control
		if is_instance_valid(hand_card):
			_previous_hand_poses[int(card_uid)] = {
				"position": hand_card.position,
				"rotation": hand_card.rotation_degrees,
			}


func _layout_fan() -> void:
	if _fan_container == null or not is_instance_valid(_fan_container):
		return
	var n := _hand_list.size()
	if n == 0:
		_previous_hand_poses.clear()
		return
	var container_w := maxf(_fan_container.size.x, 180.0)
	var card_w := float(HAND_CARD.CARD_SIZE.x)
	var spacing: float = FAN_CARD_SPACING if n == 1 else maxf(36.0, minf(FAN_CARD_SPACING, (container_w - card_w) / float(maxi(n - 1, 1))))
	var total_span := spacing * float(n - 1)
	var start_x := (container_w - total_span) * 0.5
	var centers: Array[float] = []
	centers.resize(n)
	for i in range(n):
		var hc = _hand_list[i]
		var sz := Vector2(HAND_CARD.CARD_SIZE)
		var t := 0.0 if n == 1 else (float(i) / float(n - 1)) * 2.0 - 1.0
		var rot := t * FAN_ROT_MAX
		var arc_y := FAN_ARC_HEIGHT * t * t
		var cx := start_x + float(i) * spacing
		centers[i] = cx
		hc.size = sz
		hc.pivot_offset = sz * 0.5
		hc.set_base_z_index(i)
		var target_x := cx - sz.x * 0.5
		var layout_y := HAND_OVERLAY_TOP_BLEED + arc_y
		var start_pos := Vector2.INF
		var start_rot := 0.0
		var pose: Dictionary = _previous_hand_poses.get(hc.uid, {})
		if not pose.is_empty():
			start_pos = pose.get("position", Vector2.INF)
			start_rot = float(pose.get("rotation", 0.0))
		hc.set_motion_target(Vector2(target_x, layout_y), rot, start_pos, start_rot)
	# Midpoint non-overlapping hover hit bands (anchored to layout target, just like OG).
	for i in range(n):
		var hc = _hand_list[i]
		var left_bound: float = 0.0 if i == 0 else (centers[i - 1] + centers[i]) * 0.5
		var right_bound: float = container_w if i == (n - 1) else (centers[i] + centers[i + 1]) * 0.5
		var target_x: float = centers[i] - float(hc.size.x) * 0.5
		var local_left := clampf(left_bound - target_x, 0.0, float(hc.size.x))
		var local_right := clampf(right_bound - target_x, 0.0, float(hc.size.x))
		var hit_width := maxf(1.0, local_right - local_left)
		hc.set_hover_hit_rect(Rect2(Vector2(local_left, 0.0), Vector2(hit_width, hc.size.y)))
	_previous_hand_poses.clear()


func set_selected_hand(uid: int) -> void:
	_selected_hand_uid = uid
	for card_uid in _hand_cards.keys():
		var hand_card = _hand_cards[card_uid]
		hand_card.set_selected(int(card_uid) == uid)


func get_hand_card_center_x(uid: int) -> float:
	if _hand_cards.has(uid) and is_instance_valid(_hand_cards[uid]):
		var hc = _hand_cards[uid]
		var target_pos: Vector2 = hc.get_layout_target_position()
		return _fan_container.position.x + target_pos.x + HAND_CARD.CARD_SIZE.x * 0.5
	return _surface.size.x * 0.5


func get_hand_card_geometry(uid: int) -> Dictionary:
	if not _hand_cards.has(uid) or not is_instance_valid(_hand_cards[uid]):
		return {}
	var hc = _hand_cards[uid]
	var target_pos: Vector2 = hc.get_layout_target_position()
	var target_rot: float = hc.get_layout_target_rotation()
	var center := _fan_container.global_position + target_pos + HAND_CARD.CARD_SIZE * 0.5
	return {
		"center": center,
		"size": Vector2(HAND_CARD.FACE_WIDTH, HAND_CARD.FACE_HEIGHT),
		"rotation": deg_to_rad(target_rot),
	}


func _show_drag_ghost(def_id: String, screen_pos: Vector2, uid: int = -1) -> void:
	_clear_drag_ghost()
	var ghost := Control.new()
	ghost.name = "HandDragGhost"
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.z_index = 20
	var size_px := Vector2(HAND_CARD.FACE_WIDTH, HAND_CARD.FACE_HEIGHT)
	ghost.size = size_px
	ghost.pivot_offset = size_px * 0.5
	ghost.scale = Vector2.ONE * 1.04
	var config: Dictionary = _live_face_configs.get(uid, {}) if live_mode else CATALOG.face_config(def_id)
	var card: Node3D = OTHER_GODS_CARD.new()
	OTHER_GODS_CARD.configure_from_face(card, OTHER_GODS_CARD.hud_face_config(config))
	card.set_face_mode(OTHER_GODS_CARD.FaceMode.LIT_BEVEL)
	var viewport := OTHER_GODS_CARD.create_hud_viewport(card, INSPECTOR_RESOLUTION)
	ghost.add_child(viewport)
	var face := TextureRect.new()
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face.texture = viewport.get_texture()
	face.size = size_px
	ghost.add_child(face)
	var face_material := ShaderMaterial.new()
	face_material.shader = FOREST_CARD_PREVIEW_SHADER
	face.material = face_material
	var details: Resource = _live_details.get(uid, null)
	if details != null:
		var overlay := FOREST_CARD_PREVIEW.new()
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.add_child(overlay)
		overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		overlay.show_details(details)
		overlay.set_preview_controls_visible(false)
		overlay.torch_updated.connect(func(uv: Vector2, strength: float):
			face_material.set_shader_parameter("torch_uv", uv)
			face_material.set_shader_parameter("torch_strength", strength))
	ghost.position = screen_pos - size_px * 0.5
	_surface.add_child(ghost)
	_drag_ghost = ghost
	OTHER_GODS_CARD.refresh_hud_view(viewport)


func set_drag_stance_preview(defensive: bool, stealth: bool) -> void:
	if not is_instance_valid(_drag_ghost):
		return
	var label := _drag_ghost.get_node_or_null("StancePreview") as Label
	if label == null:
		label = Label.new()
		label.name = "StancePreview"
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_drag_ghost.add_child(label)
		label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		label.offset_top = -32.0
		label.add_theme_font_size_override("font_size", 18)
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 4)
	label.text = "STEALTH" if stealth else ("DEFENSIVE" if defensive else "AGGRESSIVE")


func _move_drag_ghost(screen_pos: Vector2) -> void:
	if _drag_ghost != null and is_instance_valid(_drag_ghost):
		_drag_ghost.position = screen_pos - _drag_ghost.size * 0.5


func _clear_drag_ghost() -> void:
	if _drag_ghost != null and is_instance_valid(_drag_ghost):
		_drag_ghost.queue_free()
	_drag_ghost = null


func get_opponent_panel_target() -> Dictionary:
	if live_mode and is_instance_valid(live_opponent_panel):
		return {"center": live_opponent_panel.get_global_rect().get_center(), "size": Vector2(46, 74), "rotation": 0.0}
	if _top_panels.is_empty() or not is_instance_valid(_top_panels[0]):
		return {"center": Vector2(180.0, 44.0), "size": Vector2(54.0, 86.0), "rotation": 0.0}
	var rect := _top_panels[0].get_global_rect()
	return {"center": rect.get_center(), "size": Vector2(46.0, 74.0), "rotation": 0.0}


func play_draw_animation(uid: int, def_id: String, source_center: Vector2, source_size: Vector2,
		source_rotation: float = 0.0, delay: float = 0.0, duration_override: float = -1.0) -> void:
	if _draw_anim_layer == null:
		return
	if _active_draw_anims.has(uid) and is_instance_valid(_active_draw_anims[uid]):
		_active_draw_anims[uid].cancel()
	var anim = DRAW_ANIM.new()
	if live_mode:
		anim.back_style = live_back_style
	anim.name = "DrawAnim_%d" % uid
	_draw_anim_layer.add_child(anim)
	_active_draw_anims[uid] = anim
	_set_hand_card_alpha(uid, 0.45)
	anim.landed.connect(_on_draw_anim_landed.bind(uid))
	anim.tree_exited.connect(_on_draw_anim_exited.bind(uid, anim), CONNECT_ONE_SHOT)
	var details: Resource = _live_details.get(uid, null)
	if details == null and not live_mode:
		details = CATALOG.make_details(def_id)
	anim.play(
		_live_face_configs.get(uid, {}) if live_mode else CATALOG.face_config(def_id),
		source_center,
		source_size,
		source_rotation,
		get_hand_card_geometry.bind(uid),
		delay,
		false,
		duration_override,
		details
	)


func play_opponent_draw_animation(source_center: Vector2, source_size: Vector2, source_rotation: float = 0.0) -> void:
	if _draw_anim_layer == null:
		return
	var anim = DRAW_ANIM.new()
	if live_mode:
		anim.back_style = live_back_style
	anim.name = "OpponentDrawAnim"
	_draw_anim_layer.add_child(anim)
	anim.play({}, source_center, source_size, source_rotation, get_opponent_panel_target, 0.0, true, 0.56)


func _set_hand_card_alpha(uid: int, alpha: float) -> void:
	if _hand_cards.has(uid) and is_instance_valid(_hand_cards[uid]):
		_hand_cards[uid].set_draw_alpha(alpha)


func _on_draw_anim_landed(uid: int) -> void:
	_set_hand_card_alpha(uid, 1.0)


func _on_draw_anim_exited(uid: int, anim: Node) -> void:
	if _active_draw_anims.get(uid) == anim:
		_active_draw_anims.erase(uid)
	_set_hand_card_alpha(uid, 1.0)


func get_prompt_context() -> StringName:
	return _prompt_context if _prompt_open else &""


func is_point_over_hand(point: Vector2) -> bool:
	for card_uid in _hand_cards.keys():
		var hand_card = _hand_cards[card_uid] as Control
		if not is_instance_valid(hand_card):
			continue
		var local := hand_card.get_global_transform().affine_inverse() * point
		if Rect2(Vector2.ZERO, hand_card.size).grow(4.0).has_point(local):
			return true
	return false


func show_callout(words: String, accent: Color) -> void:
	if _callout_tween != null:
		_callout_tween.kill()
	_callout.text = words
	_callout.modulate = accent
	_callout.show()
	_callout_tween = create_tween()
	_callout_tween.tween_interval(0.62)
	_callout_tween.tween_property(_callout, "modulate:a", 0.0, 0.24)
	_callout_tween.tween_callback(_callout.hide)


func _show_floating_near(anchor: Control, text: String, color: Color) -> void:
	var floating := _label(text, 20, color, HORIZONTAL_ALIGNMENT_CENTER)
	floating.add_theme_constant_override("outline_size", 6)
	floating.add_theme_color_override("font_outline_color", INK)
	floating.z_index = 8
	_surface.add_child(floating)
	floating.size = floating.get_combined_minimum_size().max(Vector2(40.0, 24.0))
	var rect := anchor.get_global_rect()
	var start := Vector2(rect.get_center().x - floating.size.x * 0.5, rect.position.y - 12.0)
	floating.position = start
	floating.pivot_offset = floating.size * 0.5
	floating.scale = Vector2.ONE * 0.75
	floating.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(floating, "modulate:a", 1.0, 0.10)
	tween.parallel().tween_property(floating, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(floating, "position:y", start.y - 32.0, 0.80).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(floating, "modulate:a", 0.0, 0.80).set_delay(0.28)
	tween.tween_callback(floating.queue_free)


func _pop_control(control: Control) -> void:
	control.pivot_offset = control.size * 0.5
	control.scale = Vector2.ONE * 1.18
	var tween := create_tween()
	tween.tween_property(control, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Follower damage feedback -------------------------------------------------

func register_live_profile(side: int, profile: Control) -> void:
	if side < 0 or side > 1 or profile == null:
		return
	_live_profiles[side] = profile
	if _displayed_followers[side] >= 0:
		_apply_profile_followers(side, _displayed_followers[side])


## Keeps a live PlayerPanel's follower readout on the value the HUD is showing,
## so periodic state syncs cannot snap back over a roll in progress.
func sync_live_follower(side: int, fallback: int) -> void:
	if side < 0 or side > 1:
		return
	var value: int = _displayed_followers[side]
	if value < 0:
		value = maxi(0, fallback)
		_displayed_followers[side] = value
		var label: Label = _f_labels[side]
		if label != null:
			label.text = "Followers %d" % value
	_apply_profile_followers(side, value)


## Launches the −N damage readout from [param screen_origin] (a viewport point)
## to this side's follower counter, then rolls the displayed total down.
func animate_follower_damage(side: int, amount: int, screen_origin: Vector2, quick: bool = false) -> Tween:
	if _surface == null or side < 0 or side > 1 or amount <= 0:
		return null
	var start_value: int = _displayed_followers[side]
	if start_value < 0:
		start_value = maxi(0, _last_followers[side])
	if start_value <= 0:
		return null
	var dealt := mini(start_value, amount)
	var target := start_value - dealt
	_cancel_follower_damage(side)
	_expected_follower_total[side] = target
	var damage_color := Color(1.0, 0.59, 0.39)
	var damage := _label("−%d" % dealt, 54 if quick else 66, damage_color, HORIZONTAL_ALIGNMENT_CENTER)
	damage.add_theme_constant_override("outline_size", 9 if quick else 10)
	damage.add_theme_color_override("font_outline_color", INK)
	damage.z_index = 15
	_surface.add_child(damage)
	damage.size = damage.get_combined_minimum_size()
	damage.pivot_offset = damage.size * 0.5
	var view := _surface.size
	var origin: Vector2 = _surface.get_global_transform_with_canvas().affine_inverse() * screen_origin
	if view.x > 1.0 and view.y > 1.0:
		origin = origin.clamp(Vector2(36.0, 36.0), Vector2(view.x - 36.0, view.y - 36.0))
	var meter_center := _follower_meter_surface_center(side)
	damage.position = origin - damage.pivot_offset
	damage.scale = Vector2.ONE * (0.57 if quick else 0.18)
	var tween := create_tween()
	if quick:
		tween.tween_property(damage, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_interval(0.45)
		tween.tween_property(damage, "position", meter_center - damage.pivot_offset, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		tween.parallel().tween_property(damage, "scale", Vector2.ONE * 0.43, 0.36)
		tween.parallel().tween_property(damage, "modulate:a", 0.0, 0.12).set_delay(0.24)
		tween.tween_callback(_pulse_follower_meter.bind(side, damage_color))
		tween.tween_callback(damage.hide)
		tween.tween_method(_tween_follower_display.bind(side), float(start_value), float(target), 0.44)
	else:
		tween.tween_property(damage, "scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_interval(0.60)
		tween.tween_property(damage, "position", meter_center - damage.pivot_offset, 0.39).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		tween.parallel().tween_property(damage, "scale", Vector2.ONE * 0.36, 0.39)
		tween.parallel().tween_property(damage, "modulate:a", 0.0, 0.13).set_delay(0.26)
		tween.tween_callback(_pulse_follower_meter.bind(side, damage_color))
		tween.tween_method(_tween_follower_display.bind(side), float(start_value), float(target), 1.20)
	tween.tween_callback(_finish_follower_damage.bind(side, target, damage, tween))
	_follower_damage[side] = {"tween": tween, "label": damage}
	return tween


func _sync_follower_state(side: int, value: int, animate: bool) -> void:
	var active := _is_follower_animating(side)
	var expected: int = _expected_follower_total[side]
	var last: int = _last_followers[side]
	if active:
		if expected >= 0 and value == expected:
			# Authority caught up; leave the visible count to the roll.
			_last_followers[side] = value
			_expected_follower_total[side] = -1
		elif value != last:
			# An unrelated follower change superseded the damage readout.
			_cancel_follower_damage(side)
			_expected_follower_total[side] = -1
			_present_follower_state(side, value, last, animate)
		return
	if expected >= 0:
		if value == expected:
			_last_followers[side] = value
			_expected_follower_total[side] = -1
			_set_follower_display(side, value, false)
			return
		if value == last:
			# The snapshot still carries the pre-impact total.
			return
		_expected_follower_total[side] = -1
	_present_follower_state(side, value, last, animate)


func _present_follower_state(side: int, value: int, last: int, animate: bool) -> void:
	_set_follower_display(side, value, false)
	if animate and last >= 0 and value != last:
		var diff := value - last
		var words := ("+%d Followers" % diff) if diff > 0 else ("%d Followers" % diff)
		_show_floating_near(_f_labels[side], words, POSITIVE if diff > 0 else NEGATIVE)
		_pop_control(_f_labels[side])
	_last_followers[side] = value


func _set_follower_display(side: int, value: int, animated: bool) -> void:
	value = maxi(0, value)
	var changed := _displayed_followers[side] != value
	_displayed_followers[side] = value
	var label: Label = _f_labels[side]
	if label != null:
		label.text = "Followers %d" % value
	_apply_profile_followers(side, value)
	if changed:
		follower_display_changed.emit(side, value, animated)


func _apply_profile_followers(side: int, value: int) -> void:
	var profile := _live_profile(side)
	if profile == null:
		return
	if int(profile.get("followers")) != value:
		profile.set("followers", value)


func _live_profile(side: int) -> Control:
	if side < 0 or side > 1:
		return null
	var profile = _live_profiles[side]
	if profile is Control and is_instance_valid(profile):
		return profile as Control
	return null


func _follower_meter_surface_center(side: int) -> Vector2:
	var canvas_center := Vector2.ZERO
	var profile = _live_profile(side)
	if profile != null and profile.has_method(&"follower_center"):
		canvas_center = profile.call(&"follower_center")
	else:
		var label: Label = _f_labels[side]
		if label == null:
			return _surface.size * 0.5
		var font: Font = label.get_theme_font("font")
		var font_size := label.get_theme_font_size("font_size")
		var text_width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var number_width := font.get_string_size(str(maxi(_displayed_followers[side], 0)), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var local := Vector2(minf(label.size.x, text_width) - number_width * 0.5, label.size.y * 0.5)
		canvas_center = label.get_global_transform_with_canvas() * local
	return _surface.get_global_transform_with_canvas().affine_inverse() * canvas_center


func _tween_follower_display(value: float, side: int) -> void:
	_set_follower_display(side, roundi(value), true)


func _finish_follower_damage(side: int, target: int, damage: Control, tween: Tween) -> void:
	var active: Dictionary = _follower_damage[side]
	if active.get("tween") != tween:
		if is_instance_valid(damage):
			damage.queue_free()
		return
	_follower_damage[side] = {}
	_set_follower_display(side, target, true)
	if is_instance_valid(damage):
		damage.queue_free()


func _is_follower_animating(side: int) -> bool:
	var active: Dictionary = _follower_damage[side]
	var active_tween: Variant = active.get("tween")
	return active_tween is Tween and (active_tween as Tween).is_valid() and (active_tween as Tween).is_running()


func _cancel_follower_damage(side: int) -> void:
	var active: Dictionary = _follower_damage[side]
	if not active.is_empty():
		var active_tween: Variant = active.get("tween")
		if active_tween is Tween and (active_tween as Tween).is_valid():
			(active_tween as Tween).kill()
		var damage: Variant = active.get("label")
		if damage is Control and is_instance_valid(damage):
			(damage as Control).queue_free()
		_follower_damage[side] = {}
	_cancel_follower_pulse(side)


func _pulse_follower_meter(side: int, accent: Color) -> void:
	_cancel_follower_pulse(side)
	var profile = _live_profile(side)
	if profile != null and profile.get("follower_pulse") != null:
		var profile_tween := create_tween()
		profile_tween.tween_property(profile, "follower_pulse", 1.0, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		profile_tween.tween_interval(0.70)
		profile_tween.tween_property(profile, "follower_pulse", 0.0, 0.30).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_follower_pulse_tweens[side] = profile_tween
		return
	var label: Label = _f_labels[side]
	if label == null:
		return
	label.pivot_offset = label.size * 0.5
	var label_tween := create_tween()
	label_tween.tween_property(label, "scale", Vector2.ONE * 1.18, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	label_tween.parallel().tween_property(label, "modulate", accent, 0.16)
	label_tween.tween_interval(0.70)
	label_tween.tween_property(label, "scale", Vector2.ONE, 0.30).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	label_tween.parallel().tween_property(label, "modulate", Color.WHITE, 0.30)
	_follower_pulse_tweens[side] = label_tween


func _cancel_follower_pulse(side: int) -> void:
	var pulse: Variant = _follower_pulse_tweens[side]
	if pulse is Tween and (pulse as Tween).is_valid():
		(pulse as Tween).kill()
	_follower_pulse_tweens[side] = null
	var profile := _live_profile(side)
	if profile != null and profile.get("follower_pulse") != null:
		profile.set("follower_pulse", 0.0)
	var label: Label = _f_labels[side]
	if label != null:
		label.scale = Vector2.ONE
		label.modulate = Color.WHITE


# --- Inspector --------------------------------------------------------------

func hover_inspector(key: String, face_config: Dictionary, details: Resource, source_x: float) -> void:
	if _inspector_pinned or _game_over:
		return
	# The compact scenario reports the hovered board card every frame. The
	# details layout is too costly to rebuild for a card that is already shown.
	if key == _inspector_key and _inspector.visible:
		return
	_set_inspector_content(key, face_config, details)
	_inspector_key = key
	_inspector_dock_right = source_x < _surface.size.x * 0.5
	_inspector.show()
	_place_inspector()


func clear_hover_inspector(key: String) -> void:
	if _inspector_pinned or _inspector_key != key:
		return
	_inspector_key = ""
	_inspector.hide()


func pin_inspector(key: String, face_config: Dictionary, details: Resource, source_x: float) -> void:
	if _game_over:
		return
	_set_inspector_content(key, face_config, details)
	_inspector_key = key
	_inspector_pinned = true
	_inspector_dock_right = source_x < _surface.size.x * 0.5
	_inspector.show()
	_place_inspector()


func dismiss_inspector() -> void:
	_inspector_pinned = false
	_inspector_key = ""
	_inspector.hide()
	inspector_dismissed.emit()


func is_inspector_pinned() -> bool:
	return _inspector_pinned


func get_inspector_pinned_key() -> String:
	return _inspector_key if _inspector_pinned else ""


func is_point_over_inspector(point: Vector2) -> bool:
	return _inspector.visible and _inspector.get_global_rect().has_point(point)


func _set_inspector_content(_key: String, face_config: Dictionary, details: Resource) -> void:
	_live_preview_overlay.show_details(details)
	_live_preview_overlay.set_preview_controls_visible(false)
	# The details panels are laid out for the same full-bleed art the field card
	# prints. The framed plaque and trim would show as a second frame under them.
	face_config = OTHER_GODS_CARD.hud_face_config(face_config)
	var speed := -1
	if details != null and str(details.card_type).to_lower() in ["creature", "structure", "spell", "hex", "charm"]:
		speed = int(details.speed)
	var signature := "%s|%s|%s|%s|%s|%s|%s|%s|%s" % [
		str(face_config.get("card_name", "")),
		str(face_config.get("type_line", "")),
		str(face_config.get("art_texture", "")),
		str(face_config.get("art_region", Rect2())),
		str(face_config.get("accent", "")),
		str(face_config.get("ink", "")),
		str(face_config.get("level", 0)),
		str(face_config.get("attack", 0)) + ":" + str(face_config.get("defense", 0)),
		str(speed),
	]
	if _preview_card == null:
		_preview_card = OTHER_GODS_CARD.new()
		_preview_card.name = "InspectorCard"
		_preview_card.set("show_combat_badge", false)
		OTHER_GODS_CARD.configure_from_face(_preview_card, face_config)
		_preview_card.call("set_face_mode", OTHER_GODS_CARD.FaceMode.LIT_BEVEL)
		_preview_viewport = OTHER_GODS_CARD.create_hud_viewport(_preview_card, INSPECTOR_RESOLUTION)
		_inspector_face_holder.add_child(_preview_viewport)
		var camera := _preview_viewport.get_camera_3d()
		if camera != null:
			camera.cull_mask |= (1 << 18) | (1 << 19)
		_preview_card.call("set_preview_speed", speed)
		_live_preview_art.texture = _preview_viewport.get_texture()
		_preview_signature = signature
		OTHER_GODS_CARD.refresh_hud_view(_preview_viewport)
		return
	if signature == _preview_signature:
		return
	_preview_signature = signature
	OTHER_GODS_CARD.configure_from_face(_preview_card, face_config)
	# Swap the print on the existing card; a rebuild would recreate its mesh,
	# materials and face viewport for every card the pointer crosses.
	_preview_card.call("refresh_face_content")
	_preview_card.call("set_preview_speed", speed)
	OTHER_GODS_CARD.refresh_hud_view(_preview_viewport)


func _on_inspector_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		if (event as InputEventMouseButton).button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			_inspector.accept_event()
			dismiss_inspector()


# --- Prompt -----------------------------------------------------------------

func show_choice(title: String, message: String, choices: Array, context: StringName) -> void:
	for child in _prompt_buttons.get_children():
		_prompt_buttons.remove_child(child)
		child.queue_free()
	_prompt_title.text = title
	_prompt_message.text = message
	_prompt_message.visible = not message.strip_edges().is_empty()
	for item in choices:
		var choice: Dictionary = item
		var button := _make_button(str(choice.get("label", "?")), Callable())
		button.custom_minimum_size = Vector2(0.0, 42.0)
		button.disabled = bool(choice.get("disabled", false))
		var choice_id := StringName(str(choice.get("id", "")))
		button.pressed.connect(_on_prompt_button_pressed.bind(choice_id))
		_prompt_buttons.add_child(button)
	_prompt_context = context
	_prompt_open = true
	var allow_deck_click := context == &"upkeep"
	if _prompt_dim != null:
		_prompt_dim.visible = not allow_deck_click
		_prompt_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE if allow_deck_click else Control.MOUSE_FILTER_STOP
	if _prompt_center != null:
		_prompt_center.offset_bottom = -220.0 if allow_deck_click else 0.0
	_prompt_layer.show()
	_refresh_interaction()


func _on_prompt_button_pressed(choice_id: StringName) -> void:
	if not _prompt_open:
		return
	for child in _prompt_buttons.get_children():
		(child as Button).disabled = true
	var context := _prompt_context
	_prompt_open = false
	_prompt_context = &""
	_prompt_layer.hide()
	_refresh_interaction()
	choice_selected.emit(choice_id, context)


func hide_prompt() -> void:
	_prompt_open = false
	_prompt_context = &""
	if _prompt_layer != null:
		_prompt_layer.hide()
	_refresh_interaction()


func is_prompt_open() -> bool:
	return _prompt_open


# --- Game over --------------------------------------------------------------

func show_game_over(title_text: String, subtitle: String, victory: bool) -> void:
	_game_over = true
	_hide_prompt_silent()
	_inspector_pinned = false
	_inspector_key = ""
	_inspector.hide()
	_result_title.text = title_text
	_result_title.add_theme_color_override("font_color", JADE if victory else NEGATIVE)
	_result_sub.text = subtitle
	_game_over_layer.show()
	_refresh_interaction()


func is_game_over_shown() -> bool:
	return _game_over


func clear_draw_animations() -> void:
	if _draw_anim_layer != null:
		for child in _draw_anim_layer.get_children():
			_draw_anim_layer.remove_child(child)
			child.queue_free()
	_active_draw_anims.clear()


func reset_ui() -> void:
	_game_over = false
	clear_draw_animations()
	for side in range(2):
		_cancel_follower_damage(side)
		_follower_damage[side] = {}
	_follower_pulse_tweens = [null, null]
	_expected_follower_total = [-1, -1]
	_displayed_followers = [-1, -1]
	if _game_over_layer != null:
		_game_over_layer.hide()
	_hide_prompt_silent()
	if _inspector != null:
		_inspector.hide()
	_inspector_pinned = false
	_inspector_key = ""
	clear_log()
	if _callout_tween != null:
		_callout_tween.kill()
	if _callout != null:
		_callout.hide()
	_suppress_delta = true
	_last_followers = [-1, -1]
	_last_mana = [-1, -1]
	_busy = false
	_human_turn = true
	_can_end_turn = false
	_selected_hand_uid = -1
	_dragging_hand_uid = -1
	_clear_drag_ghost()
	_previous_hand_poses.clear()
	if _fan_container != null:
		for child in _fan_container.get_children():
			_fan_container.remove_child(child)
			child.queue_free()
	_hand_cards.clear()
	_live_face_configs.clear()
	_live_details.clear()
	_hand_uids.clear()
	_hand_list.clear()
	_hint.text = DEFAULT_HINT
	_refresh_interaction()


func _hide_prompt_silent() -> void:
	_prompt_open = false
	_prompt_context = &""
	if _prompt_layer != null:
		_prompt_layer.hide()


# --- Interaction state ------------------------------------------------------

func _refresh_interaction() -> void:
	if _fan_container == null:
		return
	var interactive := (_human_turn if not live_mode else live_hand_interactive) and not _busy and not _prompt_open and not _game_over
	for card_uid in _hand_cards.keys():
		var hand_card = _hand_cards[card_uid]
		if is_instance_valid(hand_card):
			hand_card.set_interactive(interactive)
			if _active_draw_anims.has(int(card_uid)):
				hand_card.set_draw_alpha(0.45)
	if _end_turn_button != null:
		_end_turn_button.disabled = not (interactive and _can_end_turn)
	_destruction_button.disabled = _busy


func _on_hand_card_clicked(uid: int) -> void:
	hand_clicked.emit(uid)


func _on_hand_card_drag_started(uid: int, screen_pos: Vector2) -> void:
	_dragging_hand_uid = uid
	if _hand_cards.has(uid) and is_instance_valid(_hand_cards[uid]):
		var hc = _hand_cards[uid]
		hc.set_dragging(true)
		_show_drag_ghost(hc.def_id, screen_pos, uid)
	hand_drag_started.emit(uid, screen_pos)


func _on_hand_card_drag_moved(uid: int, screen_pos: Vector2) -> void:
	_move_drag_ghost(screen_pos)
	hand_drag_moved.emit(uid, screen_pos)


func _on_hand_card_drag_ended(uid: int, screen_pos: Vector2) -> void:
	_clear_drag_ghost()
	if _hand_cards.has(uid) and is_instance_valid(_hand_cards[uid]):
		_hand_cards[uid].set_dragging(false)
	_dragging_hand_uid = -1
	hand_drag_ended.emit(uid, screen_pos)


func _on_hand_card_right_clicked(uid: int, screen_pos: Vector2) -> void:
	hand_right_clicked.emit(uid, screen_pos)


func _on_hand_card_hover_changed(uid: int, entered: bool) -> void:
	hand_hovered.emit(uid, entered)
