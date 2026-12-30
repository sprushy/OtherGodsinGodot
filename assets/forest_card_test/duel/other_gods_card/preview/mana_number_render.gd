extends TextureRect

const CursorTorch := preload("res://assets/forest_card_test/duel/other_gods_card/preview/mana_cursor_torch.gd")

@onready var _viewport: SubViewport = $Viewport
@onready var _camera: Camera3D = $Viewport/Camera
@onready var _pivot: Node3D = $Viewport/Pivot
@onready var _number: MeshInstance3D = $Viewport/Pivot/Number
@onready var _glyphs := _number.mesh as TextMesh

var _font_size := 0
var _view_offset := Vector2.INF
var _torch := CursorTorch.new()


func _ready() -> void:
	_viewport.add_child(_torch)
	texture = _viewport.get_texture()
	resized.connect(_update_viewport)
	visibility_changed.connect(_update_viewport)


func configure(value: String, font: Font, font_size: int) -> bool:
	if value.is_empty():
		hide()
		return false
	_font_size = font_size
	_glyphs.font = font
	_glyphs.text = value
	var bounds := _glyphs.get_aabb()
	visible = bounds.size.y > 0.0
	if visible:
		_number.position = -bounds.get_center()
		_update_viewport()
	return visible


func set_view_angle(offset: Vector2) -> void:
	if not is_visible_in_tree() or _view_offset == offset:
		return
	_view_offset = offset
	_pivot.rotation_degrees = Vector3(3.0 - offset.y * 22.0, -4.0 - offset.x * 26.0, 0.0)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func set_torch(canvas_pointer: Vector2, strength: float) -> void:
	if strength <= 0.0 or not is_visible_in_tree() or size.x <= 0.0 or size.y <= 0.0:
		if _torch.visible:
			_torch.hide()
			if is_visible_in_tree():
				_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		return
	var pointer := get_global_transform_with_canvas().affine_inverse() * canvas_pointer
	_torch.illuminate(_camera, pointer / size, strength)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _update_viewport() -> void:
	if not is_visible_in_tree() or _font_size <= 0 or size.x <= 0.0 or size.y <= 0.0:
		_torch.hide()
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	var pixels := Vector2i((size * 3.0).ceil()).max(Vector2i(2, 2))
	if _viewport.size != pixels:
		_viewport.size = pixels
	_camera.size = size.y * _glyphs.font_size * _glyphs.pixel_size / _font_size
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
