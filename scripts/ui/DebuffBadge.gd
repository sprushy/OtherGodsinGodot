class_name DebuffBadge
extends RefCounted

const SIZE := 50.0
const GAP := 4.0
const DRAIN_FLASH_SECONDS := 0.9

static func flash_red(badge: Control, elapsed_seconds: float = 0.0) -> void:
	if badge == null or elapsed_seconds >= DRAIN_FLASH_SECONDS:
		return
	var flash := ColorRect.new()
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	badge.add_child(flash)
	var update_flash := func(elapsed: float) -> void:
		var pulse := absf(sin(elapsed / DRAIN_FLASH_SECONDS * PI * 3.0))
		flash.color = Color(1.0, 0.02, 0.02, pulse * 0.78)
	update_flash.call(elapsed_seconds)
	var tween := badge.create_tween()
	tween.tween_method(update_flash, elapsed_seconds, DRAIN_FLASH_SECONDS, DRAIN_FLASH_SECONDS - elapsed_seconds)
	tween.tween_callback(flash.queue_free)

static func create(preview: Control, count: int = 1) -> PanelContainer:
	if preview == null:
		return null
	var badge := PanelContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.18, 0.02, 0.02, 0.95)
	style.border_color = Color(1.0, 0.28, 0.24, 0.98)
	style.shadow_color = Color(0.28, 0.02, 0.02, 0.52)
	style.shadow_size = 4
	style.corner_radius_top_left = 11
	style.corner_radius_top_right = 11
	style.corner_radius_bottom_left = 11
	style.corner_radius_bottom_right = 11
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		style.set_border_width(side, 1)
	badge.add_theme_stylebox_override("panel", style)
	badge.add_child(preview)

	add_stack_count(preview, count, Color(1.0, 0.28, 0.24))
	return badge

static func add_stack_count(preview: Control, count: int, color: Color) -> void:
	if count <= 1:
		return
	var count_label := Label.new()
	count_label.text = "x%d" % count
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	count_label.add_theme_font_size_override("font_size", 18)
	count_label.add_theme_color_override("font_color", color)
	count_label.add_theme_color_override("font_outline_color", Color.BLACK)
	count_label.add_theme_constant_override("outline_size", 4)
	count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.add_child(count_label)
	count_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	count_label.offset_right = -3
	count_label.offset_bottom = -2
