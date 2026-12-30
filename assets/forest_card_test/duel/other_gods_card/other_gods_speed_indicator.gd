extends Node3D
## Seven physical chevron light ribbons on each side edge of a card.
## Dimensions are expressed relative to card width; the lights use metres.

const RANK_COLORS := [
	Color(1.0, 0.065, 0.055),
	Color(1.0, 0.255, 0.015),
	Color(1.0, 0.91, 0.14),
	Color(0.16, 1.0, 0.47),
	Color(0.13, 0.68, 1.0),
	Color(0.85, 0.62, 1.0),
	Color.WHITE,
]
## Uniform 0.04 intensity steps, shifted down two steps from the initial compressed
## curve. Speed six now uses the original speed-four strength.
const RANK_INTENSITIES := [0.95, 0.99, 1.03, 1.07, 1.11, 1.15, 1.19]
const INSERT_SHADER := preload("res://assets/forest_card_test/duel/other_gods_card/speed_socket_insert.gdshader")
const HALO_SHADER := preload("res://assets/forest_card_test/duel/other_gods_card/speed_socket_halo.gdshader")
const ADDITIVE_HALO_SHADER := preload("res://assets/forest_card_test/duel/other_gods_card/speed_socket_halo_additive.gdshader")

enum LightStyle { CURRENT, ADDITIVE, INTEGRATED }
const DEFAULT_STYLE := LightStyle.INTEGRATED
## Only the light ribbons receive these tiny sources. In particular, do not
## illuminate the artwork with an unrelated circular point-light footprint.
const LIGHT_LAYER := 1 << 19
## A separate visibility layer permits the comparison viewer to place
## the complete optical indicator above its 2D readability panels.
const OPTICS_LAYER := 1 << 18
const SLOT_SPACING := 0.065
const BAND_SCALE := 0.95
## Near the bottom corners, just above the card's rounded corners.
const BOTTOM_RANK_Y := -0.725
const FRONT_SPAN := 0.040
const FOLD_SPAN := 0.040
## Embed the lens in the bevel, leaving only a tiny exposed rounded lip
## at the side of the card (whose outside edge is x = -0.5).
const EDGE_X := -0.481
const FOLD_RADIUS := 0.015
const FOLD_ANGLE := 2.45
## The peak is at the midpoint of the fold (90 degrees around the face),
## so from the front the exposed part reads as a single diagonal band.
const APEX_U := -FOLD_SPAN * (PI * 0.5) / FOLD_ANGLE
## Keep the original front-facing arm intact, stopping at the side apex.
## The returning arm is omitted rather than shrinking or moving the lens.
const FOLD_START_U := APEX_U
const PEAK_Y := 0.022
const ARROW_SLOPE := 0.64
const FRONT_CUT_SLOPE := 0.035
const FRONT_CORNER_RADIUS := 0.002
const INSERT_PROFILE := [
	Vector2(-0.010, -0.001), Vector2(-0.010, 0.002),
	Vector2(-0.0092, 0.004), Vector2(-0.0075, 0.0055),
	Vector2(-0.004, 0.0062), Vector2(0.004, 0.0062),
	Vector2(0.0075, 0.0055), Vector2(0.0092, 0.004),
	Vector2(0.010, 0.002), Vector2(0.010, -0.001),
]

static var _mesh_cache: Dictionary = {}
static var _empty_material: ShaderMaterial
static var _rank_materials: Array[ShaderMaterial] = []
static var _halo_materials: Array[ShaderMaterial] = []
static var _bright_rank_materials: Array[ShaderMaterial] = []
static var _additive_halo_materials: Array[ShaderMaterial] = []

var _inserts: Array[MeshInstance3D] = []
var _halos: Array[MeshInstance3D] = []
var _lights: Array[Node3D] = []
var _speed := -1
var _style: int = DEFAULT_STYLE


func configure(speed: int, card_width: float, thickness_ratio: float, style: int = DEFAULT_STYLE) -> void:
	_style = style
	_prepare_materials()
	if _style != LightStyle.CURRENT:
		_prepare_experimental_materials()
	var meshes: Dictionary = _get_meshes(thickness_ratio)
	_build_edge(self, meshes, card_width, thickness_ratio)
	# Reflect in the card's local X axis. This preserves the front-facing
	# geometry, the projected halo profile, and the local light placement.
	var mirrored_edge := Node3D.new()
	mirrored_edge.name = "MirroredEdge"
	mirrored_edge.transform = Transform3D(Basis(Vector3(-1.0, 0.0, 0.0), Vector3.UP, Vector3.BACK), Vector3.ZERO)
	add_child(mirrored_edge)
	_build_edge(mirrored_edge, meshes, card_width, thickness_ratio)
	set_speed(speed)


func _build_edge(edge: Node3D, meshes: Dictionary, card_width: float, thickness_ratio: float) -> void:
	for rank in RANK_COLORS.size():
		# Rank one is at the bottom; higher ranks stack upwards.
		var rank_y := BOTTOM_RANK_Y + rank * SLOT_SPACING
		var insert := MeshInstance3D.new()
		insert.name = "Rank%dInsert" % (rank + 1)
		insert.mesh = meshes["insert"]
		# Shrink the exposed face footprint about the card's left edge. Keep
		# depth unchanged so the lens still seats correctly in the bevel.
		insert.scale = Vector3(BAND_SCALE, BAND_SCALE, 1.0) * card_width
		insert.position = Vector3(-0.5 * (1.0 - BAND_SCALE), rank_y, 0.0) * card_width
		insert.layers = LIGHT_LAYER | OPTICS_LAYER
		insert.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		edge.add_child(insert)
		_inserts.append(insert)
		# Camera-space optical scattering follows the projected light ribbon,
		# with no folded transparent geometry to expose at the side.
		var halo := MeshInstance3D.new()
		halo.name = "Rank%dHalo" % (rank + 1)
		halo.mesh = meshes["halo"]
		halo.scale = insert.scale
		halo.position = insert.position
		halo.layers = OPTICS_LAYER
		halo.custom_aabb = AABB(Vector3(-0.59, -0.13, -0.08), Vector3(0.23, 0.26, 0.16))
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halo.visible = false
		edge.add_child(halo)
		_halos.append(halo)

		# Two tightly confined sources illuminate the diffusing light ribbon.
		# Its own emission dominates, so the real lights never form circles
		# or wash out the colour, and cannot illuminate the artwork.
		var sources := Node3D.new()
		sources.name = "Rank%dLights" % (rank + 1)
		edge.add_child(sources)
		for light_u: float in [APEX_U * 0.75, FRONT_SPAN * 0.62]:
			var light := OmniLight3D.new()
			var light_y := PEAK_Y - ARROW_SLOPE * absf(light_u - APEX_U)
			light.position = _wrap(light_u, light_y, 0.012, thickness_ratio) * insert.scale + insert.position
			light.light_energy = 0.0015
			light.omni_range = card_width * 0.028 * BAND_SCALE
			light.omni_attenuation = 3.0
			light.light_cull_mask = LIGHT_LAYER
			light.layers |= OPTICS_LAYER
			light.shadow_enabled = false
			sources.add_child(light)
		_lights.append(sources)


func set_speed(speed: int) -> void:
	_speed = clampi(speed, 0, RANK_COLORS.size())
	var color_index := maxi(0, _speed - 1)
	for rank in _inserts.size():
		var occupied := rank % RANK_COLORS.size() < _speed
		var additive := _style != LightStyle.CURRENT
		var lens := _bright_rank_materials[color_index] if additive else _rank_materials[color_index]
		_inserts[rank].material_override = lens if occupied else _empty_material
		_halos[rank].material_override = _additive_halo_materials[color_index] if additive else _halo_materials[color_index]
		_halos[rank].visible = occupied
		for light: OmniLight3D in _lights[rank].get_children():
			light.light_color = RANK_COLORS[color_index]
			light.light_energy = 0.0015 * RANK_INTENSITIES[color_index]
		_lights[rank].visible = occupied


static func _prepare_materials() -> void:
	if _empty_material != null:
		return
	_empty_material = ShaderMaterial.new()
	_empty_material.shader = INSERT_SHADER
	_empty_material.set_shader_parameter("occupied", false)
	for rank in RANK_COLORS.size():
		var color: Color = RANK_COLORS[rank]
		var material := ShaderMaterial.new()
		material.shader = INSERT_SHADER
		material.set_shader_parameter("occupied", true)
		material.set_shader_parameter("tint", color)
		material.set_shader_parameter("luminance", RANK_INTENSITIES[rank])
		_rank_materials.append(material)
		var halo_material := ShaderMaterial.new()
		halo_material.shader = HALO_SHADER
		halo_material.set_shader_parameter("tint", color)
		halo_material.set_shader_parameter("luminance", RANK_INTENSITIES[rank])
		_halo_materials.append(halo_material)


static func _prepare_experimental_materials() -> void:
	if not _bright_rank_materials.is_empty():
		return
	for rank in RANK_COLORS.size():
		var lens := _rank_materials[rank].duplicate() as ShaderMaterial
		lens.set_shader_parameter("core_boost", 1.65)
		_bright_rank_materials.append(lens)
		var halo := ShaderMaterial.new()
		halo.shader = ADDITIVE_HALO_SHADER
		halo.set_shader_parameter("tint", RANK_COLORS[rank])
		halo.set_shader_parameter("luminance", RANK_INTENSITIES[rank])
		_additive_halo_materials.append(halo)


static func _get_meshes(thickness_ratio: float) -> Dictionary:
	if _mesh_cache.has(thickness_ratio):
		return _mesh_cache[thickness_ratio]
	var lens := SurfaceTool.new()
	lens.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_chevron(lens, INSERT_PROFILE, 0.0, thickness_ratio)
	var halo := SurfaceTool.new()
	halo.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_halo(halo, thickness_ratio)
	var meshes := {"insert": lens.commit(), "halo": halo.commit()}
	_mesh_cache[thickness_ratio] = meshes
	return meshes


## Unfolded horizontal position u is mapped onto a curved arc around the edge
## for the left arm, while the right arm lies on the front of the card.
static func _wrap(u: float, y: float, relief: float, thickness_ratio: float) -> Vector3:
	var front_z := thickness_ratio * 0.5 + 0.004
	if u >= 0.0:
		return Vector3(EDGE_X + u, y, front_z + relief)
	var theta := -u / FOLD_SPAN * FOLD_ANGLE
	var normal := Vector3(-sin(theta) / FOLD_RADIUS, 0.0, cos(theta) / front_z).normalized()
	var point := Vector3(EDGE_X - FOLD_RADIUS * sin(theta), y, front_z * cos(theta)) + normal * relief
	# The outside shoulder of the folded lens was crossing into the card's
	# bevel, creating a notch in its visible silhouette. Give that shoulder
	# just enough clearance to follow the bevel continuously. Do not move
	# the diagonal, change its width, or extend the outermost peak.
	if relief >= 0.0015:
		var ht := thickness_ratio * 0.5
		var bevel := minf(0.008, thickness_ratio * 0.45)
		var clearance := 0.00035
		var side_push := maxf(0.0, point.x + 0.5 + clearance) / maxf(-normal.x, 0.00001)
		var front_push := maxf(0.0, ht + clearance - point.z) / maxf(normal.z, 0.00001)
		var bevel_push := maxf(0.0, 0.5 + ht - bevel + clearance + point.x - point.z) / maxf(-normal.x + normal.z, 0.00001)
		point += normal * minf(side_push, minf(front_push, bevel_push))
	return point


static func _point(u: float, profile: Vector2, rank_y: float, thickness_ratio: float) -> Vector3:
	# Preserve the folded end. At the front, the terminal now forms one
	# nearly vertical straight cut instead of a rounded tip.
	# Its longest corner stays at the previous endpoint.
	var t := clampf((u + FOLD_SPAN) / 0.008, 0.0, 1.0)
	var rounding := sqrt(maxf(0.0, 1.0 - (1.0 - t) * (1.0 - t)))
	# A very short fillet at the two front corners preserves the near-
	# vertical terminal, without returning to the former rounded capsule.
	var corner_t := clampf((FRONT_SPAN - u) / FRONT_CORNER_RADIUS, 0.0, 1.0)
	var corner_round := sqrt(maxf(0.0, 1.0 - (1.0 - corner_t) * (1.0 - corner_t)))
	var across := profile.x * lerpf(0.88, 1.0, corner_round)
	var cut := smoothstep(FRONT_SPAN - 0.018, FRONT_SPAN, u) * FRONT_CUT_SLOPE * (0.010 - across)
	var lens_u := u - cut
	var y := rank_y + PEAK_Y - ARROW_SLOPE * absf(lens_u - APEX_U) + across * lerpf(0.45, 1.0, rounding)
	return _wrap(lens_u, y, profile.y * lerpf(0.70, 1.0, rounding), thickness_ratio)


static func _surface_uv(u: float, profile: Vector2, half_width: float) -> Vector2:
	return Vector2((u + FOLD_SPAN) / (FOLD_SPAN + FRONT_SPAN), profile.x / (half_width * 2.0) + 0.5)


static func _ribbon_samples() -> Array[float]:
	# Subdivide the bent arm, placing an exact vertex at the side-facing apex.
	var samples: Array[float] = [FOLD_START_U]
	for i in range(1, 17):
		samples.append(lerpf(APEX_U, 0.0, float(i) / 16.0))
	for i in range(1, 13):
		samples.append(lerpf(0.0, FRONT_SPAN, float(i) / 12.0))
	# Extra samples near the cut keep the cap and shoulder finely defined.
	for offset: float in [0.002, 0.0015, 0.0007, 0.00025]:
		samples.insert(samples.size() - 1, FRONT_SPAN - offset)
	return samples


static func _add_halo(surface: SurfaceTool, thickness_ratio: float) -> void:
	# The shader projects the actual 3D lens path into this camera-facing
	# surface and calculates the glow by signed distance. Its corners are
	# never visible; every fragment outside the feathered glow is discarded.
	# UV2 carries the card thickness, so one shader/material works on every card.
	surface.set_uv2(Vector2(thickness_ratio, 0.0))
	_add_quad(surface, Vector3(-0.59, -0.13, 0.0), Vector3(-0.36, -0.13, 0.0),
		Vector3(-0.36, 0.13, 0.0), Vector3(-0.59, 0.13, 0.0),
		Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))


static func _add_chevron(surface: SurfaceTool, profile: Array, rank_y: float, thickness_ratio: float) -> void:
	var half_width := 0.0
	for p: Vector2 in profile:
		half_width = maxf(half_width, absf(p.x))
	var samples := _ribbon_samples()
	for i in range(samples.size() - 1):
		var u0 := samples[i]
		var u1 := samples[i + 1]
		for p in profile.size():
			var q := (p + 1) % profile.size()
			var a := _point(u0, profile[p], rank_y, thickness_ratio)
			var b := _point(u1, profile[p], rank_y, thickness_ratio)
			var c := _point(u1, profile[q], rank_y, thickness_ratio)
			var d := _point(u0, profile[q], rank_y, thickness_ratio)
			_add_quad(surface, a, b, c, d,
				_surface_uv(u0, profile[p], half_width), _surface_uv(u1, profile[p], half_width),
				_surface_uv(u1, profile[q], half_width), _surface_uv(u0, profile[q], half_width))

	# Close the two ends of the extruded socket so the edge is physical from
	# oblique viewing angles, including when a card tips during combat.
	var indices := Geometry2D.triangulate_polygon(PackedVector2Array(profile))
	for end in [0, samples.size() - 1]:
		var u := samples[end]
		var inward := samples[1] if end == 0 else samples[end - 1]
		var outward := (_wrap(u, 0.0, 0.0, thickness_ratio) -
			_wrap(inward, 0.0, 0.0, thickness_ratio)).normalized()
		if end != 0:
			outward = Vector3(1.0 - ARROW_SLOPE * FRONT_CUT_SLOPE, -FRONT_CUT_SLOPE, 0.0).normalized()
		for i in range(0, indices.size(), 3):
			var a := _point(u, profile[indices[i]], rank_y, thickness_ratio)
			var b := _point(u, profile[indices[i + 1]], rank_y, thickness_ratio)
			var c := _point(u, profile[indices[i + 2]], rank_y, thickness_ratio)
			_add_triangle(surface, a, b, c, outward,
				_surface_uv(u, profile[indices[i]], half_width),
				_surface_uv(u, profile[indices[i + 1]], half_width),
				_surface_uv(u, profile[indices[i + 2]], half_width))


static func _add_quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2) -> void:
	var normal := (b - a).cross(d - a).normalized()
	_add_triangle(surface, a, b, c, normal, ua, ub, uc)
	_add_triangle(surface, a, c, d, normal, ua, uc, ud)


static func _add_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3,
		ua: Vector2, ub: Vector2, uc: Vector2) -> void:
	# Godot's front face winding is clockwise.
	var reverse := (b - a).cross(c - a).dot(normal) > 0.0
	var points := [a, c if reverse else b, b if reverse else c]
	var uvs := [ua, uc if reverse else ub, ub if reverse else uc]
	for i in points.size():
		surface.set_normal(normal)
		surface.set_uv(uvs[i])
		surface.add_vertex(points[i])
