extends Control
## A 2D hand card using Other Gods' fan spring physics, hover lift,
## midpoint hover hit bands, and faded in-fan drag placeholder.

signal clicked(uid: int)
signal drag_started(uid: int, screen_pos: Vector2)
signal drag_moved(uid: int, screen_pos: Vector2)
signal drag_ended(uid: int, screen_pos: Vector2)
signal right_clicked(uid: int, screen_pos: Vector2)
signal hover_changed(uid: int, entered: bool)

const FACE := preload("res://assets/forest_card_test/duel/other_gods_card/other_gods_card_face.gd")
const GOLDEN := 1.61803398875
const FACE_WIDTH := 108.0
const FACE_HEIGHT := FACE_WIDTH * GOLDEN
const CARD_SIZE := Vector2(FACE_WIDTH + 6.0, FACE_HEIGHT + 6.0)
const FACE_SCALE := Vector2(FACE_WIDTH / 512.0, FACE_HEIGHT / 828.0)
const DRAG_THRESHOLD := 7.0

# Exact Other Gods VisualCard spring constants.
const SPRING_STIFFNESS := 150.0
const SPRING_DAMPING := 11.5
const ROT_STIFFNESS := 100.0
const ROT_DAMPING := 9.5
const POS_EPSILON := 0.35
const ROT_EPSILON := 0.2
const VEL_EPSILON := 2.5
const MAX_DELTA := 1.0 / 30.0
const HOVER_LIFT_PIXELS := 22.0
const HOVER_ROTATION_FACTOR := 0.35
const HOVER_Z_BUMP := 50
const HOVER_SCALE := Vector2(1.06, 1.06)

const BORDER_IDLE := Color(0.50, 0.60, 0.54, 0.45)
const BORDER_HOVER := Color(0.55, 0.94, 0.84, 0.98)
const BORDER_SELECTED := Color(1.0, 0.78, 0.42, 1.0)

var uid := -1
var def_id := ""

var _face: Control
var _hovered := false
var _selected := false
var _dragging := false
var _pressed := false
var _interactive := true
var _press_screen := Vector2.ZERO
var _draw_alpha := 1.0

# OG fan spring state.
var _base_z_index := 0
var _layout_position := Vector2.ZERO
var _layout_rotation := 0.0
var _target_valid := false
var _motion_active := false
var _hover_lifted := false
var _pos_vel := Vector2.ZERO
var _rot_vel := 0.0
var _hover_hit_rect := Rect2()


func _init() -> void:
	custom_minimum_size = CARD_SIZE
	size = CARD_SIZE
	pivot_offset = CARD_SIZE * 0.5
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	set_process(false)


func setup(p_uid: int, p_def_id: String, config: Dictionary) -> void:
	uid = p_uid
	def_id = p_def_id
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	_face = FACE.new()
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.size = Vector2(512.0, 828.0)
	_face.scale = FACE_SCALE
	_face.position = Vector2((CARD_SIZE.x - FACE_WIDTH) * 0.5, (CARD_SIZE.y - FACE_HEIGHT) * 0.5)
	_face.configure(config)
	add_child(_face)


func _draw() -> void:
	var pad := (CARD_SIZE - Vector2(FACE_WIDTH, FACE_HEIGHT)) * 0.5
	var shadow_box := StyleBoxFlat.new()
	shadow_box.bg_color = Color(0.045, 0.062, 0.052, 0.78)
	shadow_box.set_corner_radius_all(8)
	shadow_box.shadow_color = Color(0.0, 0.0, 0.0, 0.58)
	shadow_box.shadow_size = 8
	shadow_box.shadow_offset = Vector2(0, 4)
	draw_style_box(shadow_box, Rect2(pad - Vector2(2, 2), Vector2(FACE_WIDTH, FACE_HEIGHT) + Vector2(4, 4)))

	var border := BORDER_IDLE
	var width := 1.4
	if _selected:
		border = BORDER_SELECTED
		width = 2.8
	elif _hovered and _interactive:
		border = BORDER_HOVER
		width = 2.4
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0, 0, 0, 0)
	frame.border_color = border
	frame.set_border_width_all(int(ceilf(width)))
	frame.set_corner_radius_all(8)
	draw_style_box(frame, Rect2(pad - Vector2(2, 2), Vector2(FACE_WIDTH, FACE_HEIGHT) + Vector2(4, 4)))


# --- OG fan motion API ------------------------------------------------------

func set_base_z_index(idx: int) -> void:
	_base_z_index = idx
	z_index = idx + (HOVER_Z_BUMP if (_hover_lifted or _selected) else 0)


func set_hover_hit_rect(rect: Rect2) -> void:
	_hover_hit_rect = rect


func get_layout_target_position() -> Vector2:
	return _layout_position


func get_layout_target_rotation() -> float:
	return _layout_rotation


func set_motion_target(target_position: Vector2, target_rotation_degrees: float,
		start_position: Vector2 = Vector2.INF, start_rotation_degrees: float = 0.0) -> void:
	var had_target := _target_valid
	_layout_position = target_position
	_layout_rotation = target_rotation_degrees
	_target_valid = true
	if start_position != Vector2.INF:
		position = start_position
		rotation_degrees = start_rotation_degrees
		_pos_vel = Vector2.ZERO
		_rot_vel = 0.0
	if _dragging or (not had_target and start_position == Vector2.INF):
		_apply_motion_target()
		return
	_motion_active = true
	if _hover_lifted or _selected:
		z_index = _base_z_index + HOVER_Z_BUMP
	set_process(true)


func set_motion_hover_lift(lifted: bool) -> void:
	if _hover_lifted == lifted:
		return
	_hover_lifted = lifted
	if not _target_valid:
		return
	z_index = _base_z_index + (HOVER_Z_BUMP if (_hover_lifted or _selected) else 0)
	_motion_active = true
	set_process(true)


func _apply_motion_target() -> void:
	_motion_active = false
	_hover_lifted = false
	_pos_vel = Vector2.ZERO
	_rot_vel = 0.0
	z_index = _base_z_index + (HOVER_Z_BUMP if _selected else 0)
	position = _layout_position
	rotation_degrees = _layout_rotation
	scale = Vector2.ONE
	set_process(false)


func _process(delta: float) -> void:
	if not _motion_active or not _target_valid:
		set_process(false)
		return
	delta = minf(delta, MAX_DELTA)
	var lifted := (_hover_lifted and _interactive) or _selected
	var target_pos := _layout_position - (Vector2(0.0, HOVER_LIFT_PIXELS) if lifted else Vector2.ZERO)
	var target_rot := _layout_rotation * (HOVER_ROTATION_FACTOR if lifted else 1.0)
	var target_scale := HOVER_SCALE if lifted else Vector2.ONE
	var pos_force := (target_pos - position) * SPRING_STIFFNESS
	_pos_vel += (pos_force - _pos_vel * SPRING_DAMPING) * delta
	position += _pos_vel * delta
	var rot_force := (target_rot - rotation_degrees) * ROT_STIFFNESS
	_rot_vel += (rot_force - _rot_vel * ROT_DAMPING) * delta
	rotation_degrees += _rot_vel * delta
	scale = scale.lerp(target_scale, minf(1.0, delta * 14.0))
	var pos_done := position.distance_to(target_pos) <= POS_EPSILON and _pos_vel.length() <= VEL_EPSILON
	var rot_done := absf(rotation_degrees - target_rot) <= ROT_EPSILON and absf(_rot_vel) <= VEL_EPSILON
	var scale_done := scale.distance_to(target_scale) <= 0.005
	if pos_done and rot_done and scale_done:
		position = target_pos
		rotation_degrees = target_rot
		scale = target_scale
		_pos_vel = Vector2.ZERO
		_rot_vel = 0.0
		_motion_active = false
		set_process(false)


func _has_point(point: Vector2) -> bool:
	if _hover_hit_rect.has_area():
		return _hover_hit_rect.has_point(point)
	return Rect2(Vector2.ZERO, size).has_point(point)


# --- State ------------------------------------------------------------------

func set_selected(selected: bool) -> void:
	if _selected == selected:
		return
	_selected = selected
	if _target_valid:
		z_index = _base_z_index + (HOVER_Z_BUMP if (_hover_lifted or _selected) else 0)
		_motion_active = true
		set_process(true)
	queue_redraw()


func set_interactive(interactive: bool) -> void:
	if _interactive == interactive:
		return
	_interactive = interactive
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if interactive else Control.CURSOR_ARROW
	if not interactive:
		_pressed = false
		if _hovered:
			_hovered = false
			set_motion_hover_lift(false)
			hover_changed.emit(uid, false)
	_update_modulate()
	queue_redraw()


func set_dragging(dragging: bool) -> void:
	if _dragging == dragging:
		return
	_dragging = dragging
	if dragging and _target_valid:
		_apply_motion_target()
	_update_modulate()
	queue_redraw()


func set_draw_alpha(alpha: float) -> void:
	_draw_alpha = alpha
	_update_modulate()


func _update_modulate() -> void:
	var alpha := _draw_alpha
	if _dragging:
		alpha *= 0.35
	elif not _interactive:
		alpha *= 0.78
	modulate = Color(1.0, 1.0, 1.0, alpha)


func _on_mouse_entered() -> void:
	if not _interactive or _dragging:
		return
	_hovered = true
	set_motion_hover_lift(true)
	queue_redraw()
	hover_changed.emit(uid, true)


func _on_mouse_exited() -> void:
	if not _hovered:
		return
	_hovered = false
	set_motion_hover_lift(false)
	queue_redraw()
	hover_changed.emit(uid, false)


func _gui_input(event: InputEvent) -> void:
	if not _interactive:
		return
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed:
				_pressed = true
				_dragging = false
				_press_screen = get_viewport().get_mouse_position()
				accept_event()
			elif _pressed:
				_pressed = false
				var pos := get_viewport().get_mouse_position()
				if _dragging:
					_dragging = false
					_update_modulate()
					drag_ended.emit(uid, pos)
				else:
					clicked.emit(uid)
				accept_event()
		elif button.button_index == MOUSE_BUTTON_RIGHT and button.pressed:
			right_clicked.emit(uid, get_viewport().get_mouse_position())
			accept_event()
	elif event is InputEventMouseMotion:
		if _pressed:
			var pos := get_viewport().get_mouse_position()
			if not _dragging and pos.distance_to(_press_screen) >= DRAG_THRESHOLD:
				_dragging = true
				if _target_valid:
					_apply_motion_target()
				_update_modulate()
				drag_started.emit(uid, pos)
			elif _dragging:
				drag_moved.emit(uid, pos)
			if _dragging:
				accept_event()
