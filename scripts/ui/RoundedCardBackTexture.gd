@tool
extends ImageTexture

## Radii in source pixels, in top-left, top-right, bottom-left, bottom-right order.
@export var corner_radii := Vector4.ZERO:
	set(value):
		corner_radii = value
		_refresh_texture()

@export var artwork: Texture2D:
	set(value):
		artwork = value
		_refresh_texture()

func _refresh_texture() -> void:
	if artwork == null:
		return
	var artwork_image := artwork.get_image()
	if artwork_image == null or artwork_image.is_empty():
		return
	artwork_image.convert(Image.FORMAT_RGBA8)
	var width := artwork_image.get_width()
	var height := artwork_image.get_height()
	for corner in range(4):
		var radius := clampf(corner_radii[corner], 0.0, minf(width, height) * 0.5)
		var extent := ceili(radius)
		var on_right := corner % 2 == 1
		var on_bottom := corner >= 2
		for y in range(extent):
			for x in range(extent):
				var distance := Vector2(radius - x - 0.5, radius - y - 0.5).length()
				var coverage := clampf(radius + 0.5 - distance, 0.0, 1.0)
				if coverage >= 1.0:
					continue
				var px := width - 1 - x if on_right else x
				var py := height - 1 - y if on_bottom else y
				var pixel := artwork_image.get_pixel(px, py)
				pixel.a *= coverage
				artwork_image.set_pixel(px, py, pixel)
	set_image(artwork_image)
