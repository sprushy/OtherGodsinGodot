extends Node3D

const WindowsSelfUpdaterScript = preload("res://scripts/client/WindowsSelfUpdater.gd")
const GameCursorScript = preload("res://scripts/ui/GameCursor.gd")
const SnowV2WeatherControllerScript = preload("res://scripts/fx/SnowV2WeatherController.gd")
const DroughtWeatherControllerScript = preload("res://scripts/fx/DroughtWeatherController.gd")
const YggdrasilIntroScript = preload("res://scripts/ui/YggdrasilIntro.gd")
const DisplaySettingsScript = preload("res://scripts/core/DisplaySettings.gd")
const GAME_SCENE_PATH := "res://scenes/mainfork.tscn"
const SERVER_MODE_ARG := "server_mode"
const MATCH_CONFIG_ARG := "match_config"
const SMOKE_ROLE_ARG := "smoke_role"
const LOCKED_POWER_CURSOR_TEXTURE_PATH := "res://images/NorseLockedPowerCursor.png"
const CUSTOM_CURSOR_ACTIVE_META := &"other_gods_custom_cursor_active"
const FOREST_TORCH_ACTIVE_META := &"other_gods_forest_torch_active"
const LOCKED_POWER_CURSOR_ACTIVE_META := &"other_gods_locked_power_cursor_active"
const SOFTWARE_CURSOR_LAYER := 20000
const LOCKED_POWER_CURSOR_TARGET_HEIGHT := 72
const LOCKED_POWER_CURSOR_HOTSPOT_RATIO := Vector2(0.50, 0.28)

@export var game_scene_path: String = GAME_SCENE_PATH

var _game_instance: Node = null
var _flat_canvas_layer: CanvasLayer = null
var _software_cursor_layer: CanvasLayer = null
var _software_cursor_root: Node2D = null
var _software_cursor_sprite: Sprite2D = null
var _default_software_cursor_texture: Texture2D = null
var _locked_power_software_cursor_texture: Texture2D = null
var _software_cursor_showing_locked_power: bool = false
var _startup_intro_layer: CanvasLayer = null
var _startup_intro: YggdrasilIntroScript = null
# The instantiated menu stays out of the tree while its background prep runs.
var _game_attach_pending: bool = false
var _prepare_game_before_attach: bool = false
# Popup Window nodes seen entering the tree (see _on_tree_node_added).
var _tracked_popup_windows: Array[Window] = []

func _ready() -> void:
	print("[STARTUP] t=%dms Main3D._ready entry (engine boot + project init above this)" % Time.get_ticks_msec())
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	process_priority = -100
	var launch_args := _parse_user_args(OS.get_cmdline_user_args())
	if WindowsSelfUpdaterScript.is_update_launch(launch_args):
		var updater := WindowsSelfUpdaterScript.new()
		add_child(updater)
		updater.start(launch_args)
		return
	if _should_boot_server_runtime(launch_args):
		_boot_server_runtime()
		return

	DisplaySettingsScript.apply_saved(get_tree().root)

	_build_flat_canvas()
	# Smoke launches drive the menu directly as soon as the scene loads.
	_prepare_game_before_attach = not launch_args.has(SMOKE_ROLE_ARG)
	if _prepare_game_before_attach:
		_show_startup_intro()
	_load_game_deferred()
	GameCursorScript.ensure_registered()
	_sync_cursor_presentation()
	# Track popup Windows as they enter the tree rather than walking the whole
	# game tree every frame to decide which cursor to show.
	get_tree().node_added.connect(_on_tree_node_added)
	call_deferred("_build_software_cursor")
	_stagger_deferred("_build_snow_v2_weather", 2)
	_stagger_deferred("_build_drought_weather", 3)

func _stagger_deferred(method: StringName, frame_delay: int) -> void:
	# Startup jobs that each load a few textures get their own frames instead of
	# piling onto the first frame the intro is visible.
	for _frame in range(frame_delay):
		await get_tree().process_frame
	if is_inside_tree():
		call(method)

func _build_snow_v2_weather() -> void:
	var controller := SnowV2WeatherControllerScript.new()
	controller.name = "SnowV2WeatherController"
	add_child(controller)

func _build_drought_weather() -> void:
	var controller := DroughtWeatherControllerScript.new()
	controller.name = "DroughtWeatherController"
	add_child(controller)

func _exit_tree() -> void:
	if _game_instance != null and is_instance_valid(_game_instance) and _game_instance.get_parent() == null:
		# An instance still in its prep window has no parent to free it.
		_game_instance.free()
		_game_instance = null
	if get_tree() != null and get_tree().node_added.is_connected(_on_tree_node_added):
		get_tree().node_added.disconnect(_on_tree_node_added)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _build_software_cursor() -> void:
	_software_cursor_layer = CanvasLayer.new()
	_software_cursor_layer.name = "SoftwareCursorLayer"
	_software_cursor_layer.layer = SOFTWARE_CURSOR_LAYER
	add_child(_software_cursor_layer)

	_software_cursor_root = Node2D.new()
	_software_cursor_root.name = "SoftwareCursor"
	_software_cursor_layer.add_child(_software_cursor_root)

	var texture := GameCursorScript.build_texture()
	if texture != null:
		_default_software_cursor_texture = texture
		_software_cursor_sprite = Sprite2D.new()
		_software_cursor_sprite.name = "CursorVisual"
		_software_cursor_sprite.centered = false
		_software_cursor_root.add_child(_software_cursor_sprite)
		_apply_default_software_cursor()
	_locked_power_software_cursor_texture = _load_cropped_cursor_texture(
		LOCKED_POWER_CURSOR_TEXTURE_PATH,
		LOCKED_POWER_CURSOR_TARGET_HEIGHT
	)
	_update_software_cursor_position(get_viewport().get_mouse_position())

func _load_cropped_cursor_texture(texture_path: String, target_height: int) -> Texture2D:
	var source_texture := load(texture_path) as Texture2D
	if source_texture == null:
		return null
	var source_image := source_texture.get_image()
	if source_image == null or source_image.is_empty():
		return null
	var used_rect := source_image.get_used_rect()
	if used_rect.size.x <= 0 or used_rect.size.y <= 0:
		return null
	var cursor_image := source_image.get_region(used_rect)
	if cursor_image == null or cursor_image.is_empty():
		return null
	var cursor_scale := float(target_height) / float(cursor_image.get_height())
	var target_width := maxi(1, int(round(cursor_image.get_width() * cursor_scale)))
	cursor_image.resize(target_width, target_height, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(cursor_image)

func _apply_default_software_cursor() -> void:
	if _software_cursor_sprite == null or not is_instance_valid(_software_cursor_sprite):
		return
	_software_cursor_sprite.texture = _default_software_cursor_texture
	_software_cursor_sprite.scale = Vector2.ONE
	_software_cursor_sprite.position = -GameCursorScript.get_hotspot(_default_software_cursor_texture)
	_software_cursor_showing_locked_power = false

func _apply_locked_power_software_cursor() -> void:
	if _software_cursor_sprite == null or not is_instance_valid(_software_cursor_sprite):
		return
	_software_cursor_sprite.texture = _locked_power_software_cursor_texture
	_software_cursor_sprite.scale = Vector2.ONE
	var cursor_size := _locked_power_software_cursor_texture.get_size()
	_software_cursor_sprite.position = -Vector2(
		cursor_size.x * LOCKED_POWER_CURSOR_HOTSPOT_RATIO.x,
		cursor_size.y * LOCKED_POWER_CURSOR_HOTSPOT_RATIO.y
	)
	_software_cursor_showing_locked_power = true

func _update_software_cursor_position(window_position: Vector2) -> void:
	if _software_cursor_root == null or not is_instance_valid(_software_cursor_root):
		return
	_software_cursor_root.position = window_position

func _has_viewport_meta(meta_name: StringName) -> bool:
	var root_viewport := get_viewport()
	return root_viewport != null and _is_cursor_meta_active(root_viewport.get_meta(meta_name, false))

func _is_cursor_meta_active(meta_value: Variant) -> bool:
	if meta_value is Dictionary:
		for entry_value in (meta_value as Dictionary).values():
			if entry_value is Object:
				if is_instance_valid(entry_value):
					return true
			elif bool(entry_value):
				return true
		return false
	return bool(meta_value)

func _has_custom_cursor_active() -> bool:
	return _has_viewport_meta(CUSTOM_CURSOR_ACTIVE_META)

func _has_software_custom_cursor_active() -> bool:
	var root_viewport := get_viewport()
	return root_viewport != null \
		and _is_software_custom_cursor_meta(root_viewport.get_meta(CUSTOM_CURSOR_ACTIVE_META, false))

func _is_software_custom_cursor_meta(meta_value: Variant) -> bool:
	if not (meta_value is Dictionary):
		return false
	return bool((meta_value as Dictionary).get("software_cursor", false))

# Returns true when an embedded popup Window (ConfirmationDialog, AcceptDialog,
# FileDialog, etc.) is currently visible in the game subtree. Such popups render
# as real OS sub-windows, so the layer-1000 software cursor cannot draw over
# them; while one is open we must fall back to the hardware cursor so the player
# still sees a pointer over the dialog.
func _has_open_embedded_popup_window() -> bool:
	if _game_instance == null or not is_instance_valid(_game_instance):
		return false
	# Windows are collected once as they enter the tree (cheap, O(1) per node);
	# this only re-checks that short list, pruning freed entries as it goes.
	# The previous full-tree walk ran every frame and scaled with the whole UI.
	var open_popup := false
	var live_count := 0
	for index in range(_tracked_popup_windows.size()):
		var window := _tracked_popup_windows[index]
		if window == null or not is_instance_valid(window):
			continue
		_tracked_popup_windows[live_count] = window
		live_count += 1
		if not open_popup and window.is_inside_tree() and window.visible \
				and _game_instance.is_ancestor_of(window):
			open_popup = true
	_tracked_popup_windows.resize(live_count)
	return open_popup

func _on_tree_node_added(node: Node) -> void:
	if node is Window and node != get_window() and not _tracked_popup_windows.has(node):
		_tracked_popup_windows.append(node)

func _sync_cursor_presentation() -> void:
	var locked_power_cursor_active := _has_viewport_meta(LOCKED_POWER_CURSOR_ACTIVE_META)
	var custom_cursor_active := _has_custom_cursor_active()
	var software_custom_cursor_active := _has_software_custom_cursor_active()
	var popup_window_open := _has_open_embedded_popup_window()
	if _has_viewport_meta(FOREST_TORCH_ACTIVE_META) and not popup_window_open:
		if is_instance_valid(_software_cursor_root):
			_software_cursor_root.hide()
		if Input.mouse_mode != Input.MOUSE_MODE_HIDDEN:
			Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
		return
	var flat_default_pointer := not software_custom_cursor_active \
		and not locked_power_cursor_active \
		and not custom_cursor_active
	if _software_cursor_sprite == null or not is_instance_valid(_software_cursor_sprite):
		if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		return
	# Flat menu screens should never briefly lose the hardware pointer while the
	# optional software cursor layer catches up.
	var suppress_software_cursor := popup_window_open or flat_default_pointer
	var use_locked_power_software_cursor := locked_power_cursor_active \
		and _locked_power_software_cursor_texture != null \
		and not suppress_software_cursor
	if use_locked_power_software_cursor and not _software_cursor_showing_locked_power:
		_apply_locked_power_software_cursor()
	elif not use_locked_power_software_cursor and _software_cursor_showing_locked_power:
		_apply_default_software_cursor()
	if _software_cursor_root != null and is_instance_valid(_software_cursor_root):
		_software_cursor_root.visible = use_locked_power_software_cursor \
			or (not suppress_software_cursor and not locked_power_cursor_active and not custom_cursor_active)
	var show_hardware_cursor := suppress_software_cursor \
		or (not software_custom_cursor_active \
			and not use_locked_power_software_cursor \
			and (custom_cursor_active or locked_power_cursor_active))
	var desired_mouse_mode := Input.MOUSE_MODE_VISIBLE if show_hardware_cursor else Input.MOUSE_MODE_HIDDEN
	if Input.mouse_mode != desired_mouse_mode:
		Input.set_mouse_mode(desired_mouse_mode)

func _build_flat_canvas() -> void:
	_flat_canvas_layer = CanvasLayer.new()
	_flat_canvas_layer.name = "Flat2DCanvas"
	_flat_canvas_layer.layer = 100
	add_child(_flat_canvas_layer)

func _show_startup_intro() -> void:
	_startup_intro_layer = CanvasLayer.new()
	_startup_intro_layer.name = "StartupIntroLayer"
	_startup_intro_layer.layer = 300
	add_child(_startup_intro_layer)

	_startup_intro = YggdrasilIntroScript.new()
	_startup_intro_layer.add_child(_startup_intro)
	print("[STARTUP] t=%dms Yggdrasil intro started" % Time.get_ticks_msec())

func _remove_startup_intro_layer() -> void:
	if _startup_intro_layer == null:
		return
	_startup_intro_layer.queue_free()
	_startup_intro_layer = null
	_startup_intro = null

func _report_game_scene_load_error(message: String) -> void:
	push_error(message)
	if _startup_intro != null:
		_startup_intro.show_load_error()
	else:
		get_tree().quit(1)

func _load_game_deferred() -> void:
	await get_tree().process_frame
	if _startup_intro != null:
		# Let the intro draw once before requesting the menu's resources.
		await get_tree().process_frame
	var load_started_ms := Time.get_ticks_msec()
	var request_err := ResourceLoader.load_threaded_request(game_scene_path)
	if request_err != OK:
		_load_game_immediately()
		return
	# NOTE: do not load GDScript resources on the main thread inside this loop.
	# GDScript compilation is serialized behind a global cache lock, so a
	# load() here blocks until the worker has finished the whole scene graph
	# (measured: 20 s for the first card script), freezing the intro. The card
	# catalog starts warming as soon as the worker finishes loading the scene.
	while true:
		var status := ResourceLoader.load_threaded_get_status(game_scene_path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			break
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
			continue
		_report_game_scene_load_error("Main3D: threaded load of %s failed (status %d)" % [game_scene_path, status])
		return
	var scene: Resource = ResourceLoader.load_threaded_get(game_scene_path)
	print("[STARTUP] t=%dms mainfork.tscn threaded load took %dms" % [
		Time.get_ticks_msec(),
		Time.get_ticks_msec() - load_started_ms
	])
	_instantiate_loaded_game_scene(scene)

func _load_game_immediately() -> void:
	var load_started_ms := Time.get_ticks_msec()
	var scene := load(game_scene_path)
	print("[STARTUP] t=%dms mainfork.tscn load took %dms" % [
		Time.get_ticks_msec(),
		Time.get_ticks_msec() - load_started_ms
	])
	_instantiate_loaded_game_scene(scene)

func _instantiate_loaded_game_scene(scene: Resource) -> void:
	if not (scene is PackedScene):
		_report_game_scene_load_error("Main3D: could not load embedded game scene at %s" % game_scene_path)
		return
	var instantiate_started_ms := Time.get_ticks_msec()
	_game_instance = (scene as PackedScene).instantiate()
	print("[STARTUP] t=%dms mainfork.tscn instantiate took %dms (MainMenu._ready runs when added to tree)" % [
		Time.get_ticks_msec(),
		Time.get_ticks_msec() - instantiate_started_ms
	])
	if _prepare_game_before_attach:
		# Wait for the profile and assets before _ready() consumes them.
		_game_attach_pending = true
		# The menu script lives on the scene's "Control" child, not the root.
		var pending_menu := _get_embedded_menu_control()
		if pending_menu != null and pending_menu.has_method("prepare_startup_background"):
			pending_menu.call("prepare_startup_background")
		print("[STARTUP] t=%dms game scene instantiated; background prep before attach" % Time.get_ticks_msec())
		return
	_attach_game_instance()

func _startup_prep_ready() -> bool:
	var pending_menu := _get_embedded_menu_control()
	if pending_menu == null or not pending_menu.has_method("poll_startup_background"):
		return true
	return bool(pending_menu.call("poll_startup_background"))

func _attach_game_instance() -> void:
	if _game_instance == null or not is_instance_valid(_game_instance) or _game_instance.get_parent() != null:
		return
	var pending_menu := _get_embedded_menu_control()
	if _startup_intro != null and pending_menu != null and pending_menu.has_method("set_startup_intro"):
		pending_menu.call("set_startup_intro", _startup_intro)
	_game_attach_pending = false
	var attach_started_ms := Time.get_ticks_msec()
	_flat_canvas_layer.add_child(_game_instance)
	print("[STARTUP] t=%dms mainfork.tscn added to tree (MainMenu._ready complete, attach took %dms)" % [
		Time.get_ticks_msec(),
		Time.get_ticks_msec() - attach_started_ms
	])
	call_deferred("_remove_startup_intro_layer")

func _process(_delta: float) -> void:
	if _game_attach_pending and _startup_prep_ready():
		_attach_game_instance()
	_update_software_cursor_position(get_viewport().get_mouse_position())
	_sync_cursor_presentation()

func _get_embedded_menu_control() -> Control:
	if _game_instance == null or not is_instance_valid(_game_instance):
		return null
	return _game_instance.get_node_or_null("Control") as Control

func _boot_server_runtime() -> void:
	# Each dedicated match starts a fresh process. Loading mainfork also loads
	# and initializes the menu, board, practice scenes and their presentation
	# resources before the match port can open. Only the bootstrap is needed.
	var bootstrap_script := load("res://scripts/server/ServerRuntimeBootstrap.gd") as Script
	if bootstrap_script == null:
		push_error("Main3D: could not load server runtime bootstrap")
		get_tree().quit(1)
		return
	var bootstrap := bootstrap_script.new() as Node
	# Preserve the existing mount for lobby RPCs and match runtime children.
	bootstrap.name = "Main"
	add_child(bootstrap)
	set_process(false)
	set_process_input(false)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_update_software_cursor_position((event as InputEventMouseMotion).position)

func _parse_user_args(args: PackedStringArray) -> Dictionary:
	var parsed: Dictionary = {}
	for arg in args:
		var parts := String(arg).split("=", false, 1)
		if parts.size() != 2:
			continue
		parsed[str(parts[0]).strip_edges()] = str(parts[1]).strip_edges()
	return parsed

func _should_boot_server_runtime(launch_args: Dictionary) -> bool:
	if str(launch_args.get(MATCH_CONFIG_ARG, "")).strip_edges() != "":
		return true
	var requested_mode := str(launch_args.get(SERVER_MODE_ARG, "")).strip_edges().to_lower()
	if requested_mode == "lobby":
		return true
	return OS.has_feature("dedicated_server")

