extends MeshInstance3D

const HIGHLIGHT := preload("res://assets/forest_card_test/duel/board_zone_hover.gdshader")
const PULSE_MSEC := 1570
const ENTRY_TO_PEAK_MSEC := 125

const COLUMN_COUNT := 7
const COLUMN_WIDTH := 0.062
# Z extents of the painted tiles in the compact board, from near side to far side.
const ROW_BOUNDS := [
	Vector2(-0.184, -0.097),
	Vector2(-0.088, -0.001),
	Vector2(0.003, 0.087),
	Vector2(0.096, 0.188),
]
# Just above the stone surface at -0.0016 in the compact board mesh.
const SURFACE_HEIGHT := -0.00135

var _quad := QuadMesh.new()
var _highlight_material: ShaderMaterial
var _pulse_started_at := 0


func _ready() -> void:
	mesh = _quad
	rotation_degrees.x = -90.0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_highlight_material = ShaderMaterial.new()
	_highlight_material.shader = HIGHLIGHT
	material_override = _highlight_material
	hide()


func hover_at(camera: Camera3D, screen_position: Vector2) -> bool:
	var board := get_parent_node_3d()
	var board_plane := Plane(board.global_basis.y.normalized(), board.to_global(Vector3.UP * SURFACE_HEIGHT))
	var hit: Variant = board_plane.intersects_ray(camera.project_ray_origin(screen_position), camera.project_ray_normal(screen_position))
	if hit == null:
		clear()
		return false
	var point := board.to_local(hit as Vector3)
	var half_width := COLUMN_COUNT * COLUMN_WIDTH * 0.5
	if absf(point.x) >= half_width or point.z < ROW_BOUNDS.front().x or point.z >= ROW_BOUNDS.back().y:
		clear()
		return false
	var column := floori((point.x + half_width) / COLUMN_WIDTH)
	var row := 0
	for next_row in range(1, ROW_BOUNDS.size()):
		# Switch at the middle of the seam between the painted tiles.
		var seam: float = (ROW_BOUNDS[next_row - 1].y + ROW_BOUNDS[next_row].x) * 0.5
		if point.z < seam:
			break
		row = next_row
	var bounds: Vector2 = ROW_BOUNDS[row]
	var center_x := (column + 0.5) * COLUMN_WIDTH - half_width
	var tile_position := Vector3(center_x, SURFACE_HEIGHT, (bounds.x + bounds.y) * 0.5)
	var now := Time.get_ticks_msec()
	if not visible or position != tile_position:
		position = tile_position
		_quad.size = Vector2(COLUMN_WIDTH, bounds.y - bounds.x)
		_pulse_started_at = now
		show()
	var elapsed := (now - _pulse_started_at) % PULSE_MSEC - ENTRY_TO_PEAK_MSEC
	var phase := TAU * float(elapsed) / PULSE_MSEC
	_highlight_material.set_shader_parameter("pulse", 0.5 + 0.5 * cos(phase))
	return true


func set_light_color(color: Color) -> void:
	_highlight_material.set_shader_parameter("torch_color", color)


func clear() -> void:
	hide()
