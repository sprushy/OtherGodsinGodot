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
@export var level: int = 4
@export var attack: int = 1800
@export var defense: int = 900
@export var show_combat_badge := false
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
var _stealth_effect: STEALTH_EFFECT
var _stealthed := false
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
	_combat_badge = null
	if _stealthed:
		set_stealth(true)
	_build_combat_badge()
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
	_face_composite.configure({
		"card_name": card_name,
		"type_line": type_line,
		"type_runs": type_runs,
		"stat_previews": stat_previews,
		"art_texture": art_texture,
		"art_region": art_region,
		"art_only": art_only,
		"accent": accent_color,
		"ink": ink_color,
		"level": level,
		"attack": attack,
		"defense": defense,
	})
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
	var has_artwork := art_only and art_texture != null and art_region.has_area()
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


func is_stance_switch_at(camera: Camera3D, screen_point: Vector2) -> bool:
	return _combat_badge != null and _combat_badge.is_stance_switch_at(camera, screen_point)


func set_combat_base_stats(strength: int, resilience: int) -> void:
	if _combat_badge != null:
		_combat_badge.set_base_values(strength, resilience)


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


func _update_combat_badge_visibility() -> void:
	if _combat_badge != null:
		_combat_badge.visible = _dissolve_progress <= 0.0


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
