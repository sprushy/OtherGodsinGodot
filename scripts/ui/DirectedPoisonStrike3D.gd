extends MultiMeshInstance3D
## Pooled board-wide VAT renderer: one draw/material for all simultaneously arriving
## streams. Each instance has its own direction, destination, clock and impact cue.
const SLOTS := preload("res://images/ui/poison/clinging_vat/triangle_slots.res")
const POSITIONS := preload("res://images/ui/poison/clinging_vat/positions.res")
const NORMALS := preload("res://images/ui/poison/clinging_vat/normals.res")
const VENOM_SHADER := preload("res://shaders/directed_venom.gdshader")

const IMPACT_TIME := 0.64
const DURATION := 3.8
const INITIAL_CAPACITY := 64
var _strikes: Array[Dictionary] = []
var _warm_frames := 3


func _ready() -> void:
	var material := ShaderMaterial.new()
	material.shader = VENOM_SHADER
	material.set_shader_parameter("position_vat", POSITIONS)
	material.set_shader_parameter("normal_vat", NORMALS)
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_allocate(INITIAL_CAPACITY)
	multimesh.set_instance_transform(0, Transform3D.IDENTITY)
	multimesh.set_instance_custom_data(0, Color(-1.0, 0.0, 1.0, 0.0))
	multimesh.visible_instance_count = 1


func _allocate(capacity: int) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = SLOTS
	batch.instance_count = capacity
	batch.visible_instance_count = 0
	# All destinations fit inside the Forest board; the CPU vertex buffer is collapsed.
	batch.custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))
	multimesh = batch


func play(origin: Vector3, target: Vector3, card_width: float, impact: Callable = Callable(), follow: Callable = Callable()) -> void:
	var offset := target - origin
	var ground_offset := Vector3(offset.x, 0.0, offset.z)
	var distance := ground_offset.length()
	var direction := ground_offset.normalized() if distance > 0.0001 else Vector3.RIGHT
	var placement := Transform3D(Basis(direction, Vector3.UP, direction.cross(Vector3.UP)), origin)
	_strikes.append({
		"placement": placement, "target": target, "age": 0.0, "distance": distance,
		"scale": card_width / 1.38, "height": offset.y, "impact": impact, "follow": follow,
		"landed": false,
	})
	if _strikes.size() > multimesh.instance_count:
		_allocate(multimesh.instance_count * 2)
	_warm_frames = 0
	# Upload the whole group once in the next process, not once per target in the
	# synchronous rules-resolution loop.
	set_process(true)


func _process(delta: float) -> void:
	if _strikes.is_empty():
		_warm_frames -= 1
		if _warm_frames <= 0:
			multimesh.visible_instance_count = 0
			set_process(false)
		return
	var world_to_local := global_transform.affine_inverse()
	var impacts: Array[Callable] = []
	var output_index := 0
	var read_index := 0
	while read_index < _strikes.size():
		var strike: Dictionary = _strikes[read_index]
		var age := float(strike["age"]) + delta
		strike["age"] = age
		if not bool(strike["landed"]) and age >= IMPACT_TIME:
			strike["landed"] = true
			var cue: Callable = strike["impact"]
			if cue.is_valid():
				impacts.append(cue)
		if age < DURATION:
			var placement: Transform3D = strike["placement"]
			var follow: Callable = strike["follow"]
			if bool(strike["landed"]) and follow.is_valid():
				var new_target: Vector3 = follow.call()
				if new_target != Vector3.INF:
					var old_target: Vector3 = strike["target"]
					placement.origin += new_target - old_target
			multimesh.set_instance_transform(output_index, world_to_local * placement)
			multimesh.set_instance_custom_data(output_index, Color(age, strike["distance"], strike["scale"], strike["height"]))
			_strikes[output_index] = strike
			output_index += 1
		read_index += 1
	_strikes.resize(output_index)
	multimesh.visible_instance_count = output_index
	for cue in impacts:
		cue.call()
	if _strikes.is_empty():
		set_process(false)
