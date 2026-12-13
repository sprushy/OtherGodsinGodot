extends RefCounted
## "Revised" painted targeting helpers for the Askelladen Tactical Retreat preview.
## Call only during the supplied CanvasItem's draw callback; all coordinates are
## local to that CanvasItem.
## Runtime art lives under res://images/ui/illustrated_targeting/. The arrow strips
## are the pack's "dynamic" (straightened) variants because the preview bends them
## along a Bezier at runtime; the pre-curved showcase sprites are not used.
const RETREAT_ART: Array[Texture2D] = [
	preload("res://images/ui/illustrated_targeting/retreat_arrow_01.png"),
	preload("res://images/ui/illustrated_targeting/retreat_arrow_02.png"),
	preload("res://images/ui/illustrated_targeting/retreat_arrow_03.png"),
]
const RETREAT_GLOW: Array[Texture2D] = [
	preload("res://images/ui/illustrated_targeting/retreat_arrow_01_glow.png"),
	preload("res://images/ui/illustrated_targeting/retreat_arrow_02_glow.png"),
	preload("res://images/ui/illustrated_targeting/retreat_arrow_03_glow.png"),
]
const FIGHT_ART: Array[Texture2D] = [
	preload("res://images/ui/illustrated_targeting/fight_arrow_01.png"),
	preload("res://images/ui/illustrated_targeting/fight_arrow_02.png"),
	preload("res://images/ui/illustrated_targeting/fight_arrow_03.png"),
]
const FIGHT_GLOW: Array[Texture2D] = [
	preload("res://images/ui/illustrated_targeting/fight_arrow_01_glow.png"),
	preload("res://images/ui/illustrated_targeting/fight_arrow_02_glow.png"),
	preload("res://images/ui/illustrated_targeting/fight_arrow_03_glow.png"),
]
const RETREAT_OUTLINE: Texture2D = preload("res://images/ui/illustrated_targeting/retreat_card_outline.png")
const FIGHT_OUTLINE: Texture2D = preload("res://images/ui/illustrated_targeting/fight_card_outline.png")
const SWORDS: Texture2D = preload("res://images/ui/illustrated_targeting/crossed_swords.png")
const SWORDS_GLOW: Texture2D = preload("res://images/ui/illustrated_targeting/crossed_swords_glow.png")
## Arrow strips point left. Each fraction marks where its painted head joins the shaft.
const RETREAT_HEAD_U := [0.20, 0.27, 0.30]
const FIGHT_HEAD_U := [0.20, 0.32, 0.40]
# UVs at the painted endpoints, inside the transparent margins.
const RETREAT_TAIL_U := [0.960, 0.967, 0.973]
const FIGHT_TAIL_U := [0.990, 0.950, 0.956]
const RETREAT_TIP_U := [0.011, 0.014, 0.020]
const FIGHT_TIP_U := [0.015, 0.036, 0.033]
const CURVE_STEPS := 56
const RIBBON_WIDTH := 32.0
const SWORD_HEIGHT := 46.0
## The nine-slice outline art is a 256x352 glow ring whose bright core sits 24 px
## in from the texture edge. Offsetting the patch by that same inset puts the core
## on the card's border with its halo spilling outward, which is how the earlier
## painted outline read on the board.
const OUTLINE_PATCH := 48.0
const OUTLINE_INSET := 24.0

static func _bezier(a: Vector2, b: Vector2, c: Vector2, t: float) -> Vector2:
	var s := 1.0 - t
	return a * s * s + b * 2.0 * s * t + c * t * t

static func _tangent(a: Vector2, b: Vector2, c: Vector2, t: float) -> Vector2:
	return (b - a) * (1.0 - t) + (c - b) * t

static func _triangles(layer: CanvasItem, vertices: PackedVector2Array, indices: PackedInt32Array, uvs: PackedVector2Array, texture: Texture2D, tint: Color) -> void:
	if vertices.is_empty() or indices.is_empty() or texture == null:
		return
	var colors := PackedColorArray()
	colors.resize(vertices.size())
	colors.fill(tint)
	RenderingServer.canvas_item_add_triangle_array(
		layer.get_canvas_item(), indices, vertices, colors, uvs,
		PackedInt32Array(), PackedFloat32Array(), texture.get_rid()
	)

## Green when the choice color leans green (retreat), red otherwise (fight).
## Variant selects one of the three painted arrows per hue. Glow strength scales
## the separate glow strip; 0 disables it.
static func draw_arrow(layer: CanvasItem, start: Vector2, control: Vector2, end: Vector2, choice: Color, width_scale: float = 1.0, variant: int = 0, glow_strength: float = 1.0) -> void:
	var chord := start.distance_to(end)
	if chord < 6.0 or width_scale <= 0.0:
		return
	# Short paths should not fold back around themselves.
	if chord < 44.0 * width_scale:
		control = start.lerp(end, 0.5)
	var fight := choice.r > choice.g
	var index := posmod(variant, 3)
	var art: Texture2D = (FIGHT_ART if fight else RETREAT_ART)[index]
	var glow: Texture2D = (FIGHT_GLOW if fight else RETREAT_GLOW)[index]
	var head_u: float = (FIGHT_HEAD_U if fight else RETREAT_HEAD_U)[index]
	var tail_u: float = (FIGHT_TAIL_U if fight else RETREAT_TAIL_U)[index]
	var tip_u: float = (FIGHT_TIP_U if fight else RETREAT_TIP_U)[index]
	var samples := PackedVector2Array()
	var lengths := PackedFloat32Array()
	var parameters := PackedFloat32Array()
	var total := 0.0
	for i in range(CURVE_STEPS + 1):
		var t := float(i) / float(CURVE_STEPS)
		var p := _bezier(start, control, end, t)
		if i > 0:
			total += p.distance_to(samples[i - 1])
		samples.append(p)
		lengths.append(total)
		parameters.append(t)
	if total < 6.0:
		return
	var art_aspect := art.get_size().aspect()
	var width := RIBBON_WIDTH * width_scale
	var head_length := minf(width * art_aspect * head_u, total * 0.45)
	var shaft_length := total - head_length
	# Split a mesh segment at the join so only the shaft stretches on long paths.
	var join := lengths.bsearch(shaft_length)
	if not is_equal_approx(lengths[join], shaft_length):
		var fraction := inverse_lerp(lengths[join - 1], lengths[join], shaft_length)
		var join_t := lerpf(parameters[join - 1], parameters[join], fraction)
		samples.insert(join, _bezier(start, control, end, join_t))
		lengths.insert(join, shaft_length)
		parameters.insert(join, join_t)
	var vertices := PackedVector2Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	# The texture starts at the arrow tip, so u runs backwards along the path.
	for i in range(samples.size()):
		var t := parameters[i]
		var tangent := _tangent(start, control, end, t)
		if tangent.length_squared() < 0.0001:
			tangent = end - start
		var normal := tangent.normalized().orthogonal()
		var half_width := width * 0.5
		# Bound ribbon width by the local radius of curvature on tight bends.
		var d1 := tangent * 2.0
		var d2 := (end - control * 2.0 + start) * 2.0
		var cross := absf(d1.cross(d2))
		if cross > 0.001:
			half_width = minf(half_width, 0.65 * pow(d1.length(), 3.0) / cross)
		var distance := lengths[i]
		var u := lerpf(tail_u, head_u, distance / shaft_length) if distance < shaft_length \
			else lerpf(head_u, tip_u, (distance - shaft_length) / head_length)
		var j := vertices.size()
		vertices.append(samples[i] - normal * half_width)
		vertices.append(samples[i] + normal * half_width)
		uvs.append(Vector2(u, 0.0))
		uvs.append(Vector2(u, 1.0))
		if j >= 2:
			indices.append_array(PackedInt32Array([j - 2, j - 1, j, j, j - 1, j + 1]))
	if glow_strength > 0.0:
		_triangles(layer, vertices, indices, uvs, glow, Color(1.0, 1.0, 1.0, clampf(choice.a * glow_strength, 0.0, 1.0)))
	_triangles(layer, vertices, indices, uvs, art, Color(1.0, 1.0, 1.0, clampf(choice.a, 0.0, 1.0)))

## Nine-slice painted halo around a highlighted card. Intensity scales the halo's
## opacity; drive it each frame for the subtle breathing pulse.
static func draw_card_outline(layer: CanvasItem, rect: Rect2, choice: Color, _corner_radius: float = 7.0, intensity: float = 1.0) -> void:
	if not rect.has_area():
		return
	var texture: Texture2D = FIGHT_OUTLINE if choice.r > choice.g else RETREAT_OUTLINE
	var tint := Color(1.0, 1.0, 1.0, clampf(intensity * choice.a, 0.0, 1.0))
	var target := Rect2(rect.position - Vector2.ONE * OUTLINE_INSET, rect.size + Vector2.ONE * OUTLINE_INSET * 2.0)
	var patch := OUTLINE_PATCH
	# Cards smaller than two patches cannot be sliced without collapsing; fall
	# back to the whole ring so the highlight is still visible.
	if target.size.x <= patch * 2.0 or target.size.y <= patch * 2.0:
		layer.draw_texture_rect(texture, target, false, tint)
		return
	var tex_size := texture.get_size()
	var middle := Vector2(tex_size.x - patch * 2.0, tex_size.y - patch * 2.0)
	var dst_middle := Vector2(target.size.x - patch * 2.0, target.size.y - patch * 2.0)
	var strips := [
		[Rect2(0.0, 0.0, patch, patch), Rect2(target.position, Vector2(patch, patch))],
		[Rect2(patch, 0.0, middle.x, patch), Rect2(target.position + Vector2(patch, 0.0), Vector2(dst_middle.x, patch))],
		[Rect2(tex_size.x - patch, 0.0, patch, patch), Rect2(target.position + Vector2(target.size.x - patch, 0.0), Vector2(patch, patch))],
		[Rect2(0.0, patch, patch, middle.y), Rect2(target.position + Vector2(0.0, patch), Vector2(patch, dst_middle.y))],
		[Rect2(tex_size.x - patch, patch, patch, middle.y), Rect2(target.position + Vector2(target.size.x - patch, patch), Vector2(patch, dst_middle.y))],
		[Rect2(0.0, tex_size.y - patch, patch, patch), Rect2(target.position + Vector2(0.0, target.size.y - patch), Vector2(patch, patch))],
		[Rect2(patch, tex_size.y - patch, middle.x, patch), Rect2(target.position + Vector2(patch, target.size.y - patch), Vector2(dst_middle.x, patch))],
		[Rect2(tex_size.x - patch, tex_size.y - patch, patch, patch), Rect2(target.position + Vector2(target.size.x - patch, target.size.y - patch), Vector2(patch, patch))],
	]
	for strip: Array in strips:
		var dst: Rect2 = strip[1]
		var src: Rect2 = strip[0]
		layer.draw_texture_rect_region(texture, dst, src, tint)

## Painted crossed swords centred on the fight midpoint. The sprite has almost no
## transparent padding, so it is drawn smaller than the old padded emblem.
static func draw_swords(layer: CanvasItem, midpoint: Vector2, sword_scale: float = 1.0, glow_strength: float = 1.0) -> void:
	if sword_scale <= 0.0:
		return
	var tex_size := SWORDS.get_size()
	var height := SWORD_HEIGHT * sword_scale
	var size := Vector2(height * tex_size.x / maxf(tex_size.y, 1.0), height)
	var rect := Rect2(midpoint - size * 0.5, size)
	if glow_strength > 0.0:
		layer.draw_texture_rect(SWORDS_GLOW, rect, false, Color(1.0, 1.0, 1.0, clampf(glow_strength, 0.0, 1.0)))
	layer.draw_texture_rect(SWORDS, rect, false)
