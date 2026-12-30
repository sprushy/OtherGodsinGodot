class_name GameSettingsTabs
extends RefCounted

const DisplaySettingsScript = preload("res://scripts/core/DisplaySettings.gd")

const AUDIO_SETTINGS_SECTION := "audio"
const COMBAT_SETTINGS_SECTION := "combat"
const GOD_SPECIFIC_SETTINGS_SECTION := "god_specific"
const UPKEEP_HINT_SECTION := "onboarding"
const UPKEEP_HINT_MODE_KEY := "resource_choice_hint"

const MUSIC_MUTED_KEY := "music_muted"
const ALL_SOUND_MUTED_KEY := "all_sound_muted"
const STARTUP_MUSIC_TRACK_KEY := "startup_music_track"
const MASTER_VOLUME_KEY := "master_volume"
const MUSIC_VOLUME_KEY := "music_volume"
const EFFECTS_VOLUME_KEY := "effects_volume"
const STARTUP_MUSIC_TRACK_IF_THEY_HAD_HEARTS := "if_they_had_hearts"
const STARTUP_MUSIC_TRACK_RELAXING_TIME := "relaxing_time"
const AUTO_SELECT_SPELL_PLAY_ZONES_KEY := "auto_select_spell_play_zones"
const AUTO_SELECT_SPELL_PREPARE_ZONES_KEY := "auto_select_spell_prepare_zones"
const AUTO_SELECT_HEX_PREPARE_ZONES_KEY := "auto_select_hex_prepare_zones"
const AUTO_SELECT_CHARM_PLAY_ZONES_KEY := "auto_select_charm_play_zones"
const AUTO_SELECT_CHARM_PREPARE_ZONES_KEY := "auto_select_charm_prepare_zones"
const PHONE_CONTROLS_ON_DESKTOP_KEY := "phone_controls_on_desktop"
const BOARD_STYLE_KEY := "board_style"
const BOARD_STYLE_NORMAL := "normal"
const BOARD_STYLE_SNOW := "snow"
const USE_SPLASH_BOARD_BACKGROUND_KEY := "use_splash_board_background"
const SHOW_FOLLOWERS_KEY := "show_followers"
const HOVER_SHOW_CARD_OPTIONS_KEY := "hover_show_card_options"
const ALWAYS_SHOW_ABILITY_BADGES_KEY := "always_show_ability_badges"
const ADD_PRIORITY_TOGGLES_TO_ALL_CARDS_KEY := "add_priority_toggles_to_all_cards"
const HERMES_AUTO_PASS_END_PRIORITY_KEY := "hermes_auto_pass_end_priority"
const HERMES_AUTO_PASS_UPKEEP_PRIORITY_KEY := "hermes_auto_pass_upkeep_priority"
const HERMES_ADD_PRIORITY_TOGGLE_KEY := "hermes_add_priority_toggle_to_card"
const CARD_SPECIFIC_SETTINGS_SECTION := "card_specific"
const CARD_AUTO_PASS_WITHOUT_OPPOSING_TARGET_KEY := "auto_pass_without_opposing_target"
## Card name + stable setting key pairs for the per-card "auto-pass without
## opposing target" toggles. Card names match the authoritative preference
## payload consumed by MatchManager; setting keys build the persisted
## card_specific config keys.
const CARD_AUTO_PASS_WITHOUT_OPPOSING_TARGET_CARDS := [
	{"card_name": "Divine Lightning", "setting_key": "divine_lightning"},
	{"card_name": "Banishment", "setting_key": "banishment"},
	{"card_name": "Dromi", "setting_key": "dromi"},
	{"card_name": "Eris' Battle Cry", "setting_key": "eris_battle_cry"},
	{"card_name": "Gleipnir", "setting_key": "gleipnir"},
	{"card_name": "Gorgon's Gaze", "setting_key": "gorgons_gaze"},
	{"card_name": "Obsidian Reflection", "setting_key": "obsidian_reflection"},
	{"card_name": "Sep Lemutti", "setting_key": "sep_lemutti"},
	{"card_name": "Smite", "setting_key": "smite"},
	{"card_name": "Spell Demolition", "setting_key": "spell_demolition"},
	{"card_name": "The Deluge", "setting_key": "the_deluge"},
	{"card_name": "Wheel of Fire", "setting_key": "wheel_of_fire"},
	{"card_name": "Vision of Tartarus", "setting_key": "vision_of_tartarus"},
	{"card_name": "Sap Strength", "setting_key": "sap_strength"},
	{"card_name": "Sap", "setting_key": "sap"},
]

# Builds the game-settings tabs shared by the main menu Settings overlay and the
# in-match pause menu settings page. Hosts supply the current value and the
# apply/persist behavior through callables:
#   get_value.call(section: String, key: String, default_value: bool) -> bool
#   set_value.call(section: String, key: String, value: bool) -> void
# Option rows additionally use string callables:
#   get_text_value.call(section: String, key: String, default_value: String) -> String
#   set_text_value.call(section: String, key: String, value: String) -> void
# Volume slider rows use float callables:
#   get_number_value.call(section: String, key: String, default_value: float) -> float
#   set_number_value.call(section: String, key: String, value: float) -> void
# When created_toggles is provided it is filled with "section/key" -> CheckButton
# so hosts can keep external references (e.g. for observer-driven resync).

static func build_general_tab(get_value: Callable, set_value: Callable, created_toggles: Dictionary = {}, get_text_value: Callable = Callable(), set_text_value: Callable = Callable(), get_number_value: Callable = Callable(), set_number_value: Callable = Callable()) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.name = "General"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var settings := VBoxContainer.new()
	settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings.add_theme_constant_override("separation", 8)
	scroll.add_child(settings)

	var settings_info := Label.new()
	settings_info.text = "When enabled, right-click Play/Prepare will auto-pick a friendly zone and prefer reserve line slots."
	settings_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	settings_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settings_info.add_theme_color_override("font_color", Color(0.80, 0.85, 0.92))
	settings.add_child(settings_info)

	settings.add_child(_make_section_label("Controls"))
	_add_setting_toggle(settings, "Use phone controls on desktop", COMBAT_SETTINGS_SECTION, PHONE_CONTROLS_ON_DESKTOP_KEY, false, get_value, set_value, created_toggles)

	settings.add_child(_make_section_label("Placement"))
	_add_setting_toggle(settings, "Auto-select spell play zones", COMBAT_SETTINGS_SECTION, AUTO_SELECT_SPELL_PLAY_ZONES_KEY, true, get_value, set_value, created_toggles)
	_add_setting_toggle(settings, "Auto-select spell prepare zones", COMBAT_SETTINGS_SECTION, AUTO_SELECT_SPELL_PREPARE_ZONES_KEY, true, get_value, set_value, created_toggles)
	_add_setting_toggle(settings, "Auto-select hex prepare zones", COMBAT_SETTINGS_SECTION, AUTO_SELECT_HEX_PREPARE_ZONES_KEY, true, get_value, set_value, created_toggles)
	_add_setting_toggle(settings, "Auto-select charm play zones", COMBAT_SETTINGS_SECTION, AUTO_SELECT_CHARM_PLAY_ZONES_KEY, true, get_value, set_value, created_toggles)
	_add_setting_toggle(settings, "Auto-select charm prepare zones", COMBAT_SETTINGS_SECTION, AUTO_SELECT_CHARM_PREPARE_ZONES_KEY, true, get_value, set_value, created_toggles)

	settings.add_child(_make_section_label("Audio"))
	_add_setting_toggle(settings, "Mute music", AUDIO_SETTINGS_SECTION, MUSIC_MUTED_KEY, false, get_value, set_value, created_toggles)
	_add_setting_toggle(settings, "Mute all sound", AUDIO_SETTINGS_SECTION, ALL_SOUND_MUTED_KEY, false, get_value, set_value, created_toggles)
	if get_text_value.is_valid() and set_text_value.is_valid():
		_add_setting_option(settings, "Startup music", AUDIO_SETTINGS_SECTION, STARTUP_MUSIC_TRACK_KEY, STARTUP_MUSIC_TRACK_IF_THEY_HAD_HEARTS, [
			{"label": "If They Had Hearts", "value": STARTUP_MUSIC_TRACK_IF_THEY_HAD_HEARTS},
			{"label": "Relaxing Time (classic)", "value": STARTUP_MUSIC_TRACK_RELAXING_TIME},
		], get_text_value, set_text_value)
	if get_number_value.is_valid() and set_number_value.is_valid():
		_add_setting_slider(settings, "Master volume", AUDIO_SETTINGS_SECTION, MASTER_VOLUME_KEY, 1.0, get_number_value, set_number_value)
		_add_setting_slider(settings, "Music volume", AUDIO_SETTINGS_SECTION, MUSIC_VOLUME_KEY, 1.0, get_number_value, set_number_value)
		_add_setting_slider(settings, "Effects volume", AUDIO_SETTINGS_SECTION, EFFECTS_VOLUME_KEY, 1.0, get_number_value, set_number_value)

	settings.add_child(_make_section_label("Visual"))
	if get_text_value.is_valid() and set_text_value.is_valid():
		_add_setting_option(settings, "Resource choice glow", UPKEEP_HINT_SECTION, UPKEEP_HINT_MODE_KEY, "always", [
			{"label": "Always", "value": "always"},
			{"label": "Automatic (always in Story)", "value": "automatic"},
			{"label": "Off", "value": "off"},
		], get_text_value, set_text_value)
		_add_setting_option(settings, "Board style", COMBAT_SETTINGS_SECTION, BOARD_STYLE_KEY, BOARD_STYLE_NORMAL, [
			{"label": "Forest Duel (Normal)", "value": BOARD_STYLE_NORMAL},
			{"label": "Snow Stone (Snow)", "value": BOARD_STYLE_SNOW},
		], get_text_value, set_text_value)
		_add_setting_option(settings, "Forest deck backs", COMBAT_SETTINGS_SECTION, "forest_deck_back", "keyhole", [
			{"label": "Other Gods (illuminated keyhole)", "value": "keyhole"},
			{"label": "Forest Sun and Moon", "value": "celestial"},
			{"label": "Forest Sun", "value": "sun"},
			{"label": "Forest Moon", "value": "moon"},
		], get_text_value, set_text_value)
	_add_setting_toggle(settings, "Use splash image board background", COMBAT_SETTINGS_SECTION, USE_SPLASH_BOARD_BACKGROUND_KEY, false, get_value, set_value, created_toggles)
	_add_setting_toggle(settings, "Show followers", COMBAT_SETTINGS_SECTION, SHOW_FOLLOWERS_KEY, true, get_value, set_value, created_toggles)
	_add_setting_toggle(settings, "Hover show card options", COMBAT_SETTINGS_SECTION, HOVER_SHOW_CARD_OPTIONS_KEY, true, get_value, set_value, created_toggles)
	_add_setting_toggle(settings, "Always show ability badges", COMBAT_SETTINGS_SECTION, ALWAYS_SHOW_ABILITY_BADGES_KEY, false, get_value, set_value, created_toggles)

	settings.add_child(_make_section_label("Priority"))
	_add_setting_toggle(settings, "Add priority toggles to every card", COMBAT_SETTINGS_SECTION, ADD_PRIORITY_TOGGLES_TO_ALL_CARDS_KEY, false, get_value, set_value, created_toggles)

	return scroll

static func build_god_tab(get_value: Callable, set_value: Callable, created_toggles: Dictionary = {}) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.name = "God-Specific Settings"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var settings := VBoxContainer.new()
	settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings.add_theme_constant_override("separation", 8)
	scroll.add_child(settings)

	settings.add_child(_make_section_label("Hermes"))
	_add_setting_toggle(settings, "Auto-pass end phase priority (even with Offer Priority enabled)", GOD_SPECIFIC_SETTINGS_SECTION, HERMES_AUTO_PASS_END_PRIORITY_KEY, true, get_value, set_value, created_toggles)
	_add_setting_toggle(settings, "Auto-pass upkeep priority (even with Offer Priority enabled)", GOD_SPECIFIC_SETTINGS_SECTION, HERMES_AUTO_PASS_UPKEEP_PRIORITY_KEY, true, get_value, set_value, created_toggles)
	_add_setting_toggle(settings, "Add priority toggle to card", GOD_SPECIFIC_SETTINGS_SECTION, HERMES_ADD_PRIORITY_TOGGLE_KEY, true, get_value, set_value, created_toggles)

	var hermes_note := Label.new()
	hermes_note.text = "When the card toggle is hidden or set to off, Hermes will not open priority prompts himself. He remains available in priority prompts opened by another response."
	hermes_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hermes_note.add_theme_color_override("font_color", Color(0.80, 0.85, 0.92))
	settings.add_child(hermes_note)

	return scroll

static func build_card_tab(get_value: Callable, set_value: Callable, created_toggles: Dictionary = {}) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.name = "Card-Specific Settings"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var settings := VBoxContainer.new()
	settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings.add_theme_constant_override("separation", 8)
	scroll.add_child(settings)

	settings.add_child(_make_section_label("Auto-Pass Without Opposing Target"))
	for card_entry in CARD_AUTO_PASS_WITHOUT_OPPOSING_TARGET_CARDS:
		var card_name := str(card_entry.get("card_name", ""))
		var setting_key := str(card_entry.get("setting_key", ""))
		if card_name.is_empty() or setting_key.is_empty():
			continue
		_add_setting_toggle(
			settings,
			"%s: auto-pass without opposing target" % card_name,
			CARD_SPECIFIC_SETTINGS_SECTION,
			card_auto_pass_without_opposing_target_config_key(setting_key),
			card_name != "The Deluge",
			get_value,
			set_value,
			created_toggles
		)

	var card_note := Label.new()
	card_note.text = "While auto-priority is on, these cards only open a priority prompt when an opposing target is available; otherwise the window auto-passes. Turn a toggle off to keep getting prompts for friendly targets too."
	card_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card_note.add_theme_color_override("font_color", Color(0.80, 0.85, 0.92))
	settings.add_child(card_note)

	return scroll

static func card_auto_pass_without_opposing_target_config_key(setting_key: String) -> String:
	return "%s_%s" % [setting_key, CARD_AUTO_PASS_WITHOUT_OPPOSING_TARGET_KEY]

static func card_auto_pass_without_opposing_target_card_name(config_key: String) -> String:
	for card_entry in CARD_AUTO_PASS_WITHOUT_OPPOSING_TARGET_CARDS:
		var setting_key := str(card_entry.get("setting_key", ""))
		if setting_key.is_empty():
			continue
		if card_auto_pass_without_opposing_target_config_key(setting_key) == config_key:
			return str(card_entry.get("card_name", ""))
	return ""

static func add_display_tab(tabs: TabContainer, window: Window) -> void:
	if not DisplaySettingsScript.can_change_window():
		return
	var settings := VBoxContainer.new()
	settings.name = "Display"
	settings.add_theme_constant_override("separation", 10)
	tabs.add_child(settings)

	var mode := _make_setting_option_row(settings, "Window mode")
	mode.add_item("Fullscreen", Window.MODE_FULLSCREEN)
	mode.add_item("Windowed", Window.MODE_WINDOWED)

	var resolution := _make_setting_option_row(settings, "Resolution")
	var help := Label.new()
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	settings.add_child(help)

	var refresh := func() -> void:
		var fullscreen := window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
		mode.select(0 if fullscreen else 1)
		var screen_size := DisplayServer.screen_get_size(window.current_screen)
		var current: Vector2i
		var sizes: Array[Vector2i]
		if fullscreen:
			help.text = "Native matches your display. Lower resolutions render the game at fewer pixels and scale it up."
			current = window.content_scale_size if window.content_scale_mode == Window.CONTENT_SCALE_MODE_VIEWPORT else Vector2i.ZERO
			sizes = DisplaySettingsScript.render_resolution_options(screen_size)
		else:
			help.text = "Resolution sets the size of the game window."
			var usable_size := DisplayServer.screen_get_usable_rect(window.current_screen).size
			var saved := DisplaySettingsScript.load_preferences()
			current = window.size
			if window.mode != Window.MODE_WINDOWED or current.x > usable_size.x or current.y > usable_size.y:
				current = DisplaySettingsScript.fit_window_size(saved.window_size, usable_size)
			sizes = DisplaySettingsScript.window_size_options(usable_size, current)

		resolution.clear()
		for size in sizes:
			var native_label := "Native (%d × %d)" % [screen_size.x, screen_size.y]
			var pixels := DisplaySettingsScript.expanded_render_size(size, screen_size) if fullscreen else size
			resolution.add_item(native_label if size == Vector2i.ZERO else "%d × %d" % [pixels.x, pixels.y])
			resolution.set_item_metadata(resolution.item_count - 1, size)
		resolution.select(maxi(0, sizes.find(current)))

	mode.item_selected.connect(func(index: int) -> void:
		var preferences := DisplaySettingsScript.load_preferences()
		preferences.mode = DisplaySettingsScript.FULLSCREEN if mode.get_item_id(index) == Window.MODE_FULLSCREEN else DisplaySettingsScript.WINDOWED
		DisplaySettingsScript.apply(window, preferences)
		DisplaySettingsScript.save_preferences(preferences)
		refresh.call()
	)
	resolution.item_selected.connect(func(index: int) -> void:
		var preferences := DisplaySettingsScript.load_preferences()
		var size: Vector2i = resolution.get_item_metadata(index)
		if mode.get_selected_id() == Window.MODE_FULLSCREEN:
			preferences.mode = DisplaySettingsScript.FULLSCREEN
			preferences.render_resolution = size
		else:
			preferences.mode = DisplaySettingsScript.WINDOWED
			preferences.window_size = size
		DisplaySettingsScript.apply(window, preferences)
		DisplaySettingsScript.save_preferences(preferences)
		refresh.call()
	)
	settings.visibility_changed.connect(func() -> void:
		if settings.is_visible_in_tree():
			refresh.call()
	)
	refresh.call()

static func _make_section_label(label_text: String) -> Label:
	var label := Label.new()
	label.text = label_text
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", Color(0.96, 0.92, 0.68))
	return label

static func _add_setting_toggle(parent: Node, label_text: String, section: String, key: String, default_value: bool, get_value: Callable, set_value: Callable, created_toggles: Dictionary) -> void:
	var toggle := CheckButton.new()
	toggle.text = label_text
	toggle.button_pressed = bool(get_value.call(section, key, default_value))
	toggle.custom_minimum_size = Vector2(0, 34)
	var apply_setting := func(pressed: bool) -> void:
		set_value.call(section, key, pressed)
	toggle.toggled.connect(apply_setting)
	parent.add_child(toggle)
	created_toggles[_toggle_ref_key(section, key)] = toggle

static func _make_setting_option_row(parent: Node, label_text: String) -> OptionButton:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 34)
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)

	var label := Label.new()
	label.text = label_text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)

	var option := OptionButton.new()
	option.custom_minimum_size = Vector2(220, 34)
	option.accessibility_name = label_text
	row.add_child(option)
	return option

static func _add_setting_option(parent: Node, label_text: String, section: String, key: String, default_value: String, options: Array, get_value: Callable, set_value: Callable) -> void:
	var option := _make_setting_option_row(parent, label_text)
	var selected_index := 0
	for option_index in range(options.size()):
		var option_entry: Dictionary = options[option_index]
		option.add_item(str(option_entry.get("label", "")), option_index)
		option.set_item_metadata(option_index, str(option_entry.get("value", "")))
	var current_value := str(get_value.call(section, key, default_value))
	for option_index in range(options.size()):
		if str(option.get_item_metadata(option_index)) == current_value:
			selected_index = option_index
			break
	option.select(selected_index)
	var apply_setting := func(option_index: int) -> void:
		set_value.call(section, key, str(option.get_item_metadata(option_index)))
	option.item_selected.connect(apply_setting)

static func _add_setting_slider(parent: Node, label_text: String, section: String, key: String, default_value: float, get_number_value: Callable, set_number_value: Callable) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 34)
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)

	var label := Label.new()
	label.text = label_text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.custom_minimum_size = Vector2(220, 34)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)

	var value_label := Label.new()
	value_label.custom_minimum_size = Vector2(48, 0)
	value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)

	var current_value := clampf(float(get_number_value.call(section, key, default_value)), 0.0, 1.0)
	slider.set_value_no_signal(current_value)
	value_label.text = "%d%%" % int(round(current_value * 100.0))
	var apply_setting := func(new_value: float) -> void:
		value_label.text = "%d%%" % int(round(new_value * 100.0))
		set_number_value.call(section, key, new_value)
	slider.value_changed.connect(apply_setting)

static func _toggle_ref_key(section: String, key: String) -> String:
	return "%s/%s" % [section, key]
