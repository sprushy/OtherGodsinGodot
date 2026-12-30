extends RefCounted
## Colors and circular masks for the live Forest Duel god/power profiles.

const CIRCLE := preload("res://scripts/ui/forest_circle_art.gdshader")
const INK := Color(0.040, 0.062, 0.055, 0.97)
const IVORY := Color(0.94, 0.94, 0.83)
const COPPER := Color(0.93, 0.72, 0.43)

static func circle_style(extent: float, color: Color = INK) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(0.62, 0.70, 0.56, 0.85)
	style.set_border_width_all(2)
	style.set_corner_radius_all(int(extent * 0.5))
	style.corner_detail = 24
	return style

static func circle_art(control: CanvasItem) -> void:
	var material := ShaderMaterial.new()
	material.shader = CIRCLE
	control.material = material

