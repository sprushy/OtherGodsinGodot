extends Node3D
## 3D Other Gods card with a golden-ratio beveled body.
##
## Runtime structure (generated in [method rebuild]):
##   OtherGodsCard (Node3D, this script)
##   ├── Area3D
##   │   └── CollisionShape3D (BoxShape3D)
##   ├── CardBody (MeshInstance3D)
##   │     Surface 0: Front Face (+Z)   other_gods_card_face.gdshader
##   │     Surface 1: Back Face (-Z)    other_gods_card_back.gdshader
##   │     Surface 2: Rim               other_gods_card_rim.gdshader
##   └── FaceViewport (SubViewport)
##       └── FaceComposite (Control, other_gods_card_face.gd)
##
## Mesh space: +X is the right edge of the artwork, +Y is the top edge and +Z
## is the front normal. CardBody and the collision shape are rotated by
## FACE_ROTATION_DEGREES so the root's local +Z points to the top of the card
## and the printed face looks up (+Y) on the duel field.

const GOLDEN_RATIO := 1.61803398875
const FACE_RESOLUTION := Vector2i(512, 828)
const FACE_ROTATION_DEGREES := Vector3(-90.0, 180.0, 0.0)
const GENERATED_NODES := [&"CardBody", &"Area3D", &"FaceViewport"]

const FACE_SHADER := preload("res://assets/forest_card_test/duel/other_gods_card/other_gods_card_face.gdshader")
const BACK_SHADER := preload("res://assets/forest_card_test/duel/other_gods_card/other_gods_card_back.gdshader")
const RIM_SHADER := preload("res://assets/forest_card_test/duel/other_gods_card/other_gods_card_rim.gdshader")
const FACE_COMPOSITE := preload("res://assets/forest_card_test/duel/other_gods_card/other_gods_card_face.gd")
const COMBAT_BADGE := preload("res://assets/forest_card_test/duel/other_gods_card/other_gods_combat_badge.gd")
const SPEED_INDICATOR := preload("res://assets/forest_card_test/duel/other_gods_card/other_gods_speed_indicator.gd")
const PREVIEW_DETAILS := preload("res://assets/forest_card_test/duel/other_gods_card/card_preview_details.gd")
const STEALTH_EFFECT := preload("res://assets/forest_card_test/duel/other_gods_card/stealth/card_stealth.gd")
## Default artwork: Mummu, The One Who Has Awoken (992 x 1586).
const DEFAULT_ART := preload("res://assets/forest_card_test/duel/mummu.png")
const MUMMU_CUTOUT_MASK := preload("res://assets/forest_card_test/duel/mummu_cutout_mask.png")

enum FaceMode { FLAT, LIT, LIT_BEVEL }

@export_group("Card Content")
@export var card_name: String = "MUMMU"
@export var type_line: String = "OTHER GOD  ·  ABYSS"
@export var type_runs: Array = []
@export var stat_previews: Dictionary = {}
@export var art_texture: Texture2D = DEFAULT_ART
## Source rectangle inside [member art_texture]. The default crops the Mummu
## illustration to the 432:594 art-window aspect (centre 1364 px of 1586).
@export var art_region: Rect2 = Rect2(0.0, 111.0, 992.0, 1364.0)
## Full-art face: draws only the illustration (cover-cropped to the golden-ratio
## card) inside a thin accent border, with no title, type line or ATK/DEF plate.
@export var art_only: bool = false
## Overlays the hover inspector's parchment name banner on an art-only face.
@export var name_banner: bool = false
@export var level: int = 4
@export var attack: int = 1800
@export var defense: int = 900
@export var show_combat_badge := false
## Allows the speed sockets to be viewed on their own, without combat stats.
@export var show_speed_indicator := false
## Default fixture style, overridable by the dedicated comparison viewer.
var speed_light_style: int = SPEED_INDICATOR.DEFAULT_STYLE
## Display ATK/RES exactly as supplied instead of demo /100 values.
@export var native_stats: bool = false
@export var accent_color: Color = Color(0.42, 0.70, 0.98)
@export var ink_color: Color = Color(0.045, 0.060, 0.085)
## Opt in for Mummu's illustration, whose motion masks match its original art.
@export var mummu_art_motion := false
@export var preview_details: PREVIEW_DETAILS

@export_group("Dimensions")
## Card width in metres. Height is always width * golden ratio.
@export var width: float = 0.054
## Thickness as a fraction of width.
@export var thickness_ratio: float = 0.030
## In-plane chamfer size as a fraction of width.
@export var bevel_ratio: float = 0.008
## Rounded corner radius as a fraction of width.
@export var corner_radius_ratio: float = 0.06
@export_range(2, 24) var corner_segments: int = 10

@export_group("Material")
@export_range(0.0, 1.0) var face_roughness: float = 0.55
@export_range(0.0, 2.0) var face_emission: float = 0.62
@export_range(0.0, 12.0) var relief_strength: float = 6.0
@export_range(0.0, 0.6) var emboss_amount: float = 0.22
## Duplicated preview cards turn this off to share another card's face texture.
@export var use_own_face_viewport: bool = true

var height: float:
	get:
		return width * GOLDEN_RATIO

var _body: MeshInstance3D
var _collision_area: Area3D
var _collision_shape: CollisionShape3D
var _face_viewport: SubViewport
var _face_composite
var _front_material: ShaderMaterial
var _back_material: ShaderMaterial
var _rim_material: ShaderMaterial
var _combat_badge: COMBAT_BADGE
var _speed_indicator: SPEED_INDICATOR
var _stealth_effect: STEALTH_EFFECT
var _prepared_effect: STEALTH_EFFECT
var _stealthed := false
var _prepared_magic := false
var _defending := false
var _face_mode := FaceMode.LIT
var _dissolve_progress := 0.0
var _has_mummu_art := false
var _art_animation_enabled := true
var _mummu_cutout_enabled := false
var _combat_hovered := false
var _art_hover_tween: Tween
var _art_surge_tween: Tween
var _displayed_details: PREVIEW_DETAILS


## Face config shared by HUD card renders (hand, drag ghost, draw flight,
## inspector): full-bleed art only, because the details overlay prints the
## frame and stats on top.
static func hud_face_config(config: Dictionary) -> Dictionary:
	var hud_config := config.duplicate()
	hud_config["art_only"] = true
	return hud_config


static func configure_from_face(card: Node3D, config: Dictionary) -> void:
	if card == null:
		return
	card.set("card_name", str(config.get("card_name", "")))
	card.set("type_line", str(config.get("type_line", "")))
	var configured_runs: Variant = config.get("type_runs", [])
	card.set("type_runs", (configured_runs as Array).duplicate(true) if configured_runs is Array else [])
	var configured_previews: Variant = config.get("stat_previews", {})
	card.set("stat_previews", (configured_previews as Dictionary).duplicate(true) if configured_previews is Dictionary else {})
	card.set("art_texture", config.get("art_texture"))
	card.set("art_region", config.get("art_region", Rect2()))
	card.set("art_only", bool(config.get("art_only", false)))
	card.set("name_banner", bool(config.get("name_banner", false)))
	card.set("accent_color", config.get("accent", Color(0.42, 0.70, 0.98)))
	card.set("ink_color", config.get("ink", Color(0.045, 0.060, 0.085)))
	card.set("level", int(config.get("level", 0)))
	card.set("attack", int(config.get("attack", 0)))
	card.set("defense", int(config.get("defense", 0)))


static func create_hud_viewport(card: Node3D, resolution: Vector2i = FACE_RESOLUTION) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.name = "HudCardView"
	viewport.size = resolution
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.gui_disable_input = true
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

	var world_env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.background_color = Color(0.0, 0.0, 0.0, 0.0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.89, 0.94, 0.91)
	environment.ambient_light_energy = 0.2
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	world_env.environment = environment
	viewport.add_child(world_env)

	var daylight := DirectionalLight3D.new()
	daylight.rotation_degrees = Vector3(-58.0, -37.0, 0.0)
	daylight.light_color = Color(1.0, 0.97, 0.89)
	daylight.light_energy = 0.22
	viewport.add_child(daylight)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-41.0, 136.0, 0.0)
	fill.light_color = Color(0.90, 0.95, 1.0)
	fill.light_energy = 0.116
	viewport.add_child(fill)

	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	var card_width := float(card.get("width")) if card != null else 1.0
	camera.size = card_width * GOLDEN_RATIO
	camera.position = Vector3(0.0, 1.0, 0.0)
	camera.rotation_degrees = FACE_ROTATION_DEGREES
	camera.near = 0.01
	camera.far = 10.0
	camera.current = true
	viewport.add_child(camera)

	if card != null:
		card.position = Vector3.ZERO
		viewport.add_child(card)
	return viewport


static func refresh_hud_view(viewport: SubViewport) -> void:
	if viewport == null or not is_instance_valid(viewport):
		return
	# The card face is itself a SubViewport; wait until it has painted before
	# asking the 3D card view to render once above it.
	await RenderingServer.frame_post_draw
	if not is_instance_valid(viewport):
		return
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	if is_instance_valid(viewport):
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	_displayed_details = preview_details
	for node_name: StringName in GENERATED_NODES:
		var existing := get_node_or_null(NodePath(node_name))
		if existing != null:
			remove_child(existing)
			existing.free()
	_build_collision()
	_build_body()
	_dissolve_progress = 0.0
	_stealth_effect = null
	_prepared_effect = null
	_combat_badge = null
	_speed_indicator = null
	if _stealthed:
		set_stealth(true)
	if _prepared_magic:
		set_prepared_magic(true)
	_build_combat_badge()
	_build_speed_indicator()
	_build_face_viewport()
	_apply_material_settings()


func _build_collision() -> void:
	_collision_area = Area3D.new()
	_collision_area.name = "Area3D"
	add_child(_collision_area)
	_collision_shape = CollisionShape3D.new()
	_collision_shape.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, height, get_thickness())
	_collision_shape.shape = shape
	_collision_shape.rotation_degrees = FACE_ROTATION_DEGREES
	_collision_area.add_child(_collision_shape)


func _build_body() -> void:
	_front_material = ShaderMaterial.new()
	_front_material.shader = FACE_SHADER
	_back_material = ShaderMaterial.new()
	_back_material.shader = BACK_SHADER
	_rim_material = ShaderMaterial.new()
	_rim_material.shader = RIM_SHADER
	_body = MeshInstance3D.new()
	_body.name = "CardBody"
	_body.mesh = _generate_mesh()
	_body.rotation_degrees = FACE_ROTATION_DEGREES
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_body.set_surface_override_material(0, _front_material)
	_body.set_surface_override_material(1, _back_material)
	_body.set_surface_override_material(2, _rim_material)
	add_child(_body)


func _build_combat_badge() -> void:
	_combat_badge = null
	if not show_combat_badge:
		return
	_combat_badge = COMBAT_BADGE.new()
	_combat_badge.name = "CombatStats"
	_combat_badge.position = Vector3(0, 0, get_thickness() * 0.5 + width * 0.004)
	_combat_badge.scale = Vector3.ONE * width
	_combat_badge.native_stats = native_stats
	_body.add_child(_combat_badge)
	_combat_badge.configure(GOLDEN_RATIO, attack, defense)
	_combat_badge.set_defending(_defending)
	_combat_badge.set_stealth(_stealthed)
	_update_combat_badge_visibility()


func _build_speed_indicator() -> void:
	if not (show_combat_badge or show_speed_indicator) or _displayed_details == null:
		return
	if _displayed_details.speed < 0:
		return
	_speed_indicator = SPEED_INDICATOR.new()
	_speed_indicator.name = "SpeedSockets"
	_body.add_child(_speed_indicator)
	_speed_indicator.configure(_displayed_details.speed, width, thickness_ratio, speed_light_style)
	_apply_speed_spill(_displayed_details.speed)
	_update_combat_badge_visibility()

func set_preview_speed(speed: int) -> void:
	if _body == null:
		return
	if speed < 0:
		if _speed_indicator != null:
			_speed_indicator.visible = false
		_apply_speed_spill(0)
		return
	if _speed_indicator == null:
		_speed_indicator = SPEED_INDICATOR.new()
		_speed_indicator.name = "SpeedSockets"
		_body.add_child(_speed_indicator)
		_speed_indicator.configure(speed, width, thickness_ratio, speed_light_style)
	else:
		_speed_indicator.visible = true
		_speed_indicator.set_speed(speed)
	_apply_speed_spill(speed)


func _apply_speed_spill(speed: int) -> void:
	if speed_light_style != SPEED_INDICATOR.LightStyle.INTEGRATED:
		return
	var occupied := clampi(speed, 0, SPEED_INDICATOR.RANK_COLORS.size())
	var color_index := maxi(0, occupied - 1)
	for material in [_front_material, _rim_material]:
		material.set_shader_parameter("speed_spill_rank", occupied)
		material.set_shader_parameter("speed_spill_tint", SPEED_INDICATOR.RANK_COLORS[color_index])
		material.set_shader_parameter("speed_spill_strength", SPEED_INDICATOR.RANK_INTENSITIES[color_index])
	_rim_material.set_shader_parameter("speed_spill_card_width", width)


func _build_face_viewport() -> void:
	_face_viewport = null
	_face_composite = null
	if not use_own_face_viewport:
		return
	_face_viewport = SubViewport.new()
	_face_viewport.name = "FaceViewport"
	_face_viewport.size = FACE_RESOLUTION
	_face_viewport.disable_3d = true
	_face_viewport.transparent_bg = false
	_face_viewport.gui_disable_input = true
	_face_viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	_face_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_face_viewport)
	_face_composite = FACE_COMPOSITE.new()
	_face_composite.name = "FaceComposite"
	_face_composite.position = Vector2.ZERO
	_face_composite.size = Vector2(FACE_RESOLUTION)
	_face_viewport.add_child(_face_composite)
	_face_composite.configure(_face_content())
	_front_material.set_shader_parameter("face", _face_viewport.get_texture())
	refresh_face()


func _apply_material_settings() -> void:
	if _front_material == null:
		return
	_front_material.set_shader_parameter("roughness", face_roughness)
	_front_material.set_shader_parameter("emission_energy", face_emission)
	_front_material.set_shader_parameter("relief_strength", relief_strength)
	_front_material.set_shader_parameter("emboss_amount", emboss_amount)
	_front_material.set_shader_parameter("art_only", art_only)
	_front_material.set_shader_parameter("card_corner_ratio", minf(corner_radius_ratio, 0.45))
	_apply_face_mode()
	_configure_printed_artwork()
	_back_material.set_shader_parameter("accent", accent_color)
	_back_material.set_shader_parameter("ink", ink_color)
	_back_material.set_shader_parameter("emission_energy", face_emission)
	_rim_material.set_shader_parameter("accent", accent_color)


func _configure_printed_artwork() -> void:
	# The name banner is composited in the face viewport, so let the shader
	# sample that composite instead of the raw printed illustration.
	var has_artwork := art_only and not name_banner and art_texture != null and art_region.has_area()
	_front_material.set_shader_parameter("has_printed_artwork", has_artwork)
	_has_mummu_art = has_artwork and mummu_art_motion
	_apply_art_animation()
	if not has_artwork:
		return
	var pixel_region := FACE_COMPOSITE.art_cover_region(art_region)
	var texture_size := art_texture.get_size()
	var offset := pixel_region.position / texture_size
	var size := pixel_region.size / texture_size
	_front_material.set_shader_parameter("printed_artwork", art_texture)
	_front_material.set_shader_parameter("printed_uv_rect", Vector4(offset.x, offset.y, size.x, size.y))
	_front_material.set_shader_parameter("printed_ink", ink_color)
	if _has_mummu_art:
		_front_material.set_shader_parameter("cutout_mask", MUMMU_CUTOUT_MASK)
	_apply_mummu_cutout()


## Removes the card body, frame and illustration backdrop so only Mummu's
## figure is drawn against the field (also used by the enlarged HUD preview).
func set_mummu_cutout(enabled: bool) -> void:
	if _mummu_cutout_enabled == enabled:
		return
	_mummu_cutout_enabled = enabled
	_apply_mummu_cutout()


func is_mummu_cutout_enabled() -> bool:
	return _mummu_cutout_enabled


func _apply_mummu_cutout() -> void:
	var active := _mummu_cutout_enabled and _has_mummu_art
	if _front_material != null:
		_front_material.set_shader_parameter("cutout_enabled", active)
	if _back_material != null:
		_back_material.set_shader_parameter("cutout_hidden", active)
	if _rim_material != null:
		_rim_material.set_shader_parameter("cutout_hidden", active)
	if _body != null:
		_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if active else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func set_flat_face(enabled: bool) -> void:
	set_face_mode(FaceMode.FLAT if enabled else FaceMode.LIT)


func set_face_mode(mode: FaceMode) -> void:
	_face_mode = mode
	if _front_material != null:
		_apply_face_mode()


func _apply_face_mode() -> void:
	_front_material.set_shader_parameter("flat_face", _face_mode == FaceMode.FLAT)
	_front_material.set_shader_parameter("printed_bevel", _face_mode == FaceMode.LIT_BEVEL)


func set_art_animation_enabled(enabled: bool) -> void:
	if _art_animation_enabled == enabled:
		return
	_art_animation_enabled = enabled
	if _front_material != null:
		_apply_art_animation()


func _apply_art_animation() -> void:
	if _art_hover_tween != null:
		_art_hover_tween.kill()
	if _art_surge_tween != null:
		_art_surge_tween.kill()
	var active := _has_mummu_art and _art_animation_enabled
	_front_material.set_shader_parameter("mummu_motion_enabled", active)
	_front_material.set_shader_parameter("mummu_hover_amount", 1.0 if active and _combat_hovered else 0.0)
	_front_material.set_shader_parameter("mummu_surge_amount", 0.0)


func play_art_surge(windup: float, lunge: float) -> void:
	if not _has_mummu_art or not _art_animation_enabled:
		return
	if _art_surge_tween != null:
		_art_surge_tween.kill()
	_art_surge_tween = create_tween().set_trans(Tween.TRANS_SINE)
	var surge := ^"shader_parameter/mummu_surge_amount"
	_art_surge_tween.tween_property(_front_material, surge, 0.36, windup).set_ease(Tween.EASE_IN)
	_art_surge_tween.tween_property(_front_material, surge, 1.0, lunge).set_ease(Tween.EASE_OUT)
	_art_surge_tween.tween_property(_front_material, surge, 0.0, 0.42).set_ease(Tween.EASE_OUT)


func get_thickness() -> float:
	return width * thickness_ratio


func get_card_size() -> Vector2:
	return Vector2(width, height)


## A frame centered on the printed surface, with local +Z facing out.
func get_face_frame() -> Transform3D:
	var center := _body.to_global(Vector3(0.0, 0.0, get_thickness() * 0.5))
	return Transform3D(_body.global_basis.orthonormalized(), center)


func get_face_material() -> ShaderMaterial:
	return _front_material


func get_preview_details() -> PREVIEW_DETAILS:
	return _displayed_details


func set_live_preview_details(details: PREVIEW_DETAILS) -> void:
	var old_speed := _displayed_details.speed if _displayed_details != null else -1
	preview_details = details
	_displayed_details = details
	if details != null and details.speed != old_speed:
		set_preview_speed(details.speed)


func get_back_material() -> ShaderMaterial:
	return _back_material


func get_rim_material() -> ShaderMaterial:
	return _rim_material


## Copy the printed card body for a grave without its combat badge or collision.
func make_grave_display() -> MeshInstance3D:
	var display := MeshInstance3D.new()
	display.mesh = _body.mesh
	display.rotation_degrees = FACE_ROTATION_DEGREES
	display.cast_shadow = _body.cast_shadow
	var face := _front_material.duplicate() as ShaderMaterial
	face.set_shader_parameter("crack", 0.0)
	face.set_shader_parameter("cutout_enabled", false)
	face.set_shader_parameter("stealth_amount", 0.0)
	face.set_shader_parameter("mummu_motion_enabled", false)
	display.set_surface_override_material(0, face)
	display.set_surface_override_material(1, _back_material.duplicate() as ShaderMaterial)
	display.set_surface_override_material(2, _rim_material.duplicate() as ShaderMaterial)
	for surface in display.mesh.get_surface_count():
		var material := display.get_surface_override_material(surface) as ShaderMaterial
		material.set_shader_parameter("dissolve", 0.0)
	return display


func get_face_viewport() -> SubViewport:
	return _face_viewport


func get_face_texture() -> Texture2D:
	if _face_viewport != null:
		return _face_viewport.get_texture()
	if _front_material != null:
		return _front_material.get_shader_parameter("face") as Texture2D
	return null


func refresh_face() -> void:
	if _face_viewport != null:
		_face_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


## The exported card content as the face composite reads it.
func _face_content() -> Dictionary:
	return {
		"card_name": card_name,
		"type_line": type_line,
		"type_runs": type_runs,
		"stat_previews": stat_previews,
		"art_texture": art_texture,
		"art_region": art_region,
		"art_only": art_only,
		"name_banner": name_banner,
		"accent": accent_color,
		"ink": ink_color,
		"level": level,
		"attack": attack,
		"defense": defense,
	}


## Re-applies the card content to the face composite and materials that already
## exist. Unlike [method rebuild] nothing is recreated, so a HUD preview stays
## cheap while it is switched between cards.
func refresh_face_content() -> void:
	if _face_composite != null:
		_face_composite.configure(_face_content())
	refresh_face()
	_apply_material_settings()


## Updates the printed combat stats and the raised STR / RES badge.
func set_stats(new_attack: int, new_defense: int) -> void:
	if attack == new_attack and defense == new_defense:
		return
	attack = new_attack
	defense = new_defense
	if _combat_badge != null:
		_combat_badge.set_values(attack, defense)
	if _face_composite != null and _face_composite.set_stats(attack, defense):
		refresh_face()


func set_defending(defending: bool) -> void:
	_defending = defending
	if _combat_badge != null:
		_combat_badge.set_defending(defending)


func is_defending() -> bool:
	return _defending


func set_stance_switch_enabled(enabled: bool) -> void:
	if _combat_badge != null:
		_combat_badge.set_stance_switch_enabled(enabled)


func is_stance_switch_at(camera: Camera3D, screen_point: Vector2) -> bool:
	return _combat_badge != null and _combat_badge.is_stance_switch_at(camera, screen_point)


## World-space centre of the stat currently raised on the combat badge.
func combat_stat_center() -> Vector3:
	if _combat_badge != null and _combat_badge.visible:
		return _combat_badge.active_stat_center()
	return global_position


func set_combat_base_stats(strength: int, resilience: int) -> void:
	if _combat_badge != null:
		_combat_badge.set_base_values(strength, resilience)



func set_effect_badges(entries: Array, boon: bool = false) -> void:
	if _body == null:
		return
	var badge_name := "BoonBadges" if boon else "DebuffBadges"
	var old := _body.get_node_or_null(badge_name)
	if old != null:
		_body.remove_child(old)
		old.queue_free()
	if entries.is_empty():
		return
	var badges := Node3D.new()
	badges.name = badge_name
	_body.add_child(badges)
	var side := width * minf(0.38, (0.76 if boon else 1.18) / float(entries.size()))
	for i in range(entries.size()):
		var badge := Node3D.new()
		badges.add_child(badge)
		var x := -width * 0.46 + side * (0.5 + float(i) * 1.08) if boon else width * 0.48 - side * 0.5
		var y := width * 0.57 - side * (0.5 if boon else 0.5 + float(i) * 1.08)
		badge.position = Vector3(x, y, get_thickness() * 0.5 + width * 0.006)
		var frame := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * side
		frame.mesh = quad
		var red := StandardMaterial3D.new()
		red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		red.albedo_color = Color(0.32, 0.95, 0.57) if boon else Color(0.95, 0.19, 0.14)
		frame.material_override = red
		frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		badge.add_child(frame)
		var path := str(entries[i].get("path", ""))
		var texture := UITextureCache.get_texture(path) if not path.is_empty() else null
		if texture != null:
			var icon := Sprite3D.new()
			icon.texture = texture
			var crop_side := mini(texture.get_width(), texture.get_height())
			icon.region_enabled = true
			icon.region_rect = Rect2((texture.get_width() - crop_side) * 0.5, (texture.get_height() - crop_side) * 0.5, crop_side, crop_side)
			icon.pixel_size = side * 0.895 / float(crop_side)
			icon.position.z = width * 0.001
			icon.render_priority = 8
			icon.double_sided = false
			badge.add_child(icon)
		else:
			var mark := Label3D.new()
			mark.text = str(entries[i].get("label", "+")) if boon else "-"
			mark.font_size = 64
			mark.pixel_size = side / 75.0
			mark.modulate = Color(1.0, 0.88, 0.8)
			mark.position.z = width * 0.001
			mark.render_priority = 8
			badge.add_child(mark)
		var count := int(entries[i].get("count", 1))
		if count > 1:
			var count_view := SubViewport.new()
			count_view.size = Vector2i(160, 160)
			count_view.transparent_bg = true
			count_view.disable_3d = true
			count_view.gui_disable_input = true
			count_view.render_target_update_mode = SubViewport.UPDATE_ONCE
			badge.add_child(count_view)
			var count_area := Control.new()
			count_area.size = Vector2(160, 160)
			count_view.add_child(count_area)
			DebuffBadge.add_stack_count(count_area, count, Color(0.4, 1.0, 0.4) if boon else Color(1.0, 0.28, 0.24))
			var label := count_area.get_child(0) as Label
			label.add_theme_font_size_override("font_size", 72)
			label.add_theme_constant_override("outline_size", 16)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.offset_right = 0
			label.offset_bottom = 0
			var stack := Sprite3D.new()
			stack.texture = count_view.get_texture()
			stack.pixel_size = side / 160.0
			stack.position.z = width * 0.002
			stack.shaded = false
			stack.double_sided = false
			stack.render_priority = 9
			badge.add_child(stack)

func set_combat_hovered(hovered: bool) -> void:
	if _combat_badge != null:
		_combat_badge.set_hovered(hovered)
	if _combat_hovered == hovered:
		return
	_combat_hovered = hovered
	if not _has_mummu_art or not _art_animation_enabled:
		return
	if _art_hover_tween != null:
		_art_hover_tween.kill()
	_art_hover_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_art_hover_tween.tween_property(_front_material, ^"shader_parameter/mummu_hover_amount",
		1.0 if hovered else 0.0, 0.22 if hovered else 0.38)


func set_stealth(enabled: bool) -> void:
	_stealthed = enabled
	if _stealth_effect == null:
		if not enabled or _body == null:
			return
		_stealth_effect = STEALTH_EFFECT.new()
		_stealth_effect.name = "CardStealth"
		_stealth_effect.position.z = get_thickness() * 0.5
		_body.add_child(_stealth_effect)
		_stealth_effect.configure(get_card_size(), _front_material)
		_stealth_effect.fade_out_finished.connect(_update_combat_badge_visibility)
	_stealth_effect.set_active(enabled)
	if _combat_badge != null:
		_combat_badge.set_stealth(enabled)
	_update_combat_badge_visibility()


func set_prepared_magic(enabled: bool) -> void:
	_prepared_magic = enabled
	if _prepared_effect == null:
		if not enabled or _body == null:
			return
		_prepared_effect = STEALTH_EFFECT.new()
		_prepared_effect.name = "PreparedMagicFog"
		_prepared_effect.position.z = get_thickness() * 0.5
		_body.add_child(_prepared_effect)
		_prepared_effect.configure(get_card_size(), _front_material, true)
	_prepared_effect.set_active(enabled)


func _update_combat_badge_visibility() -> void:
	if _combat_badge != null:
		_combat_badge.visible = _dissolve_progress <= 0.0
	if _speed_indicator != null:
		_speed_indicator.visible = _dissolve_progress <= 0.0


func set_level(value: int) -> void:
	if level == value:
		return
	level = value
	if _face_composite != null and _face_composite.set_level(level):
		refresh_face()


## frees this card's SubViewport and displays [param source]'s composite instead.
## Used by the duplicated preview defenders so they do not render extra viewports.
func share_face_from(source: Node3D) -> void:
	_face_composite = null
	if _face_viewport != null:
		remove_child(_face_viewport)
		_face_viewport.free()
		_face_viewport = null
	if _front_material != null and source != null and source.has_method("get_face_texture"):
		_front_material.set_shader_parameter("face", source.call("get_face_texture"))
		_displayed_details = source.call("get_preview_details") as PREVIEW_DETAILS if source.has_method("get_preview_details") else null
		var source_face: ShaderMaterial = source.call("get_face_material") if source.has_method("get_face_material") else null
		var has_artwork: bool = source_face != null and source_face.get_shader_parameter("has_printed_artwork") == true
		_front_material.set_shader_parameter("has_printed_artwork", has_artwork)
		if has_artwork:
			for uniform in [&"printed_artwork", &"printed_uv_rect", &"printed_ink", &"cutout_mask"]:
				_front_material.set_shader_parameter(uniform, source_face.get_shader_parameter(uniform))
		var mummu_source: bool = has_artwork and source.get("mummu_art_motion") == true
		if _has_mummu_art != mummu_source:
			_has_mummu_art = mummu_source
			_apply_art_animation()
		_apply_mummu_cutout()


func set_crack(progress: float) -> void:
	if _front_material != null:
		_front_material.set_shader_parameter("crack", progress)


func set_crack_to_edges(enabled: bool) -> void:
	if _front_material != null:
		_front_material.set_shader_parameter("crack_to_edges", enabled)


func set_dissolve(progress: float) -> void:
	_dissolve_progress = progress
	_update_combat_badge_visibility()
	if _stealth_effect != null:
		_stealth_effect.visible = progress <= 0.0
	if _prepared_effect != null:
		_prepared_effect.visible = progress <= 0.0
	for material in [_front_material, _back_material, _rim_material]:
		if material != null:
			(material as ShaderMaterial).set_shader_parameter("dissolve", progress)


func reset_surface() -> void:
	set_crack(0.0)
	set_crack_to_edges(false)
	set_dissolve(0.0)


# --- Procedural mesh ---------------------------------------------------------

func _generate_mesh() -> ArrayMesh:
	var hw := width * 0.5
	var hh := height * 0.5
	var ht := get_thickness() * 0.5
	var corner_radius := minf(width * corner_radius_ratio, minf(hw, hh) * 0.9)
	var bevel := clampf(width * bevel_ratio, 0.0, minf(get_thickness() * 0.45, minf(hw, hh) * 0.5))
	var inset_radius := maxf(corner_radius - bevel, 0.0001)
	var steps := maxi(corner_segments, 2)
	var corner_x := hw - corner_radius
	var corner_y := hh - corner_radius

	var outer := _outline(corner_x, corner_y, corner_radius, steps)
	var inner := _outline(corner_x, corner_y, inset_radius, steps)
	var outer_points: Array = outer["points"]
	var outer_normals: Array = outer["normals"]
	var inner_points: Array = inner["points"]
	var inner_normals: Array = inner["normals"]
	var count := inner_points.size()

	# --- Surface 0: Front Face (+Z) ---
	var front := SurfaceTool.new()
	front.begin(Mesh.PRIMITIVE_TRIANGLES)
	front.set_normal(Vector3(0, 0, 1))
	front.set_uv(Vector2(0.5, 0.5))
	front.add_vertex(Vector3(0, 0, ht))
	for index in count:
		var point: Vector2 = inner_points[index]
		front.set_normal(Vector3(0, 0, 1))
		front.set_uv(_face_uv(point.x, point.y, hw, hh, false))
		front.add_vertex(Vector3(point.x, point.y, ht))
	for index in count:
		var next := (index + 1) % count
		front.add_index(0)
		front.add_index(1 + next)
		front.add_index(1 + index)

	# --- Surface 1: Back Face (-Z) ---
	var back := SurfaceTool.new()
	back.begin(Mesh.PRIMITIVE_TRIANGLES)
	back.set_normal(Vector3(0, 0, -1))
	back.set_uv(Vector2(0.5, 0.5))
	back.add_vertex(Vector3(0, 0, -ht))
	for index in count:
		var point: Vector2 = inner_points[index]
		back.set_normal(Vector3(0, 0, -1))
		back.set_uv(_face_uv(point.x, point.y, hw, hh, true))
		back.add_vertex(Vector3(point.x, point.y, -ht))
	for index in count:
		var next := (index + 1) % count
		back.add_index(0)
		back.add_index(1 + index)
		back.add_index(1 + next)

	# --- Surface 2: Rim (front bevel, side wall, back bevel) ---
	var rim := SurfaceTool.new()
	rim.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edge_front := ht
	var edge_back := -ht + bevel
	var chamfer_v := clampf(bevel / maxf(get_thickness(), 0.00001), 0.02, 0.45)
	var perimeter_u := _perimeter_u(outer_points)
	# Band 0: front bevel (inner front outline -> outer outline).
	_add_rim_band(rim, inner_points, inner_normals, edge_front, outer_points, outer_normals, ht - bevel, perimeter_u, 0.0, chamfer_v, 1.0)
	# Band 1: side wall (outer outline, front -> back).
	_add_rim_band(rim, outer_points, outer_normals, ht - bevel, outer_points, outer_normals, edge_back, perimeter_u, chamfer_v, 1.0 - chamfer_v, 0.0)
	# Band 2: back bevel (outer outline -> inner back outline).
	_add_rim_band(rim, outer_points, outer_normals, edge_back, inner_points, inner_normals, -ht, perimeter_u, 1.0 - chamfer_v, 1.0, -1.0)

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, front.commit_to_arrays())
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, back.commit_to_arrays())
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, rim.commit_to_arrays())
	mesh.surface_set_name(0, "Front Face")
	mesh.surface_set_name(1, "Back Face")
	mesh.surface_set_name(2, "Rim")
	return mesh


## Returns the CCW rounded-rectangle outline (viewed from +Z) as a Dictionary
## with parallel "points" and outward "normals" arrays. Both the outer and the
## bevel-inset outline share the same corner centres and vertex count.
func _outline(corner_x: float, corner_y: float, radius: float, steps: int) -> Dictionary:
	var points: Array[Vector2] = []
	var normals: Array[Vector2] = []
	for corner in range(4):
		var center := Vector2(
			corner_x if corner == 0 or corner == 3 else -corner_x,
			corner_y if corner == 0 or corner == 1 else -corner_y)
		var start_angle := float(corner) * PI * 0.5
		for step in range(steps):
			var angle := start_angle + PI * 0.5 * float(step) / float(steps)
			var normal := Vector2(cos(angle), sin(angle))
			normals.append(normal)
			points.append(center + normal * radius)
	return {"points": points, "normals": normals}


func _perimeter_u(points: Array) -> Array[float]:
	var cumulative: Array[float] = [0.0]
	var total := 0.0
	var count := points.size()
	for index in count:
		var a: Vector2 = points[index]
		var b: Vector2 = points[(index + 1) % count]
		total += a.distance_to(b)
		cumulative.append(total)
	var result: Array[float] = []
	for index in count:
		result.append(cumulative[index] / maxf(total, 0.00001))
	return result


func _add_rim_band(strip: SurfaceTool, upper_points: Array, upper_normals: Array, upper_z: float,
		lower_points: Array, lower_normals: Array, lower_z: float, perimeter_u: Array[float],
		upper_v: float, lower_v: float, z_normal: float) -> void:
	var count := upper_points.size()
	for index in count:
		var top_point: Vector2 = upper_points[index]
		var top_normal: Vector2 = upper_normals[index]
		var bottom_point: Vector2 = lower_points[index]
		var bottom_normal: Vector2 = lower_normals[index]
		strip.set_normal(Vector3(top_normal.x, top_normal.y, z_normal).normalized())
		strip.set_uv(Vector2(perimeter_u[index], upper_v))
		strip.add_vertex(Vector3(top_point.x, top_point.y, upper_z))
		strip.set_normal(Vector3(bottom_normal.x, bottom_normal.y, z_normal).normalized())
		strip.set_uv(Vector2(perimeter_u[index], lower_v))
		strip.add_vertex(Vector3(bottom_point.x, bottom_point.y, lower_z))
	for index in count:
		var next := (index + 1) % count
		var upper := index * 2
		var upper_next := next * 2
		strip.add_index(upper)
		strip.add_index(upper_next)
		strip.add_index(upper + 1)
		strip.add_index(upper_next)
		strip.add_index(upper_next + 1)
		strip.add_index(upper + 1)


func _face_uv(x: float, y: float, hw: float, hh: float, mirrored: bool) -> Vector2:
	var u := 0.5 + x / (2.0 * hw)
	if mirrored:
		u = 1.0 - u
	return Vector2(u, 0.5 - y / (2.0 * hh))
