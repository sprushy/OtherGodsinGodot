extends Control
## Reusable, transparent player HUD. Its children keep the original layer
## resolution; scale the Control as a whole for a particular duel viewport.
signal power_selected(index: int, power_name: String)
signal god_selected
signal god_right_clicked
signal god_hovered(entered: bool)
signal power_hovered(index: int, entered: bool)

const GATE := preload("res://assets/forest_card_test/duel/player_panel/power_gate.gd")
const CIRCLE_SHADER := preload("res://assets/forest_card_test/duel/player_panel/circle_art.gdshader")
const FRAME := preload("res://assets/forest_card_test/duel/player_panel/gates/norse/gate_sealed.webp")
const FONT := preload("res://assets/forest_card_test/duel/player_panel/art/Norsebold.otf")
const DESIGN_SIZE := Vector2(464,410)
const PORTRAIT := Vector2(165,207)
const RADIUS := 122.0
const POWER_SIZE := 162.0
const CENTERS := [Vector2(340,78),Vector2(382,207),Vector2(340,336)]
const GOLD_DARK := Color("#392a1b")
const GOLD := Color("#b28a4f")
const GOLD_LIGHT := Color("#ebc97e")
const IVORY := Color("#fff1cc")
const SHADOW := Color(0.01,0.015,0.012,0.72)
@export var mirrored := false
@export var username := "sprush":
	set(value):
		username = value
		if _overlay != null:
			_overlay.queue_redraw()
@export var followers := 100:
	set(value):
		followers = maxi(0,value)
		if _overlay != null:
			_crest.tooltip_text = "Followers: %d" % followers
			_overlay.queue_redraw()
var follower_pulse := 0.0:
	set(value):
		follower_pulse = value
		if _overlay != null:
			_overlay.queue_redraw()
var mana := 0:
	set(value):
		if mana != value:
			mana = value
			if _overlay != null:
				_overlay.queue_redraw()
## Shows the portrait as part of the followers/direct-attack target zone.
var direct_target := false:
	set(value):
		if direct_target == value:
			return
		direct_target = value
		if _overlay != null:
			_overlay.queue_redraw()
var _gates: Array[Control] = []
var _gate_keys := ["", "", ""]
var _overlay: Control
var _crest: Control
var _portrait: TextureRect
var _name_font: SystemFont

func _ready() -> void:
	custom_minimum_size = DESIGN_SIZE
	size = DESIGN_SIZE
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_name_font = SystemFont.new()
	_name_font.font_names = PackedStringArray(["Georgia", "Cambria", "Liberation Serif", "DejaVu Serif"])
	_name_font.font_weight = 700
	_portrait = TextureRect.new()
	_portrait.name = "GodPortrait"
	_portrait.flip_h = mirrored
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_SCALE
	_portrait.position = _visual_point(PORTRAIT) - Vector2.ONE*RADIUS
	_portrait.size = Vector2.ONE*RADIUS*2.0
	_portrait.mouse_filter = MOUSE_FILTER_STOP
	_portrait.mouse_entered.connect(func(): god_hovered.emit(true))
	_portrait.mouse_exited.connect(func(): god_hovered.emit(false))
	_portrait.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				god_selected.emit()
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				god_right_clicked.emit())
	var portrait_material := ShaderMaterial.new()
	portrait_material.shader = CIRCLE_SHADER
	portrait_material.set_shader_parameter("crop_scale", Vector2(0.91,0.91))
	portrait_material.set_shader_parameter("crop_center", Vector2(0.50,0.455))
	_portrait.material = portrait_material
	add_child(_portrait)

	for i in range(3):
		var gate := GATE.new()
		gate.name = "PowerSlot%d" % (i+1)
		gate.size = Vector2.ONE * POWER_SIZE
		gate.position = _visual_point(CENTERS[i]) - Vector2(0.5,0.483333)*POWER_SIZE
		add_child(gate)
		gate.hide()
		gate.activated.connect(func(title: String): power_selected.emit(i, title))
		gate.mouse_entered.connect(func(): power_hovered.emit(i, true))
		gate.mouse_exited.connect(func(): power_hovered.emit(i, false))
		_gates.append(gate)

	_overlay = Control.new()
	_overlay.name = "CrestAndBanner"
	_overlay.mouse_filter = MOUSE_FILTER_IGNORE
	_overlay.size = DESIGN_SIZE
	add_child(_overlay)
	_overlay.draw.connect(_draw_overlay)
	_crest = Control.new()
	_crest.name = "FollowersTooltip"
	_crest.position = _visual_point(Vector2(165,11)) - Vector2(51,0)
	_crest.size = Vector2(102,86)
	_crest.mouse_filter = MOUSE_FILTER_PASS
	_crest.tooltip_text = "Followers: %d" % followers
	add_child(_crest)
	# Tight sockets sit above the very edge of the name plaque, not behind it.
	for gate in _gates:
		move_child(gate, -1)

# Block clicks only on the actual silhouette, so empty regions remain playable.
func _has_point(point: Vector2) -> bool:
	point = _visual_point(point)
	if point.distance_to(PORTRAIT) <= 154.0 or Rect2(30,308,270,69).has_point(point) or Rect2(114,10,102,86).has_point(point):
		return true
	for center in CENTERS:
		if point.distance_to(center) <= POWER_SIZE * 0.43:
			return true
	return false

func _visual_point(point: Vector2) -> Vector2:
	return Vector2(DESIGN_SIZE.x - point.x, point.y) if mirrored else point

func set_god_art(art: Texture2D) -> void:
	_portrait.texture = art
	if art != null:
		var s := art.get_size()
		var narrow := minf(s.x, s.y)
		_portrait.material.set_shader_parameter("crop_scale", Vector2(narrow/s.x, narrow/s.y)*0.91)

func set_power(index: int, key: String, kind: String, title: String, art: Texture2D, locked: bool, cost: String) -> void:
	var gate = _gates[index]
	if key.is_empty():
		if gate.culture != "neutral" or not _gate_keys[index].is_empty():
			gate.configure("neutral", "", null, Color("#b0b0b0"))
		gate.cost = ""
		gate.mouse_filter = MOUSE_FILTER_IGNORE
		gate.modulate = Color(0.82, 0.82, 0.82, 1.0)
		gate.show()
		_gate_keys[index] = ""
		return
	var first: bool = _gate_keys[index] != key
	if first:
		gate.configure(kind, title, art, Color("#e5c27b"))
		_gate_keys[index] = key
	else:
		gate.set_art(art)
	gate.cost = cost
	gate.modulate = Color.WHITE
	gate.mouse_filter = MOUSE_FILTER_STOP
	gate.show()
	if locked:
		if gate.is_opening_or_open():
			gate.reset_gate()
	elif first:
		gate.preview_time(GATE.DURATION)
	elif not gate.is_opening_or_open():
		gate.open_gate()

func follower_center() -> Vector2:
	return get_global_transform_with_canvas() * _visual_point(Vector2(165,49))

func _mirror_drawing(canvas: CanvasItem) -> void:
	if mirrored:
		canvas.draw_set_transform(Vector2(DESIGN_SIZE.x,0),0,Vector2(-1,1))
	else:
		canvas.draw_set_transform(Vector2.ZERO)

func reset_powers() -> void:
	for gate in _gates:
		gate.reset_gate()

func open_power(index: int) -> void:
	if index >= 0 and index < _gates.size():
		_gates[index].open_gate()

func set_preview_time(t: float) -> void:
	for gate in _gates:
		gate.preview_time(t)

func _draw() -> void:
	_mirror_drawing(self)
	# A dark wrought-metal spine joins the three sockets to the shield.
	# Each power is its own round control; there is no rectangular backing.
	var arm := PackedVector2Array([Vector2(266,117),Vector2(305,92),CENTERS[0]])
	var arm2 := PackedVector2Array([Vector2(290,207),Vector2(330,207),CENTERS[1]])
	var arm3 := PackedVector2Array([Vector2(266,296),Vector2(305,322),CENTERS[2]])
	for pts in [arm,arm2,arm3]:
		draw_polyline(pts,Color(0,0,0,0.5),39,true)
		draw_polyline(pts,Color("#342a1d"),31,true)
		draw_polyline(pts,Color("#967446"),24,true)
		draw_polyline(pts,Color("#253b36"),18,true)
		draw_polyline(pts,Color("#b29458"),2,true)
	for i in range(9,0,-1):
		draw_circle(PORTRAIT + Vector2(2,6),151.0 + i*0.8,Color(0,0,0,0.065),true,-1,true)
	draw_circle(PORTRAIT,151,Color("#121b18"),true,-1,true)
	draw_circle(PORTRAIT,148,Color("#493420"),true,-1,true)
	draw_circle(PORTRAIT,144,Color("#b58d50"),true,-1,true)
	draw_circle(PORTRAIT,140,Color("#142620"),true,-1,true)
	# Repurpose the project's original engraved Norse rim under Thor's cutout.
	draw_texture_rect(FRAME,Rect2(PORTRAIT-Vector2(0.5,0.483333)*391.0,Vector2.ONE*391.0),false)
	draw_circle(PORTRAIT,127,Color("#2d2014"),true,-1,true)
	draw_circle(PORTRAIT,124.4,Color("#c79d62"),true,-1,true)
	draw_set_transform(Vector2.ZERO)

func _poly(c: CanvasItem, points: PackedVector2Array, color: Color, outline: Color, width := 1.0) -> void:
	c.draw_colored_polygon(points,color)
	var ring := points.duplicate()
	ring.append(points[0])
	c.draw_polyline(ring,outline,width,true)

func _scaled(points: PackedVector2Array, center: Vector2, factor: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for p in points:
		result.append(center+(p-center)*factor)
	return result

func _text(c: CanvasItem, value: String, center: Vector2, font_size: int, color: Color, face: Font = FONT) -> void:
	# Mirror the structure, not the lettering or numeric readout.
	if mirrored:
		c.draw_set_transform(Vector2.ZERO)
		center = _visual_point(center)
	var w := face.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	var base := center + Vector2(-w/2.0,(face.get_ascent(font_size)-face.get_descent(font_size))/2.0)
	c.draw_string_outline(face,base+Vector2(0,1.5),value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,5,Color("#13100c"))
	c.draw_string(face,base,value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)
	_mirror_drawing(c)

func _draw_overlay() -> void:
	var c := _overlay
	_mirror_drawing(c)
	# Riveted inner collar and worn gold highlight, above the cutout.
	c.draw_arc(PORTRAIT,RADIUS+1.3,0,TAU,128,Color("#382516"),5,true)
	c.draw_arc(PORTRAIT,RADIUS+3.1,0,TAU,128,GOLD,2.4,true)
	c.draw_arc(PORTRAIT,RADIUS+4.0,PI*0.97,PI*1.95,96,GOLD_LIGHT,1.2,true)
	c.draw_arc(PORTRAIT,RADIUS-0.8,0,TAU,128,Color(0.015,0.012,0.008,0.75),1.2,true)
	for a in [0.69,2.45,3.83,5.60]:
		var p := PORTRAIT+Vector2.from_angle(a)*141.0
		c.draw_circle(p,4.4,GOLD_DARK,true,-1,true)
		c.draw_circle(p,3.1,GOLD,true,-1,true)
		c.draw_circle(p+Vector2(-0.9,-1),1.0,GOLD_LIGHT,true,-1,true)

	# Heart-shaped follower crest with angular wrought-steel edges.
	var heart := PackedVector2Array([Vector2(165,25),Vector2(149,13),Vector2(126,17),Vector2(115,34),Vector2(116,51),Vector2(131,70),Vector2(165,96),Vector2(199,70),Vector2(214,51),Vector2(215,34),Vector2(204,17),Vector2(181,13)])
	var hc := Vector2(165,49)
	_poly(c,_translated(_scaled(heart,hc,1.09),Vector2(0,4)),SHADOW,Color(0,0,0,0.4),3)
	_poly(c,heart,Color("#79512e"),Color("#291b13"),3)
	_poly(c,_scaled(heart,hc,0.91),GOLD,Color("#ead09a"),1.5)
	_poly(c,_scaled(heart,hc,0.80),Color("#351a20"),Color("#412919"),2.5)
	# Inset garnet facets: understated, not a copied red health gem.
	var facet := PackedVector2Array([Vector2(165,34),Vector2(149,23),Vector2(132,27),Vector2(124,40),Vector2(130,56),Vector2(165,82)])
	c.draw_colored_polygon(facet,Color("#60303b"))
	c.draw_polyline(PackedVector2Array([Vector2(126,35),Vector2(132,27),Vector2(149,23),Vector2(165,34)]),Color("#ad6266"),1.8,true)
	c.draw_polyline(PackedVector2Array([Vector2(181,23),Vector2(198,27),Vector2(205,40)]),Color("#b88f62"),1.3,true)
	_text(c,str(followers),Vector2(165,49),roundi(36.0 + follower_pulse*6.0),IVORY.lerp(Color("#ff7652"),follower_pulse),_name_font)

	# A dark sea-green enamel name plaque, bronzed edges and original
	# chevron endcaps. It overlaps only the very bottom of the portrait.
	var banner := PackedVector2Array([Vector2(30,320),Vector2(55,308),Vector2(275,308),Vector2(300,320),Vector2(287,344),Vector2(300,365),Vector2(271,377),Vector2(59,377),Vector2(30,365),Vector2(43,344)])
	var bc := Vector2(165,343)
	_poly(c,_translated(_scaled(banner,bc,1.03),Vector2(0,5)),SHADOW,Color(0,0,0,0.3),3)
	_poly(c,banner,GOLD_DARK,Color("#1a160f"),3.2)
	_poly(c,_scaled(banner,bc,0.955),GOLD,Color("#d4ae69"),1.2)
	_poly(c,_scaled(banner,bc,0.90),Color("#142e2a"),Color("#52391f"),2.0)
	var inner := PackedVector2Array([Vector2(57,319),Vector2(273,319),Vector2(282,327),Vector2(266,334),Vector2(64,334),Vector2(48,327)])
	c.draw_colored_polygon(inner,Color("#294f43"))
	c.draw_line(Vector2(62,367),Vector2(268,367),Color("#4b7461"),1.1,true)
	for side in [-1,1]:
		var x: float = 165.0+side*108.0
		var chevron := PackedVector2Array([Vector2(x-side*8,328),Vector2(x+side*6,343),Vector2(x-side*8,358)])
		c.draw_polyline(chevron,Color("#967240"),2.0,true)
		c.draw_circle(Vector2(165.0+side*123.0,343),2.7,GOLD_LIGHT,true,-1,true)
	var font_size := 38
	while _name_font.get_string_size(username,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x > 181.0 and font_size > 16:
		font_size -= 1
	_text(c,username,Vector2(165,343),font_size,IVORY,_name_font)
	_text(c,"%d mana" % mana,Vector2(165,396),23,Color("#a8dbff"),_name_font)
	c.draw_set_transform(Vector2.ZERO)

func _translated(source: PackedVector2Array, offset: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for p in source:
		points.append(p+offset)
	return points





