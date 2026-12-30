extends Control
## 2D composite of an Other Gods card face: frame, title plaque, framed art,
## type line and ATK / DEF / level medallions.
##
## Rendered once per card inside a SubViewport (see other_gods_card.gd) and fed
## to the front-face shader as its `face` texture. The layout constants below
## are mirrored in other_gods_card_face.gdshader so the shader can emboss the
## plates and borders drawn here.

const CANVAS_SIZE := Vector2(512.0, 828.0)
const TITLE_RECT := Rect2(40.0, 26.0, 432.0, 88.0)
const ART_FRAME := Rect2(33.0, 119.0, 446.0, 608.0)
const ART_RECT := Rect2(40.0, 126.0, 432.0, 594.0)
const ART_CHAMFER := 16.0
const STATS_RECT := Rect2(40.0, 733.0, 432.0, 69.0)
const ATK_CAPSULE := Rect2(54.0, 742.0, 162.0, 51.0)
const DEF_CAPSULE := Rect2(296.0, 742.0, 162.0, 51.0)
const PARCHMENT_TEXTURE := preload("res://assets/forest_card_test/duel/other_gods_card/preview/Parchment.png")
const BANNER_PANEL_INSET := 0.037
const BANNER_TOP := 0.029
const BANNER_HEIGHT := 0.065
const BANNER_HEADER_INSET := 0.057
const BANNER_HEADER_TOP := 0.030
const BANNER_HEADER_HEIGHT := 0.063
const BANNER_INK := Color(0.066, 0.038, 0.023)
const BANNER_SHADOW := Color(0.17, 0.10, 0.04, 0.19)
const PREVIEW_ATK_CAPSULE := Rect2(48.0, 742.0, 162.0, 51.0)
const PREVIEW_DEF_CAPSULE := Rect2(302.0, 742.0, 162.0, 51.0)
const LEVEL_CENTER := Vector2(256.0, 767.0)
const LEVEL_RADIUS := 31.0
const TYPE_RUN_MAX_LINES := 2
const TYPE_RUN_LINE_SEP := 0.3
const TYPE_RUN_ORANGE := Color(1.0, 0.62, 0.22, 1.0)
const TYPE_RUN_BLUE := Color(0.45, 0.78, 1.0, 1.0)
const STAT_INCREASE_COLOR := Color(0.40, 1.0, 0.40, 1.0)
const STAT_DECREASE_COLOR := Color(1.0, 0.35, 0.35, 1.0)
const STAT_PREVIEW_ARROW_ALPHA := 0.58

const IVORY := Color(0.96, 0.93, 0.82)
const SHADOW := Color(0.0, 0.0, 0.0, 0.72)

var card_name := "MUMMU"
var type_line := "OTHER GOD  ·  ABYSS"
var type_runs: Array = []
var stat_previews: Dictionary = {}
var art_texture: Texture2D
var art_region := Rect2(0.0, 111.0, 992.0, 1364.0)
var art_only := false
var name_banner := false
var accent := Color(0.42, 0.70, 0.98)
var ink := Color(0.045, 0.060, 0.085)
var level := 4
var attack := 1800
var defense := 900

var _title_font: FontVariation
var _banner_font: SystemFont
var _small_font: FontVariation
var _type_font: FontVariation
var _value_font: FontVariation


func configure(config: Dictionary) -> void:
	card_name = str(config.get("card_name", card_name)).to_upper()
	var configured_type_runs: Variant = config.get("type_runs", [])
	type_runs = []
	if configured_type_runs is Array:
		for run_value in configured_type_runs:
			if not (run_value is Dictionary):
				continue
			var run_copy := (run_value as Dictionary).duplicate(true)
			run_copy["text"] = str(run_copy.get("text", "")).to_upper()
			type_runs.append(run_copy)
	if not type_runs.is_empty():
		type_line = _plain_type_runs(type_runs)
	else:
		type_line = str(config.get("type_line", type_line)).to_upper()
	var configured_previews: Variant = config.get("stat_previews", {})
	stat_previews = {}
	if configured_previews is Dictionary:
		stat_previews = (configured_previews as Dictionary).duplicate(true)
	art_texture = config.get("art_texture", art_texture)
	art_region = config.get("art_region", art_region)
	art_only = bool(config.get("art_only", art_only))
	name_banner = bool(config.get("name_banner", name_banner))
	accent = config.get("accent", accent)
	ink = config.get("ink", ink)
	level = int(config.get("level", level))
	attack = int(config.get("attack", attack))
	defense = int(config.get("defense", defense))
	queue_redraw()


func set_level(value: int) -> bool:
	if level == value:
		return false
	level = value
	if art_only:
		return false
	queue_redraw()
	return true


func set_stats(new_attack: int, new_defense: int) -> bool:
	if attack == new_attack and defense == new_defense:
		return false
	attack = new_attack
	defense = new_defense
	if art_only:
		return false
	queue_redraw()
	return true


func _draw() -> void:
	var full := Rect2(Vector2.ZERO, CANVAS_SIZE)
	if art_only:
		_draw_art_only(full)
		return
	_ensure_fonts()
	_draw_vertical_gradient(full, ink.lightened(0.075), ink.darkened(0.22))
	_draw_backdrop()
	_draw_title_plaque()
	_draw_art_window()
	_draw_stats_plate()


func _ensure_fonts() -> void:
	if _title_font != null:
		return
	var base := ThemeDB.fallback_font
	_title_font = FontVariation.new()
	_title_font.base_font = base
	_title_font.variation_embolden = 0.85
	_title_font.spacing_glyph = 3
	_small_font = FontVariation.new()
	_small_font.base_font = base
	_small_font.variation_embolden = 0.55
	_small_font.spacing_glyph = 2
	_type_font = FontVariation.new()
	_type_font.base_font = base
	_type_font.variation_embolden = 0.55
	_type_font.spacing_glyph = 0
	_value_font = FontVariation.new()
	_value_font.base_font = base
	_value_font.variation_embolden = 0.65
	_value_font.spacing_glyph = 1


## Full-art face: the illustration alone fills the whole golden-ratio canvas,
## cover-cropped (no stretching). No title, type line, stats, accent border or
## corner studs: the rounded silhouette and edge come from the 3D card body
## (and from the rounded clip in the HUD preview), so the art runs to the edge
## with no inner frame and no artwork showing outside a border line.
func _draw_art_only(full: Rect2) -> void:
	draw_rect(full, ink)
	if art_texture != null:
		draw_texture_rect_region(art_texture, full, art_cover_region(art_region))
	if name_banner:
		_draw_name_banner()


## Mirrors the hover pop-up's NameAndManaPanel parchment strip and title label.
func _draw_name_banner() -> void:
	_ensure_banner_font()
	var paper := StyleBoxTexture.new()
	paper.texture = PARCHMENT_TEXTURE
	paper.modulate_color = Color(1.0, 1.0, 1.0, 0.79)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		paper.set_texture_margin(side, 12.0)
	var panel_rect := Rect2(
		CANVAS_SIZE.x * BANNER_PANEL_INSET,
		CANVAS_SIZE.y * BANNER_TOP,
		CANVAS_SIZE.x * (1.0 - 2.0 * BANNER_PANEL_INSET),
		CANVAS_SIZE.y * BANNER_HEIGHT
	)
	draw_style_box(paper, panel_rect)
	if card_name.is_empty():
		return
	var header_rect := Rect2(
		CANVAS_SIZE.x * BANNER_HEADER_INSET,
		CANVAS_SIZE.y * BANNER_HEADER_TOP,
		CANVAS_SIZE.x * (1.0 - 2.0 * BANNER_HEADER_INSET),
		CANVAS_SIZE.y * BANNER_HEADER_HEIGHT
	)
	var scale_factor := CANVAS_SIZE.y / 576.0
	var font_size := maxi(12, roundi(28.0 * scale_factor))
	var max_width := header_rect.size.x - 16.0
	while font_size > 1 and _banner_font.get_string_size(card_name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > max_width:
		font_size -= 1
	var ascent := _banner_font.get_ascent(font_size)
	var descent := _banner_font.get_descent(font_size)
	var baseline := header_rect.position.y + (header_rect.size.y + ascent - descent) * 0.5
	var origin_x := header_rect.position.x
	draw_string(
		_banner_font,
		Vector2(origin_x + 1.0, baseline + 1.0),
		card_name,
		HORIZONTAL_ALIGNMENT_CENTER,
		header_rect.size.x,
		font_size,
		BANNER_SHADOW
	)
	draw_string(
		_banner_font,
		Vector2(origin_x, baseline),
		card_name,
		HORIZONTAL_ALIGNMENT_CENTER,
		header_rect.size.x,
		font_size,
		BANNER_INK
	)


func _ensure_banner_font() -> void:
	if _banner_font != null:
		return
	_banner_font = SystemFont.new()
	_banner_font.font_names = PackedStringArray(["Times New Roman", "Liberation Serif", "Noto Serif"])
	_banner_font.font_weight = 700


## Crops the artwork to [param target_aspect] (card-face golden ratio by
## default, cover fit, centred).
static func art_cover_region(region: Rect2, target_aspect: float = -1.0) -> Rect2:
	if target_aspect <= 0.0:
		target_aspect = CANVAS_SIZE.x / CANVAS_SIZE.y
	var source_aspect := region.size.x / maxf(region.size.y, 1.0)
	if source_aspect > target_aspect:
		var width := region.size.y * target_aspect
		region.position.x += (region.size.x - width) * 0.5
		region.size.x = width
	else:
		var height := region.size.x / target_aspect
		region.position.y += (region.size.y - height) * 0.5
		region.size.y = height
	return region


func _draw_backdrop() -> void:
	# Soft accent halo around the art mount.
	for index in range(4):
		var spread := 10.0 + index * 9.0
		var halo := ART_FRAME.grow(spread)
		_rounded(halo, Color(accent, 0.05 - index * 0.011), Color(0, 0, 0, 0), 0.0, 24.0 + spread * 0.5)
	# Engraved diagonal weave over the outer frame.
	var weave := Color(accent, 0.035)
	for offset in range(-int(CANVAS_SIZE.y), int(CANVAS_SIZE.x), 16):
		draw_line(Vector2(maxf(offset, 0.0), maxf(-offset, 0.0)), Vector2(minf(offset + CANVAS_SIZE.y, CANVAS_SIZE.x), minf(CANVAS_SIZE.y, CANVAS_SIZE.x - offset)), weave, 1.0)
		draw_line(Vector2(minf(offset + CANVAS_SIZE.y, CANVAS_SIZE.x), maxf(-offset, 0.0)), Vector2(maxf(offset, 0.0), minf(CANVAS_SIZE.y, CANVAS_SIZE.x - offset)), weave, 1.0)
	# Double outer border.
	_rounded(Rect2(12, 12, CANVAS_SIZE.x - 24, CANVAS_SIZE.y - 24), Color(0, 0, 0, 0), Color(accent, 0.86), 3.0, 30.0)
	_rounded(Rect2(19, 19, CANVAS_SIZE.x - 38, CANVAS_SIZE.y - 38), Color(0, 0, 0, 0), Color(accent, 0.36), 1.4, 24.0)
	# Corner studs.
	for corner in [Vector2(32, 32), Vector2(CANVAS_SIZE.x - 32, 32), Vector2(32, CANVAS_SIZE.y - 32), Vector2(CANVAS_SIZE.x - 32, CANVAS_SIZE.y - 32)]:
		_draw_diamond(corner, 5.5, accent)


func _draw_title_plaque() -> void:
	var plate := Color(ink.lightened(0.055), 0.97)
	_rounded(TITLE_RECT, plate, Color(accent, 0.95), 2.6, 16.0)
	_rounded(TITLE_RECT.grow(-5.0), Color(0, 0, 0, 0), Color(accent, 0.30), 1.2, 12.0)
	# Inner top highlight.
	draw_line(TITLE_RECT.position + Vector2(18, 6), TITLE_RECT.position + Vector2(TITLE_RECT.size.x - 18, 6), Color(1, 1, 1, 0.07), 1.4, true)
	var title_area := Rect2(TITLE_RECT.position.x, TITLE_RECT.position.y + 2.0, TITLE_RECT.size.x, 54.0)
	var title_size := _fit_font_size(_title_font, card_name, title_area.size.x - 28.0, 42, 1)
	_draw_text(_title_font, card_name, title_area, title_size, Color(accent.lightened(0.10), 0.9), HORIZONTAL_ALIGNMENT_CENTER, Vector2(0, 2.5), SHADOW)
	_draw_text(_title_font, card_name, title_area, title_size, IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	var type_area := Rect2(TITLE_RECT.position.x + 14.0, TITLE_RECT.position.y + 57.0, TITLE_RECT.size.x - 28.0, 24.0)
	if not type_runs.is_empty():
		_draw_type_run_lines(type_area)
		return
	var type_size := _fit_font_size(_small_font, type_line, type_area.size.x, 14, 10)
	_draw_text(_small_font, type_line, type_area, type_size, accent.lightened(0.24), HORIZONTAL_ALIGNMENT_CENTER)


func _draw_art_window() -> void:
	var mount := ink.lightened(0.045)
	_rounded(ART_FRAME, mount, Color(accent, 0.9), 2.4, 16.0)
	_rounded(ART_FRAME.grow(5.0), Color(0, 0, 0, 0), Color(accent, 0.24), 1.2, 21.0)
	if art_texture != null:
		draw_texture_rect_region(art_texture, ART_RECT, art_cover_region(art_region, ART_RECT.size.x / ART_RECT.size.y))
	else:
		draw_rect(ART_RECT, ink.lightened(0.14))
	# Chamfer the four art corners so the art sits in an octagonal reliquary mount.
	var p := ART_RECT.position
	var e := ART_RECT.end
	var c := ART_CHAMFER
	draw_colored_polygon(PackedVector2Array([p, p + Vector2(c, 0), p + Vector2(0, c)]), mount)
	draw_colored_polygon(PackedVector2Array([Vector2(e.x, p.y), Vector2(e.x - c, p.y), Vector2(e.x, p.y + c)]), mount)
	draw_colored_polygon(PackedVector2Array([Vector2(p.x, e.y), Vector2(p.x + c, e.y), Vector2(p.x, e.y - c)]), mount)
	draw_colored_polygon(PackedVector2Array([e, e - Vector2(c, 0), e - Vector2(0, c)]), mount)
	var trim := Color(accent.lightened(0.18), 0.9)
	draw_line(p + Vector2(c, 0), p + Vector2(0, c), trim, 1.8, true)
	draw_line(Vector2(e.x - c, p.y), Vector2(e.x, p.y + c), trim, 1.8, true)
	draw_line(Vector2(p.x, e.y - c), Vector2(p.x + c, e.y), trim, 1.8, true)
	draw_line(e - Vector2(c, 0), e - Vector2(0, c), trim, 1.8, true)
	# Soft inner shadow below the frame's top lip.
	for step in range(4):
		draw_rect(Rect2(ART_RECT.position.x, ART_RECT.position.y + step * 3.0, ART_RECT.size.x, 3.0), Color(0, 0, 0, 0.15 * (1.0 - step / 4.0)))


func _draw_stats_plate() -> void:
	var plate := Color(ink.lightened(0.055), 0.97)
	_rounded(STATS_RECT, plate, Color(accent, 0.95), 2.6, 16.0)
	_rounded(STATS_RECT.grow(-5.0), Color(0, 0, 0, 0), Color(accent, 0.28), 1.2, 12.0)
	var has_preview_layout := not stat_previews.is_empty()
	_draw_stat_capsule(
		PREVIEW_ATK_CAPSULE if has_preview_layout else ATK_CAPSULE,
		"ATK",
		attack,
		_stat_preview_for("str")
	)
	_draw_stat_capsule(
		PREVIEW_DEF_CAPSULE if has_preview_layout else DEF_CAPSULE,
		"DEF",
		defense,
		_stat_preview_for("res")
	)
	_draw_level_medallion()


func _stat_preview_for(kind: String) -> Dictionary:
	var entry: Variant = stat_previews.get(kind, null)
	if entry is Dictionary:
		return entry as Dictionary
	return {}


func _draw_stat_capsule(rect: Rect2, caption: String, value: int, preview: Dictionary = {}) -> void:
	if preview.has("current") and preview.has("target"):
		var current_value := int(preview.get("current", value))
		var target_value := int(preview.get("target", current_value))
		if target_value != current_value:
			_draw_stat_preview_capsule(rect, caption, current_value, target_value)
			return
	_rounded(rect, ink.darkened(0.28), Color(accent, 0.52), 1.4, 15.0)
	draw_line(rect.position + Vector2(14, 5), rect.position + Vector2(rect.size.x - 14, 5), Color(1, 1, 1, 0.06), 1.2, true)
	var caption_area := Rect2(rect.position.x + 14.0, rect.position.y + 2.0, 58.0, rect.size.y - 4.0)
	_draw_text(_small_font, caption, caption_area, 15, accent.lightened(0.22), HORIZONTAL_ALIGNMENT_LEFT, Vector2(0, 1), SHADOW)
	var value_area := Rect2(rect.position.x + 6.0, rect.position.y + 1.0, rect.size.x - 22.0, rect.size.y - 2.0)
	_draw_text(_value_font, str(value), value_area, 30, Color(accent.lightened(0.3), 0.55), HORIZONTAL_ALIGNMENT_RIGHT, Vector2(0, 2), SHADOW)
	_draw_text(_value_font, str(value), value_area, 30, IVORY, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_stat_preview_capsule(
	rect: Rect2,
	caption: String,
	current_value: int,
	target_value: int
) -> void:
	_rounded(rect, ink.darkened(0.28), Color(accent, 0.52), 1.4, 15.0)
	draw_line(rect.position + Vector2(14, 5), rect.position + Vector2(rect.size.x - 14, 5), Color(1, 1, 1, 0.06), 1.2, true)
	var caption_area := Rect2(rect.position.x + 14.0, rect.position.y + 2.0, 50.0, rect.size.y - 4.0)
	_draw_text(_small_font, caption, caption_area, 15, accent.lightened(0.22), HORIZONTAL_ALIGNMENT_LEFT, Vector2(0, 1), SHADOW)
	var direction_color := STAT_INCREASE_COLOR if target_value > current_value else STAT_DECREASE_COLOR
	var current_text := str(current_value)
	var target_text := str(target_value)
	var left_limit := rect.position.x + 56.0
	var right_edge := rect.end.x - 14.0
	var arrow_width := 13.0
	var value_gap := 5.0
	var max_values_width := maxf(20.0, right_edge - left_limit)
	var font_size := 28
	while font_size > 16:
		var trial_current_w := _value_font.get_string_size(
			current_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size
		).x
		var trial_target_w := _value_font.get_string_size(
			target_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size
		).x
		var trial_group_w := trial_current_w + value_gap + arrow_width + value_gap + trial_target_w
		if trial_group_w <= max_values_width:
			break
		font_size -= 1
	var current_w := _value_font.get_string_size(
		current_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size
	).x
	var target_w := _value_font.get_string_size(
		target_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size
	).x
	var group_w := current_w + value_gap + arrow_width + value_gap + target_w
	var group_x := right_edge - group_w
	var value_y := rect.position.y + 1.0
	var value_h := rect.size.y - 2.0
	_draw_text(
		_value_font,
		current_text,
		Rect2(group_x, value_y, current_w + 3.0, value_h),
		font_size,
		direction_color,
		HORIZONTAL_ALIGNMENT_LEFT,
		Vector2(0, 2),
		SHADOW
	)
	var arrow_x := group_x + current_w + value_gap
	var center_y := rect.position.y + rect.size.y * 0.5
	var arrow_color := Color(direction_color, STAT_PREVIEW_ARROW_ALPHA)
	var arrow_head := 6.0
	draw_line(
		Vector2(arrow_x, center_y),
		Vector2(arrow_x + arrow_width, center_y),
		arrow_color,
		2.0,
		true
	)
	draw_line(
		Vector2(arrow_x + arrow_width, center_y),
		Vector2(arrow_x + arrow_width - arrow_head, center_y - arrow_head * 0.72),
		arrow_color,
		2.0,
		true
	)
	draw_line(
		Vector2(arrow_x + arrow_width, center_y),
		Vector2(arrow_x + arrow_width - arrow_head, center_y + arrow_head * 0.72),
		arrow_color,
		2.0,
		true
	)
	_draw_text(
		_value_font,
		target_text,
		Rect2(arrow_x + arrow_width + value_gap, value_y, target_w + 3.0, value_h),
		font_size,
		direction_color,
		HORIZONTAL_ALIGNMENT_LEFT,
		Vector2(0, 2),
		SHADOW
	)


func _draw_type_run_lines(rect: Rect2) -> void:
	var words := _split_type_runs_into_words(type_runs)
	if words.is_empty():
		return
	var font: Font = _type_font if _type_font != null else _small_font
	var chosen_size := 6
	var chosen_lines: Array = []
	var chosen_line_slot := 0.0
	for candidate_size in range(12, 5, -1):
		var wrapped := _wrap_type_words(words, font, candidate_size, rect.size.x)
		if wrapped.is_empty() or wrapped.size() > TYPE_RUN_MAX_LINES:
			continue
		var line_slot := font.get_height(candidate_size)
		var candidate_line_step := line_slot + TYPE_RUN_LINE_SEP
		if candidate_line_step * float(wrapped.size()) - TYPE_RUN_LINE_SEP > rect.size.y:
			continue
		chosen_size = candidate_size
		chosen_lines = wrapped
		chosen_line_slot = line_slot
		break
	if chosen_lines.is_empty():
		var fallback_wrapped := _wrap_type_words(words, font, 6, rect.size.x)
		if fallback_wrapped.is_empty():
			return
		chosen_lines = fallback_wrapped
		chosen_line_slot = font.get_height(6)
	var line_step := chosen_line_slot + TYPE_RUN_LINE_SEP
	var text_height := line_step * float(chosen_lines.size()) - TYPE_RUN_LINE_SEP
	var start_y := rect.position.y + maxf(0.0, (rect.size.y - text_height) * 0.5)
	var space_width := font.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, chosen_size).x
	var ascent := font.get_ascent(chosen_size)
	var descent := font.get_descent(chosen_size)
	var default_color := accent.lightened(0.24)
	for line_index in range(chosen_lines.size()):
		var line := chosen_lines[line_index] as Array
		if line.is_empty():
			continue
		var line_width := 0.0
		for word_index in range(line.size()):
			if word_index > 0:
				line_width += space_width
			line_width += float((line[word_index] as Dictionary).get("w", 0.0))
		var x := rect.position.x + maxf(0.0, (rect.size.x - line_width) * 0.5)
		var baseline := start_y + float(line_index) * line_step \
			+ (chosen_line_slot - (ascent + descent)) * 0.5 + ascent
		for word_index in range(line.size()):
			var word := line[word_index] as Dictionary
			var word_text := str(word.get("text", ""))
			if word_text != "":
				draw_string(
					font,
					Vector2(x, baseline),
					word_text,
					HORIZONTAL_ALIGNMENT_LEFT,
					-1,
					chosen_size,
					_type_run_color(str(word.get("color", "")), default_color)
				)
			x += float(word.get("w", 0.0))
			if word_index < line.size() - 1:
				x += space_width


func _type_run_color(token: String, default_color: Color) -> Color:
	match token:
		"orange":
			return TYPE_RUN_ORANGE
		"blue":
			return TYPE_RUN_BLUE
	return default_color


static func _plain_type_runs(runs: Array) -> String:
	var text := ""
	for run_value in runs:
		if run_value is Dictionary:
			text += str((run_value as Dictionary).get("text", ""))
	return text


static func _split_type_runs_into_words(runs: Array) -> Array:
	var words: Array = []
	var current_text := ""
	var current_color := ""
	for run_value in runs:
		if not (run_value is Dictionary):
			continue
		var run := run_value as Dictionary
		var run_text := str(run.get("text", ""))
		var run_color := str(run.get("color", ""))
		for character in run_text:
			if character == " " or character == "\n":
				if current_text != "":
					words.append({"text": current_text, "color": current_color})
					current_text = ""
				if character == "\n":
					words.append({"text": "\n", "color": ""})
				continue
			if current_text != "" and current_color != run_color:
				words.append({"text": current_text, "color": current_color})
				current_text = ""
			current_color = run_color
			current_text += character
	if current_text != "":
		words.append({"text": current_text, "color": current_color})
	return words


static func _wrap_type_words(words: Array, font: Font, font_size: int, max_width: float) -> Array:
	var lines: Array = []
	var current_line: Array = []
	var current_width := 0.0
	var space_width := font.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	for word_value in words:
		var word := word_value as Dictionary
		var word_text := str(word.get("text", ""))
		if word_text == "\n":
			if not current_line.is_empty():
				lines.append(current_line)
				current_line = []
				current_width = 0.0
			continue
		var word_width := font.get_string_size(word_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		if not current_line.is_empty() and current_width + space_width + word_width > max_width:
			lines.append(current_line)
			current_line = []
			current_width = 0.0
		if not current_line.is_empty():
			current_width += space_width
		current_line.append({
			"text": word_text,
			"color": str(word.get("color", "")),
			"w": word_width,
		})
		current_width += word_width
	if not current_line.is_empty():
		lines.append(current_line)
	return lines


func _draw_level_medallion() -> void:
	draw_circle(LEVEL_CENTER, LEVEL_RADIUS + 5.0, Color(accent, 0.16))
	draw_circle(LEVEL_CENTER, LEVEL_RADIUS, ink.lightened(0.10))
	draw_arc(LEVEL_CENTER, LEVEL_RADIUS, 0.0, TAU, 48, accent, 2.8, true)
	draw_arc(LEVEL_CENTER, LEVEL_RADIUS - 5.0, 0.0, TAU, 48, Color(accent, 0.38), 1.2, true)
	var caption_area := Rect2(LEVEL_CENTER.x - 30.0, LEVEL_CENTER.y - 21.0, 60.0, 13.0)
	_draw_text(_small_font, "LV", caption_area, 11, accent.lightened(0.22), HORIZONTAL_ALIGNMENT_CENTER)
	var value_area := Rect2(LEVEL_CENTER.x - 30.0, LEVEL_CENTER.y - 4.0, 60.0, 27.0)
	_draw_text(_value_font, str(level), value_area, 26, IVORY, HORIZONTAL_ALIGNMENT_CENTER)


func _fit_font_size(font: Font, text: String, max_width: float, base_size: int, min_size: int) -> int:
	if text.is_empty() or max_width <= 0.0:
		return base_size
	var candidate_size := base_size
	while candidate_size > min_size:
		var measured := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, candidate_size).x
		if measured <= max_width:
			break
		candidate_size -= 1
	return candidate_size


func _rounded(rect: Rect2, fill: Color, border: Color, border_width: float, radius: float) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	if border_width > 0.0:
		box.set_border_width_all(int(ceilf(border_width)))
		box.border_width_left = int(border_width)
		box.border_width_right = int(border_width)
		box.border_width_top = int(border_width)
		box.border_width_bottom = int(border_width)
	box.set_corner_radius_all(int(radius))
	box.corner_radius_top_left = int(radius)
	box.corner_radius_top_right = int(radius)
	box.corner_radius_bottom_left = int(radius)
	box.corner_radius_bottom_right = int(radius)
	box.anti_aliasing = true
	draw_style_box(box, rect)


func _draw_vertical_gradient(rect: Rect2, top: Color, bottom: Color) -> void:
	var points := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	draw_polygon(points, PackedColorArray([top, top, bottom, bottom]))


func _draw_diamond(center: Vector2, radius: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(0, -radius), center + Vector2(radius, 0),
		center + Vector2(0, radius), center + Vector2(-radius, 0),
	]), color)


func _draw_text(font: Font, text: String, rect: Rect2, font_size: int, color: Color,
		alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER, offset: Vector2 = Vector2.ZERO, shadow: Color = Color(0, 0, 0, 0)) -> void:
	if text.is_empty():
		return
	var ascent := font.get_ascent(font_size)
	var descent := font.get_descent(font_size)
	var baseline := rect.position.y + (rect.size.y + ascent - descent) * 0.5 + offset.y
	var x := rect.position.x + offset.x
	if shadow.a > 0.0:
		draw_string(font, Vector2(x, baseline + 2.0), text, alignment, rect.size.x, font_size, shadow)
	draw_string(font, Vector2(x, baseline), text, alignment, rect.size.x, font_size, color)
