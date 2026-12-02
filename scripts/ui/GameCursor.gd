extends RefCounted
class_name GameCursor

const CURSOR_TEXTURE := preload("res://images/ui/cursors/StealthFogCursorSmall.png")

const CURSOR_TARGET_HEIGHT := 53
const CURSOR_HOTSPOT_RATIO := Vector2(0.10, 0.08)
const DEFAULT_CURSOR_SHAPES := [
	Input.CURSOR_ARROW,
	Input.CURSOR_POINTING_HAND,
	Input.CURSOR_HELP,
]

static var _registered_target_height: int = 0

static func get_target_height() -> int:
	return CURSOR_TARGET_HEIGHT

static func build_texture() -> Texture2D:
	# Share the pre-sized texture the project uses during Windows startup.
	return CURSOR_TEXTURE

static func get_hotspot(texture: Texture2D) -> Vector2:
	if texture == null:
		return Vector2.ZERO
	var size := texture.get_size()
	return (size * CURSOR_HOTSPOT_RATIO).clamp(Vector2.ZERO, (size - Vector2.ONE).max(Vector2.ZERO))

static func ensure_registered(cursor_shapes: Array = DEFAULT_CURSOR_SHAPES) -> bool:
	var target_height := get_target_height()
	_registered_target_height = target_height
	var cursor_texture := build_texture()
	if cursor_texture == null:
		return false
	var hotspot := get_hotspot(cursor_texture)
	for cursor_shape in cursor_shapes:
		Input.set_custom_mouse_cursor(cursor_texture, cursor_shape, hotspot)
	return true

static func clear(cursor_shapes: Array = DEFAULT_CURSOR_SHAPES) -> void:
	for cursor_shape in cursor_shapes:
		Input.set_custom_mouse_cursor(null, cursor_shape)
