extends RichTextLabel
## Preserve standard keyword tooltips, with rich inline symbols for God Death.

func _make_custom_tooltip(for_text: String) -> Object:
	if for_text.strip_edges() != str(BaseCard.KEYWORD_HINTS.get("God Death", "")):
		return null

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", get_theme_stylebox("panel", "TooltipPanel"))
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.custom_minimum_size = Vector2(300, 0)
	label.custom_maximum_size = Vector2(300, -1)
	label.size.x = 300
	var font_size := get_theme_font_size("font_size", "TooltipLabel")
	label.add_theme_font_size_override("normal_font_size", font_size)
	label.add_theme_font_size_override("bold_font_size", font_size)
	label.add_theme_color_override("default_color", get_theme_color("font_color", "TooltipLabel"))
	panel.add_child(label)
	label.text = BaseCard.get_keyword_description_bbcode("God Death", font_size)
	return panel
