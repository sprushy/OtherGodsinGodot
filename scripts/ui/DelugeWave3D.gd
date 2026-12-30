extends MeshInstance3D
## The Deluge crashing wave for the Forest 3D board. It sweeps across the
## board left-to-right in screen space, carrying away every victim node the
## Forest board has retained for it.

signal wave_finished

const SLOTS := preload("res://images/ui/deluge/triangle_slots.res")
const POSITIONS := preload("res://images/ui/deluge/positions.res")
const NORMALS := preload("res://images/ui/deluge/normals.res")
const WAVE_SHADER := preload("res://shaders/deluge_wave.gdshader")

const FPS := 40.0
const FRAMES := 56
const DURATION := FRAMES / FPS
const TRAVEL_START_X := 0.27
const TRAVEL_END_X := -0.27
const SIM_FRONT_START := -2.166
const SIM_FRONT_END := 4.152
const DEPTH_SCALE := 0.165
const HEIGHT_SCALE := 0.15
const SWEEP_TIME := 0.52
const CARD_HIT_OFFSET := 0.016
# Simulated wave-front X sampled from the baked VAT (one value per frame).
const FRONT_SIM_X := [
	-2.166, -2.031, -1.879, -1.725, -1.567, -1.412, -1.257, -1.100,
	-0.947, -0.796, -0.639, -0.489, -0.301, -0.110, 0.074, 0.261,
	0.449, 0.634, 0.816, 0.996, 1.188, 1.378, 1.564, 1.751,
	1.971, 2.180, 2.387, 2.588, 2.754, 2.904, 3.049, 3.174,
	3.291, 3.404, 3.516, 3.637, 3.805, 3.982, 4.133, 4.152,
	4.152, 4.148, 4.152, 4.152, 4.152, 4.152, 4.152, 4.152,
	4.152, 4.152, 4.152, 4.152, 4.152, 4.152, 4.152, 4.152,
]

var _material: ShaderMaterial
var _elapsed := 0.0
var _current_frame := 0
var _finished_emitted := false
var _victims: Array[Dictionary] = []
var _victim_count := 0


func play() -> void:
	mesh = SLOTS
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-0.34, -0.02, -0.26), Vector3(0.84, 0.38, 0.52))
	_material = ShaderMaterial.new()
	_material.shader = WAVE_SHADER
	_material.set_shader_parameter("position_vat", POSITIONS)
	_material.set_shader_parameter("normal_vat", NORMALS)
	_material.set_shader_parameter("travel_start_x", TRAVEL_START_X)
	_material.set_shader_parameter("travel_end_x", TRAVEL_END_X)
	_material.set_shader_parameter("sim_front_start", SIM_FRONT_START)
	_material.set_shader_parameter("sim_front_end", SIM_FRONT_END)
	_material.set_shader_parameter("depth_scale", DEPTH_SCALE)
	_material.set_shader_parameter("height_scale", HEIGHT_SCALE)
	material_override = _material
	_update_wave_pose()
	set_process(true)


## Hand a board card node to the wave. The card stays put until the crest
## reaches its slot, then it is lifted, tumbled, and pulled under the surge.
func adopt_victim(uid: String, node: Node3D) -> void:
	if node == null or not is_instance_valid(node):
		return
	var hash_value := absi(uid.hash())
	var seed_a := float(hash_value % 997) / 996.0
	var seed_b := float((hash_value / 7) % 991) / 990.0
	var home_position := node.position
	var hit_time := _hit_time_for_x(home_position.x + CARD_HIT_OFFSET) + seed_a * 0.02
	hit_time = maxf(hit_time, _elapsed + 0.015 + float(_victim_count) * 0.024)
	_victim_count += 1
	var spin_sign := 1.0 if (hash_value % 2) == 0 else -1.0
	_victims.append({
		"uid": uid,
		"node": node,
		"home_position": home_position,
		"home_basis": node.basis,
		"hit_time": hit_time,
		"seed_a": seed_a,
		"seed_b": seed_b,
		"tumble": Vector3(2.1 + seed_a * 2.2, 2.6 + seed_b * 2.4, (3.0 + seed_b * 2.2) * spin_sign),
		"drift_z": (seed_a - 0.5) * 0.07,
		"surge": 0.105 + seed_b * 0.06,
		"finished": false,
	})


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= DURATION:
		if not _finished_emitted:
			_finished_emitted = true
			_elapsed = DURATION
			_update_wave_pose()
			_update_victims()
			wave_finished.emit()
		return
	_update_wave_pose()
	_update_victims()


func _update_wave_pose() -> void:
	_current_frame = mini(int(_elapsed * FPS), FRAMES - 1)
	_material.set_shader_parameter("frame_index", _current_frame)
	_material.set_shader_parameter("dissolve", smoothstep(DURATION - 0.22, DURATION - 0.02, _elapsed))
	_material.set_shader_parameter("time", _elapsed)


func _front_local_x_for_frame(frame: int) -> float:
	var clamped_frame := clampi(frame, 0, FRONT_SIM_X.size() - 1)
	var sim_x := float(FRONT_SIM_X[clamped_frame])
	var t := (sim_x - SIM_FRONT_START) / (SIM_FRONT_END - SIM_FRONT_START)
	return lerpf(TRAVEL_START_X, TRAVEL_END_X, t)


func _hit_time_for_x(target_x: float) -> float:
	var previous_x := _front_local_x_for_frame(0)
	for frame in range(1, FRONT_SIM_X.size()):
		var current_x := _front_local_x_for_frame(frame)
		if current_x <= target_x:
			var span := previous_x - current_x
			var fraction := 0.0 if span <= 0.00001 else clampf((previous_x - target_x) / span, 0.0, 1.0)
			return (float(frame - 1) + fraction) / FPS
		previous_x = current_x
	return float(FRONT_SIM_X.size() - 1) / FPS


func _update_victims() -> void:
	var front_x := _front_local_x_for_frame(_current_frame)
	for actor in _victims:
		if bool(actor["finished"]):
			continue
		var node = actor["node"]
		if not is_instance_valid(node):
			actor["finished"] = true
			continue
		var home_position: Vector3 = actor["home_position"]
		var home_basis: Basis = actor["home_basis"]
		var hit_time := float(actor["hit_time"])
		if _elapsed < hit_time:
			# The card shivers as the crest closes on its slot.
			var distance := front_x - (home_position.x + CARD_HIT_OFFSET)
			if distance < 0.075 and distance > -0.02 and _elapsed > 0.05:
				var tension := (1.0 - clampf(distance / 0.075, 0.0, 1.0)) * 0.05
				var seed_a := float(actor["seed_a"])
				var seed_b := float(actor["seed_b"])
				node.basis = home_basis * Basis.from_euler(Vector3(
					sin(_elapsed * 38.0 + seed_a * 6.0) * tension,
					0.0,
					sin(_elapsed * 45.0 + seed_b * 5.0) * tension * 0.7
				))
				node.position = home_position + Vector3(0.0, absf(sin(_elapsed * 31.0)) * tension * 0.015, 0.0)
			continue
		var p := clampf((_elapsed - hit_time) / SWEEP_TIME, 0.0, 1.0)
		var seed_a := float(actor["seed_a"])
		var surge := float(actor["surge"]) * (1.0 - pow(1.0 - p, 2.0)) + p * 0.035
		var lift := sin(p * PI) * (0.036 + seed_a * 0.018) + p * 0.006
		var sink := -p * p * (0.085 + float(actor["seed_b"]) * 0.025)
		var drift_z := float(actor["drift_z"]) * p + sin(p * PI * 1.5 + seed_a * TAU) * 0.012
		node.position = home_position + Vector3(-surge, lift + sink, drift_z)
		var tumble: Vector3 = actor["tumble"]
		node.basis = home_basis * Basis.from_euler(tumble * (p * p * 0.75 + p * 0.25))
		if node.has_method("set_dissolve"):
			node.call("set_dissolve", smoothstep(0.55, 0.98, p))
		if p >= 0.97:
			actor["finished"] = true
			node.visible = false
