extends Control

signal torch_updated(uv: Vector2, strength: float)

enum PreviewStyle { PARCHMENT, SMOOTH, FLAT }

const STYLE_NAMES := ["Parchment", "Smooth", "Flat"]
const DETAILS := preload("res://assets/forest_card_test/duel/other_gods_card/card_preview_details.gd")
const MANA_NUMBER_RENDER := preload("res://assets/forest_card_test/duel/other_gods_card/preview/mana_number_render.tscn")
const ManaNumberRender := preload("res://assets/forest_card_test/duel/other_gods_card/preview/mana_number_render.gd")
const MANA_ORB_RENDER := preload("res://assets/forest_card_test/duel/other_gods_card/preview/mana_orb_render.tscn")
const ManaOrbRender := preload("res://assets/forest_card_test/duel/other_gods_card/preview/mana_orb_render.gd")
const PARCHMENT_TEXTURE := preload("res://assets/forest_card_test/duel/other_gods_card/preview/Parchment.png")
const RELIEF_SHADER := preload("res://assets/forest_card_test/duel/other_gods_card/preview/card_detail_relief.gdshader")
const TORCH_CURSOR := preload("res://assets/forest_card_test/ambience/torch_cursor/torch_cursor.gd")
const SACRIFICE_ICON := preload("res://assets/forest_card_test/duel/other_gods_card/preview/SacrificeCost.png")
const STAT_ICONS := [
	preload("res://assets/forest_card_test/duel/other_gods_card/preview/MummuSpeed.png"),
	preload("res://assets/forest_card_test/duel/other_gods_card/preview/MummuStrength.png"),
	preload("res://assets/forest_card_test/duel/other_gods_card/preview/MummuResilience.png"),
]
const CONTENT_INSET := 0.057
const CONTENT_WIDTH := 1.0 - 2.0 * CONTENT_INSET
const PANEL_INSET := 0.037
const TYPE_MAX_WIDTH := 0.956
const RULES_MAX_WIDTH := 0.870
const STAT_ROW_TOP := 0.944
const STAT_ROW_HEIGHT := 0.049
const STAT_ICON_SIZE := 23.0
const MANA_VIEW_RANGE := 0.65
const MANA_VIEW_RESPONSE := 11.0
const INK := Color(0.066, 0.038, 0.023)
const FLAT_PARCHMENT := Color(0.96, 0.91, 0.80, 0.79)
const FLAT_PANEL_EDGE := Color(0.53, 0.36, 0.18)
const BUTTON_TEXT := Color(0.96, 0.96, 0.94)
const GOLD := Color(0.95, 0.82, 0.56)
const TYPE_ORANGE_HEX := "#c26105"
const TYPE_BLUE_HEX := "#0f52ad"
const TYPE_ORANGE_COLOR := Color(0.76, 0.38, 0.02, 1.0)
const TYPE_BLUE_COLOR := Color(0.06, 0.32, 0.68, 1.0)
const STAT_INCREASE_COLOR := Color(0.08, 0.54, 0.16, 1.0)
const STAT_DECREASE_COLOR := Color(0.78, 0.13, 0.13, 1.0)
const STAT_ARROW_ALPHA := 0.34
const STAT_ALT_ALPHA := 0.34
const STAT_KINDS := ["spd", "str", "res"]
const STAT_PREVIEW_INSET := 0.014

class PreviewStatArrow extends Control:
	var arrow_color := Color(0.066, 0.038, 0.023, 0.54)

	func _draw() -> void:
		var mid_y := size.y * 0.5
		var pad_x := 1.0
		var x0 := pad_x
		var x1 := maxf(x0 + 4.0, size.x - pad_x)
		var head := minf(size.y * 0.28, (x1 - x0) * 0.48)
		var line_w := maxf(1.2, size.y * 0.09)
		draw_line(Vector2(x0, mid_y), Vector2(x1, mid_y), arrow_color, line_w, true)
		draw_line(Vector2(x1, mid_y), Vector2(x1 - head, mid_y - head * 0.75), arrow_color, line_w, true)
		draw_line(Vector2(x1, mid_y), Vector2(x1 - head, mid_y + head * 0.75), arrow_color, line_w, true)

var _details: Control
@export var enable_keyword_hovers := false
var _preview_controls: HBoxContainer
var _info_toggle: Button
var _style_toggle: Button
var _info_hidden := false
var _controls_visible := true
var _pending_details: Resource = null
var _preview_style := PreviewStyle.PARCHMENT
var _name_panel: Panel
var _header: HBoxContainer
var _title: Label
var _title_spacer: Control
var _type_panel: PanelContainer
var _type_line: RichTextLabel
var _type_source_bbcode := ""
var _levels: HBoxContainer
var _mana: HBoxContainer
var _cost: Label
var _mana_number: ManaNumberRender
var _sacrifice_number_render: ManaNumberRender
var _discard_number_render: ManaNumberRender
var _mana_orb: ManaOrbRender
var _sacrifice_number: Label
var _sacrifice_icon: TextureRect
var _discard_number: Label
var _discard_icon: TextureRect
var _raw_ability_text := ""
var _decorated_ability_text := ""
var _mana_view := Vector2.ZERO
var _mana_target := Vector2.ZERO
var _torch_position := Vector2.ZERO
var _torch_inside := false
var _torch_fade := 0.0
var _board_torch: TORCH_CURSOR
var _stat_centers: Array[CenterContainer] = []
var _stat_rows: Array[HBoxContainer] = []
var reserve_speed_indicator_space := false
var compact_type_padding := false
var footer_scale := 1.25
var stat_scale := 1.3
var badge_scale := 1.0
var _stat_visible: Array[bool] = [false, true, true]
var _stat_values: Array[Label] = []
var _stat_arrows: Array[PreviewStatArrow] = []
var _stat_targets: Array[Label] = []
var _stat_icons: Array[TextureRect] = []
var _has_stat_previews := false
var _stat_font := FontVariation.new()
var _rules_panel: PanelContainer
var _effect: RichTextLabel
var _type_layout_style := StyleBoxEmpty.new()
var _rules_layout_style := StyleBoxEmpty.new()
var _panel_style: StyleBox
var _type_style: StyleBox
var _rules_style: StyleBox
var _stats_style: StyleBox
var _letter_relief := ShaderMaterial.new()
var _icon_relief := ShaderMaterial.new()
static var _bbcode_image_regex: RegEx
static var _bbcode_tag_regex: RegEx


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_details = Control.new()
	_details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_details)
	_details.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Times New Roman", "Liberation Serif", "Noto Serif"])
	var serif_bold := serif.duplicate() as SystemFont
	serif_bold.font_weight = 700
	_stat_font.base_font = serif_bold
	var details_theme := Theme.new()
	details_theme.default_font = serif
	details_theme.set_color("font_color", "Label", INK)
	_details.theme = details_theme

	_create_panel_styles()
	_letter_relief.shader = RELIEF_SHADER
	_icon_relief.shader = RELIEF_SHADER
	_icon_relief.set_shader_parameter("icon", true)
	_name_panel = _add_panel("NameAndManaPanel", 0.029, 0.065)

	_header = _add_row(_details)
	_place(_header, Rect2(CONTENT_INSET, 0.030, CONTENT_WIDTH, 0.063))
	_title_spacer = Control.new()
	_title_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header.add_child(_title_spacer)
	_title = _add_label(_header)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_override("font", serif_bold)
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.resized.connect(_fit_title_to_actual_width)
	_set_label_relief(_title)
	_mana = _add_row(_header)
	_mana.alignment = BoxContainer.ALIGNMENT_END
	_cost = _add_label(_mana)
	_cost.add_theme_font_override("font", serif_bold)
	_cost.add_theme_color_override("font_color", GOLD)
	_cost.add_theme_color_override("font_outline_color", INK)
	_mana_number = MANA_NUMBER_RENDER.instantiate() as ManaNumberRender
	_cost.add_child(_mana_number)
	_mana_number.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mana_orb = MANA_ORB_RENDER.instantiate() as ManaOrbRender
	_mana.add_child(_mana_orb)
	_sacrifice_number = _add_label(_mana)
	_sacrifice_number.add_theme_font_override("font", serif_bold)
	_sacrifice_number.add_theme_color_override("font_color", GOLD)
	_sacrifice_number.add_theme_color_override("font_outline_color", INK)
	_sacrifice_number_render = MANA_NUMBER_RENDER.instantiate() as ManaNumberRender
	_sacrifice_number.add_child(_sacrifice_number_render)
	_sacrifice_number_render.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sacrifice_icon = _add_symbol(_mana, SACRIFICE_ICON)
	_sacrifice_number.hide()
	_sacrifice_icon.hide()
	_discard_number = _add_label(_mana)
	_discard_number.add_theme_font_override("font", serif_bold)
	_discard_number.add_theme_color_override("font_color", GOLD)
	_discard_number.add_theme_color_override("font_outline_color", INK)
	_discard_number_render = MANA_NUMBER_RENDER.instantiate() as ManaNumberRender
	_discard_number.add_child(_discard_number_render)
	_discard_number_render.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_discard_icon = _add_symbol(_mana, BaseCard.get_discard_cost_icon_texture())
	_discard_number.hide()
	_discard_icon.hide()

	_levels = _add_row(_details)
	_levels.name = "LevelRow"
	_levels.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_levels.add_theme_constant_override("separation", 0)

	_type_panel = PanelContainer.new()
	_type_panel.name = "TypePanel"
	_type_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_type_panel.add_theme_stylebox_override("panel", _type_layout_style if compact_type_padding else _type_style)
	_details.add_child(_type_panel)
	_place(_type_panel, Rect2(0.5, 0.73, 0.0, 0.04))
	_type_line = RichTextLabel.new()
	_type_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_type_line.bbcode_enabled = true
	_type_line.fit_content = true
	_type_line.scroll_active = false
	_type_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_type_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_type_line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_type_line.add_theme_font_override("normal_font", serif_bold)
	_type_line.add_theme_font_override("bold_font", serif_bold)
	_type_line.add_theme_color_override("default_color", INK)
	_type_line.add_theme_constant_override("line_separation", 0)
	_type_panel.add_child(_type_line)
	_type_line.resized.connect(_layout_footer.call_deferred)
	if compact_type_padding:
		_type_panel.draw.connect(_draw_footer_paper.bind(true))

	_rules_panel = PanelContainer.new()
	_rules_panel.name = "RulesPanel"
	_rules_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rules_panel.add_theme_stylebox_override("panel", _rules_layout_style if compact_type_padding else _rules_style)
	_details.add_child(_rules_panel)
	_place(_rules_panel, Rect2(0.5, STAT_ROW_TOP - 0.16, 0.0, 0.16))

	_effect = preload("res://scripts/ui/KeywordHintLabel.gd").new()
	_effect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_effect.mouse_force_pass_scroll_events = false
	_effect.bbcode_enabled = true
	_effect.scroll_active = false
	_effect.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_effect.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_effect.add_theme_font_override("normal_font", serif)
	_effect.add_theme_font_override("bold_font", serif_bold)
	_effect.add_theme_color_override("default_color", INK)
	_rules_panel.add_child(_effect)
	_effect.resized.connect(_layout_footer.call_deferred)
	if compact_type_padding:
		_rules_panel.draw.connect(_draw_footer_paper.bind(false))

	var column_width := (1.0 - 2.0 * PANEL_INSET) / STAT_ICONS.size()
	for index in STAT_ICONS.size():
		var center := CenterContainer.new()
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_details.add_child(center)
		_place(center, Rect2(PANEL_INSET + index * column_width, STAT_ROW_TOP, column_width, STAT_ROW_HEIGHT))
		_stat_centers.append(center)
		center.sort_children.connect(_layout_footer.call_deferred)
		var panel := PanelContainer.new()
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_theme_stylebox_override("panel", _stats_style)
		center.add_child(panel)
		var stat := _add_row(panel)
		stat.alignment = BoxContainer.ALIGNMENT_CENTER
		_stat_rows.append(stat)
		var icon := _add_symbol(stat, STAT_ICONS[index])
		icon.material = _icon_relief
		_stat_icons.append(icon)
		var value := _add_label(stat)
		value.add_theme_font_override("font", _stat_font)
		_set_label_relief(value)
		_stat_values.append(value)
		var arrow := PreviewStatArrow.new()
		arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		arrow.hide()
		stat.add_child(arrow)
		_stat_arrows.append(arrow)
		var target_value := _add_label(stat)
		target_value.add_theme_font_override("font", _stat_font)
		_set_label_relief(target_value)
		target_value.hide()
		_stat_targets.append(target_value)

	_preview_controls = _add_row(self)
	_preview_controls.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_preview_controls.visible = _controls_visible
	_info_toggle = _add_preview_button("InfoToggle", "Hide info", "Hide or show the card details", _toggle_info)
	_style_toggle = _add_preview_button("StyleToggle", "Style · " + STYLE_NAMES[_preview_style], "Cycle through Parchment, Smooth, and Flat", _toggle_style)

	resized.connect(_fit)
	get_parent().visibility_changed.connect(_update_preview_tracking)
	get_window().mouse_exited.connect(_leave_torch_area)
	get_window().focus_exited.connect(_leave_torch_area)
	hide()
	_update_preview_tracking()
	if _pending_details != null:
		var pending := _pending_details
		_pending_details = null
		show_details(pending)


func _toggle_info() -> void:
	_info_hidden = not _info_hidden
	_details.visible = not _info_hidden
	_info_toggle.text = "Show info" if _info_hidden else "Hide info"
	_info_toggle.release_focus()


func _toggle_style() -> void:
	_preview_style = ((_preview_style + 1) % STYLE_NAMES.size()) as PreviewStyle
	_style_toggle.text = "Style · " + STYLE_NAMES[_preview_style]
	_create_panel_styles()
	# Size the new style boxes before containers read their minimum sizes.
	_fit()
	_name_panel.add_theme_stylebox_override("panel", _panel_style)
	_type_panel.add_theme_stylebox_override("panel", _type_layout_style if compact_type_padding else _type_style)
	_rules_panel.add_theme_stylebox_override("panel", _rules_layout_style if compact_type_padding else _rules_style)
	for index in _stat_rows.size():
		var panel := _stat_rows[index].get_parent() as PanelContainer
		panel.add_theme_stylebox_override("panel", _stats_style)
		_stat_icons[index].material = _icon_relief if _preview_style != PreviewStyle.FLAT else null
		_set_label_relief(_stat_values[index])
		_set_label_relief(_stat_targets[index])
	_set_label_relief(_title)


func contains_controls(point: Vector2) -> bool:
	return visible and (
		_preview_controls.get_global_rect().has_point(point)
		or (_levels.is_visible_in_tree() and _levels.get_global_rect().has_point(point))
	)


func _update_preview_tracking() -> void:
	var active := (get_parent() as Control).is_visible_in_tree()
	set_process_input(active)
	if active:
		_aim_torch(get_local_mouse_position())
	else:
		_torch_inside = false
		_torch_fade = 0.0
		_set_relief_torch(0.0)
		torch_updated.emit(Vector2.ZERO, 0.0)
		set_process(false)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		# Track the card as a whole even when a child panel intercepts GUI input.
		_aim_torch(get_global_transform_with_canvas().affine_inverse() * event.position)


func _leave_torch_area() -> void:
	if is_processing_input():
		_aim_torch(Vector2(-1, -1))


func _aim_torch(pointer: Vector2) -> void:
	_torch_inside = Rect2(Vector2.ZERO, size).has_point(pointer)
	_mana_target = Vector2.ZERO
	if _torch_inside:
		_torch_position = pointer
		_mana_target = (pointer / size - Vector2(0.5, 0.5)) * MANA_VIEW_RANGE
	set_process(_torch_inside or _torch_fade > 0.0 or not _mana_view.is_equal_approx(_mana_target))


func _process(delta: float) -> void:
	var step := minf(delta, 0.05)
	var weight := 1.0 - exp(-MANA_VIEW_RESPONSE * step)
	_mana_view = _mana_view.lerp(_mana_target, weight)
	if _mana_view.distance_squared_to(_mana_target) < 0.000001:
		_mana_view = _mana_target
	_mana_number.set_view_angle(_mana_view)
	_sacrifice_number_render.set_view_angle(_mana_view)
	_discard_number_render.set_view_angle(_mana_view)
	_mana_orb.set_view_angle(_mana_view)
	_torch_fade = move_toward(_torch_fade, 1.0 if _torch_inside else 0.0, step * 7.0)
	var has_board_torch := is_instance_valid(_board_torch)
	var strength := _torch_fade * (_board_torch.light_strength if has_board_torch else TORCH_CURSOR.light_at(TORCH_CURSOR.animation_frame()))
	var offset := Vector2.ZERO
	var canvas_transform := get_global_transform_with_canvas()
	if has_board_torch:
		offset = canvas_transform.affine_inverse().basis_xform(_board_torch.light_offset)
	var pointer := _torch_position + offset
	var canvas_pointer := canvas_transform * pointer
	_mana_number.set_torch(canvas_pointer, strength)
	_sacrifice_number_render.set_torch(canvas_pointer, strength)
	_discard_number_render.set_torch(canvas_pointer, strength)
	_mana_orb.set_torch(canvas_pointer, strength)
	_set_relief_torch(strength, offset)
	torch_updated.emit(pointer / size.max(Vector2.ONE), strength)
	if not _torch_inside and _torch_fade == 0.0 and _mana_view == _mana_target:
		set_process(false)


func set_board_torch(cursor: Node) -> void:
	_board_torch = cursor as TORCH_CURSOR


func _set_relief_torch(strength: float, offset: Vector2 = Vector2.ZERO) -> void:
	var pointer := get_global_transform() * (_torch_position + offset)
	for relief_material in [_letter_relief, _icon_relief]:
		relief_material.set_shader_parameter("torch_position", pointer)
		relief_material.set_shader_parameter("torch_width", size.x * 0.22)
		relief_material.set_shader_parameter("torch_strength", strength)


func set_preview_controls_visible(p_visible: bool) -> void:
	_controls_visible = p_visible
	if _preview_controls != null:
		_preview_controls.visible = p_visible


func show_details(details: DETAILS) -> void:
	if not is_node_ready():
		_pending_details = details
		return
	visible = details != null
	if details == null:
		return
	_update_effect_badges(details)
	_title.text = details.display_name
	if not details.type_runs.is_empty():
		_type_source_bbcode = _build_type_runs_bbcode(details.type_runs)
		_type_line.text = _type_source_bbcode
		_type_panel.visible = not _type_line.get_parsed_text().is_empty()
	else:
		var plain_types := " · ".join(details.get_display_types())
		_type_source_bbcode = _escape_bbcode(plain_types)
		_type_line.text = _type_source_bbcode
		_type_panel.visible = not plain_types.is_empty()
	for icon in _levels.get_children():
		icon.free()
	if details.level_symbol != null:
		for index in details.level:
			var tile := _add_symbol(_levels, details.level_symbol)
			tile.self_modulate = Color(1.0, 0.96, 0.78)
	var show_mana_cost := details.mana_cost > 0
	var show_sacrifice_cost := details.sacrifice_cost > 0
	var show_discard_cost := details.discard_cost > 0
	_cost.text = str(details.mana_cost)
	_sacrifice_number.text = str(details.sacrifice_cost)
	_discard_number.text = str(details.discard_cost)
	_cost.visible = show_mana_cost
	_mana_orb.visible = show_mana_cost
	_sacrifice_number.visible = show_sacrifice_cost
	_sacrifice_icon.visible = show_sacrifice_cost
	_discard_number.visible = show_discard_cost
	_discard_icon.visible = show_discard_cost
	_mana.visible = show_mana_cost or show_sacrifice_cost or show_discard_cost
	var card_type := details.card_type.strip_edges().to_lower()
	var has_stats := details.strength > 0 or details.resilience > 0
	var is_creature := card_type == "creature"
	var is_structure := card_type == "structure"
	# Speed is shown by the physical side lights on the card, not a stat icon.
	_stat_visible[0] = false
	_stat_visible[1] = has_stats and card_type != "god" and is_creature
	_stat_visible[2] = is_structure or (has_stats and is_creature)
	for index in _stat_centers.size():
		_stat_centers[index].visible = _stat_visible[index]
	var base_stats := [details.speed, details.strength, details.resilience]
	_has_stat_previews = false
	for index in STAT_KINDS.size():
		if not _stat_visible[index]:
			_stat_arrows[index].hide()
			_stat_targets[index].hide()
			continue
		var kind := str(STAT_KINDS[index])
		var base_val := int(base_stats[index])
		var preview_entry: Variant = details.stat_previews.get(kind, null)
		if preview_entry is Dictionary and (preview_entry as Dictionary).has("current") and (preview_entry as Dictionary).has("target"):
			var entry_dict := preview_entry as Dictionary
			var current_val := int(entry_dict.get("current", base_val))
			var target_val := int(entry_dict.get("target", current_val))
			if target_val != current_val or bool(entry_dict.get("show_forms", false)):
				_has_stat_previews = true
				var fallback_color := STAT_INCREASE_COLOR if target_val > current_val else STAT_DECREASE_COLOR
				var current_color := _resolve_stat_color(str(entry_dict.get("current_color", "")), fallback_color)
				var target_color := _resolve_stat_color(str(entry_dict.get("target_color", "")), fallback_color)
				_stat_values[index].text = str(current_val)
				_stat_values[index].add_theme_color_override("font_color", current_color)
				_stat_arrows[index].arrow_color = Color(target_color, STAT_ARROW_ALPHA)
				_stat_arrows[index].queue_redraw()
				_stat_arrows[index].show()
				_stat_targets[index].text = str(target_val)
				_stat_targets[index].add_theme_color_override("font_color", Color(target_color, STAT_ALT_ALPHA))
				_stat_targets[index].show()
				continue
		_stat_values[index].text = str(base_val)
		var stat_color := INK
		if details.show_stat_modifiers and index in [1, 2]:
			var original := details.base_strength if index == 1 else details.base_resilience
			if base_val > original:
				stat_color = STAT_INCREASE_COLOR
			elif base_val < original:
				stat_color = STAT_DECREASE_COLOR
		_stat_values[index].add_theme_color_override("font_color", stat_color)
		_stat_arrows[index].hide()
		_stat_targets[index].hide()
	_raw_ability_text = details.ability_text
	_rules_panel.visible = not _raw_ability_text.strip_edges().is_empty()
	_fit()
	_effect.scroll_to_line(0)

func _update_effect_badges(details: DETAILS) -> void:
	var old := get_node_or_null("EffectBadges")
	if old != null:
		remove_child(old)
		old.queue_free()
	var layer := Control.new()
	layer.name = "EffectBadges"
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for is_buff in [true, false]:
		var entries: Array = details.buff_badges if is_buff else details.debuff_badges
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", roundi(6 * badge_scale))
		layer.add_child(row)
		row.set_anchors_preset(Control.PRESET_TOP_LEFT if is_buff else Control.PRESET_TOP_RIGHT)
		row.offset_left = 12.0 * badge_scale if is_buff else (-12.0 - 86.0 * entries.size()) * badge_scale
		row.offset_top = 82.0 * badge_scale
		for entry: Dictionary in entries:
			var panel := PanelContainer.new()
			panel.custom_minimum_size = Vector2(80, 80) * badge_scale
			panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var style := StyleBoxFlat.new()
			style.bg_color = Color(0.04, 0.18, 0.13, 0.95) if is_buff else Color(0.18, 0.02, 0.02, 0.95)
			style.border_color = Color(0.55, 1.0, 0.76) if is_buff else Color(1.0, 0.28, 0.24)
			for edge in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
				style.set_border_width(edge, maxi(1, roundi(4 * badge_scale)))
			panel.add_theme_stylebox_override("panel", style)
			row.add_child(panel)
			var preview := TextureRect.new()
			preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var path := str(entry.get("path", ""))
			preview.texture = UITextureCache.get_texture(path) if not path.is_empty() else null
			panel.add_child(preview)
			if preview.texture == null:
				var symbol := Label.new()
				symbol.text = str(entry.get("label", "+")) if is_buff else "-"
				symbol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				symbol.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				preview.add_child(symbol)
				symbol.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			DebuffBadge.add_stack_count(preview, int(entry.get("count", 1)), Color(0.4, 1.0, 0.4) if is_buff else Color(1.0, 0.28, 0.24))
			if int(entry.get("count", 1)) > 1:
				var count_label := preview.get_child(preview.get_child_count() - 1) as Label
				count_label.add_theme_font_size_override("font_size", maxi(1, roundi(36 * badge_scale)))
				count_label.add_theme_constant_override("outline_size", maxi(1, roundi(8 * badge_scale)))
				count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				count_label.offset_right = 0
				count_label.offset_bottom = 0


func _fit() -> void:
	var scale_factor := size.y / 576.0
	var cost_font_size := maxi(12, roundi(24 * scale_factor))
	var header_gap := maxi(3, roundi(11 * scale_factor))
	var mana_gap := maxi(2, roundi(5 * scale_factor))
	_header.add_theme_constant_override("separation", header_gap)
	_mana.add_theme_constant_override("separation", mana_gap)
	var symbol_size := roundf(27 * scale_factor)
	_mana_orb.custom_minimum_size = Vector2.ONE * symbol_size
	var sacrifice_symbol_size := roundf(symbol_size * 0.90)
	_sacrifice_icon.custom_minimum_size = Vector2.ONE * sacrifice_symbol_size
	var discard_height := roundf(symbol_size * 0.65)
	var discard_width := roundf(discard_height * 0.64)
	_discard_icon.custom_minimum_size = Vector2(discard_width, discard_height)
	_discard_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for cost_label in [_cost, _sacrifice_number, _discard_number]:
		cost_label.add_theme_font_size_override("font_size", cost_font_size)
	# Keep the title's width and font sizing while the smaller cost sits flush right.
	var cost_font := _cost.get_theme_font("font")
	var has_metal := false
	if _cost.visible:
		has_metal = _mana_number.configure(_cost.text, cost_font, cost_font_size)
	else:
		_mana_number.configure("", cost_font, cost_font_size)
	_cost.add_theme_color_override("font_color", Color.TRANSPARENT if has_metal else GOLD)
	_cost.add_theme_constant_override("outline_size", 0 if has_metal else maxi(1, roundi(3.0 * scale_factor)))
	for pair in [[_sacrifice_number, _sacrifice_number_render], [_discard_number, _discard_number_render]]:
		var cost_label: Label = pair[0]
		var number_render: ManaNumberRender = pair[1]
		var has_cost_metal := number_render.configure(cost_label.text if cost_label.visible else "", cost_font, cost_font_size)
		cost_label.add_theme_color_override("font_color", Color.TRANSPARENT if has_cost_metal else GOLD)
		cost_label.add_theme_constant_override("outline_size", 0 if has_cost_metal else maxi(1, roundi(3.0 * scale_factor)))
	var slot_font_size := maxi(12, roundi(26 * scale_factor))
	var cost_width := 0.0
	var cost_segment_count := 0
	if _cost.visible:
		cost_width += cost_font.get_string_size(_cost.text, HORIZONTAL_ALIGNMENT_LEFT, -1, slot_font_size).x + mana_gap + roundf(29 * scale_factor)
		cost_segment_count += 1
	if _sacrifice_number.visible:
		cost_width += cost_font.get_string_size(_sacrifice_number.text, HORIZONTAL_ALIGNMENT_LEFT, -1, slot_font_size).x + mana_gap + sacrifice_symbol_size
		cost_segment_count += 1
	if _discard_number.visible:
		cost_width += cost_font.get_string_size(_discard_number.text, HORIZONTAL_ALIGNMENT_LEFT, -1, slot_font_size).x + mana_gap + discard_width
		cost_segment_count += 1
	if cost_segment_count > 1:
		cost_width += mana_gap * float(cost_segment_count - 1)
	_mana.custom_minimum_size.x = cost_width
	var header_width := size.x * CONTENT_WIDTH
	var preferred_size := maxi(12, roundi(28 * scale_factor))
	var title_font := _title.get_theme_font("font")
	var preferred_width := title_font.get_string_size(_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, preferred_size).x
	var right_width := _mana.custom_minimum_size.x if _mana.visible else 0.0
	# Keep the title centered when possible, then reclaim the left spacer
	# before reducing the font size for longer names.
	var spacer_width := 0.0
	if _mana.visible:
		spacer_width = clampf(header_width - right_width - 2.0 * header_gap - preferred_width, 0.0, right_width)
	_title_spacer.visible = spacer_width > 0.0
	_title_spacer.custom_minimum_size.x = spacer_width
	var title_width := header_width - right_width
	if _mana.visible:
		title_width -= header_gap
	if _title_spacer.visible:
		title_width -= spacer_width + header_gap
	_fit_label(_title, maxf(0.0, title_width), preferred_size, 1)
	_fit_level_row(scale_factor)

	var icon_size := roundf((STAT_ICON_SIZE * (0.88 if _has_stat_previews else 1.0)) * scale_factor * stat_scale)
	# Size the visible digits to the icon and trim the font's extra line height.
	var stat_font_size := maxi(10, roundi(icon_size * (1.28 if _has_stat_previews else 1.48)))
	var line_trim := maxi(0, floori((_stat_font.base_font.get_height(stat_font_size) - icon_size) * 0.5))
	_stat_font.spacing_top = -line_trim
	_stat_font.spacing_bottom = -line_trim
	var stat_inset := STAT_PREVIEW_INSET if _has_stat_previews else PANEL_INSET
	var visible_stat_indices: Array[int] = []
	for index in _stat_visible.size():
		if _stat_visible[index]:
			visible_stat_indices.append(index)
	var visible_stat_count := visible_stat_indices.size()
	var col_w := (1.0 - 2.0 * stat_inset) / maxf(1.0, float(visible_stat_count))
	var spread := 0.022 if _has_stat_previews and visible_stat_count == 3 else 0.0
	for slot in visible_stat_count:
		var index := visible_stat_indices[slot]
		var left := stat_inset + slot * col_w
		if visible_stat_count == 3:
			if slot == 0:
				left -= spread * 0.5
			elif slot == 2:
				left += spread * 0.5
		var stat_row_height := STAT_ROW_HEIGHT * stat_scale
		_place(_stat_centers[index], Rect2(left, STAT_ROW_TOP + STAT_ROW_HEIGHT - stat_row_height, col_w, stat_row_height))
	for row in _stat_rows:
		row.add_theme_constant_override("separation", maxi(2, roundi((3.0 if _has_stat_previews else 4.0) * scale_factor)))
	for icon in _stat_icons:
		icon.custom_minimum_size = Vector2.ONE * icon_size
	for value in _stat_values:
		value.add_theme_font_size_override("font_size", stat_font_size)
	for target_val in _stat_targets:
		target_val.add_theme_font_size_override("font_size", stat_font_size)
	for arrow in _stat_arrows:
		arrow.custom_minimum_size = Vector2(roundf(11.0 * scale_factor * stat_scale), icon_size)
		arrow.queue_redraw()

	if _panel_style is StyleBoxFlat:
		var radius := maxi(3, roundi(7.0 * scale_factor))
		for style: StyleBoxFlat in [_panel_style, _type_style, _rules_style, _stats_style]:
			style.set_corner_radius_all(radius)
	_stats_style.content_margin_left = 6.5 * scale_factor
	_stats_style.content_margin_right = 6.5 * scale_factor
	_stats_style.content_margin_top = 3.0 * scale_factor
	_stats_style.content_margin_bottom = 3.0 * scale_factor
	var type_size := maxi(8, roundi((14.5 if not _type_line.get_parsed_text().is_empty() and _type_line.get_parsed_text().length() > 75 else 16.0) * scale_factor * footer_scale))
	var body_size := maxi(9, roundi(17 * scale_factor * footer_scale))
	# Use one actual space in the typeface, as in "Demon · Targeting".
	var type_font := _type_line.get_theme_font("normal_font")
	var footer_side_padding := type_font.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, type_size).x if compact_type_padding else 8.0 * scale_factor
	_type_style.content_margin_left = footer_side_padding
	_type_style.content_margin_right = footer_side_padding
	_type_style.content_margin_top = 2.0 * scale_factor * footer_scale
	_type_style.content_margin_bottom = 2.0 * scale_factor * footer_scale
	_rules_style.content_margin_left = footer_side_padding
	_rules_style.content_margin_right = footer_side_padding
	_rules_style.content_margin_top = 1.5 * scale_factor * footer_scale
	_rules_style.content_margin_bottom = 1.5 * scale_factor * footer_scale
	if compact_type_padding:
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			_type_layout_style.set_content_margin(side, _type_style.get_margin(side))
			_rules_layout_style.set_content_margin(side, _rules_style.get_margin(side))
	_type_line.add_theme_font_size_override("normal_font_size", type_size)
	_type_line.add_theme_font_size_override("bold_font_size", type_size)
	_effect.add_theme_font_size_override("normal_font_size", body_size)
	_effect.add_theme_font_size_override("bold_font_size", body_size)
	_effect.add_theme_constant_override("line_separation", 0)
	var body_icon_size := maxi(9, roundi(14.0 * scale_factor * footer_scale))
	var decorated_ability := _decorate_ability_text(body_icon_size)
	if decorated_ability != _decorated_ability_text:
		_decorated_ability_text = decorated_ability
		_effect.text = decorated_ability
	_size_footer_widths(type_size, body_size)
	_layout_footer.call_deferred()

	var button_scale := maxf(0.75, scale_factor)
	var button_gap := roundi(8.0 * button_scale)
	var control_width := 226.0 * button_scale + button_gap
	_preview_controls.add_theme_constant_override("separation", button_gap)
	_preview_controls.offset_left = -control_width * 0.5
	_preview_controls.offset_right = control_width * 0.5
	_preview_controls.offset_top = 6.0 * button_scale
	_preview_controls.offset_bottom = 34.0 * button_scale
	_info_toggle.custom_minimum_size.x = 92.0 * button_scale
	_style_toggle.custom_minimum_size.x = 134.0 * button_scale
	var normal := _button_box(Color(0.06, 0.10, 0.14, 0.96), button_scale)
	var hover := _button_box(Color(0.12, 0.20, 0.27), button_scale)
	var pressed := _button_box(Color(0.17, 0.26, 0.34), button_scale)
	for button: Button in [_info_toggle, _style_toggle]:
		button.add_theme_font_size_override("font_size", maxi(10, roundi(13 * button_scale)))
		button.add_theme_stylebox_override("normal", normal)
		button.add_theme_stylebox_override("hover", hover)
		button.add_theme_stylebox_override("pressed", pressed)
		button.add_theme_color_override("font_color", BUTTON_TEXT)


func _size_footer_widths(type_size: int, body_size: int) -> void:
	var type_font := _type_line.get_theme_font("normal_font")
	var type_padding := _type_style.get_minimum_size().x + (2.0 if compact_type_padding else 6.0)
	var type_max_width := size.x * (0.84 if reserve_speed_indicator_space else TYPE_MAX_WIDTH)
	var available_width := maxf(1.0, type_max_width - type_padding)
	var balanced_types := _balance_type_lines(_type_source_bbcode, type_font, type_size, available_width)
	if _type_line.text != balanced_types:
		_type_line.text = balanced_types
	var type_width := _measure_rich_text_width(balanced_types, type_font, type_size)
	_set_centered_width(_type_panel, minf(type_max_width, ceilf(type_width) + _type_style.get_minimum_size().x + (2.0 if compact_type_padding else 6.0)))
	# Measure unwrapped text for short effects. The rendered BBCode determines
	# the actual height after wrapping at the available width. Inline cost
	# icons are [img] tags, which get_parsed_text() drops, so their widths
	# must be measured from the BBCode source and added back in.
	var bold_font := _effect.get_theme_font("bold_font")
	var rules_width := _measure_rich_text_width(_decorated_ability_text, bold_font, body_size)
	_set_centered_width(_rules_panel, minf(size.x * RULES_MAX_WIDTH, ceilf(rules_width) + _rules_style.get_minimum_size().x + 2.0))


func _balance_type_lines(bbcode: String, font: Font, font_size: int, max_width: float) -> String:
	var parts := bbcode.split(" · ", true)
	if parts.size() < 2 or _measure_rich_text_width(bbcode, font, font_size) <= max_width:
		return bbcode
	# Prefer the fewest lines, then the most even widths among those layouts.
	var line_counts: Array[int] = []
	var penalties: Array[float] = []
	var breaks: Array[int] = []
	line_counts.resize(parts.size() + 1)
	penalties.resize(parts.size() + 1)
	breaks.resize(parts.size())
	for start in range(parts.size() - 1, -1, -1):
		line_counts[start] = parts.size() + 1
		penalties[start] = INF
		for end in range(start + 1, parts.size() + 1):
			var line := " · ".join(parts.slice(start, end))
			var width := _measure_rich_text_width(line, font, font_size)
			if width > max_width and end > start + 1:
				break
			var count := 1 + line_counts[end]
			var penalty := pow(maxf(0.0, max_width - width), 2) + penalties[end]
			if count < line_counts[start] or (count == line_counts[start] and penalty < penalties[start]):
				line_counts[start] = count
				penalties[start] = penalty
				breaks[start] = end
	var lines := PackedStringArray()
	var index := 0
	while index < parts.size():
		var end := breaks[index]
		lines.append(" · ".join(parts.slice(index, end)))
		index = end
	return "\n".join(lines)

func _decorate_ability_text(icon_size: int) -> String:
	if _raw_ability_text.strip_edges().is_empty():
		return ""
	return BaseCard.apply_keyword_hints(BaseCard.apply_action_cost_symbols(_raw_ability_text, null, icon_size))


# Max single-line width of BBCode text: plain text measured with the font plus
# the widths of any inline [img] icons. Godot's own measurement ignores images,
# which would under-size the rules panel for icon-decorated ability text.
func _measure_rich_text_width(bbcode: String, font: Font, font_size: int) -> float:
	if bbcode.strip_edges().is_empty():
		return 0.0
	if _bbcode_image_regex == null:
		_bbcode_image_regex = RegEx.create_from_string("\\[img(?:=([0-9]+)x[0-9]+)?\\]([^\\[]*)\\[/img\\]")
	if _bbcode_tag_regex == null:
		_bbcode_tag_regex = RegEx.create_from_string("\\[/?[^\\]]*\\]")
	var max_width := 0.0
	for raw_line in bbcode.split("\n", true):
		var line := str(raw_line)
		var icon_width := 0.0
		for match_result in _bbcode_image_regex.search_all(line):
			if match_result.get_string(1) != "":
				icon_width += float(match_result.get_string(1))
		var plain_line := _bbcode_image_regex.sub(line, " ", true)
		plain_line = _bbcode_tag_regex.sub(plain_line, "", true)
		var text_width := font.get_string_size(plain_line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		max_width = maxf(max_width, text_width + icon_width)
	return max_width


func _draw_footer_paper(is_type: bool) -> void:
	var panel := _type_panel if is_type else _rules_panel
	var label := _type_line if is_type else _effect
	var style := _type_style if is_type else _rules_style
	var paper_width := panel.size.x
	# Fit only the painted background. The centred text keeps its original
	# wrap width, so even long type/effect text cannot gain extra lines.
	# A scrolling effect keeps the full background behind its scrollbar.
	if not label.scroll_active:
		var line_width := float(label.get_content_width())
		if line_width > 0.0:
			paper_width = minf(paper_width, ceilf(line_width) + style.get_minimum_size().x)
	panel.draw_style_box(style, Rect2(Vector2((panel.size.x - paper_width) * 0.5, 0.0), Vector2(paper_width, panel.size.y)))


func _set_centered_width(panel: Control, width: float) -> void:
	panel.offset_left = -width * 0.5
	panel.offset_right = width * 0.5


func _layout_footer() -> void:
	if size.y <= 0.0 or not visible:
		return
	var stats_top := size.y
	var stats_bottom := 0.0
	var has_visible_stats := false
	for center in _stat_centers:
		if not center.visible:
			continue
		has_visible_stats = true
		var panel := center.get_child(0) as Control
		var top := center.position.y + panel.position.y
		stats_top = minf(stats_top, top)
		stats_bottom = maxf(stats_bottom, top + panel.size.y)
	var bottom := size.y
	if has_visible_stats:
		bottom = stats_top - maxf(0.0, size.y - stats_bottom)
	else:
		# Hidden stat containers are not laid out, so reconstruct the bottom of
		# a standard stat box at the current scale. Use its bottom clearance
		# for the effect box, just as visible stats use that clearance above them.
		var row_height := size.y * STAT_ROW_HEIGHT * stat_scale
		var row_top := size.y * (STAT_ROW_TOP + STAT_ROW_HEIGHT) - row_height
		var stat_content_height := maxf(_stat_icons[1].get_combined_minimum_size().y, _stat_values[1].get_combined_minimum_size().y)
		var stat_box_height := stat_content_height + _stats_style.get_minimum_size().y
		var reference_row_height := maxf(row_height, stat_box_height)
		var reference_stats_bottom := row_top + (reference_row_height + stat_box_height) * 0.5
		bottom -= maxf(0.0, size.y - reference_stats_bottom)
	var type_height := 0.0
	if _type_panel.visible:
		var type_content_height := float(_type_line.get_content_height())
		type_height = type_content_height + _type_style.get_minimum_size().y + 2.0 * size.y / 576.0 * footer_scale
		if compact_type_padding:
			_type_panel.queue_redraw()
	var gap := 0.006 * size.y if _type_panel.visible and _rules_panel.visible else 0.0
	if _rules_panel.visible:
		var top_limit := _header.get_rect().end.y + 0.024 * size.y
		var available_height := maxf(1.0, bottom - top_limit - type_height - gap)
		var content_height := float(_effect.get_content_height())
		var measured_height := content_height + 6.0 * size.y / 576.0 * footer_scale
		var rules_height := minf(measured_height, available_height)
		_rules_panel.anchor_top = (bottom - rules_height) / size.y
		_rules_panel.anchor_bottom = bottom / size.y
		# Only effects exceeding the available card height need scrolling.
		var overflow := measured_height > available_height
		_effect.scroll_active = overflow
		if enable_keyword_hovers and _decorated_ability_text.contains("[hint="):
			_effect.mouse_filter = Control.MOUSE_FILTER_STOP
		else:
			_effect.mouse_filter = Control.MOUSE_FILTER_PASS if overflow else Control.MOUSE_FILTER_IGNORE
		if compact_type_padding:
			_rules_panel.queue_redraw()
		bottom -= rules_height + gap
	_type_panel.anchor_top = (bottom - type_height) / size.y
	_type_panel.anchor_bottom = bottom / size.y


func _fit_title_to_actual_width() -> void:
	if not is_instance_valid(_title) or _title.size.x <= 0.0:
		return
	_fit_label(_title, _title.size.x, maxi(12, roundi(28 * size.y / 576.0)), 1)

func _fit_label(label: Label, available: float, preferred: int, minimum: int) -> void:
	var font := label.get_theme_font("font")
	var font_size := maxi(minimum, preferred)
	while font_size > minimum and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > available:
		font_size -= 1
	label.add_theme_font_size_override("font_size", font_size)


func _fit_level_row(scale_factor: float) -> void:
	var count := _levels.get_child_count()
	_levels.visible = count > 0
	if count == 0:
		return
	var available := size.x * CONTENT_WIDTH
	var tile_size := clampf(floorf(available / count), 0.0, roundf(28 * scale_factor))
	for tile: TextureRect in _levels.get_children():
		tile.custom_minimum_size = Vector2.ONE * tile_size
	var half_width := count * tile_size * 0.5
	_levels.offset_left = -half_width
	_levels.offset_right = half_width
	_levels.offset_top = -0.5 * tile_size
	_levels.offset_bottom = 0.5 * tile_size


func _add_preview_button(button_name: String, text: String, hint: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = button_name
	button.text = text
	button.tooltip_text = hint
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.pressed.connect(action)
	_preview_controls.add_child(button)
	return button


func _button_box(fill: Color, scale_factor: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = Color(0.42, 0.57, 0.65, 0.85)
	box.set_border_width_all(1)
	box.set_corner_radius_all(maxi(3, roundi(5.0 * scale_factor)))
	return box


static func make_parchment_style() -> StyleBoxTexture:
	var paper := StyleBoxTexture.new()
	paper.texture = PARCHMENT_TEXTURE
	paper.modulate_color = Color(1.0, 1.0, 1.0, 0.79)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		paper.set_texture_margin(side, 12.0)
	return paper


func _create_panel_styles() -> void:
	if _preview_style == PreviewStyle.PARCHMENT:
		_panel_style = make_parchment_style()
	else:
		var flat := StyleBoxFlat.new()
		flat.bg_color = FLAT_PARCHMENT
		flat.border_color = FLAT_PANEL_EDGE
		flat.set_border_width_all(1)
		_panel_style = flat
	_type_style = _panel_style.duplicate() as StyleBox
	_rules_style = _panel_style.duplicate() as StyleBox
	_stats_style = _panel_style.duplicate() as StyleBox


func _add_panel(panel_name: String, top: float, height: float, inset: float = PANEL_INSET) -> Panel:
	var panel := Panel.new()
	panel.name = panel_name
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _panel_style)
	_details.add_child(panel)
	_place(panel, Rect2(inset, top, 1.0 - 2.0 * inset, height))
	return panel


func _place(control: Control, rect: Rect2) -> void:
	control.anchor_left = rect.position.x
	control.anchor_top = rect.position.y
	control.anchor_right = rect.end.x
	control.anchor_bottom = rect.end.y


func _add_row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	return row


func _add_label(parent: Control) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


func _set_label_relief(label: Label) -> void:
	var raised := _preview_style != PreviewStyle.FLAT
	label.material = _letter_relief if raised else null
	if raised:
		label.add_theme_color_override("font_shadow_color", Color(0.17, 0.10, 0.04, 0.19))
		label.add_theme_constant_override("shadow_offset_x", 1)
		label.add_theme_constant_override("shadow_offset_y", 1)
	else:
		label.remove_theme_color_override("font_shadow_color")
		label.remove_theme_constant_override("shadow_offset_x")
		label.remove_theme_constant_override("shadow_offset_y")


func _resolve_stat_color(token: String, fallback: Color) -> Color:
	match token:
		"orange":
			return TYPE_ORANGE_COLOR
		"blue":
			return TYPE_BLUE_COLOR
	return fallback


func _escape_bbcode(text: String) -> String:
	return text.replace("[", "[lb]")


func _build_type_runs_bbcode(runs: Array) -> String:
	var out := ""
	for run_value in runs:
		if not (run_value is Dictionary):
			continue
		var run := run_value as Dictionary
		var text := _escape_bbcode(str(run.get("text", "")))
		if text.is_empty():
			continue
		match str(run.get("color", "")):
			"orange":
				out += "[color=%s]%s[/color]" % [TYPE_ORANGE_HEX, text]
			"blue":
				out += "[color=%s]%s[/color]" % [TYPE_BLUE_HEX, text]
			_:
				out += text
	return out


func _add_symbol(parent: Container, texture: Texture2D) -> TextureRect:
	var symbol := TextureRect.new()
	symbol.texture = texture
	symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	symbol.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	symbol.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	parent.add_child(symbol)
	return symbol
