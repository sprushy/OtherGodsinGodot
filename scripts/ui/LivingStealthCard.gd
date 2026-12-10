extends Control
## Visual-only placeholder for an UNKNOWN stealthed card. Never pass real card art.
const FACE := preload("res://images/ui/living_stealth/stealth_face_open.png")
const EYE_MASK := preload("res://images/ui/living_stealth/stealth_eye_light_mask.png")
const BREATH_MASK := preload("res://images/ui/living_stealth/stealth_breath_mask.png")
const FACE_SHADER := preload("res://scripts/ui/living_stealth.gdshader")

@export_enum("Original", "Ancient", "Ambiguous") var creature_variant: int = 0

@export var hover_breath_seconds: float = 9.6
@export var idle_breath_seconds: float = 12.0
@export_range(0.0, 2.0) var motion_strength: float = 1.0
@export_range(0.0, 2.0) var light_strength: float = 1.0
@export var blink_min_seconds: float = 10.0
@export var blink_max_seconds: float = 16.0
@export var blink_close_seconds: float = 0.72
@export var blink_hold_seconds: float = 0.28
@export var blink_open_seconds: float = 0.90
@export var animate_idle: bool = true
@export_range(0.0, 4.0) var fog_breath_strength: float = 2.8
var _fog_breath := Vector3.ZERO
@export var external_cursor: bool = false
@export var soften_existing_fog: bool = false
@export_range(0.0, 0.2) var hover_fog_reduction: float = 0.06

var _art: TextureRect
var _material: ShaderMaterial
var _rng := RandomNumberGenerator.new()
var _hover := 0.0
var _phase := 0.0
var _elapsed := 0.0
var _blink_wait := 0.0
var _blink_time := -1.0
var _openness := 1.0
var _external_position := Vector2.INF
var _was_inside := false
var _fog: Control
var _fog_baseline := 0.42
var _fog_written := false
var _preserve_fog_state := false

func _ready() -> void:
	add_to_group("living_stealth_faces")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_rng.randomize()
	_phase = _rng.randf_range(0.0, TAU)
	_schedule_blink()
	_art = TextureRect.new()
	_art.name = "LivingFace"
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_SCALE
	var face_texture: Texture2D = FACE
	var eye_texture: Texture2D = EYE_MASK
	var breath_texture: Texture2D = BREATH_MASK
	var shader: Shader = FACE_SHADER
	if creature_variant != 0:
		var prefix := "ancient" if creature_variant == 1 else "ambiguous"
		face_texture = load("res://images/ui/living_stealth/%s_face.png" % prefix) as Texture2D
		eye_texture = load("res://images/ui/living_stealth/%s_eyes.png" % prefix) as Texture2D
		breath_texture = load("res://images/ui/living_stealth/%s_breath.png" % prefix) as Texture2D
		shader = load("res://scripts/ui/stealth_%s.gdshader" % prefix) as Shader
		hover_breath_seconds = 11.6
		idle_breath_seconds = 13.5
		fog_breath_strength = 3.4
		motion_strength = 1.10
		light_strength = 1.05
	_art.texture = face_texture
	_material = ShaderMaterial.new() # per-card, never share mutable uniforms
	_material.shader = shader
	_material.set_shader_parameter("eye_mask", eye_texture)
	_material.set_shader_parameter("breath_mask", breath_texture)
	_art.material = _material
	add_child(_art)
	_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visibility_changed.connect(_on_visibility_changed)

func set_external_cursor_global(game_viewport_position: Vector2) -> void:
	# Same coordinate space as get_global_rect() and Main3D's mapped fog cursor.
	external_cursor = true
	_external_position = game_viewport_position

func use_local_cursor() -> void:
	external_cursor = false
	_external_position = Vector2.INF

func set_fog_overlay(overlay: Control) -> void:
	if _fog == overlay and is_instance_valid(_fog):
		# Same overlay (zone refreshed but this face was preserved); do not
		# zero the breath or the fog visibly snaps.
		return
	_restore_fog()
	_fog = overlay
	if is_instance_valid(_fog):
		_fog_baseline = float(_fog.get("fog_alpha"))

func begin_reparent_preserving_fog() -> void:
	_preserve_fog_state = true

func end_reparent_preserving_fog() -> void:
	_preserve_fog_state = false

func get_fog_breath() -> Vector3:
	return _fog_breath if is_visible_in_tree() else Vector3.ZERO

func get_fog_muzzle_global() -> Vector2:
	return get_global_transform() * (size * Vector2(0.5, 0.61 if creature_variant != 0 else 0.63))

func _restore_fog() -> void:
	if is_instance_valid(_fog) and _fog.has_method("set_creature_breath"):
		_fog.call("set_creature_breath", Vector3.ZERO)
	if _fog_written and is_instance_valid(_fog):
		_fog.set("fog_alpha", _fog_baseline)
	_fog_written = false

func _exit_tree() -> void:
	if _preserve_fog_state:
		return
	_restore_fog()

func _on_visibility_changed() -> void:
	if _preserve_fog_state:
		return
	if not is_visible_in_tree():
		_hover = 0.0
		_fog_breath = Vector3.ZERO
		_external_position = Vector2.INF
		_restore_fog()

func _schedule_blink() -> void:
	_blink_wait = _rng.randf_range(maxf(0.25, blink_min_seconds), maxf(blink_min_seconds, blink_max_seconds))

func exhale_now() -> void:
	_phase = 0.0

func blink_now() -> void:
	if _blink_time < 0.0:
		_blink_time = 0.0

func _update_blink(delta: float) -> void:
	if _blink_time < 0.0:
		if _hover > 0.22:
			_blink_wait -= delta
			if _blink_wait <= 0.0:
				_blink_time = 0.0
		return
	_blink_time += delta
	var close_time := maxf(0.05, blink_close_seconds)
	var hold_time := maxf(0.0, blink_hold_seconds)
	var open_time := maxf(0.05, blink_open_seconds)
	if _blink_time < close_time:
		_openness = 1.0 - smoothstep(0.0, close_time, _blink_time)
	elif _blink_time < close_time + hold_time:
		_openness = 0.0
	elif _blink_time < close_time + hold_time + open_time:
		_openness = smoothstep(0.0, open_time, _blink_time-close_time-hold_time)
	else:
		_openness = 1.0
		_blink_time = -1.0
		_schedule_blink()

func _process(delta: float) -> void:
	if not is_visible_in_tree() or _material == null:
		return
	var inside := false
	if external_cursor:
		inside = _external_position != Vector2.INF and get_global_rect().has_point(_external_position)
	else:
		inside = Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position())
	if inside and not _was_inside:
		blink_now()
	_was_inside = inside
	_hover = lerpf(_hover, 1.0 if inside else 0.0, 1.0-exp(-delta*3.0))
	_elapsed += delta
	# Exhale runs on its own idle cycle; not tied to mouse entry.
	var period := maxf(0.4, idle_breath_seconds)
	_phase = fposmod(_phase + delta*TAU/period, TAU) # continuous phase, no jump on hover
	var activity := (0.25 if animate_idle else 0.0)
	var breath := (0.72*sin(_phase)+0.28*sin(_phase-0.48))*activity*motion_strength
	# Gradual outward push, followed by a longer, passive return.
	# The fog's own drift continues; no inward suction or condensation.
	var cycle := fposmod(_phase, TAU) / TAU
	var rise := smoothstep(0.0, 0.20, cycle)
	var settle := 1.0 - smoothstep(0.34, 0.68, cycle)
	var power := fog_breath_strength
	var flow := rise * settle * power
	var ember := clampf(flow / 3.4, 0.0, 1.0) if creature_variant != 0 else 0.0
	_fog_breath = Vector3(flow, ember, 0.0)
	if creature_variant != 0:
		_material.set_shader_parameter("ember", ember)
	var pulse := 0.55+0.29*sin(_phase-0.40)+0.12*sin(_elapsed*0.71+1.6)
	_update_blink(delta)
	_material.set_shader_parameter("breath", breath)
	_material.set_shader_parameter("drift", sin(_elapsed*0.47)*activity*motion_strength)
	_material.set_shader_parameter("eye_open", _openness)
	_material.set_shader_parameter("eye_light", (0.10+_hover*(0.30+0.65*pulse))*light_strength)
	_material.set_shader_parameter("ambient_light", (0.04+_hover*(0.06+0.18*pulse))*(0.9 if creature_variant != 0 else light_strength))
	_material.set_shader_parameter("awareness", _hover)
	if soften_existing_fog and is_instance_valid(_fog):
		_fog.set("fog_alpha", maxf(0.0, _fog_baseline-hover_fog_reduction*_hover))
		_fog_written = true
	else:
		if _fog_written and is_instance_valid(_fog):
			_fog.set("fog_alpha", _fog_baseline)
		_fog_written = false
	if is_instance_valid(_fog) and _fog.has_method("set_creature_breath"):
		var fog_rect := _fog.get_global_rect()
		if fog_rect.has_area():
			var muzzle := (get_fog_muzzle_global() - fog_rect.position) / fog_rect.size
			_fog.call("set_creature_breath", _fog_breath, muzzle)
