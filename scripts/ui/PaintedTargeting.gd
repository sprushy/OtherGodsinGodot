extends RefCounted
## Vibrant targeting helpers for the Askelladen Tactical Retreat preview.
## Call only during the supplied CanvasItem's draw callback; all coordinates
## are local to that CanvasItem.
## Runtime art lives beside the other UI art under res://images/ui/vibrant_targeting/.
const GREEN: Array[Texture2D] = [
	preload("res://images/ui/vibrant_targeting/retreat_01.png"),
	preload("res://images/ui/vibrant_targeting/retreat_02.png"),
	preload("res://images/ui/vibrant_targeting/retreat_03.png"),
]
const RED: Array[Texture2D] = [
	preload("res://images/ui/vibrant_targeting/fight_01.png"),
	preload("res://images/ui/vibrant_targeting/fight_02.png"),
	preload("res://images/ui/vibrant_targeting/fight_03.png"),
]
const GREEN_GLOW: Array[Texture2D] = [
	preload("res://images/ui/vibrant_targeting/retreat_01_glow.png"),
	preload("res://images/ui/vibrant_targeting/retreat_02_glow.png"),
	preload("res://images/ui/vibrant_targeting/retreat_03_glow.png"),
]
const RED_GLOW: Array[Texture2D] = [
	preload("res://images/ui/vibrant_targeting/fight_01_glow.png"),
	preload("res://images/ui/vibrant_targeting/fight_02_glow.png"),
	preload("res://images/ui/vibrant_targeting/fight_03_glow.png"),
]
const SWORDS: Texture2D = preload("res://images/ui/vibrant_targeting/crossed_swords.png")
const SWORDS_GLOW: Texture2D = preload("res://images/ui/vibrant_targeting/crossed_swords_glow.png")
const HEAD_U := 0.65
const TAIL_U := 24.0 / 1536.0
const TIP_U := 1511.0 / 1536.0
# Halo tuning: wider than the pigment ribbon and drawn twice so the soft glow
# stacks into a stronger bloom without HDR/bloom post-processing.
const ARROW_GLOW_SPREAD := 1.55
const SWORD_GLOW_SPREAD := 1.55
const GLOW_PASSES := 2

static func _bezier(a: Vector2, b: Vector2, c: Vector2, t: float) -> Vector2:
	var s := 1.0 - t
	return a * s * s + b * 2.0 * s * t + c * t * t

static func _palette(choice: Color) -> Array[Color]:
	if choice.g > choice.r:
		return [Color("40794f"), Color("d6f4be"), Color("78e69a")]
	return [Color("a63a35"), Color("ffd0ad"), Color("ff6248")]

static func _triangles(layer: CanvasItem, vertices: PackedVector2Array, colors: PackedColorArray, indices: PackedInt32Array, uvs: PackedVector2Array = PackedVector2Array(), texture: Texture2D = null) -> void:
	var texture_rid := RID()
	if texture != null:
		texture_rid = texture.get_rid()
	RenderingServer.canvas_item_add_triangle_array(layer.get_canvas_item(), indices, vertices, colors, uvs, PackedInt32Array(), PackedFloat32Array(), texture_rid)

## Green when the choice color leans green (retreat), red otherwise (fight).
## Variant selects one of the three painted arrows per hue. Glow strength
## scales the separate glow pass; 0 disables it.
static func draw_arrow(layer: CanvasItem, start: Vector2, control: Vector2, end: Vector2, choice: Color, width_scale: float = 1.0, variant: int = 0, glow_strength: float = 1.0) -> void:
	var chord := start.distance_to(end)
	if chord < 4.0 or width_scale <= 0.0:
		return
	# Short paths should not fold back around themselves.
	if chord < 32.0 * width_scale:
		control = start.lerp(end, 0.5)
	var samples := PackedVector2Array()
	var lengths := PackedFloat32Array()
	var total := 0.0
	const STEPS := 64
	for i in range(STEPS + 1):
		var p := _bezier(start, control, end, float(i) / float(STEPS))
		if i > 0:
			total += p.distance_to(samples[i - 1])
		samples.append(p)
		lengths.append(total)
	if total < 4.0:
		return
	var head_length := minf(64.0 * width_scale, total * 0.52)
	var half_width := 25.0 * width_scale
	var variants: Array[Texture2D] = GREEN if choice.g > choice.r else RED
	var glows: Array[Texture2D] = GREEN_GLOW if choice.g > choice.r else RED_GLOW
	var index := posmod(variant, 3)
	var vertices := PackedVector2Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	var row_centers := PackedVector2Array()
	var row_normals := PackedVector2Array()
	var row_widths := PackedFloat32Array()
	# Split the ribbon by travelled distance, not Bezier t. This keeps the head
	# from growing with the length of the arrow. A row is inserted at the join.
	var distances := PackedFloat32Array(lengths)
	distances.append(total - head_length)
	distances.sort()
	var row := 0
	for i in range(distances.size()):
		var s := distances[i]
		if i > 0 and s - distances[i - 1] < 0.0001:
			continue
		while row < STEPS - 1 and lengths[row + 1] < s:
			row += 1
		var segment := maxf(lengths[row + 1] - lengths[row], 0.00001)
		var k := clampf((s - lengths[row]) / segment, 0.0, 1.0)
		var t := (float(row) + k) / float(STEPS)
		var p := _bezier(start, control, end, t)
		var tangent := (control - start) * (1.0 - t) + (end - control) * t
		if tangent.length_squared() < 0.0001:
			tangent = end - start
		var n := tangent.normalized().orthogonal()
		# Bound ribbon width by the local radius of curvature on tight bends.
		var d1 := tangent * 2.0
		var d2 := (end - control * 2.0 + start) * 2.0
		var cross := absf(d1.cross(d2))
		var w := half_width
		if cross > 0.001:
			w = minf(w, 0.65 * pow(d1.length(), 3.0) / cross)
		row_centers.append(p)
		row_normals.append(n)
		row_widths.append(w)
		var u: float
		if s <= total - head_length:
			u = lerpf(TAIL_U, HEAD_U, s / (total - head_length))
		else:
			u = lerpf(HEAD_U, TIP_U, (s - (total - head_length)) / head_length)
		var tint := Color(1.0, 1.0, 1.0, choice.a)
		var j := vertices.size()
		vertices.append(p - n * w)
		vertices.append(p + n * w)
		uv.append(Vector2(u, 0.0))
		uv.append(Vector2(u, 1.0))
		colors.append(tint)
		colors.append(tint)
		if j >= 2:
			indices.append_array(PackedInt32Array([j-2, j-1, j, j, j-1, j+1]))
	if glow_strength > 0.0:
		# Rebuild the ribbon wider for the glow pass so the halo spreads past
		# the pigment, then draw it twice to deepen the bloom.
		var glow_tint := Color(1.0, 1.0, 1.0, clampf(choice.a * glow_strength, 0.0, 1.0))
		var glow_vertices := PackedVector2Array()
		var glow_uv := PackedVector2Array()
		var glow_colors := PackedColorArray()
		var glow_indices := PackedInt32Array()
		for i in range(row_centers.size()):
			var gp := row_centers[i]
			var gn := row_normals[i]
			var gw := row_widths[i] * ARROW_GLOW_SPREAD
			var gj := glow_vertices.size()
			glow_vertices.append(gp - gn * gw)
			glow_vertices.append(gp + gn * gw)
			glow_uv.append(uv[i * 2])
			glow_uv.append(uv[i * 2 + 1])
			glow_colors.append(glow_tint)
			glow_colors.append(glow_tint)
			if gj >= 2:
				glow_indices.append_array(PackedInt32Array([gj-2, gj-1, gj, gj, gj-1, gj+1]))
		for _pass in range(GLOW_PASSES):
			_triangles(layer, glow_vertices, glow_colors, glow_indices, glow_uv, glows[index])
	_triangles(layer, vertices, colors, indices, uv, variants[index])

## Textured crossed swords centered on a padded 48 px square.
static func draw_swords(layer: CanvasItem, midpoint: Vector2, sword_scale: float = 1.0, glow_strength: float = 1.0) -> void:
	if sword_scale <= 0.0:
		return
	var size := Vector2.ONE * 48.0 * sword_scale
	var rect := Rect2(midpoint - size * 0.5, size)
	if glow_strength > 0.0:
		# A wider, double-drawn glow spreads the icon's halo past the blades.
		var glow_size := size * SWORD_GLOW_SPREAD
		var glow_rect := Rect2(midpoint - glow_size * 0.5, glow_size)
		var glow_tint := Color(1.0, 1.0, 1.0, clampf(glow_strength, 0.0, 1.0))
		for _pass in range(GLOW_PASSES):
			layer.draw_texture_rect(SWORDS_GLOW, glow_rect, false, glow_tint)
	layer.draw_texture_rect(SWORDS, rect, false)

## Painted halo around a highlighted card. Intensity above 1 brightens the glow;
## drive it each frame for the subtle breathing pulse.
static func draw_card_outline(layer: CanvasItem, rect: Rect2, choice: Color, corner_radius: float = 7.0, intensity: float = 1.0, front_edges_only: bool = false) -> void:
	if not rect.has_area():
		return
	var radius := minf(maxf(corner_radius, 2.0), minf(rect.size.x, rect.size.y) * 0.5)
	if radius < 1.5:
		return
	var palette := _palette(choice)
	var hue: Color = palette[2]
	var bright: Color = palette[1]
	var centers := [rect.position + Vector2(radius, radius), Vector2(rect.end.x-radius, rect.position.y+radius), rect.end-Vector2(radius,radius), Vector2(rect.position.x+radius,rect.end.y-radius)]
	# Soft halo outside the card, bright narrow rim at 1.0px, very little inside.
	# The outer bands reach further and stay brighter for a stronger glow read.
	var offsets := [-1.75, 0.0, 1.0, 2.4, 4.5, 8.0, 13.0, 20.0, 28.0]
	var opacity := [0.0, 0.66, 1.0, 0.88, 0.55, 0.30, 0.14, 0.05, 0.0]
	var normals := PackedVector2Array()
	var origins := PackedVector2Array()
	for c in range(4):
		for k in range(9):
			# The deck stack is displaced down and right from its top card.
			if front_edges_only and (c == 0 or (c == 1 and k < 8) or (c == 3 and k > 0)):
				continue
			var angle := PI + float(c) * PI * 0.5 + float(k) * PI / 16.0
			normals.append(Vector2(cos(angle), sin(angle)))
			origins.append(centers[c])
	# Subdivide the four straight edges so the painted rim has gentle variation.
	var ns := PackedVector2Array()
	var os := PackedVector2Array()
	for i in range(normals.size()):
		var next := (i + 1) % normals.size()
		ns.append(normals[i])
		os.append(origins[i])
		if origins[i] != origins[next] and (not front_edges_only or next != 0):
			var length := origins[i].distance_to(origins[next])
			var count := maxi(1, int(ceil(length / 11.0)))
			for k in range(1, count):
				var f := float(k) / float(count)
				ns.append(normals[i].lerp(normals[next], f).normalized())
				os.append(origins[i].lerp(origins[next], f))
	var vertices := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var n := ns.size()
	for band in range(offsets.size()):
		for i in range(n):
			var p := os[i] + ns[i] * radius
			var variation := 0.88 + 0.09 * sin(p.x*0.057 + p.y*0.032) + 0.05 * sin(p.x*0.19-p.y*0.12)
			vertices.append(os[i] + ns[i] * (radius + float(offsets[band])))
			var col := bright if band == 2 else hue
			col.a = clampf(float(opacity[band]) * intensity * variation * choice.a, 0.0, 1.0)
			if front_edges_only:
				var from_far_corner := p - rect.position - Vector2.ONE * radius
				col.a *= clampf(minf(from_far_corner.x, from_far_corner.y) / 18.0, 0.0, 1.0)
			colors.append(col)
	var segment_count := n - 1 if front_edges_only else n
	for band in range(offsets.size()-1):
		for i in range(segment_count):
			var j := (i+1) % n
			var a := band*n+i
			var b := band*n+j
			var c := (band+1)*n+i
			var d := (band+1)*n+j
			indices.append_array(PackedInt32Array([a,b,c,c,b,d]))
	_triangles(layer, vertices, colors, indices)
