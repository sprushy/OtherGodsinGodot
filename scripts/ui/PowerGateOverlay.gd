class_name PowerGateOverlay
extends Control
## Cultural power gate for face-down powers, ported from the gate packs'
## animation.js (shared by the Sumerian, Norse, Celtic, Tian, Nahuatl, Olympic
## and Neutral packs).
##   idle  : sealed stone, inverted symbol wheel, gently pulsing rim.
##   unlock: the packs' opening sequence at double speed, drawn over the real
##           power art that sits behind it in the zone.

signal finished

const UNLOCK_PLAYBACK_SPEED := 2.0
const UNLOCK_DURATION := 5.10 / UNLOCK_PLAYBACK_SPEED
const ALIGN := 2.30
const CRACK := 2.47
const CRACK_END := 2.95
const RELEASE := 3.13
const LIGHT_SHADER := preload("res://scripts/ui/power_gate_light.gdshader")
const RING_SHADER := preload("res://scripts/ui/power_gate_ring.gdshader")
const HALO_SHADER := preload("res://scripts/ui/power_gate_halo.gdshader")

static var _texture_cache: Dictionary = {}
# uid -> {"face_down": bool, "tick": int}. Static on purpose: the board's zone
# UIs are rebuilt wholesale on mana changes (and unlocking spends mana), so the
# face-down -> face-up transition cannot live on a BoardZoneUI instance.
static var _power_state_by_uid: Dictionary = {}
# uid -> unlock start time in msec, for the duration of the opening sequence.
static var _unlock_started_msec: Dictionary = {}

@export var asset_dir: String = "res://images/ui/power_gates/neutral"
@export var animate_idle: bool = true
@export_range(0.0, 1.0) var base_alpha: float = 1.0
@export_range(0.0, 1.0) var hover_alpha: float = 1.0
@export var hovered: bool = false

var _layout: Dictionary = {}
var _layers: Array = []
var _center := Vector2(0.5, 0.4778)
var _textures: Dictionary = {}
var _time := 0.0
var _clock := 0.0
var _playing := false
var _hover_blend := 0.0
var _idle_accum := 0.0
var _drawn_layer_count := 0
var _crack := 0.0
var _lit := 0.0
var _charge := 0.0
var _pulse := 0.5
var _has_halo_energy := false
var _glow: ColorRect = null
var _ring: ColorRect = null
var _stone: Control = null
var _emissive: Control = null
var _rim: Control = null
var _halo: ColorRect = null


class GatePart extends Control:
	var gate: PowerGateOverlay = null
	var part: String = "stone"

	func _draw() -> void:
		if gate != null:
			gate.draw_part(self, part)


static func track_power_state(power: Card) -> void:
	if power == null or not ("uid" in power):
		return
	var uid := str(power.uid)
	if uid.is_empty():
		return
	var now := Time.get_ticks_msec()
	var previous = _power_state_by_uid.get(uid)
	_power_state_by_uid[uid] = {"face_down": power.is_face_down, "tick": now}
	if previous is Dictionary and bool(previous.get("face_down", false)) and not power.is_face_down:
		_unlock_started_msec[uid] = now
	if _power_state_by_uid.size() > 64:
		for stale_uid in _power_state_by_uid.keys():
			if now - int(_power_state_by_uid[stale_uid].get("tick", now)) > 60000:
				_power_state_by_uid.erase(stale_uid)


static func get_unlock_elapsed(uid: String) -> float:
	if not _unlock_started_msec.has(uid):
		return -1.0
	var elapsed := float(Time.get_ticks_msec() - int(_unlock_started_msec[uid])) / 1000.0
	if elapsed >= UNLOCK_DURATION:
		_unlock_started_msec.erase(uid)
		return -1.0
	return elapsed


static func reset_unlock_tracking() -> void:
	_power_state_by_uid.clear()
	_unlock_started_msec.clear()


static func _load_texture(dir: String, tex_name: String) -> Texture2D:
	var path := dir.path_join(tex_name + ".webp")
	if not ResourceLoader.exists(path):
		path = dir.path_join(tex_name + ".png")
	if _texture_cache.has(path):
		return _texture_cache[path]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = ResourceLoader.load(path) as Texture2D
	_texture_cache[path] = tex
	return tex


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	resized.connect(_redraw)
	_load_layout()
	_build_parts()
	_clock = randf() * 100.0
	_update_shaders()
	_redraw()


func _load_layout() -> void:
	var path := asset_dir.path_join("layout.json")
	if FileAccess.file_exists(path):
		var file := FileAccess.open(path, FileAccess.READ)
		if file != null:
			var parsed = JSON.parse_string(file.get_as_text())
			file.close()
			if parsed is Dictionary:
				_layout = parsed
	_layers = _layout.get("layers", [])
	var center = _layout.get("center", [0.5, 0.4778])
	if center is Array and center.size() >= 2:
		_center = Vector2(float(center[0]), float(center[1]))


func _tex(tex_name: String) -> Texture2D:
	if _textures.has(tex_name):
		return _textures[tex_name]
	var tex := _load_texture(asset_dir, tex_name)
	_textures[tex_name] = tex
	return tex


func _make_shader_rect(shader: Shader) -> ColorRect:
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.color = Color.WHITE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var rect_material := ShaderMaterial.new()
	rect_material.shader = shader
	rect.material = rect_material
	add_child(rect)
	return rect


func _build_parts() -> void:
	# Draw order follows animation.js: light behind the stone, then the stone
	# layers, their emissive maps, and finally the rim and travelling halo.
	_glow = _make_shader_rect(LIGHT_SHADER)
	_ring = _make_shader_rect(RING_SHADER)
	_stone = GatePart.new()
	_stone.gate = self
	_stone.part = "stone"
	_add_part(_stone)
	_emissive = GatePart.new()
	_emissive.gate = self
	_emissive.part = "emissive"
	var add_material := CanvasItemMaterial.new()
	add_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_emissive.material = add_material
	_add_part(_emissive)
	_rim = GatePart.new()
	_rim.gate = self
	_rim.part = "rim"
	_add_part(_rim)
	_halo = _make_shader_rect(HALO_SHADER)
	var energy := _tex("veil_energy")
	_has_halo_energy = energy != null
	if _has_halo_energy:
		(_halo.material as ShaderMaterial).set_shader_parameter("energy_tex", energy)


func _add_part(part: Control) -> void:
	part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(part)
	part.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _redraw() -> void:
	for node in [_stone, _emissive, _rim]:
		if node != null and is_instance_valid(node):
			node.queue_redraw()


func play_unlock(start_time: float = 0.0) -> void:
	_playing = true
	_time = clampf(start_time, 0.0, UNLOCK_DURATION)
	hovered = false
	_update_shaders()
	_redraw()


func is_playing() -> bool:
	return _playing


func get_play_time() -> float:
	return _time


func get_drawn_layer_count() -> int:
	return _drawn_layer_count

func get_loaded_layer_count() -> int:
	var count := 0
	for layer in _layers:
		if _tex(str(layer.get("name", ""))) != null:
			count += 1
	return count


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_clock = fmod(_clock + delta, 1000.0)
	_hover_blend = lerpf(_hover_blend, 1.0 if hovered else 0.0, 1.0 - exp(-delta * 9.0))
	modulate.a = lerpf(base_alpha, hover_alpha, _hover_blend)
	if _playing:
		_time = minf(UNLOCK_DURATION, _time + delta)
		_update_shaders()
		_redraw()
		if _time >= UNLOCK_DURATION:
			_playing = false
			finished.emit()
			queue_free()
	elif animate_idle:
		# Rest state: the rim keeps pulsing; 30 fps is plenty for it.
		_idle_accum += delta
		if _idle_accum >= 1.0 / 30.0:
			_idle_accum = 0.0
			_update_shaders()
			_rim.queue_redraw()


func _update_shaders() -> void:
	var t := _time * UNLOCK_PLAYBACK_SPEED
	var aspect := size.x / maxf(size.y, 1.0)
	var center := _center
	_crack = _ease(CRACK, CRACK_END, t)
	_charge = _smooth(0.08, 1.32, t)
	_pulse = 0.5 + 0.5 * sin(_clock * 1.35)
	_lit = _crack * (1.0 - _smooth(3.84, 4.53, t)) if _playing and t >= CRACK else 0.0

	var show_light := _lit > 0.0
	_glow.visible = show_light
	_ring.visible = show_light
	if show_light:
		var surge: float = _lit * (0.90 + 0.10 * sin(_clock * 9.5)) * (1.0 - 0.38 * _smooth(3.55, 4.10, t))
		var glow_material := _glow.material as ShaderMaterial
		glow_material.set_shader_parameter("center", center)
		glow_material.set_shader_parameter("surge", surge)
		glow_material.set_shader_parameter("aspect", aspect)
		var ring_material := _ring.material as ShaderMaterial
		ring_material.set_shader_parameter("center", center)
		ring_material.set_shader_parameter("surge", surge)
		ring_material.set_shader_parameter("ring_alpha", 1.0 - _smooth(3.43, 3.98, t))
		ring_material.set_shader_parameter("aspect", aspect)

	var vanish := 1.0 - _smooth(3.55, 4.68, t)
	_halo.visible = vanish > 0.0 and _has_halo_energy
	if _halo.visible:
		var intensity: float = vanish * (0.035 + 0.035 * _pulse + _charge * (0.48 + 0.15 * sin(_clock * 3.4)))
		var halo_material := _halo.material as ShaderMaterial
		halo_material.set_shader_parameter("center", center)
		halo_material.set_shader_parameter("clock", _clock)
		halo_material.set_shader_parameter("charge", _charge)
		halo_material.set_shader_parameter("intensity", intensity)
		halo_material.set_shader_parameter("aspect", aspect)


func draw_part(canvas: CanvasItem, part: String) -> void:
	var t := _time * UNLOCK_PLAYBACK_SPEED
	var w := size.x
	var h := size.y
	if w <= 0.0 or h <= 0.0:
		return
	var full := Rect2(Vector2.ZERO, Vector2(w, h))
	match part:
		"stone":
			_drawn_layer_count = 0
			if t < CRACK:
				_draw_tex(canvas, _tex("gate_sealed"), full, 1.0)
				if t < ALIGN:
					var pivot := Vector2(_center.x * w, _center.y * h)
					var ring_tex := _tex("symbol_ring")
					if ring_tex != null:
						var angle: float = PI * (1.0 - _ease(0.08, ALIGN, t))
						canvas.draw_set_transform(pivot, angle, Vector2.ONE)
						_draw_tex(canvas, ring_tex, Rect2(-pivot, full.size), 1.0)
						canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
					for layer in _layers:
						var layer_name := str(layer.get("name", ""))
						if layer_name.begins_with("bolt_") or layer_name == "lock":
							_draw_layer_stone(canvas, layer, t)
			else:
				for layer in _layers:
					_draw_layer_stone(canvas, layer, t)
		"emissive":
			if t >= CRACK:
				var light := 0.24 * _lit
				for layer in _layers:
					_draw_layer_emissive(canvas, layer, t, light)
		"rim":
			if t < CRACK:
				_draw_tex(canvas, _tex("veil_idle"), full, 1.0)
				var veil_alpha: float = clampf(
					_charge * (0.84 + 0.13 * sin(_clock * 5.1)) + (1.0 - _charge) * (0.04 + 0.055 * _pulse),
					0.0,
					1.0
				)
				_draw_tex(canvas, _tex("veil"), full, veil_alpha)


func _draw_tex(canvas: CanvasItem, tex: Texture2D, rect: Rect2, alpha: float) -> void:
	if tex == null or alpha <= 0.001 or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	canvas.draw_texture_rect(tex, rect, false, Color(1.0, 1.0, 1.0, clampf(alpha, 0.0, 1.0)))


func _draw_layer_stone(canvas: CanvasItem, layer: Dictionary, t: float) -> void:
	var layer_name := str(layer.get("name", ""))
	var pose := _pose(layer_name, t)
	if float(pose.alpha) < 0.001:
		return
	var rect := _layer_rect(layer, pose)
	var normal := _tex(layer_name)
	var sealed := _tex(layer_name + "_sealed")
	_draw_tex(canvas, sealed if sealed != null else normal, rect, float(pose.alpha))
	if sealed != null and _crack > 0.0:
		_draw_tex(canvas, normal, rect, float(pose.alpha) * _crack)
	_drawn_layer_count += 1


func _draw_layer_emissive(canvas: CanvasItem, layer: Dictionary, t: float, light: float) -> void:
	var layer_name := str(layer.get("name", ""))
	var pose := _pose(layer_name, t)
	var alpha := float(pose.alpha)
	if alpha < 0.001:
		return
	var rect := _layer_rect(layer, pose)
	var sealed := _tex(layer_name + "_sealed")
	if light > 0.0:
		var glow := _tex(layer_name + "_glow")
		if glow != null:
			_draw_tex(canvas, glow, rect, alpha * light * (_crack if sealed != null else 1.0))
	var opening_light := _tex(layer_name + "_opening_light")
	if opening_light != null and _crack > 0.0:
		var opening_alpha: float = alpha * _crack * (1.0 - _smooth(4.02, 4.76, t)) * (0.76 + 0.08 * sin(t * 11.0))
		_draw_tex(canvas, opening_light, rect, opening_alpha)


func _layer_rect(layer: Dictionary, pose: Dictionary) -> Rect2:
	var w := size.x
	var h := size.y
	var pose_scale := float(pose.scale)
	var lx := float(layer.get("x", 0.0))
	var ly := float(layer.get("y", 0.0))
	var x := (_center.x + (lx - _center.x) * pose_scale + float(pose.dx)) * w
	var y := (_center.y + (ly - _center.y) * pose_scale + float(pose.dy)) * h
	return Rect2(x, y, float(layer.get("w", 1.0)) * w * pose_scale, float(layer.get("h", 1.0)) * h * pose_scale)


func _pose(layer_name: String, t: float) -> Dictionary:
	var dx := 0.0
	var dy := 0.0
	var pose_scale := 1.0
	var alpha := 1.0
	var crack := _ease(CRACK, CRACK_END, t)
	var p := _ease(3.55, 4.87, t)
	var q := _ease(3.25, 4.09, t)
	var m := _ease(RELEASE, 3.60, t)
	if layer_name == "veil":
		alpha = 1.0 - _smooth(3.55, 4.68, t)
	if layer_name.begins_with("panel_"):
		var suffix := layer_name.substr(layer_name.length() - 2, 2)
		var z := crack * 0.009 + p * 0.63
		dx = -z if suffix.substr(1, 1) == "w" else z
		dy = -z if suffix.substr(0, 1) == "n" else z
	if layer_name.begins_with("bolt_"):
		var side := layer_name.substr(layer_name.length() - 1, 1)
		var z2 := q * 0.77
		dx = -z2 if side == "w" else (z2 if side == "e" else 0.0)
		dy = -z2 if side == "n" else (z2 if side == "s" else 0.0)
	if layer_name == "lock":
		pose_scale = 1.0 - m * 0.28
		alpha = 1.0 - _smooth(3.28, 3.60, t)
	return {"dx": dx, "dy": dy, "scale": pose_scale, "alpha": alpha}


func _smooth(a: float, b: float, t: float) -> float:
	if b <= a:
		return 1.0 if t >= b else 0.0
	var x := clampf((t - a) / (b - a), 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


func _ease(a: float, b: float, t: float) -> float:
	if b <= a:
		return 1.0 if t >= b else 0.0
	var x := clampf((t - a) / (b - a), 0.0, 1.0)
	return x * x * x * (x * (6.0 * x - 15.0) + 10.0)
