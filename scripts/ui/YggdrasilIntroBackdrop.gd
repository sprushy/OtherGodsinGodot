extends Control

const ART_SIZE := Vector2(1920, 1080)
const MASK_SHADER := preload("res://scripts/ui/YggdrasilSceneMask.gdshader")
const BACKGROUND := preload("res://images/ui/splash/cloud_menu/background.jpg")
const TREE_MASK := preload("res://images/ui/splash/cloud_menu/tree-depth-mask.png")
const FOREGROUND_MIST := preload("res://images/ui/splash/cloud_menu/foreground-mist.png")
const HALL_LIGHT := preload("res://images/ui/splash/cloud_menu/hall-light.png")
const LAVA_LIGHT := preload("res://images/ui/splash/cloud_menu/lava-light.png")
const CANOPY_LIGHT := preload("res://images/ui/splash/cloud_menu/canopy-light.png")
const ROOT_LIGHT := preload("res://images/ui/splash/cloud_menu/root-lava-light.png")
const CLOUD_1 := preload("res://images/ui/splash/cloud_menu/cloud-1.png")
const CLOUD_2 := preload("res://images/ui/splash/cloud_menu/cloud-2.png")
const CLOUD_3 := preload("res://images/ui/splash/cloud_menu/cloud-3.png")
const CLOUD_4 := preload("res://images/ui/splash/cloud_menu/cloud-4.png")
const CLOUD_5 := preload("res://images/ui/splash/cloud_menu/cloud-5.png")
const CLOUD_7 := preload("res://images/ui/splash/cloud_menu/cloud-7.png")
const VENT_MOLTEN := preload("res://images/ui/splash/cloud_menu/vent-molten.png")
const VENT_SMOKE := preload("res://images/ui/splash/cloud_menu/vent-smoke.png")
const VENT_LIGHT := preload("res://images/ui/splash/cloud_menu/vent-reflected-light.png")
const VENT_MASK := preload("res://images/ui/splash/cloud_menu/vent-rock-mask.png")
const VENT_FRAGMENTS := [
	preload("res://images/ui/splash/cloud_menu/vent-fragment-0.png"),
	preload("res://images/ui/splash/cloud_menu/vent-fragment-1.png"),
	preload("res://images/ui/splash/cloud_menu/vent-fragment-2.png"),
	preload("res://images/ui/splash/cloud_menu/vent-fragment-3.png"),
]

# Texture, starting position as a fraction of the canvas, width fraction,
# horizontal speed in reference pixels per second, opacity, and drift phase.
const REAR_CLOUDS := [
	[CLOUD_7, Vector2(0.12, 0.28), 0.20, -4.67, 0.78, 0.4],
	[CLOUD_3, Vector2(0.18, 0.40), 0.16, -4.00, 0.72, 1.3],
	[CLOUD_5, Vector2(0.26, 0.23), 0.14, -3.33, 0.70, 2.1],
	[CLOUD_3, Vector2(0.06, 0.61), 0.22, -4.67, 0.74, 2.9],
	[CLOUD_2, Vector2(0.73, 0.12), 0.28, -4.67, 0.68, 1.8],
	[CLOUD_5, Vector2(0.13, 0.69), 0.13, 6.50, 0.72, 4.3],
	[CLOUD_7, Vector2(0.14, 0.76), 0.18, 6.25, 0.77, 6.0],
]
const FRONT_CLOUDS := [
	[CLOUD_1, Vector2(0.64, 0.11), 0.45, 10.00, 0.96, 0.0],
	[CLOUD_2, Vector2(0.74, 0.48), 0.40, 8.67, 0.94, 1.6],
	[CLOUD_7, Vector2(0.06, 0.52), 0.21, -6.67, 0.88, 2.1],
	[CLOUD_3, Vector2(0.44, 0.70), 0.36, 7.33, 0.88, 3.4],
	[CLOUD_5, Vector2(0.84, 0.35), 0.17, 6.00, 0.84, 5.1],
	[CLOUD_3, Vector2(1.12, 0.62), 0.20, -6.00, 0.84, 7.2],
]
const FOREGROUND_CLOUDS := [
	[CLOUD_3, Vector2(0.04, 0.89), 0.45, -12.00, 0.86, 3.0],
	[CLOUD_2, Vector2(0.66, 0.92), 0.52, 8.67, 0.94, 2.0],
	[CLOUD_5, Vector2(0.90, 0.80), 0.26, 6.67, 0.82, 5.0],
]

var elapsed := 0.0
var _layers: Array[Control] = []
var _split_material: ShaderMaterial

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	size = ART_SIZE
	_add_layer(_draw_splitting_cloud, _make_tree_mask())
	_split_material = _layers.back().material as ShaderMaterial
	_split_material.set_shader_parameter("split_cloud", true)
	_split_material.set_shader_parameter("cloud_texture", CLOUD_4)
	_add_layer(_draw_rear_clouds, _make_tree_mask())
	_add_layer(_draw_root_light)
	_add_layer(_draw_vent, _make_mask(VENT_MASK, Rect2(0, 795, 340, 220)))
	_add_layer(_draw_front_clouds)

func _add_layer(draw_layer: Callable, shader_material: ShaderMaterial = null) -> void:
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Size the layer to the full art so Godot's Control visibility rect stays
	# on-screen when the backdrop is scaled/offset to cover a resized window.
	layer.size = ART_SIZE
	layer.material = shader_material
	add_child(layer)
	layer.draw.connect(draw_layer.bind(layer))
	_layers.append(layer)

func _make_tree_mask() -> ShaderMaterial:
	var shader_material := _make_mask(TREE_MASK, Rect2(Vector2.ZERO, ART_SIZE))
	shader_material.set_shader_parameter("correct_tree_edge", true)
	return shader_material

func _make_mask(texture: Texture2D, area: Rect2) -> ShaderMaterial:
	var shader_material := ShaderMaterial.new()
	shader_material.shader = MASK_SHADER
	shader_material.set_shader_parameter("occlusion_texture", texture)
	shader_material.set_shader_parameter("occlusion_rect", Vector4(area.position.x, area.position.y, area.size.x, area.size.y))
	return shader_material

func _process(delta: float) -> void:
	elapsed += minf(delta, 0.1)
	queue_redraw()
	for layer in _layers:
		layer.queue_redraw()

func _draw() -> void:
	var scene_rect := Rect2(Vector2.ZERO, ART_SIZE)
	draw_texture_rect(BACKGROUND, scene_rect, false)
	draw_texture_rect(HALL_LIGHT, scene_rect, false, _opacity(0.1375 * _pulse(11.0, 0.6)))
	draw_texture_rect(LAVA_LIGHT, scene_rect, false, _opacity(
		0.10 + 0.11 * _pulse(18.0, 1.7) + 0.05 * _pulse(5.5, 0.4) + 0.02 * _pulse(2.2, 2.1)
	))
	draw_texture_rect(CANOPY_LIGHT, scene_rect, false, _opacity(canopy_light()))

func canopy_light() -> float:
	var slow := 0.032 + 0.032 * _pulse(47.0, 0.9)
	var breeze := (0.010 + 0.012 * _pulse(8.5, 1.7)) * (0.35 + 0.65 * _pulse(29.0, 2.3))
	return slow + breeze + 0.004 * _pulse(2.6, 0.4) + 0.003 * _pulse(1.7, 2.1)

func _pulse(period: float, phase: float) -> float:
	return 0.5 + 0.5 * sin(elapsed * TAU / period + phase)

func _opacity(alpha: float) -> Color:
	return Color(1.0, 1.0, 1.0, alpha)

func _cloud_rect(texture: Texture2D, start: Vector2, width_fraction: float, speed: float, phase: float) -> Rect2:
	var width := ART_SIZE.x * width_fraction
	var height := width * texture.get_height() / texture.get_width()
	var span := ART_SIZE.x * 1.12 + width
	var x := fposmod(start.x * ART_SIZE.x + elapsed * speed + width, span) - width
	var bob := 6.0 * sin(elapsed * 0.067 + phase) + 3.0 * sin(elapsed * 0.1809 + phase * 1.6)
	var stretch := Vector2(1.0 + 0.012 * sin(elapsed * 0.0871 + phase * 1.4),
		1.0 + 0.025 * sin(elapsed * 0.134 + phase))
	var center := Vector2(x, start.y * ART_SIZE.y + bob) + Vector2(width, height) * 0.5
	var cloud_size := Vector2(width, height) * stretch
	return Rect2(center - cloud_size * 0.5, cloud_size)

func _draw_clouds(layer: Control, clouds: Array) -> void:
	for cloud: Array in clouds:
		var rect := _cloud_rect(cloud[0], cloud[1], cloud[2], cloud[3], cloud[5])
		layer.draw_texture_rect(cloud[0], rect, false, _opacity(cloud[4]))

func _draw_splitting_cloud(layer: Control) -> void:
	const START := Vector2(0.30, 0.30)
	const WIDTH_FRACTION := 0.26
	const SPEED := 8.67
	var rect := _cloud_rect(CLOUD_4, START, WIDTH_FRACTION, -SPEED, 0.8)
	var width := ART_SIZE.x * WIDTH_FRACTION
	var first_wrap := (START.x * ART_SIZE.x + width) / SPEED
	var cycle := (ART_SIZE.x * 1.12 + width) / SPEED
	var age := elapsed if elapsed < first_wrap else fposmod(elapsed - first_wrap, cycle) - 42.0
	var separated_seconds := maxf(0.0, age - 17.0)
	var acceleration_time := minf(5.0, separated_seconds)
	var left_drift := SPEED * 0.20 * (0.1 * acceleration_time * acceleration_time + maxf(0.0, separated_seconds - 5.0))
	_split_material.set_shader_parameter("cloud_age", age)
	_split_material.set_shader_parameter("left_drift", left_drift)
	_split_material.set_shader_parameter("cloud_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
	layer.draw_rect(Rect2(rect.position - Vector2(left_drift, 0), rect.size + Vector2(left_drift, 0)), _opacity(0.87))

func _draw_rear_clouds(layer: Control) -> void:
	_draw_clouds(layer, REAR_CLOUDS)

func _draw_root_light(layer: Control) -> void:
	var eruption := smoothstep(0.0, 1.2, _vent_age()) * (1.0 - smoothstep(5.8, 8.0, _vent_age()))
	var glow := 0.12 + 0.14 * _pulse(21.0, 2.0) + 0.06 * _pulse(6.0, 0.7) + 0.025 * _pulse(2.5, 1.4)
	layer.draw_texture_rect(ROOT_LIGHT, Rect2(Vector2.ZERO, ART_SIZE), false, _opacity(minf(0.36, glow + 0.10 * eruption)))
	if eruption > 0.0:
		layer.draw_texture_rect(VENT_LIGHT, Rect2(25, 795, 315, 184), false, _opacity(0.60 * eruption))

func _vent_age() -> float:
	return fposmod(elapsed + 14.0, 72.0)

func _draw_vent(layer: Control) -> void:
	var time := _vent_age()
	if time >= 9.2:
		return
	var glow := smoothstep(0.0, 0.85, time) * (1.0 - smoothstep(6.8, 9.2, time))
	layer.draw_texture_rect_region(VENT_MOLTEN, Rect2(54, 944, 112, 42), Rect2(0, 59, 112, 51), _opacity(0.72 * glow))
	for puff in range(5):
		var age := (time - 1.0 - float(puff) * 0.76) / (1.5 + float(puff) * 0.18)
		var opacity := smoothstep(0.0, 0.10, age) * (1.0 - smoothstep(0.34, 1.0, age))
		if opacity <= 0.0:
			continue
		var center := Vector2(118.0 + 14.0 * age + float(puff) * 4.0, 959.0 - 48.0 * age)
		var puff_size := Vector2(48, 21) * (1.0 + age)
		layer.draw_texture_rect(VENT_SMOKE, Rect2(center - puff_size * 0.5, puff_size), false, _opacity(0.27 * opacity))
	for ember in range(18):
		var age := time - (1.2 + float(ember % 7) * 0.13 if ember < 12 else 3.6 + float(ember % 4) * 0.19)
		var opacity := smoothstep(0.0, 0.05, age) * (1.0 - smoothstep(0.6, 1.45, age))
		if opacity <= 0.0:
			continue
		var offset := float(ember % 9) - 4.0
		var center := Vector2(118.0 + offset * (2.0 + age * 10.0), 958.0 - (43.0 + float(ember % 8) * 6.0) * age + 27.0 * age * age)
		var texture: Texture2D = VENT_FRAGMENTS[ember % VENT_FRAGMENTS.size()]
		var ember_size := texture.get_size() * (0.62 - 0.20 * age)
		layer.draw_texture_rect(texture, Rect2(center - ember_size * 0.5, ember_size), false, _opacity(opacity))

func _draw_front_clouds(layer: Control) -> void:
	_draw_clouds(layer, FRONT_CLOUDS)
	var mist_x := ART_SIZE.x * (-0.09 + 0.045 * sin(elapsed * 0.0382))
	layer.draw_texture_rect(FOREGROUND_MIST, Rect2(mist_x, ART_SIZE.y * 0.84 + 4.0 * sin(elapsed * 0.0938), ART_SIZE.x * 1.18, ART_SIZE.y * 0.22), false, _opacity(0.86))
	_draw_clouds(layer, FOREGROUND_CLOUDS)
