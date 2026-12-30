extends Control
## Hosts the actual Forest world in the match's window. Only the HUD is 2D;
## no render texture, SubViewportContainer or board resampling is involved.
const SCENE_PATH := "res://assets/forest_card_test/forest_duel.tscn"
const LIVE_PATH := "res://scripts/ui/ForestLiveDuel.gd"
const DIRECT_BOARD_GROUP := &"forest_direct_board"

var host: Control
var _world: Node3D
var _live: Node3D
var _hud_surface: Control
var _requested := false
var _load_failed := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	if DisplayServer.get_name() == "headless":
		return
	add_to_group(DIRECT_BOARD_GROUP)
	host.visibility_changed.connect(_on_host_visibility_changed)

func _on_host_visibility_changed() -> void:
	# Cached match scenes can be shown and hidden independently of the menu.
	# Defer the tree mutation until the visibility notification has completed.
	call_deferred("_refresh_from_host")

func _refresh_from_host() -> void:
	if is_instance_valid(host) and is_inside_tree():
		host.call("_layout_forest_backdrop")

func set_active(active: bool) -> void:
	_requested = active
	var wanted := _requested and is_instance_valid(host) and host.is_visible_in_tree() \
		and get_viewport() == get_tree().root and DisplayServer.get_name() != "headless"
	if not wanted:
		_remove_world()
		return
	if not is_instance_valid(_world) and not _load_failed:
		_build_world()
	visible = has_live_view()

func _build_world() -> void:
	# Cached matches can be switched in the same frame. Only one direct board
	# may register its camera and WorldEnvironment with the window.
	for presenter in get_tree().get_nodes_in_group(DIRECT_BOARD_GROUP):
		if presenter != self and presenter.call("has_live_view"):
			presenter.call("_remove_world")
	# Load on the main scene thread, not in the threaded menu warm-up graph.
	var live_script := ResourceLoader.load(LIVE_PATH, "GDScript") as GDScript
	var scene := ResourceLoader.load(SCENE_PATH, "PackedScene") as PackedScene
	if live_script == null or not live_script.can_instantiate() or scene == null or not scene.can_instantiate():
		_fail_load("Forest Duel renderer failed to load; the match has no board.")
		return
	var world := scene.instantiate() as Node3D
	if world == null:
		_fail_load("Forest Duel scene has no 3D root.")
		return
	var live_node := world.get_node_or_null("OGDuelScenario") as Node3D
	var hud := world.get_node_or_null("OGDuelScenario/HUD")
	if live_node == null or hud == null:
		world.free()
		_fail_load("Forest Duel scene is missing its match controller or HUD.")
		return
	live_node.set_script(live_script)
	if not live_node.has_method("sync_match"):
		world.free()
		_fail_load("Forest Duel match controller failed to initialize.")
		return
	var board := world.get_node_or_null("Board")
	if board != null:
		board.set("embedded_match", true)
	_world = world
	_live = live_node
	_live.set("host", host)
	_live.set("match_surface", self)
	hud.set("live_mode", true)
	# Node3D renders directly in the same root viewport as the menu and match.
	add_child(_world)
	if not has_live_view():
		_fail_load("Forest Duel match controller failed to initialize.")
		return
	# Keep Forest HUD controls beside OG's controls in the same canvas, under
	# the existing transient overlays and modal prompts. The original HUD
	# controller still owns the surface and all of its connections.
	_hud_surface = hud.get("_surface") as Control
	if not is_instance_valid(_hud_surface):
		_fail_load("Forest Duel HUD failed to initialize.")
		return
	_hud_surface.reparent(self, false)
	_hud_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The original torch's canvas art must appear above OG's match canvas;
	# its world art, light and canopy occlusion remain entirely in 3D.
	if board != null:
		var cursor := board.call("get_torch_cursor") as CanvasLayer
		if cursor != null:
			var canvas_owner: Node = self
			while canvas_owner != null and not canvas_owner is CanvasLayer:
				canvas_owner = canvas_owner.get_parent()
			if canvas_owner is CanvasLayer:
				cursor.layer = (canvas_owner as CanvasLayer).layer + 8
	var camera := world.get_node_or_null("DuelCamera") as Camera3D
	if camera != null:
		camera.make_current()

func _fail_load(message: String) -> void:
	_load_failed = true
	push_warning(message)
	_remove_world()

func _remove_world() -> void:
	hide()
	var old_surface := _hud_surface
	var old_world := _world
	_hud_surface = null
	_world = null
	_live = null
	if is_instance_valid(old_surface):
		# Remove immediately so cached matches do not intercept the new HUD.
		old_surface.hide()
		if old_surface.get_parent() == self:
			remove_child(old_surface)
			old_surface.queue_free()
	if is_instance_valid(old_world):
		# Leaving the tree unregisters its camera, WorldEnvironment and lights;
		# hiding a Control would not hide its 3D or CanvasLayer descendants.
		remove_child(old_world)
		old_world.queue_free()

func has_live_view() -> bool:
	return is_instance_valid(_world) and is_instance_valid(_live) \
		and _live.has_method("sync_match") and _live.has_meta("forest_live_ready")

## True once this presentation failed to load and gave the board back to the
## legacy interface. The host keeps the legacy board mounted in that case.
func load_failed() -> bool:
	return _load_failed

func sync_match() -> void:
	if visible and is_instance_valid(_live):
		_live.call("sync_match")

func _gui_input(event: InputEvent) -> void:
	# This full-screen control replaces the SubViewportContainer's input
	# surface. Child HUD widgets and OG modal dialogs receive GUI input first.
	if not visible or not is_instance_valid(_live) or not event is InputEventMouse:
		return
	var pointer := event.duplicate() as InputEventMouse
	pointer.position = get_global_transform_with_canvas() * event.position
	_live.call("handle_board_pointer", pointer)
	accept_event()

func zone_screen_rect(zone: Zone) -> Rect2:
	if visible and is_instance_valid(_live):
		return _live.call("zone_screen_rect", zone)
	return Rect2()
