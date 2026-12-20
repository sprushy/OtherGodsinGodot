extends Node3D

const SWORD := preload("res://images/AggressiveSwordOverlay.png")
const SHIELD := preload("res://images/DefenseShieldOverlay.png")
const STEALTH_SHIELD := preload("res://images/StealthDefenseShieldOverlay.png")
const SWORD_MESH := preload("res://assets/forest_card_test/duel/other_gods_card/og_sword.obj")
const SHIELD_MESH := preload("res://assets/forest_card_test/duel/other_gods_card/og_shield.obj")
const SWITCH_TO_AGGRESSIVE := preload("res://images/ui/SwitchToAggressiveSymbol.png")
const SWITCH_TO_DEFENSIVE := preload("res://images/ui/SwitchToDefensiveSymbol.png")
const STANCE_SWITCH_SHADER := preload("res://assets/forest_card_test/duel/other_gods_card/stance_switch.gdshader")
const ICON_SHADER := preload("res://assets/forest_card_test/duel/other_gods_card/other_gods_icon.gdshader")
const DESIGN_WIDTH := 160.0
const STAT_AREA_HEIGHT := 42.0
const STAT_SIZE := Vector2(48.0, 22.0)
const STAT_FONT_SIZE := 32.0
const STAT_TOP := 28.0
const PRIMARY_LEFT := 6.0
const SECONDARY_LEFT := DESIGN_WIDTH - PRIMARY_LEFT - STAT_SIZE.x
const ICON_WIDTH := 0.52
const ICON_LIFT := 0.035
const STANCE_SWITCH_WIDTH := 0.235
const INACTIVE_ICON_ALPHA := 0.50
const STAT_DEPTH := 0.052
const STAT_BASE := 0.023
const TEXTURE_SCALE := 2
const NORMAL_STAT := Color(0.92, 0.97, 1.0)
const INCREASED_STAT := Color(0.4, 1.0, 0.4)
const REDUCED_STAT := Color(1.0, 0.35, 0.35)

static var _stat_mesh: ArrayMesh
static var _stat_material: StandardMaterial3D

var _sword: MeshInstance3D
var _shield: MeshInstance3D
var _shield_material: ShaderMaterial
var _stance_switch: Sprite3D
var _stats_view: SubViewport
var _primary: Label
var _secondary: Label
var _secondary_slab: MeshInstance3D
var _values: Vector2i
var _base_values: Vector2i
var _defending := false
var _hovered := false
var _stealthed := false
var native_stats := false


func configure(card_height: float, strength: int, resilience: int) -> void:
	var bottom := -card_height * 0.5
	_sword = _add_icon("Sword", SWORD_MESH, SWORD, bottom)
	_shield = _add_icon("Shield", SHIELD_MESH, SHIELD, bottom)
	_shield_material = _shield.material_override as ShaderMaterial

	_stats_view = SubViewport.new()
	_stats_view.name = "StatViewport"
	_stats_view.size = Vector2i(DESIGN_WIDTH, STAT_AREA_HEIGHT) * TEXTURE_SCALE
	_stats_view.transparent_bg = true
	_stats_view.disable_3d = true
	_stats_view.gui_disable_input = true
	add_child(_stats_view)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.12, 0.24, 0.9)
	style.border_color = Color(0.62, 0.8, 1.0, 0.95)
	style.set_border_width_all(TEXTURE_SCALE)
	style.set_corner_radius_all(6 * TEXTURE_SCALE)
	_primary = _add_stat("Primary", PRIMARY_LEFT, style)
	_secondary = _add_stat("Secondary", SECONDARY_LEFT, style)
	_secondary.get_parent().hide()
	_add_stat_slab("PrimaryBadge", PRIMARY_LEFT, bottom)
	_secondary_slab = _add_stat_slab("SecondaryBadge", SECONDARY_LEFT, bottom)
	_secondary_slab.hide()

	var stats := _add_sprite("Stats", _stats_view.get_texture(), 5)
	stats.pixel_size = 1.0 / (DESIGN_WIDTH * TEXTURE_SCALE)
	stats.position = Vector3(0.0, bottom + STAT_AREA_HEIGHT / (2.0 * DESIGN_WIDTH), STAT_BASE + STAT_DEPTH + 0.002)
	_stance_switch = _add_sprite("StanceSwitch", SWITCH_TO_DEFENSIVE, 6)
	_stance_switch.pixel_size = STANCE_SWITCH_WIDTH / SWITCH_TO_DEFENSIVE.get_height()
	_stance_switch.scale.x = float(SWITCH_TO_DEFENSIVE.get_height()) / SWITCH_TO_DEFENSIVE.get_width()
	_stance_switch.position = Vector3(_stat_center(PRIMARY_LEFT), bottom + 0.325, STAT_BASE + STAT_DEPTH + 0.012)
	var switch_material := ShaderMaterial.new()
	switch_material.shader = STANCE_SWITCH_SHADER
	switch_material.render_priority = 6
	_stance_switch.material_override = switch_material
	_values = Vector2i(strength, resilience)
	_base_values = _values
	_update_icons()
	_refresh()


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
	_update_icons()
	_refresh()


func set_hovered(hovered: bool) -> void:
	if _hovered == hovered:
		return
	_hovered = hovered
	_refresh_secondary_visibility()


## Swaps the badge's shield to the black stealth shield for stealth-mode creatures.
func set_stealth(enabled: bool) -> void:
	if _stealthed == enabled:
		return
	_stealthed = enabled
	if _shield_material != null:
		_shield_material.set_shader_parameter("artwork", STEALTH_SHIELD if _stealthed else SHIELD)
	_refresh_secondary_visibility()


func _refresh_secondary_visibility() -> void:
	if _secondary == null or _secondary_slab == null or _stats_view == null:
		return
	var panel := _secondary.get_parent() as Control
	if panel == null:
		return
	var show_secondary := _hovered or _stealthed
	if panel.visible != show_secondary:
		panel.visible = show_secondary
		_secondary_slab.visible = show_secondary
		_update_icons()
		_stats_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _update_icons() -> void:
	var secondary_visible := _secondary_slab.visible
	_sword.position.x = _stat_center(SECONDARY_LEFT if _defending else PRIMARY_LEFT)
	_shield.position.x = _stat_center(PRIMARY_LEFT if _defending else SECONDARY_LEFT)
	_sword.visible = not _defending or secondary_visible
	_shield.visible = _defending or secondary_visible
	_sword.material_override.set_shader_parameter("opacity", INACTIVE_ICON_ALPHA if _defending else 1.0)
	_shield.material_override.set_shader_parameter("opacity", 1.0 if _defending else INACTIVE_ICON_ALPHA)
	_stance_switch.texture = SWITCH_TO_AGGRESSIVE if _defending else SWITCH_TO_DEFENSIVE
	_stance_switch.material_override.set_shader_parameter("symbol", _stance_switch.texture)
	_stance_switch.visible = secondary_visible


func is_stance_switch_at(camera: Camera3D, screen_point: Vector2) -> bool:
	if not is_visible_in_tree():
		return false
	var face := Plane(_stance_switch.global_basis.z.normalized(), _stance_switch.global_position)
	var hit: Variant = face.intersects_ray(camera.project_ray_origin(screen_point), camera.project_ray_normal(screen_point))
	if hit == null:
		return false
	var local := _stance_switch.to_local(hit as Vector3)
	var bounds := _stance_switch.get_aabb()
	return Rect2(Vector2(bounds.position.x, bounds.position.y), Vector2(bounds.size.x, bounds.size.y)).has_point(Vector2(local.x, local.y))


func _refresh() -> void:
	if _defending:
		_set_stat(_primary, _values.y, _base_values.y)
		_set_stat(_secondary, _values.x, _base_values.x)
	else:
		_set_stat(_primary, _values.x, _base_values.x)
		_set_stat(_secondary, _values.y, _base_values.y)
	_stats_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _format_stat(value: int) -> String:
	# Scenario cards use real Other Gods textbook stats (18, 23) directly.
	if native_stats:
		return str(value)
	# Combat stats are tracked in hundreds (1800 -> 18); display every badge
	# value as a two-digit number so the enlarged digits fit the stat plate.
	return "%02d" % roundi(float(value) / 100.0)


func _set_stat(label: Label, value: int, base: int) -> void:
	label.text = _format_stat(value)
	var color := NORMAL_STAT
	if value > base:
		color = INCREASED_STAT
	elif value < base:
		color = REDUCED_STAT
	label.add_theme_color_override("font_color", color)
	var font := label.get_theme_font("font")
	var font_size := STAT_FONT_SIZE * TEXTURE_SCALE
	var text_width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var available := (label.get_parent() as Control).size.x - 8 * TEXTURE_SCALE
	label.add_theme_font_size_override("font_size", maxi(1, floori(font_size * minf(1.0, available / text_width))))
	# Large digits are taller than the stat plate; size the label to its text and
	# centre it on the plate so the glyphs overflow evenly above and below.
	label.reset_size()
	var plate := label.get_parent() as Control
	label.position = ((plate.size - label.size) * 0.5).round()


func _add_stat(node_name: String, left: float, style: StyleBoxFlat) -> Label:
	var panel := Panel.new()
	panel.name = node_name
	panel.position = Vector2(left, STAT_AREA_HEIGHT - STAT_TOP) * TEXTURE_SCALE
	panel.size = STAT_SIZE * TEXTURE_SCALE
	panel.add_theme_stylebox_override("panel", style)
	_stats_view.add_child(panel)
	var label := Label.new()
	label.name = "Value"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(label)
	return label


func _add_icon(node_name: String, mesh: Mesh, texture: Texture2D, bottom: float) -> MeshInstance3D:
	var icon_height := ICON_WIDTH * texture.get_height() / texture.get_width()
	var extension := maxf(18.0 / DESIGN_WIDTH, icon_height * 0.34)
	var material := ShaderMaterial.new()
	material.shader = ICON_SHADER
	material.set_shader_parameter("artwork", texture)
	var icon := MeshInstance3D.new()
	icon.name = node_name
	icon.mesh = mesh
	icon.material_override = material
	icon.scale = Vector3.ONE * ICON_WIDTH
	icon.position = Vector3(0, bottom + icon_height * 0.5 - extension + ICON_LIFT, 0.004)
	icon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(icon)
	return icon


func _stat_center(left: float) -> float:
	return -0.5 + (left + STAT_SIZE.x * 0.5) / DESIGN_WIDTH


func _add_stat_slab(node_name: String, left: float, bottom: float) -> MeshInstance3D:
	if _stat_mesh == null:
		_stat_mesh = _make_stat_mesh()
		_stat_material = StandardMaterial3D.new()
		_stat_material.albedo_color = Color(0.13, 0.22, 0.38)
		_stat_material.roughness = 0.6
		_stat_material.emission_enabled = true
		_stat_material.emission = Color(0.09, 0.16, 0.28)
		_stat_material.emission_energy_multiplier = 0.5
	var slab := MeshInstance3D.new()
	slab.name = node_name
	slab.mesh = _stat_mesh
	slab.material_override = _stat_material
	slab.position = Vector3(
		_stat_center(left),
		bottom + (STAT_TOP - STAT_SIZE.y * 0.5) / DESIGN_WIDTH,
		STAT_BASE
	)
	slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(slab)
	return slab


func _make_stat_mesh() -> ArrayMesh:
	var outline := PackedVector2Array()
	var radius := 6.0 / DESIGN_WIDTH
	var corner_centers := STAT_SIZE / (2.0 * DESIGN_WIDTH) - Vector2.ONE * radius
	for corner in range(4):
		var angle := (1.0 - corner) * PI * 0.5
		var center := corner_centers * Vector2.from_angle(angle - PI * 0.25).sign()
		for step in range(6):
			outline.append(center + Vector2.from_angle(angle - PI * step / 10.0) * radius)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	var front := Vector3(0, 0, STAT_DEPTH)
	for index in outline.size():
		var a := outline[index]
		var b := outline[(index + 1) % outline.size()]
		var a_front := Vector3(a.x, a.y, STAT_DEPTH)
		var b_front := Vector3(b.x, b.y, STAT_DEPTH)
		var a_shoulder := Vector3(a.x * 1.025, a.y * 1.05, STAT_DEPTH - 0.012)
		var b_shoulder := Vector3(b.x * 1.025, b.y * 1.05, STAT_DEPTH - 0.012)
		var a_back := Vector3(a.x * 1.025, a.y * 1.05, 0)
		var b_back := Vector3(b.x * 1.025, b.y * 1.05, 0)
		for vertex in [front, a_front, b_front, a_shoulder, b_shoulder, b_front, a_shoulder, b_front, a_front,
				a_back, b_back, b_shoulder, a_back, b_shoulder, a_shoulder, Vector3.ZERO, b_back, a_back]:
			surface.add_vertex(vertex)
	surface.generate_normals()
	return surface.commit()


func _add_sprite(node_name: String, texture: Texture2D, priority: int) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.name = node_name
	sprite.texture = texture
	sprite.double_sided = false
	sprite.render_priority = priority
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sprite)
	return sprite
