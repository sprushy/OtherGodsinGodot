extends Node3D
## Painted sleep runes floating in the Forest world, always facing the camera.
## Each instance starts with a fresh breath when Sleep becomes visible.

const GLYPH := preload("res://images/ui/sleep_z.png")
const BREATH_PERIOD := 3.0
const RELEASE_SPACING := 0.16
const LIFETIME := 7.8
const GLYPHS_PER_BREATH := 3
const BREATHS_IN_POOL := 3
const GLYPH_COUNT := GLYPHS_PER_BREATH * BREATHS_IN_POOL

var card_width := 0.054
var phase_offset := 0.0
var _glyphs: Array[Sprite3D] = []
var _start_time := 0.0


func _ready() -> void:
	_start_time = float(Time.get_ticks_msec()) * 0.001
	for i in range(GLYPH_COUNT):
		var glyph := Sprite3D.new()
		glyph.name = "DreamZ%d" % i
		glyph.texture = GLYPH
		glyph.pixel_size = card_width * 0.47 / float(GLYPH.get_width())
		glyph.shaded = false
		glyph.double_sided = true
		glyph.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glyph.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		glyph.no_depth_test = false
		glyph.visible = false
		add_child(glyph)
		_glyphs.append(glyph)
	_update_glyphs()


func _process(_delta: float) -> void:
	_update_glyphs()


func _update_glyphs() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		for glyph in _glyphs:
			glyph.hide()
		return
	var axes := camera.global_basis.orthonormalized()
	var clock := float(Time.get_ticks_msec()) * 0.001 - _start_time
	var breath_time := fposmod(clock, BREATH_PERIOD)
	# A short exhale drives the release and the pulse of every existing Z.
	var breath := smoothstep(0.0, 0.30, breath_time) * (1.0 - smoothstep(0.55, 1.15, breath_time))
	for i in range(_glyphs.size()):
		var glyph := _glyphs[i]
		var column := i % GLYPHS_PER_BREATH
		var row := int(i / GLYPHS_PER_BREATH)
		var since_first_release := clock - float(row) * BREATH_PERIOD - float(column) * RELEASE_SPACING
		if since_first_release < 0.0:
			glyph.hide()
			continue
		var elapsed := fposmod(since_first_release, BREATH_PERIOD * BREATHS_IN_POOL)
		if elapsed >= LIFETIME:
			glyph.hide()
			continue
		var age := elapsed / LIFETIME
		var opacity := smoothstep(0.0, 0.30, elapsed) * (1.0 - smoothstep(0.70, 0.94, age))
		var grow := smoothstep(0.0, 0.60, age)
		var drift := sin(age * TAU + float(column) * 0.8 + phase_offset) * 0.035
		# Each exhale releases a vertical group, with the first Z highest.
		# A camera-facing offset lifts it clear of the card face without
		# inheriting a card's stance/flip rotation.
		var offset := axes.x * card_width * (age * 0.10 + drift) \
			+ axes.y * card_width * (0.05 + float(2 - column) * 0.19 + age * 1.08) \
			+ axes.z * card_width * (0.24 + age * 0.18)
		var tilt := deg_to_rad(-8.0 + age * 14.0 + sin(age * TAU) * 3.0)
		var glyph_scale := lerpf(0.23 / 0.47, 0.34 / 0.47, grow) * (0.90 + 0.10 * breath)
		var basis := (axes * Basis(Vector3.BACK, tilt)).scaled(Vector3.ONE * glyph_scale)
		glyph.global_transform = Transform3D(basis, global_position + offset)
		glyph.modulate = Color(1.0, 1.0, 1.0, opacity * (0.78 + 0.18 * breath))
		glyph.visible = opacity > 0.005
