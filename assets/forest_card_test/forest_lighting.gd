extends Node3D

const WIND := preload("res://assets/forest_card_test/ambience/canopy_wind.gdshader")
const DAPPLE := preload("res://assets/forest_card_test/ambience/leaf_dapple.gdshader")
const TORCH_CURSOR := preload("res://assets/forest_card_test/ambience/torch_cursor/torch_cursor.gd")
const TORCH_SHADOW_FILL := preload("res://assets/forest_card_test/ambience/torch_cursor/torch_shadow_fill.gdshader")
const BOARD_ZONE_HOVER := preload("res://assets/forest_card_test/duel/board_zone_hover.gd")
const DAMAGE_LP_LIMITS := [0.75, 0.50, 0.25]
const DAMAGE_MESHES := [
	[
		["n_l_02_01_destroy", "n_l_02_02_destroy", "n_l_02_03_destroy", "n_l_02_04_destroy",
			"n_r_06_01_destroy", "n_r_06_01_destroy1", "n_l_02_04_destroy2"],
		["n_l_05_01_destroy", "n_l_05_02_destroy", "n_l_05_03_destroy", "n_r_01_01_destroy",
			"n_r_01_02_destroy", "n_r_01_03_destroy", "n_r_01_04_destroy"],
		["n_l_03_01_destroy", "n_l_03_02_destroy", "n_l_03_03_destroy", "n_l_03_04_destroy",
			"n_l_03_05_destroy", "n_l_04_01_destroy", "n_l_04_02_destroy"],
	],
	[
		["f_l_07_01_destroy", "f_l_07_01_destroy1", "f_r_02_01_destroy", "f_r_02_02_destroy",
			"f_r_02_03_destroy1", "f_r_02_03_destroy2"],
		["f_l_04_01_destroy", "f_l_04_02_destroy", "f_l_04_03_destroy", "f_l_04_04_destroy",
			"f_r_03_01_destroy", "f_r_03_02_destroy", "f_r_03_03_destroy"],
		["f_l_05_01_destroy", "f_l_05_02_destroy", "f_l_05_03_destroy", "f_r_01_01_destroy",
			"f_r_01_02_destroy", "f_r_01_03_destroy", "f_r_01_04_destroy"],
	],
]
const CRACK_SURFACE_LIFT := 0.0512
const TORCH_BOARD_SURFACE := 0.008
const TORCH_WICK_HEIGHT := 0.06
const TORCH_RANGE := 0.16
const TORCH_DAPPLE_RADIUS := 0.18
const TORCH_POWER := 0.0146
const TORCH_GLOW_RANGE := 0.105
const TORCH_GLOW_POWER := 0.0077
const TORCH_DIM_COLOR := Color(1.0, 0.40, 0.16)
const TORCH_FLARE_COLOR := Color(1.0, 0.62, 0.31)

@export_range(0.0, 1.0, 0.01) var foliage_brightness := 0.88
@export_range(0.0, 0.008, 0.0001) var sway_distance := 0.0028
@export_range(0.0, 0.15, 0.001) var center_trim := 0.0
@export var enable_damage := false
## Embedded matches supply the pointer in the same viewport coordinates.
var embedded_match := false
var embedded_pointer_provider: Callable

var _damage_meshes: Dictionary[StringName, MeshInstance3D] = {}
var _damage_materials: Dictionary[Vector2i, StandardMaterial3D] = {}
var _damage_tweens: Array[Tween] = [null, null]
var _damage_levels: Array[int] = [0, 0]
var _dapple_materials: Array[ShaderMaterial] = []
var _torch_shadow_materials: Array[ShaderMaterial] = []
var _tree_materials: Array[ShaderMaterial] = []
var _cursor_torch := SpotLight3D.new()
var _torch_glow := OmniLight3D.new()
var _torch_cursor := TORCH_CURSOR.new()
var _torch_board_center := Vector2.ZERO
var _pointer := Vector2.ZERO
var _pointer_available := false
var _pointer_suppressed := false
var _torch_fade := 0.0
@onready var _zone_hover := get_node_or_null(^"ZoneHover") as BOARD_ZONE_HOVER


func _ready() -> void:
	var animated_surfaces: Dictionary[Material, ShaderMaterial] = {}
	var terrain_surfaces: Dictionary[StandardMaterial3D, StandardMaterial3D] = {}
	var trunk_surfaces: Dictionary[StandardMaterial3D, ShaderMaterial] = {}
	for child in find_children("*", "MeshInstance3D", true, false):
		var instance := child as MeshInstance3D
		if instance.mesh == null:
			continue
		for surface in range(instance.mesh.get_surface_count()):
			var source := instance.get_active_material(surface) as StandardMaterial3D
			if source == null:
				continue
			if _is_torch_ground_receiver(instance, source):
				if not terrain_surfaces.has(source):
					terrain_surfaces[source] = _make_torch_ground_receiver(source)
				instance.set_surface_override_material(surface, terrain_surfaces[source])
				continue
			if instance.name.begins_with("woods") and source.resource_name.begins_with("MT_Mat_002_02_"):
				if not trunk_surfaces.has(source):
					trunk_surfaces[source] = _make_tree_material(source, false)
				instance.set_surface_override_material(surface, trunk_surfaces[source])
				continue
			if not animated_surfaces.has(source):
				var effect := _ambient_material(source)
				if effect == null:
					continue
				animated_surfaces[source] = effect
			instance.set_surface_override_material(surface, animated_surfaces[source])
	if enable_damage:
		_prepare_damage()
	_setup_cursor_torch()


func _is_torch_ground_receiver(instance: MeshInstance3D, source: StandardMaterial3D) -> bool:
	# The side paths share a material with the trunks, so only include their ground meshes.
	return (
		source.resource_name.begins_with("MT_Mat_002_01_")
		or (source.resource_name.begins_with("MT_Mat_002_02_") and instance.name.begins_with("ground_boundary"))
	)


func _make_torch_ground_receiver(source: StandardMaterial3D) -> StandardMaterial3D:
	var terrain := source.duplicate() as StandardMaterial3D
	var fill := ShaderMaterial.new()
	fill.shader = TORCH_SHADOW_FILL
	fill.set_shader_parameter("surface_texture", source.albedo_texture)
	fill.set_shader_parameter("surface_tint", source.albedo_color)
	fill.set_shader_parameter("surface_roughness", source.roughness)
	fill.next_pass = terrain.next_pass
	terrain.next_pass = fill
	_torch_shadow_materials.append(fill)
	return terrain


func _setup_cursor_torch() -> void:
	_cursor_torch.name = "ForestCursorTorch"
	_cursor_torch.light_color = TORCH_FLARE_COLOR
	_cursor_torch.light_specular = 0.36
	_cursor_torch.spot_range = TORCH_RANGE
	_cursor_torch.spot_attenuation = 0.85
	_cursor_torch.spot_angle = 49.0
	_cursor_torch.spot_angle_attenuation = 1.3
	_cursor_torch.shadow_enabled = true
	# Keep some torch fill under branches that occlude the direct light.
	_cursor_torch.shadow_opacity = 0.48
	_cursor_torch.shadow_blur = 1.3
	for material in _torch_shadow_materials:
		material.set_shader_parameter("torch_cone_slope", tan(deg_to_rad(_cursor_torch.spot_angle)))
		material.set_shader_parameter("torch_clear_range", TORCH_RANGE)
	_cursor_torch.hide()
	add_child(_cursor_torch)
	_torch_glow.name = "ForestTorchGlow"
	_torch_glow.omni_range = TORCH_GLOW_RANGE
	_torch_glow.omni_attenuation = 1.45
	_torch_glow.light_specular = 0.18
	_torch_glow.hide()
	add_child(_torch_glow)
	_torch_cursor.name = "TorchCursor"
	_torch_cursor.external_cursor_owner = embedded_match
	add_child(_torch_cursor)
	if embedded_match:
		return
	get_window().mouse_entered.connect(_capture_pointer)
	get_window().focus_entered.connect(_capture_pointer)
	get_window().mouse_exited.connect(_release_pointer)
	get_window().focus_exited.connect(_release_pointer)
	_capture_pointer()


func _capture_pointer() -> void:
	_pointer = get_viewport().get_mouse_position()
	_pointer_available = true


func _release_pointer() -> void:
	_pointer_available = false
	_torch_cursor.release()
	if _zone_hover != null:
		_zone_hover.clear()


## Hides the torch cursor and restores the OS cursor while a board card is
## hovered so the Other Gods cursor can take over.
func set_pointer_suppressed(suppressed: bool) -> void:
	if _pointer_suppressed == suppressed:
		return
	_pointer_suppressed = suppressed
	if suppressed:
		_torch_cursor.release()
		if _zone_hover != null:
			_zone_hover.clear()
		_torch_fade = 0.0
		_cursor_torch.hide()
		_torch_glow.hide()


func _input(event: InputEvent) -> void:
	if not embedded_match and event is InputEventMouseMotion:
		_pointer = event.position
		_pointer_available = true


func get_torch_cursor() -> TORCH_CURSOR:
	return _torch_cursor


func _process(delta: float) -> void:
	var embedded_over_interface := false
	if embedded_match:
		var pointer_data: Dictionary = embedded_pointer_provider.call() if embedded_pointer_provider.is_valid() else {}
		_pointer_available = bool(pointer_data.get("active", false))
		embedded_over_interface = bool(pointer_data.get("over_interface", false))
		if _pointer_available:
			_pointer = pointer_data.get("pointer", Vector2.ZERO)
	var positioned := false
	var over_zone := false
	var viewport := get_viewport()
	var camera := viewport.get_camera_3d()
	if not _pointer_suppressed and _pointer_available and camera != null and viewport.get_visible_rect().has_point(_pointer):
		var over_interface := embedded_over_interface if embedded_match else viewport.gui_get_hovered_control() != null
		if _zone_hover != null and not over_interface:
			over_zone = _zone_hover.hover_at(camera, _pointer)
		_torch_cursor.track(_pointer, TORCH_CURSOR.animation_frame(), delta)
		positioned = _position_cursor_torch(camera, over_interface)
	if _zone_hover != null and not over_zone:
		_zone_hover.clear()
	if not positioned:
		_torch_cursor.release()
	var color := TORCH_DIM_COLOR.lerp(TORCH_FLARE_COLOR, _torch_cursor.light_strength)
	if over_zone:
		_zone_hover.set_light_color(color)
	_torch_fade = 0.0 if over_zone else move_toward(_torch_fade, 1.0 if positioned else 0.0, delta * 7.0)
	if _torch_fade == 0.0 and not _cursor_torch.visible and not embedded_match:
		return
	var intensity := _torch_fade * _torch_cursor.light_strength
	_cursor_torch.visible = intensity > 0.0
	_cursor_torch.light_energy = intensity * TORCH_POWER
	_cursor_torch.light_color = color
	_torch_glow.visible = _cursor_torch.visible
	_torch_glow.light_energy = intensity * TORCH_GLOW_POWER
	_torch_glow.light_color = color
	var flame_origin := _cursor_torch.global_position
	var flame_axis := -_cursor_torch.global_basis.z
	var canopy_fade := _torch_fade if _torch_cursor.is_in_scene() else 0.0
	var camera_position := camera.get_camera_transform().origin if camera != null else Vector3.ZERO
	for material in _tree_materials:
		material.set_shader_parameter("torch_origin", flame_origin)
		material.set_shader_parameter("torch_axis", flame_axis)
		material.set_shader_parameter("torch_strength", intensity)
		material.set_shader_parameter("torch_occluder_fade", canopy_fade)
		material.set_shader_parameter("torch_camera_position", camera_position)
	for material in _dapple_materials:
		material.set_shader_parameter("torch_center", _torch_board_center)
		material.set_shader_parameter("torch_strength", intensity)
	var clear_strength := _torch_fade * minf(1.0, _torch_cursor.light_strength * 2.0)
	for material in _torch_shadow_materials:
		material.set_shader_parameter("torch_origin", flame_origin)
		material.set_shader_parameter("torch_axis", flame_axis)
		material.set_shader_parameter("torch_clear_strength", clear_strength)


func _position_cursor_torch(camera: Camera3D, over_interface: bool) -> bool:
	var wick_plane := Plane(Vector3.UP, global_position.y + TORCH_WICK_HEIGHT)
	var wick_hit: Variant = wick_plane.intersects_ray(camera.project_ray_origin(_pointer), camera.project_ray_normal(_pointer))
	if wick_hit == null:
		return false
	var wick_position: Vector3 = wick_hit
	var flame_position := _pointer + _torch_cursor.light_offset
	var flame_ray := camera.project_ray_normal(flame_position)
	var board_surface := Plane(Vector3.UP, global_position.y + TORCH_BOARD_SURFACE)
	var hit: Variant = board_surface.intersects_ray(camera.project_ray_origin(flame_position), flame_ray)
	if hit == null:
		return false
	var pool_center: Vector3 = hit
	var depth := -(camera.global_transform.affine_inverse() * wick_position).z
	_cursor_torch.global_position = camera.project_position(flame_position, depth)
	_torch_glow.global_position = _cursor_torch.global_position
	_cursor_torch.look_at(pool_center, camera.global_basis.y)
	_torch_cursor.place_in_scene(camera, wick_position, over_interface)
	var offset := pool_center - global_position
	_torch_board_center = Vector2(offset.x, offset.z)
	return true


func _prepare_damage() -> void:
	for child in find_children("*destroy*", "MeshInstance3D", true, false):
		var crack := child as MeshInstance3D
		_damage_meshes[crack.name] = crack
		crack.hide()
	for side in DAMAGE_MESHES.size():
		for phase in DAMAGE_LP_LIMITS.size():
			var slot := Vector2i(side, phase)
			for mesh_name: String in DAMAGE_MESHES[side][phase]:
				var crack := _damage_meshes.get(StringName(mesh_name)) as MeshInstance3D
				# The compact board's center cut removed two of the far-side patches.
				if crack == null:
					continue
				if not _damage_materials.has(slot):
					var material := crack.get_active_material(0).duplicate() as StandardMaterial3D
					material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					material.albedo_color.a = 0.0
					_damage_materials[slot] = material
				crack.material_override = _damage_materials[slot]
				crack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				crack.position += crack.get_parent_node_3d().global_basis.inverse() * (global_basis.y.normalized() * CRACK_SURFACE_LIFT)


func set_life_ratio(side: int, life_ratio: float) -> void:
	var level := 0
	for limit: float in DAMAGE_LP_LIMITS:
		if life_ratio < limit:
			level += 1
	if level == _damage_levels[side]:
		return
	_damage_levels[side] = level
	if _damage_tweens[side] != null:
		_damage_tweens[side].kill()
	var fade := create_tween().set_parallel()
	_damage_tweens[side] = fade
	var delay := 0.0
	for phase in DAMAGE_LP_LIMITS.size():
		var revealed := phase < level
		for mesh_name: String in DAMAGE_MESHES[side][phase]:
			var crack := _damage_meshes.get(StringName(mesh_name)) as MeshInstance3D
			if crack != null:
				crack.visible = revealed
		var material := _damage_materials[Vector2i(side, phase)]
		if not revealed:
			material.albedo_color.a = 0.0
		elif material.albedo_color.a < 1.0:
			fade.tween_property(material, "albedo_color:a", 1.0, 0.32).set_delay(delay)
			delay += 0.11
	if is_zero_approx(delay):
		fade.kill()


func _make_tree_material(source: StandardMaterial3D, foliage: bool) -> ShaderMaterial:
	var effect := ShaderMaterial.new()
	effect.shader = WIND
	effect.resource_name = source.resource_name
	effect.render_priority = 3
	effect.set_shader_parameter("foliage", source.albedo_texture)
	effect.set_shader_parameter("sway_distance", sway_distance if foliage else 0.0)
	effect.set_shader_parameter("ground_height", global_position.y)
	var foliage_tint := Color(foliage_brightness, foliage_brightness, foliage_brightness)
	effect.set_shader_parameter("tint", source.albedo_color * foliage_tint if foliage else source.albedo_color)
	effect.set_shader_parameter("surface_roughness", 0.86 if foliage else source.roughness)
	effect.set_shader_parameter("surface_specular", 0.22 if foliage else source.metallic_specular)
	effect.set_shader_parameter("transmit_torchlight", foliage)
	_tree_materials.append(effect)
	return effect


func _ambient_material(source: StandardMaterial3D) -> ShaderMaterial:
	if source.resource_name.begins_with("MT_Mat_002_03_"):
		return _make_tree_material(source, true)
	if not source.resource_name.begins_with("fxm_BG_leafShadow_"):
		return null
	var effect := ShaderMaterial.new()
	effect.shader = DAPPLE
	effect.resource_name = source.resource_name
	effect.render_priority = source.render_priority
	effect.set_shader_parameter("shade_mask", source.albedo_texture)
	effect.set_shader_parameter("shade_strength", source.albedo_color.a)
	effect.set_shader_parameter("center_trim", center_trim)
	effect.set_shader_parameter("phase", 2.3 if "Shadow_02" in source.resource_name else 0.0)
	effect.set_shader_parameter("board_origin", Vector2(global_position.x, global_position.z))
	effect.set_shader_parameter("torch_radius", TORCH_DAPPLE_RADIUS)
	_dapple_materials.append(effect)
	_torch_shadow_materials.append(effect)
	return effect
