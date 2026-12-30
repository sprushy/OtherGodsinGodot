extends Node3D

const CARD_STYLE := preload("res://assets/forest_card_test/duel/card_preview_overlay.gd")
const SWITCH_TO_AGGRESSIVE := preload("res://assets/forest_card_test/duel/other_gods_card/SwitchToAggressiveSymbol.png")
const SWITCH_TO_DEFENSIVE := preload("res://assets/forest_card_test/duel/other_gods_card/SwitchToDefensiveSymbol.png")
const STANCE_SWITCH_SHADER := preload("res://assets/forest_card_test/duel/other_gods_card/stance_switch.gdshader")
const DESIGN_WIDTH := 160.0
const STAT_AREA_HEIGHT := 35.0
const TEXTURE_SCALE := 2
const ROW_INSET := 8.0
const COLUMN_GAP := 3.0
const COLUMN_WIDTH := (DESIGN_WIDTH - 2.0 * ROW_INSET - COLUMN_GAP) * 0.5
const ICON_SIZE := 20.8
const FONT_SIZE := 61
const PANEL_INSET := 5.6
const ICON_GAP := 3.5
const STANCE_SWITCH_WIDTH := 0.235
const STAT_DISPLAY_SCALE := 1.35
## Active stat sits in the right-hand column of the two-column stats sprite.
const ACTIVE_STAT_CENTER_X := (ROW_INSET + COLUMN_WIDTH * 1.5 + COLUMN_GAP) / DESIGN_WIDTH - 0.5

var native_stats := false

var _stance_switch: Sprite3D
var _stats_view: SubViewport
var _stats_sprite: Sprite3D
var _active_stat: Label
var _active_icon: TextureRect
var _values: Vector2i
var _base_values: Vector2i
var _defending := false
var _hovered := false
var _stealthed := false
var _stance_switch_enabled := true


func configure(card_height: float, strength: int, resilience: int) -> void:
	var bottom := -card_height * 0.5
	_stats_view = SubViewport.new()
	_stats_view.name = "StatViewport"
	_stats_view.size = Vector2i(DESIGN_WIDTH, STAT_AREA_HEIGHT) * TEXTURE_SCALE
	_stats_view.transparent_bg = true
	_stats_view.disable_3d = true
	_stats_view.gui_disable_input = true
	add_child(_stats_view)

	var paper := CARD_STYLE.make_parchment_style()
	paper.modulate_color.a = 0.97
	paper.content_margin_left = PANEL_INSET * TEXTURE_SCALE
	paper.content_margin_right = PANEL_INSET * TEXTURE_SCALE
	paper.content_margin_top = 3.1 * TEXTURE_SCALE
	paper.content_margin_bottom = 3.1 * TEXTURE_SCALE

	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Times New Roman", "Liberation Serif", "Noto Serif"])
	serif.font_weight = 700
	var font := FontVariation.new()
	font.base_font = serif
	var line_trim := maxi(0, floori((serif.get_height(FONT_SIZE) - ICON_SIZE * TEXTURE_SCALE) * 0.5))
	font.spacing_top = -line_trim
	font.spacing_bottom = -line_trim

	var icon_relief := ShaderMaterial.new()
	icon_relief.shader = CARD_STYLE.RELIEF_SHADER
	icon_relief.set_shader_parameter("icon", true)
	var letter_relief := ShaderMaterial.new()
	letter_relief.shader = CARD_STYLE.RELIEF_SHADER
	var badges := HBoxContainer.new()
	badges.position.x = ROW_INSET * TEXTURE_SCALE
	badges.size = Vector2(DESIGN_WIDTH - 2.0 * ROW_INSET, STAT_AREA_HEIGHT) * TEXTURE_SCALE
	badges.add_theme_constant_override("separation", int(COLUMN_GAP * TEXTURE_SCALE))
	_stats_view.add_child(badges)
	# Reserve the left column for the stance switch. Speed now lives on the
	# card's physical left edge, while the active stat stays in its own column.
	var empty_slot := CenterContainer.new()
	var active_slot := CenterContainer.new()
	for slot: CenterContainer in [empty_slot, active_slot]:
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.sort_children.connect(_queue_stats_render)
		badges.add_child(slot)
	_active_stat = _add_stat(active_slot, "ActiveStat", 1, paper, font, icon_relief, letter_relief)
	_active_icon = _active_stat.get_parent().get_child(0) as TextureRect

	var stats := _add_sprite("Stats", _stats_view.get_texture(), 5)
	stats.pixel_size = STAT_DISPLAY_SCALE / (DESIGN_WIDTH * TEXTURE_SCALE)
	stats.position = Vector3(
		-ACTIVE_STAT_CENTER_X * (STAT_DISPLAY_SCALE - 1.0),
		bottom + STAT_AREA_HEIGHT * STAT_DISPLAY_SCALE / (2.0 * DESIGN_WIDTH),
		0.004
	)
	_stats_sprite = stats

	_stance_switch = _add_sprite("StanceSwitch", SWITCH_TO_DEFENSIVE, 6)
	_stance_switch.pixel_size = STANCE_SWITCH_WIDTH / SWITCH_TO_DEFENSIVE.get_height()
	_stance_switch.scale.x = float(SWITCH_TO_DEFENSIVE.get_height()) / SWITCH_TO_DEFENSIVE.get_width()
	_stance_switch.position = Vector3(-COLUMN_WIDTH / (2.0 * DESIGN_WIDTH), bottom + 0.325, 0.087)
	var switch_material := ShaderMaterial.new()
	switch_material.shader = STANCE_SWITCH_SHADER
	switch_material.render_priority = 6
	_stance_switch.material_override = switch_material

	_values = Vector2i(strength, resilience)
	_base_values = _values
	_update_stance()


func set_values(strength: int, resilience: int) -> void:
	_values = Vector2i(strength, resilience)
	_refresh()


func set_base_values(strength: int, resilience: int) -> void:
	var base := Vector2i(strength, resilience)
	if _base_values != base:
		_base_values = base
		_refresh()


func set_defending(defending: bool) -> void:
	if _defending == defending:
		return
	_defending = defending
	_update_stance()


func set_hovered(hovered: bool) -> void:
	_hovered = hovered
	_stance_switch.visible = _stance_switch_enabled and (_hovered or _stealthed)


func set_stealth(enabled: bool) -> void:
	_stealthed = enabled
	_stance_switch.visible = _stance_switch_enabled and (_hovered or _stealthed)


func set_stance_switch_enabled(enabled: bool) -> void:
	_stance_switch_enabled = enabled
	_stance_switch.visible = enabled and (_hovered or _stealthed)


func _update_stance() -> void:
	_active_icon.texture = CARD_STYLE.STAT_ICONS[2 if _defending else 1]
	_stance_switch.texture = SWITCH_TO_AGGRESSIVE if _defending else SWITCH_TO_DEFENSIVE
	_stance_switch.material_override.set_shader_parameter("symbol", _stance_switch.texture)
	_stance_switch.visible = _stance_switch_enabled and (_hovered or _stealthed)
	_refresh()


func is_stance_switch_at(camera: Camera3D, screen_point: Vector2) -> bool:
	if not _stance_switch_enabled or not is_visible_in_tree():
		return false
	var face := Plane(_stance_switch.global_basis.z.normalized(), _stance_switch.global_position)
	var hit: Variant = face.intersects_ray(camera.project_ray_origin(screen_point), camera.project_ray_normal(screen_point))
	if hit == null:
		return false
	var local := _stance_switch.to_local(hit as Vector3)
	var bounds := _stance_switch.get_aabb()
	return Rect2(Vector2(bounds.position.x, bounds.position.y), Vector2(bounds.size.x, bounds.size.y)).has_point(Vector2(local.x, local.y))


## World-space centre of the stat currently shown on the raised badge.
func active_stat_center() -> Vector3:
	if _stats_sprite == null:
		return global_position
	return _stats_sprite.to_global(Vector3(ACTIVE_STAT_CENTER_X * STAT_DISPLAY_SCALE, 0.0, 0.002))


func _refresh() -> void:
	# The demo tracks STR and RES in hundreds. Scenario cards already use printed units.
	var divisor := 1.0 if native_stats else 100.0
	var value := _values.y if _defending else _values.x
	var base := _base_values.y if _defending else _base_values.x
	_set_stat(_active_stat, roundi(value / divisor), value - base)
	_queue_stats_render()


func _queue_stats_render() -> void:
	_stats_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _set_stat(label: Label, value: int, delta: int = 0) -> void:
	label.text = str(value)
	var color := CARD_STYLE.INK
	if delta > 0:
		color = CARD_STYLE.STAT_INCREASE_COLOR
	elif delta < 0:
		color = CARD_STYLE.STAT_DECREASE_COLOR
	label.add_theme_color_override("font_color", color)
	var font := label.get_theme_font("font")
	var text_width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var available := (COLUMN_WIDTH - ICON_SIZE - ICON_GAP - 2.0 * PANEL_INSET) * TEXTURE_SCALE
	label.add_theme_font_size_override("font_size", maxi(1, floori(FONT_SIZE * minf(1.0, available / text_width))))


func _add_stat(
		slot: CenterContainer, stat_name: String, index: int, paper: StyleBoxTexture, font: Font,
		icon_relief: ShaderMaterial, letter_relief: ShaderMaterial
) -> Label:
	var panel := PanelContainer.new()
	panel.name = stat_name
	panel.add_theme_stylebox_override("panel", paper)
	slot.add_child(panel)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(ICON_GAP * TEXTURE_SCALE))
	panel.add_child(row)

	var icon := TextureRect.new()
	icon.texture = CARD_STYLE.STAT_ICONS[index]
	icon.material = icon_relief
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2.ONE * ICON_SIZE * TEXTURE_SCALE
	row.add_child(icon)

	var label := Label.new()
	label.name = "Value"
	label.material = letter_relief
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", font)
	row.add_child(label)
	return label


func _add_sprite(node_name: String, texture: Texture2D, priority: int) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.name = node_name
	sprite.texture = texture
	sprite.double_sided = false
	sprite.render_priority = priority
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sprite)
	return sprite
