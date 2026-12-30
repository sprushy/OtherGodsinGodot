extends Control

signal destination_requested
signal settings_requested

const UIHoverSfxScript := preload("res://scripts/core/UIHoverSfx.gd")
const BackdropScript := preload("res://scripts/ui/YggdrasilIntroBackdrop.gd")
const WORDMARK := preload("res://images/ui/splash/cloud_menu/other-gods-wordmark.png")
const EMBLEM := preload("res://images/ui/splash/cloud_menu/other-gods-emblem.png")
const ARENA := preload("res://images/ui/splash/cloud_menu/arena.png")
const SETTINGS := preload("res://images/ui/splash/cloud_menu/settings.png")
const EXIT := preload("res://images/ui/splash/cloud_menu/exit.png")
const DEBUG_ART := preload("res://images/ui/splash/cloud_menu/debug.png")
const CORNER_TEXTURES: Array[Texture2D] = [
	preload("res://images/ui/splash/cloud_menu/corner-top-left.png"),
	preload("res://images/ui/splash/cloud_menu/corner-top-right.png"),
	preload("res://images/ui/splash/cloud_menu/corner-bottom-left.png"),
	preload("res://images/ui/splash/cloud_menu/corner-bottom-right.png"),
]
const MULTIPLAYER := &"arena"
const DEBUG := &"debug"
const ART_SIZE := BackdropScript.ART_SIZE
const MENU_CENTER_X := 1255.0
const WORDMARK_SCALE := 530.0 / 1866.0
const OPTION_HEIGHT := 96.0
const OPTION_ART_SCALE := 0.97
const MENU_EDGE_MARGIN := 24.0
const EMBLEM_FLOAT_HEIGHT := 8.0
const EMBLEM_FLOAT_PERIOD := 9.0
const OPENING_MENU_DELAY_MS := 4000
const TITLE_FADE_SECONDS := 1.0
const OPTION_FADE_SECONDS := 0.75
const RETURN_MENU_FADE_SECONDS := 1.25

var play_opening_sequence := true
var destination: StringName = &""
var settings_pending := false

var _backdrop: BackdropScript
var _menu: Control
var _title: TextureRect
var _loading_status: Label
var _menu_bounds := Rect2()
var _emblem: Sprite2D
var _buttons: Array[Button] = []
var _revealed_buttons: Array[Button] = []
var _ink_bounds: Dictionary = {}
var _corners: Array[TextureRect] = []
var _indicated_button: Button
# The option the player just chose; its corners stay framed while the menu
# scene attaches (the buttons themselves are disabled from that moment on).
var _chosen_button: Button
var _options_interactive := true
var _keep_exit_available := false
var _keyboard_navigation := false
var _opening_reveal_at_ms := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_to_group(UIHoverSfxScript.CLICK_ZONE_GROUP)

	_backdrop = BackdropScript.new()
	add_child(_backdrop)
	_menu = Control.new()
	_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu.size = ART_SIZE
	_menu.hide()
	add_child(_menu)

	_title = _add_art(_menu, WORDMARK, WORDMARK.get_size() * WORDMARK_SCALE)
	_title.position = Vector2(MENU_CENTER_X, 330.0) - _title.size * 0.5
	_menu_bounds = Rect2(_title.position, _title.size)
	# A sprite can move between whole pixels without snapping like a UI control.
	_emblem = Sprite2D.new()
	_emblem.texture = EMBLEM
	_emblem.centered = false
	_emblem.scale = Vector2.ONE * WORDMARK_SCALE
	_emblem.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_title.add_child(_emblem)
	_add_option(MULTIPLAYER, "Arena", ARENA, 486.0)
	_add_option(&"settings", "Settings", SETTINGS, 616.0)
	if OS.is_debug_build():
		_add_option(DEBUG, "Debug", DEBUG_ART, 746.0)
	_add_option(&"exit", "Exit", EXIT, 876.0 if OS.is_debug_build() else 746.0)
	for index in range(_buttons.size()):
		var button := _buttons[index]
		var bounds := Rect2(button.position, button.size).merge(_indicator_bounds(button))
		_menu_bounds = _menu_bounds.merge(bounds)
		var previous := _buttons[posmod(index - 1, _buttons.size())]
		var next := _buttons[(index + 1) % _buttons.size()]
		button.focus_neighbor_top = button.get_path_to(previous)
		button.focus_previous = button.focus_neighbor_top
		button.focus_neighbor_bottom = button.get_path_to(next)
		button.focus_next = button.focus_neighbor_bottom
	for texture in CORNER_TEXTURES:
		var corner := _add_art(_menu, texture, texture.get_size() * WORDMARK_SCALE)
		corner.hide()
		_corners.append(corner)

	_loading_status = Label.new()
	_loading_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_status.add_theme_font_size_override(&"font_size", 24)
	_loading_status.position = Vector2(_menu_bounds.position.x, _menu_bounds.end.y + 8.0)
	_loading_status.size.x = _menu_bounds.size.x
	_menu.add_child(_loading_status)
	_menu_bounds = _menu_bounds.merge(Rect2(_loading_status.position, Vector2(_loading_status.size.x, 34.0)))

	resized.connect(_fit_art)
	_fit_art()
	if play_opening_sequence:
		_opening_reveal_at_ms = Time.get_ticks_msec() + OPENING_MENU_DELAY_MS
	else:
		_show_return_menu()

func _add_option(option: StringName, label: String, texture: Texture2D, center_y: float) -> void:
	var button := Button.new()
	button.name = str(option).to_pascal_case()
	button.accessibility_name = label
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.disabled = true
	var no_frame := StyleBoxEmpty.new()
	for style_name in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		button.add_theme_stylebox_override(style_name, no_frame)
	_menu.add_child(button)
	button.size = texture.get_size() * (OPTION_HEIGHT / texture.get_height())
	button.position = Vector2(MENU_CENTER_X, center_y) - button.size * 0.5
	var option_art := _add_art(button, texture, button.size * OPTION_ART_SCALE)
	option_art.position = (button.size - option_art.size) * 0.5
	button.pressed.connect(_on_option_pressed.bind(button, option))
	_buttons.append(button)
	_ink_bounds[button] = Rect2(button.position, button.size)

func _add_art(parent: Control, texture: Texture2D, dimensions: Vector2) -> TextureRect:
	var art := TextureRect.new()
	art.texture = texture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.size = dimensions
	parent.add_child(art)
	return art

func _fit_art() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var cover := maxf(size.x / ART_SIZE.x, size.y / ART_SIZE.y)
	_backdrop.scale = Vector2.ONE * cover
	_backdrop.position = (size - ART_SIZE * cover) * 0.5

	# Match the backdrop crop until it would cut off an option or its corners.
	var margin := Vector2.ONE * minf(MENU_EDGE_MARGIN, minf(size.x, size.y) * 0.1)
	var available := size - margin * 2.0
	var menu_scale := minf(cover, minf(available.x / _menu_bounds.size.x, available.y / _menu_bounds.size.y))
	_menu.scale = Vector2.ONE * menu_scale
	var centered := (size - ART_SIZE * menu_scale) * 0.5
	_menu.position = centered.clamp(
		margin - _menu_bounds.position * menu_scale,
		size - margin - _menu_bounds.end * menu_scale
	)

func _input(event: InputEvent) -> void:
	if not _options_interactive:
		return
	if event is InputEventMouse:
		_keyboard_navigation = false
	elif event is InputEventKey and (event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_down")
			or event.is_action_pressed(&"ui_focus_next") or event.is_action_pressed(&"ui_focus_prev")
			or event.is_action_pressed(&"ui_accept")):
		_keyboard_navigation = true

func _show_return_menu() -> void:
	_menu.modulate.a = 0.0
	_menu.show()
	for button in _buttons:
		_finish_option_reveal(button)
	var reveal := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	reveal.tween_property(_menu, "modulate:a", 1.0, RETURN_MENU_FADE_SECONDS)

func _begin_opening_menu_reveal() -> void:
	_opening_reveal_at_ms = 0
	_title.modulate.a = 0.0
	var reveal := create_tween().set_trans(Tween.TRANS_LINEAR)
	reveal.tween_property(_title, "modulate:a", 1.0, TITLE_FADE_SECONDS)
	for button in _buttons:
		button.hide()
		button.modulate.a = 0.0
		reveal.tween_callback(button.show)
		reveal.tween_property(button, "modulate:a", 1.0, OPTION_FADE_SECONDS)
		reveal.tween_callback(_finish_option_reveal.bind(button))
	_menu.show()
	print("[STARTUP] t=%dms intro menu revealed" % Time.get_ticks_msec())

func _finish_option_reveal(button: Button) -> void:
	_revealed_buttons.append(button)
	button.disabled = not (_options_interactive or (_keep_exit_available and button == _buttons.back()))
	if not button.disabled and (button == _buttons[0] or button == _chosen_button):
		button.grab_focus()

func _process(_delta: float) -> void:
	if _opening_reveal_at_ms > 0 and Time.get_ticks_msec() >= _opening_reveal_at_ms:
		_begin_opening_menu_reveal()
	var time: float = _backdrop.elapsed
	var warmth := clampf((_backdrop.canopy_light() - 0.032) / 0.065, 0.0, 1.0)
	_menu.modulate = Color(1.0 + 0.12 * warmth, 1.0 + 0.06 * warmth, 1.0, _menu.modulate.a)
	var float_phase := TAU * maxf(0.0, time - 5.9) / EMBLEM_FLOAT_PERIOD
	_emblem.position.y = -EMBLEM_FLOAT_HEIGHT * (0.5 - 0.5 * cos(float_phase))
	_refresh_indicator()

func set_loading_status(message: String) -> void:
	_loading_status.text = message

func show_load_error() -> void:
	set_loading_status("Menu failed to load. Restart to retry.")
	_chosen_button = _buttons.back()
	set_options_interactive(false, true)
	if not _chosen_button.disabled:
		_chosen_button.grab_focus()

func _refresh_indicator() -> void:
	var indicated: Button
	if _menu.visible:
		if _options_interactive:
			if _keyboard_navigation:
				var focus_owner := get_viewport().gui_get_focus_owner()
				if focus_owner in _revealed_buttons:
					indicated = focus_owner as Button
			else:
				for button in _revealed_buttons:
					if button.is_hovered():
						indicated = button
						break
		elif _chosen_button in _revealed_buttons:
			indicated = _chosen_button
	if indicated == _indicated_button:
		return
	_indicated_button = indicated
	for corner in _corners:
		corner.visible = indicated != null
	if indicated == null:
		return
	var bounds := _indicator_bounds(indicated)
	_corners[0].position = bounds.position
	_corners[1].position = Vector2(bounds.end.x - _corners[1].size.x, bounds.position.y)
	_corners[2].position = Vector2(bounds.position.x, bounds.end.y - _corners[2].size.y)
	_corners[3].position = bounds.end - _corners[3].size

func _indicator_bounds(button: Button) -> Rect2:
	var bounds: Rect2 = _ink_bounds[button]
	return bounds.grow_individual(24.0, 25.0, 24.0, 23.0)

func set_options_interactive(enabled: bool, keep_exit_available: bool = false) -> void:
	_options_interactive = enabled
	_keep_exit_available = keep_exit_available
	var focus_button := _chosen_button
	if enabled:
		_chosen_button = null
	for button in _revealed_buttons:
		button.disabled = not (enabled or (keep_exit_available and button == _buttons.back()))
		if button.disabled:
			button.release_focus()
	if enabled and not _revealed_buttons.is_empty():
		if focus_button == null:
			focus_button = _buttons[0]
		focus_button.grab_focus()
	_refresh_indicator()

func _on_option_pressed(button: Button, option: StringName) -> void:
	if button.disabled:
		return
	if option == &"exit":
		set_options_interactive(false)
		# Leave enough time for the shared click sound before shutting down.
		get_tree().create_timer(0.25).timeout.connect(get_tree().quit)
		return
	_chosen_button = button
	set_options_interactive(false, true)
	if option == &"settings":
		settings_pending = true
		set_loading_status("Loading settings…")
		settings_requested.emit()
		return
	destination = option
	set_loading_status("Opening Arena…" if option == MULTIPLAYER else "Opening debug menu…")
	destination_requested.emit()
