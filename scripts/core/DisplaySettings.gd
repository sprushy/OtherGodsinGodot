extends RefCounted

const SETTINGS_PATH := "user://settings.cfg"
const SECTION := "display"
const FULLSCREEN := "fullscreen"
const WINDOWED := "windowed"
const DEFAULT_WINDOW_SIZE := Vector2i(1280, 720)
const MIN_RENDER_SIZE := Vector2i(1280, 720)
const NATIVE_RESOLUTION := Vector2i.ZERO
const WINDOW_FRAME_ALLOWANCE := Vector2i(32, 64)
const PRESETS: Array[Vector2i] = [
	Vector2i(1024, 576),
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
	Vector2i(3840, 2160),
]

static func can_change_window() -> bool:
	return OS.has_feature("pc") and DisplayServer.get_name() != "headless" and not Engine.is_embedded_in_editor()

static func load_preferences(settings_path: String = SETTINGS_PATH) -> Dictionary:
	var config := ConfigFile.new()
	config.load(settings_path)
	var window_size = config.get_value(SECTION, "window_size", DEFAULT_WINDOW_SIZE)
	var resolution = config.get_value(SECTION, "render_resolution", NATIVE_RESOLUTION)
	return {
		"mode": WINDOWED if config.get_value(SECTION, "mode", FULLSCREEN) == WINDOWED else FULLSCREEN,
		"window_size": window_size if window_size is Vector2i and window_size.x > 0 and window_size.y > 0 else DEFAULT_WINDOW_SIZE,
		"render_resolution": resolution if resolution is Vector2i and resolution in PRESETS and resolution.x >= MIN_RENDER_SIZE.x else NATIVE_RESOLUTION,
	}

static func save_preferences(preferences: Dictionary, settings_path: String = SETTINGS_PATH) -> void:
	var config := ConfigFile.new()
	config.load(settings_path)
	config.set_value(SECTION, "mode", preferences.mode)
	config.set_value(SECTION, "window_size", preferences.window_size)
	config.set_value(SECTION, "render_resolution", preferences.render_resolution)
	var error := config.save(settings_path)
	if error != OK:
		push_warning("Could not save display settings: %s" % error_string(error))

static func apply_saved(window: Window) -> void:
	if not can_change_window():
		return
	var args := OS.get_cmdline_args()
	for override in ["--windowed", "--fullscreen", "--maximized", "--resolution", "-w", "-f", "-m"]:
		if override in args:
			return
	apply(window, load_preferences())

static func apply(window: Window, preferences: Dictionary) -> void:
	var screen_size := DisplayServer.screen_get_size(window.current_screen)
	if preferences.mode == FULLSCREEN:
		window.mode = Window.MODE_FULLSCREEN
		_apply_render_resolution(window, resolve_render_resolution(preferences.render_resolution, screen_size))
		return

	_apply_render_resolution(window, NATIVE_RESOLUTION)
	var usable_rect := DisplayServer.screen_get_usable_rect(window.current_screen)
	var target := fit_window_size(preferences.window_size, usable_rect.size)
	var leaving_macos_fullscreen := OS.get_name() == "macOS" and window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	if leaving_macos_fullscreen:
		# AppKit restores the previous window frame when the fullscreen animation ends.
		window.size_changed.connect(_set_windowed_geometry.bind(window, target, usable_rect), Object.CONNECT_ONE_SHOT | Object.CONNECT_DEFERRED)
	window.mode = Window.MODE_WINDOWED
	if not leaving_macos_fullscreen:
		_set_windowed_geometry(window, target, usable_rect)

static func _set_windowed_geometry(window: Window, target: Vector2i, usable_rect: Rect2i) -> void:
	if window.mode == Window.MODE_WINDOWED and window.size != target:
		window.size = target
		@warning_ignore("integer_division")
		window.position = usable_rect.position + (usable_rect.size - target) / 2

static func _apply_render_resolution(window: Window, resolution: Vector2i) -> void:
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	if resolution == NATIVE_RESOLUTION:
		window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		window.content_scale_size = Vector2i(
			ProjectSettings.get_setting("display/window/size/viewport_width"),
			ProjectSettings.get_setting("display/window/size/viewport_height")
		)
	else:
		# Keep the desktop mode and upscale the game's viewport to fill the screen.
		window.content_scale_size = resolution
		window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT

static func fit_window_size(requested: Vector2i, usable_size: Vector2i) -> Vector2i:
	if usable_size.x <= WINDOW_FRAME_ALLOWANCE.x or usable_size.y <= WINDOW_FRAME_ALLOWANCE.y:
		return requested
	var available := usable_size - WINDOW_FRAME_ALLOWANCE
	var scale := minf(1.0, minf(float(available.x) / requested.x, float(available.y) / requested.y))
	return Vector2i(Vector2(requested) * scale).max(Vector2i.ONE)

static func resolve_render_resolution(resolution: Vector2i, screen_size: Vector2i) -> Vector2i:
	if resolution.x >= screen_size.x or resolution.y >= screen_size.y:
		return NATIVE_RESOLUTION
	return resolution

static func expanded_render_size(resolution: Vector2i, screen_size: Vector2i) -> Vector2i:
	if resolution == NATIVE_RESOLUTION or screen_size.x <= 0 or screen_size.y <= 0:
		return screen_size
	var scale := maxf(float(resolution.x) / screen_size.x, float(resolution.y) / screen_size.y)
	return Vector2i((Vector2(screen_size) * scale).floor()).max(resolution)

static func window_size_options(usable_size: Vector2i, current: Vector2i) -> Array[Vector2i]:
	var options: Array[Vector2i] = []
	for preset in PRESETS:
		if fit_window_size(preset, usable_size) == preset:
			options.append(preset)
	if current not in options:
		options.append(current)
	options.sort()
	return options

static func render_resolution_options(screen_size: Vector2i) -> Array[Vector2i]:
	var options: Array[Vector2i] = [NATIVE_RESOLUTION]
	for preset in PRESETS:
		if preset.x >= MIN_RENDER_SIZE.x and resolve_render_resolution(preset, screen_size) == preset:
			options.append(preset)
	return options
