extends Control
## Layer-by-layer port of the supplied 960x960 gate animation. No video decoder
## or baked background. Each piece stays within the original padded canvas.
signal opened
signal activated(power_name: String)
const CIRCLE_SHADER := preload("res://assets/forest_card_test/duel/player_panel/circle_art.gdshader")
const DURATION := 5.10
const ALIGN := 2.30
const CRACK := 2.47
const CRACK_END := 2.95
const RELEASE := 3.13
const GOLD := Color("#c09a55")
var power_name := ""
var culture := ""
var _art: TextureRect
var _textures: Dictionary = {}
var _layout: Dictionary
var _layers: Array
var _center := Vector2(0.5, 0.483333)
var _radius := 0.355
var _canvas_scale := 1.0
var _clock := 0.0
var _time := 0.0
var _playing := false
var _hover := false
var _accent := Color("#8fe58c")
var _radial: GradientTexture2D
var _cost_style: StyleBoxFlat
var cost := "":
	set(value):
		cost = value
		queue_redraw()


func configure(kind: String, title: String, texture: Texture2D, accent: Color) -> void:
	culture = kind
	power_name = title
	_accent = accent
	var dir := "res://assets/forest_card_test/duel/player_panel/gates/" + culture + "/"
	if not FileAccess.file_exists(dir + "layout.json"):
		dir = "res://images/ui/power_gates/" + culture + "/"
	_textures.clear()
	if _art != null:
		remove_child(_art)
		_art.queue_free()
	_layout = JSON.parse_string(FileAccess.get_file_as_string(dir + "layout.json"))
	_layers = _layout["layers"]
	_center = Vector2(_layout["center"][0], _layout["center"][1])
	_canvas_scale = 1.0 if _layout.has("gate_radius") else 0.75
	_radius = float(_layout.get("gate_radius", 0.355))
	if _canvas_scale < 1.0:
		_center = Vector2(0.5, 0.483333)
		for layer in _layers:
			layer["x"] = 0.125 + float(layer["x"]) * _canvas_scale
			layer["y"] = 0.125 + float(layer["y"]) * _canvas_scale
			layer["w"] = float(layer["w"]) * _canvas_scale
			layer["h"] = float(layer["h"]) * _canvas_scale

	for base_name in ["gate_sealed", "symbol_ring", "veil_idle", "veil", "veil_energy"]:
		_load_tex(dir, base_name)
	for layer in _layers:
		var layer_name: String = layer["name"]
		for suffix in ["", "_sealed", "_glow", "_opening_light"]:
			_load_tex(dir, layer_name + suffix)
	_art = TextureRect.new()
	_art.name = "PowerArtwork"
	_art.texture = texture
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_SCALE
	_art.mouse_filter = MOUSE_FILTER_IGNORE
	_art.show_behind_parent = true
	var art_material := ShaderMaterial.new()
	art_material.shader = CIRCLE_SHADER

	_art.material = art_material
	add_child(_art)
	set_art(texture)
	_art.hide()
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(accent.lerp(Color.WHITE, 0.62), 0.95), Color(accent, 0.62), Color(accent, 0.0)])
	gradient.offsets = PackedFloat32Array([0.0, 0.48, 1.0])
	_radial = GradientTexture2D.new()
	_radial.gradient = gradient
	_radial.fill = GradientTexture2D.FILL_RADIAL
	_radial.fill_from = Vector2(0.5, 0.5)
	_radial.fill_to = Vector2(1.0, 0.5)
	_radial.width = 256
	_radial.height = 256
	mouse_filter = MOUSE_FILTER_STOP
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	tooltip_text = ""
	if not resized.is_connected(_resize_art):
		mouse_entered.connect(func(): _hover = true; queue_redraw())
		mouse_exited.connect(func(): _hover = false; queue_redraw())
		resized.connect(_resize_art)
	_resize_art()
	reset_gate()

func set_art(texture: Texture2D) -> void:
	_art.texture = texture
	if texture != null:
		var art_size := texture.get_size()
		var narrow := minf(art_size.x, art_size.y)
		_art.material.set_shader_parameter("crop_scale", Vector2(narrow / art_size.x, narrow / art_size.y))

func is_opening_or_open() -> bool:
	return _playing or _time >= DURATION

func _load_tex(dir: String, tex_name: String) -> void:
	var path := dir + tex_name + ".webp"
	if ResourceLoader.exists(path) and not _textures.has(tex_name):
		_textures[tex_name] = load(path)

func _resize_art() -> void:
	if _art == null:
		return
	var radius := size.x * _radius
	_art.position = size * _center - Vector2.ONE * radius
	_art.size = Vector2.ONE * radius * 2.0
	queue_redraw()

func _has_point(point: Vector2) -> bool:
	return point.distance_to(size * _center) <= size.x * 0.43

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		activated.emit(power_name)
		accept_event()

func open_gate() -> void:
	if _playing or _time >= DURATION:
		return
	_time = 0.0
	_playing = true
	tooltip_text = ""

func reset_gate() -> void:
	_playing = false
	_time = 0.0
	_art.hide()
	tooltip_text = ""
	queue_redraw()

func preview_time(t: float) -> void:
	_time = clampf(t, 0.0, DURATION)
	_playing = false
	_art.visible = _time >= CRACK
	queue_redraw()

func _process(delta: float) -> void:
	_clock += delta
	if _playing:
		_time = minf(_time + delta, DURATION)
		_art.visible = _time >= CRACK
		if _time >= DURATION:
			_playing = false
			tooltip_text = ""
			queue_redraw()
			opened.emit()
	if _time < DURATION or _hover:
		queue_redraw()

func _smooth(a: float, b: float, t: float) -> float:
	var x := clampf((t - a) / (b - a), 0.0, 1.0)
	return x*x*(3.0 - 2.0*x)

func _ease(a: float, b: float, t: float) -> float:
	var x := clampf((t - a) / (b - a), 0.0, 1.0)
	return x*x*x*(x*(6.0*x - 15.0) + 10.0)

func _paint(key: String, rect: Rect2, opacity := 1.0) -> void:
	if opacity <= 0.001 or not _textures.has(key):
		return
	var tint := Color(1, 1, 1, opacity)
	if _canvas_scale < 1.0 and (key == "gate_sealed" or key.begins_with("veil")):
		# Legacy full-canvas textures have opaque black pixels in their corners.
		# Sample the original circular art only, matching the padded Forest rim.
		var uv_center := Vector2(_layout["center"][0], _layout["center"][1])
		var uv_radius := _radius / _canvas_scale
		var points := PackedVector2Array()
		var uvs := PackedVector2Array()
		for i in range(96):
			var uv := uv_center + Vector2.from_angle(TAU * float(i) / 96.0) * uv_radius
			uvs.append(uv)
			points.append(rect.position + uv * rect.size)
		draw_polygon(points, PackedColorArray([tint]), uvs, _textures[key])
	else:
		draw_texture_rect(_textures[key], rect, false, tint)

func _paint_layer(layer: Dictionary, t: float, light: float, crack: float) -> void:
	var n: String = layer["name"]
	var origin := Vector2(layer["x"], layer["y"])
	var extent := Vector2(layer["w"], layer["h"])
	var d := Vector2.ZERO
	var zoom := 1.0
	var alpha := 1.0
	if n == "veil":
		alpha = 1.0 - _smooth(3.55,4.68,t)
	elif n.begins_with("panel_"):
		var z := _ease(CRACK,CRACK_END,t)*0.009 + _ease(3.55,4.87,t)*0.63
		d = Vector2(-z if n.ends_with("w") else z, -z if n.substr(6,1) == "n" else z)
	elif n.begins_with("bolt_"):
		var z := _ease(3.25,4.09,t)*0.77
		d = Vector2(-z if n.ends_with("w") else z if n.ends_with("e") else 0.0, -z if n.ends_with("n") else z if n.ends_with("s") else 0.0)
	elif n == "lock":
		zoom = 1.0 - _ease(RELEASE,3.60,t)*0.28
		alpha = 1.0 - _smooth(3.28,3.60,t)
	if n.begins_with("panel_") or n.begins_with("bolt_"):
		var bolt := n.begins_with("bolt_")
		var amp := 0.77 if bolt else 0.639
		var distance := Vector2(origin.x - 0.015 if d.x < 0 else 1.0 - origin.x - extent.x - 0.015, origin.y - 0.015 if d.y < 0 else 1.0 - origin.y - extent.y - 0.015)
		d = d * distance.max(Vector2.ZERO) / amp
		alpha *= 1.0 - _smooth(3.58 if bolt else 3.88, 4.12 if bolt else 4.75, t)
	var box := Rect2((_center + (origin - _center) * zoom + d) * size, extent * size * zoom)
	var sealed := n + "_sealed"
	_paint(sealed if _textures.has(sealed) else n, box, alpha)
	if _textures.has(sealed):
		_paint(n, box, alpha * crack)
	_paint(n + "_glow", box, alpha * light * crack)
	_paint(n + "_opening_light", box, alpha * crack * (1.0 - _smooth(4.02,4.76,t)) * (0.76 + 0.08*sin(t*11.0)))

func _draw() -> void:
	if _textures.is_empty():
		return
	var c := size * _center
	var r := size.x * _radius
	var full := Rect2(size * (1.0 - _canvas_scale) * 0.5, size * _canvas_scale)
	# Permanent socket, distinct from the gate's movable metal.
	for i in range(7, 0, -1):
		draw_arc(c + Vector2(0, 2), r + i * 0.85, 0.0, TAU, 96, Color(0.015,0.017,0.016,0.12), 2.0, true)
	draw_arc(c, r + 4.0, 0.0, TAU, 96, Color("#241d14"), 10.0, true)
	draw_arc(c, r + 3.4, 0.0, TAU, 96, GOLD.darkened(0.28), 4.8, true)
	draw_arc(c, r + 4.0, PI*0.98, PI*1.94, 70, GOLD.lightened(0.22), 1.35, true)
	draw_arc(c, r + 0.4, 0.0, TAU, 96, Color("#080b09"), 1.5, true)
	if _time >= DURATION:
		if _hover:
			draw_arc(c, r + 3.5, 0, TAU, 96, Color(_accent,0.7), 2.0, true)
		_draw_cost(c, r)
		return
	var pulse := 0.5 + 0.5*sin(_clock*1.35)
	var charge := _smooth(0.08,1.32,_time)
	if _time < CRACK:
		_paint("gate_sealed",full)
		if _time < ALIGN:
			draw_set_transform(c,PI*(1.0-_ease(0.08,ALIGN,_time)))
			_paint("symbol_ring",Rect2(full.position - c, full.size))
			draw_set_transform(Vector2.ZERO)
		for layer in _layers:
			var n: String = layer["name"]
			if n.begins_with("bolt_") or n == "lock":
				_paint_layer(layer,0.0,0.0,0.0)
		_paint("veil_idle",full)
		_paint("veil",full, clampf(charge*(0.84+0.13*sin(_clock*5.1))+(1.0-charge)*(0.04+0.055*pulse),0.0,1.0))
	else:
		var crack := _smooth(CRACK,CRACK_END,_time)
		var lit := crack*(1.0-_smooth(3.67,4.25,_time))
		var light_size := size.x * float(_layout.get("motion_scale",0.75)) * 0.64
		if lit > 0.001:
			draw_texture_rect(_radial,Rect2(c-Vector2.ONE*light_size/2.0,Vector2.ONE*light_size),false,Color(1,1,1,lit))
		for layer in _layers:
			_paint_layer(layer,_time,0.12*lit,crack)
	var vanish := 1.0-_smooth(3.55,4.68,_time)
	_paint("veil_energy",full,vanish*(0.04+0.035*pulse+charge*(0.48+0.15*sin(_clock*3.4))))
	_draw_cost(c, r)

func _draw_cost(c: Vector2, r: float) -> void:
	if cost.is_empty():
		return
	var font := ThemeDB.fallback_font
	var w := maxf(34.0, font.get_string_size(cost, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 14.0)
	var rect := Rect2(c + Vector2(-w * 0.5, r * 0.68), Vector2(w, 27))
	if _cost_style == null:
		_cost_style = StyleBoxFlat.new()
		_cost_style.bg_color = Color("#13231e")
		_cost_style.border_color = GOLD
		_cost_style.set_border_width_all(2)
		_cost_style.set_corner_radius_all(8)
	draw_style_box(_cost_style, rect)
	draw_string(font, rect.position + Vector2(0, 20), cost, HORIZONTAL_ALIGNMENT_CENTER, w, 21, Color("#fff1cc"))
