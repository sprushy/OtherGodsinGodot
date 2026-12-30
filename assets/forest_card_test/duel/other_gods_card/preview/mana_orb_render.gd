extends TextureRect

const CursorTorch := preload("res://assets/forest_card_test/duel/other_gods_card/preview/mana_cursor_torch.gd")

@onready var _viewport: SubViewport = $Viewport
@onready var _face_up_rig: Node3D = $Viewport/FaceUpRig
@onready var _camera: Camera3D = $Viewport/FaceUpRig/Camera
@onready var _sphere: MeshInstance3D = $Viewport/FaceUpRig/Sphere
@onready var _sphere_radius: float = (_sphere.mesh as SphereMesh).radius
@onready var _liquid := _sphere.get_active_material(0).duplicate() as ShaderMaterial

var _torch := CursorTorch.new()


func _ready() -> void:
	_sphere.material_override = _liquid
	_face_up_rig.add_child(_torch)
	texture = _viewport.get_texture()
	resized.connect(_update_viewport)
	visibility_changed.connect(_update_viewport)
	_update_viewport()


func set_view_angle(offset: Vector2) -> void:
	if not is_visible_in_tree():
		return
	_camera.position = Vector3(offset.x * 0.78, -offset.y * 0.78, 2.0)
	# The rig lays the card face up (+Z local points to +Y world).
	_camera.look_at(_face_up_rig.global_position, _face_up_rig.global_basis.y)


func set_torch(canvas_pointer: Vector2, strength: float) -> void:
	var side := minf(size.x, size.y)
	if strength <= 0.0 or not is_visible_in_tree() or side <= 0.0:
		_clear_torch()
		return
	var pointer := get_global_transform_with_canvas().affine_inverse() * canvas_pointer
	var texture_origin := (size - Vector2.ONE * side) * 0.5
	_torch.illuminate(_camera, (pointer - texture_origin) / side, strength)
	_liquid.set_shader_parameter("liquid_torch_position", _sphere.to_local(_torch.global_position) / _sphere_radius)
	_liquid.set_shader_parameter("liquid_torch_energy", _torch.light_energy)


func _clear_torch() -> void:
	_torch.hide()
	_liquid.set_shader_parameter("liquid_torch_energy", 0.0)


func _update_viewport() -> void:
	if not is_visible_in_tree() or size.x <= 0.0 or size.y <= 0.0:
		_clear_torch()
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	var side := maxi(2, ceili(minf(size.x, size.y) * 3.0))
	var pixels := Vector2i(side, side)
	if _viewport.size != pixels:
		_viewport.size = pixels
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
