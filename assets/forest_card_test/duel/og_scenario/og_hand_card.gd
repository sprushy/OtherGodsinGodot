extends Control
## A 2D hand card using Other Gods' fan spring physics, hover lift,
## midpoint hover hit bands, and faded in-fan drag placeholder.

signal clicked(uid: int)
signal drag_started(uid: int, screen_pos: Vector2)
signal drag_moved(uid: int, screen_pos: Vector2)
signal drag_ended(uid: int, screen_pos: Vector2)
signal right_clicked(uid: int, screen_pos: Vector2)
signal hover_changed(uid: int, entered: bool)

const CARD := preload("res://assets/forest_card_test/duel/other_gods_card/other_gods_card.gd")
const FOREST_CARD_PREVIEW := preload("res://assets/forest_card_test/duel/card_preview_overlay.gd")
const FOREST_CARD_PREVIEW_SHADER := preload("res://assets/forest_card_test/duel/card_preview.gdshader")
const GOLDEN := 1.61803398875
const FACE_WIDTH := 170.0
const FACE_HEIGHT := FACE_WIDTH * GOLDEN
const CARD_SIZE := Vector2(FACE_WIDTH + 6.0, FACE_HEIGHT + 6.0)
const FACE_RESOLUTION := Vector2i(512, 828)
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

var uid := -1
var def_id := ""

var _face: TextureRect
var _viewport: SubViewport
var _preview_overlay: Control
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


func setup(p_uid: int, p_def_id: String, config: Dictionary, details: Resource = null) -> void:
	uid = p_uid
	def_id = p_def_id
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	var card: Node3D = CARD.new()
	CARD.configure_from_face(card, CARD.hud_face_config(config))
	card.set_face_mode(CARD.FaceMode.LIT_BEVEL)
	_viewport = CARD.create_hud_viewport(card, FACE_RESOLUTION)
	add_child(_viewport)
	_face = TextureRect.new()
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_face.texture = _viewport.get_texture()
	_face.position = Vector2((CARD_SIZE.x - FACE_WIDTH) * 0.5, (CARD_SIZE.y - FACE_HEIGHT) * 0.5)
	_face.size = Vector2(FACE_WIDTH, FACE_HEIGHT)
	var shader_mat := ShaderMaterial.new()
	shader_mat.shader = FOREST_CARD_PREVIEW_SHADER
	_face.material = shader_mat
	add_child(_face)
	if details != null:
		_preview_overlay = FOREST_CARD_PREVIEW.new()
		_preview_overlay.badge_scale = FACE_WIDTH / 296.0
		_preview_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_face.add_child(_preview_overlay)
		_preview_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_preview_overlay.show_details(details)
		_preview_overlay.set_preview_controls_visible(false)
		_preview_overlay.torch_updated.connect(func(uv: Vector2, strength: float):
			shader_mat.set_shader_parameter("torch_uv", uv)
			shader_mat.set_shader_parameter("torch_strength", strength))
	CARD.refresh_hud_view(_viewport)


func update_details(details: Resource) -> void:
	if is_instance_valid(_preview_overlay):
		_preview_overlay.show_details(details)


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


func set_dragging(dragging: bool) -> void:
	if _dragging == dragging:
		return
	_dragging = dragging
	if dragging and _target_valid:
		_apply_motion_target()
	_update_modulate()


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
	hover_changed.emit(uid, true)


func _on_mouse_exited() -> void:
	if not _hovered:
		return
	_hovered = false
	set_motion_hover_lift(false)
	hover_changed.emit(uid, false)


# Drag positions come from the event itself. Inside a SubViewport,
# Viewport.get_mouse_position() is derived from the hardware cursor through the
# window/embedder transform rather than from delivered input, so it can
# disagree with the press and motion the control actually received.
func _gui_input(event: InputEvent) -> void:
	if not _interactive:
		return
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed:
				_pressed = true
				_dragging = false
				_press_screen = button.global_position
				accept_event()
			elif _pressed:
				_pressed = false
				if _dragging:
					_dragging = false
					_update_modulate()
					drag_ended.emit(uid, button.global_position)
				else:
					clicked.emit(uid)
				accept_event()
		elif button.button_index == MOUSE_BUTTON_RIGHT and button.pressed:
			right_clicked.emit(uid, button.global_position)
			accept_event()
	elif event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if _pressed:
			var pos := motion.global_position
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
