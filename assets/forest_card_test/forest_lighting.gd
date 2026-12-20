extends Node3D

const WIND := preload("res://assets/forest_card_test/ambience/canopy_wind.gdshader")
const DAPPLE := preload("res://assets/forest_card_test/ambience/leaf_dapple.gdshader")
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

@export_range(0.0, 1.0, 0.01) var foliage_brightness := 0.88
@export_range(0.0, 0.008, 0.0001) var sway_distance := 0.0028
@export_range(0.0, 0.15, 0.001) var center_trim := 0.0
@export var enable_damage := false

var _damage_meshes: Dictionary[StringName, MeshInstance3D] = {}
var _damage_materials: Dictionary[Vector2i, StandardMaterial3D] = {}
var _damage_tweens: Array[Tween] = [null, null]
var _damage_levels: Array[int] = [0, 0]


func _ready() -> void:
	var animated_surfaces: Dictionary[Material, ShaderMaterial] = {}
	for child in find_children("*", "MeshInstance3D", true, false):
		var instance := child as MeshInstance3D
		if instance.mesh == null:
			continue
		for surface in range(instance.mesh.get_surface_count()):
			var source := instance.get_active_material(surface) as StandardMaterial3D
			if source == null:
				continue
			if not animated_surfaces.has(source):
				var effect := _ambient_material(source)
				if effect == null:
					continue
				animated_surfaces[source] = effect
			instance.set_surface_override_material(surface, animated_surfaces[source])
	if enable_damage:
		_prepare_damage()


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


func _ambient_material(source: StandardMaterial3D) -> ShaderMaterial:
	var effect := ShaderMaterial.new()
	if source.resource_name.begins_with("MT_Mat_002_03_"):
		effect.shader = WIND
		effect.set_shader_parameter("foliage", source.albedo_texture)
		effect.set_shader_parameter("sway_distance", sway_distance)
		effect.set_shader_parameter("ground_height", global_position.y)
		effect.set_shader_parameter("tint", source.albedo_color * Color(foliage_brightness, foliage_brightness, foliage_brightness))
	elif source.resource_name.begins_with("fxm_BG_leafShadow_"):
		effect.shader = DAPPLE
		effect.render_priority = source.render_priority
		effect.set_shader_parameter("shade_mask", source.albedo_texture)
		effect.set_shader_parameter("shade_strength", source.albedo_color.a)
		effect.set_shader_parameter("center_trim", center_trim)
		effect.set_shader_parameter("phase", 2.3 if "Shadow_02" in source.resource_name else 0.0)
		effect.set_shader_parameter("board_origin", Vector2(global_position.x, global_position.z))
	else:
		return null
	effect.resource_name = source.resource_name
	return effect
