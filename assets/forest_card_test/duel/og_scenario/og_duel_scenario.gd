extends Node3D
## Playable godless/powerless Other Gods scenario on the Forest compact board.
## Side 0 (near) is the human player; Side 1 (far) is a simple bot opponent.

signal life_changed(side: int, life_ratio: float)
signal back_requested

enum Destruction { OTHER_GODS, GLASS_CRACK, MDPRO4_GRAVE_1 }

const CATALOG := preload("res://assets/forest_card_test/duel/og_scenario/og_catalog.gd")
const CARD_DATA := preload("res://assets/forest_card_test/duel/og_scenario/og_duel_card.gd")
const OTHER_GODS_CARD := preload("res://assets/forest_card_test/duel/other_gods_card/other_gods_card.gd")
const OTHER_GODS_FX := preload("res://assets/forest_card_test/duel/other_gods/card_destruction_fx.gd")
const MARK_SHADER := preload("res://assets/forest_card_test/duel/duel_marks.gdshader")
const REFERENCE_TRAILS := preload("res://assets/forest_card_test/duel/comparison/mdpro3_trails.tres")
const REFERENCE_TRAIL_SHADER := preload("res://assets/forest_card_test/duel/comparison/reference_trail.gdshader")
const TRAIL_LIBRARY := &"mdpro3"
const EARTH_SECONDARY := preload("res://assets/forest_card_test/duel/comparison/trail_textures/fxt_Trail_atkeah_02.png")
const MDPRO4_DIVINE_TRAIL := preload("res://assets/forest_card_test/duel/comparison/mdpro4/divine_trail.png")
const TRAIL_TEXTURES := {
	&"dak": preload("res://assets/forest_card_test/duel/comparison/trail_textures/fxt_Trail_atkdak_01.png"),
	&"dve": preload("res://assets/forest_card_test/duel/comparison/trail_textures/fxt_Trail_atkdve_01.png"),
	&"eah": preload("res://assets/forest_card_test/duel/comparison/trail_textures/fxt_Trail_atkeah_01.png"),
	&"fie": preload("res://assets/forest_card_test/duel/comparison/trail_textures/fxt_Trail_atkfie_01.png"),
	&"lit": preload("res://assets/forest_card_test/duel/comparison/trail_textures/fxt_Trail_atklit_01.png"),
	&"wtr": preload("res://assets/forest_card_test/duel/comparison/trail_textures/fxt_Trail_atkwtr_01.png"),
	&"wid": preload("res://assets/forest_card_test/duel/comparison/trail_textures/fxt_Trail_atkwin_01.png"),
}
const TRAIL_PALETTES := {
	&"dak": [Color(0.09, 0.0, 0.27), Color(1.0, 0.0, 0.75)],
	&"dve": [Color(1.0, 0.73, 0.18), Color.WHITE],
	&"eah": [Color(0.44, 0.25, 0.036), Color(0.73, 0.39, 0.11)],
	&"fie": [Color(1.0, 0.016, 0.0), Color(1.0, 0.31, 0.0)],
	&"lit": [Color(1.0, 0.76, 0.09), Color(1.0, 0.91, 0.25)],
	&"wtr": [Color(0.0, 0.12, 1.0), Color(0.0, 0.97, 1.0)],
	&"wid": [Color(0.03, 0.56, 0.0), Color(0.39, 1.0, 0.35)],
}

const CHARGE := preload("res://assets/forest_card_test/duel/audio/charge.wav")
const RUSH := preload("res://assets/forest_card_test/duel/audio/rush.wav")
const STRIKE := preload("res://assets/forest_card_test/duel/audio/strike.wav")
const GUARD_HIT := preload("res://assets/forest_card_test/duel/audio/guard_hit.wav")
const DIRECT_HITS := [preload("res://assets/forest_card_test/duel/audio/direct_near.wav"), preload("res://assets/forest_card_test/duel/audio/direct_far.wav")]
const BATTLE_METERS := [preload("res://assets/forest_card_test/duel/audio/meter_near.wav"), preload("res://assets/forest_card_test/duel/audio/meter_far.wav")]
const WELL_ARRIVAL := preload("res://assets/forest_card_test/duel/audio/well_arrival.wav")
const BREAK := preload("res://assets/forest_card_test/duel/audio/break.wav")
const TRANSFER := preload("res://assets/forest_card_test/duel/audio/transfer.wav")
const DRAW_SOUND := preload("res://audio/draw.ogg")

const CARD_WIDTH := 0.054
const GOLDEN := 1.61803398875
const CARD_SIZE := Vector2(CARD_WIDTH, CARD_WIDTH * GOLDEN)
const BOARD_Y := 0.008
const LANE_COUNT := 7
const LANE_PITCH := 0.062
const ROW_COUNT := 2
const ROW_Z := [[-0.050, -0.146], [0.045, 0.146]]
const BOT_LANE_PRIORITY := [3, 2, 4, 1, 5, 0, 6]
const STARTING_FRONTLINE := [["harii_warrior", "valkyrie_warrior"], ["brown_bear", "lesser_mushussu"]]
const PLAYER_ENDS := [Vector3(0.0, BOARD_Y, -0.233), Vector3(0.0, BOARD_Y, 0.233)]
## Direct strikes target the full band beyond the far field row. The small gap
## keeps that band from stealing drops on the back edge of the reserve row.
const DIRECT_ZONE_HALF_WIDTH := 0.228
const DIRECT_ZONE_NEAR_Z := 0.194
const DIRECT_ZONE_FAR_Z := 0.266
const DIRECT_ROW_GAP := 0.004
const GRAVE_MARKERS := [^"GraveNear", ^"GraveFar"]
const GRAVE_POSITIONS := [Vector3(-0.2625, 0.009, -0.101), Vector3(0.2625, 0.009, 0.101)]
const GRAVE_FLOOR_DROP := 0.0156
const GRAVE_CARD_SCALE := 0.67
## Physical draw-deck stacks seated flush on the carved stone deck slabs (y=0.0146)
## directly behind GraveNear/GraveFar: x∈[±0.2336, ±0.3034], z∈[±0.1557, ±0.2605].
const DECK_BASES := [Vector3(-0.2685, 0.0150, -0.2081), Vector3(0.2685, 0.0150, 0.2081)]
const DECK_LAYER_STEP := 0.00068
const DECK_LAYER_THICKNESS_RATIO := 0.012
const DECK_STACK_MAX := 40

const STARTING_FOLLOWERS := 100
const STARTING_HAND := 5
const HAND_LIMIT := 7
const FATIGUE_START_TURN := 98
const HEAVY_ATTACK_STR := 26
const TRAIL_STEPS := 24
const DRAG_THRESHOLD := 7.0

const COLOR_SUMMON := Color(0.38, 0.94, 0.72)
const COLOR_MOVE := Color(0.42, 0.78, 1.0)
const COLOR_ATTACK := Color(1.0, 0.45, 0.30)
const COLOR_DIRECT := Color(1.0, 0.78, 0.28)
const COLOR_SELECTED := Color(1.0, 0.86, 0.45)
const COLOR_HOVER := Color(0.95, 1.0, 0.92)

const Mode := CARD_DATA.Mode

@onready var _board_cards_root: Node3D = $BoardCards
@onready var _deck_stacks_root: Node3D = $DeckStacks
@onready var _grave_cards_root: Node3D = $GraveCards
@onready var _zone_marks_root: Node3D = $ZoneMarks
@onready var _trail: MeshInstance3D = $AttackTrail
@onready var _trail_animation: AnimationPlayer = $TrailAnimation
@onready var _impact: Node3D = $Impact
@onready var _flash: MeshInstance3D = $Impact/Flash
@onready var _sparks: CPUParticles3D = $Impact/Sparks
@onready var _light: OmniLight3D = $Impact/Light
@onready var _hud = $HUD
@onready var _stages = $AttackStages
@onready var _mdpro4_effects = $MDPro4Effects
@onready var _grave_ghosts = $GraveGhosts

var _trail_mesh := ImmediateMesh.new()
var _reference_layers: Array[MeshInstance3D] = []
var _active_ref_layers := 0
var _ref_animation_name: StringName = &""
var _ref_entry_time := 0.0
var _drag_arrow: MeshInstance3D
var _drag_arrow_mesh := ImmediateMesh.new()

var _deck_layers: Array = [[], []]
var _deck_marks: Array[MeshInstance3D] = [null, null]
var _hovered_deck := -1
var _grave_displays: Array[MeshInstance3D] = [null, null]
var _slot_marks: Array = []
var _direct_marks: Array[MeshInstance3D] = [null, null]

var _rng := RandomNumberGenerator.new()
var _next_uid := 1
var _all_cards: Dictionary = {}
var _decks: Array = [[], []]
var _hands: Array = [[], []]
var _graves: Array = [[], []]
var _board: Array = [] # [side][row][lane] -> card or null
var _followers: Array[int] = [STARTING_FOLLOWERS, STARTING_FOLLOWERS]
var _mana: Array[int] = [0, 2]

var _turn_number := 1
var _active_side := 0
var _phase_text := "UPKEEP"
var _normal_summon_used := false
var _has_resolved_attack := false
var _game_over := false
var _busy := false
var _waiting_prompt := false
var _auto_start := true
var _destruction: int = Destruction.OTHER_GODS

# Selection / drag / hover state for human input.
var _selected_hand_uid := -1
var _selected_board_card = null
var _hovered_board_card = null
var _dragging_hand_uid := -1
var _dragging_board_card = null
var _board_press_card = null
var _board_press_pos := Vector2.ZERO
var _hover_drop_target: Dictionary = {}
var _pinned_card_key := ""

# Pending interactive prompt payloads.
var _pending_summon: Dictionary = {}
var _pending_attack: Dictionary = {}
var _pending_stance_card = null
var _pending_intercept: Dictionary = {}
var _prompt_resolve: Callable = Callable()
var _last_prompt_choice: StringName = &""


func _ready() -> void:
	_rng.randomize()
	_trail.mesh = _trail_mesh
	_init_reference_trails()
	_init_drag_arrow()
	_build_slot_marks()
	_build_deck_stacks()
	_connect_hud()
	if _auto_start:
		start_new_match()


func _init_reference_trails() -> void:
	for index in range(4):
		var layer := MeshInstance3D.new()
		layer.name = "ReferenceTrail%d" % index
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		layer.mesh = ImmediateMesh.new()
		var material := ShaderMaterial.new()
		material.shader = REFERENCE_TRAIL_SHADER
		material.render_priority = 14
		layer.material_override = material
		layer.hide()
		add_child(layer)
		_reference_layers.append(layer)
	if not _trail_animation.has_animation_library(TRAIL_LIBRARY):
		_trail_animation.add_animation_library(TRAIL_LIBRARY, REFERENCE_TRAILS)


func _init_drag_arrow() -> void:
	_drag_arrow = MeshInstance3D.new()
	_drag_arrow.name = "DragArrow"
	_drag_arrow.mesh = _drag_arrow_mesh
	_drag_arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.render_priority = 15
	_drag_arrow.material_override = mat
	_drag_arrow.hide()
	add_child(_drag_arrow)


func _connect_hud() -> void:
	_hud.end_turn_requested.connect(_on_end_turn_requested)
	_hud.restart_requested.connect(start_new_match)
	_hud.back_requested.connect(back_requested.emit)
	_hud.destruction_changed.connect(func(index: int) -> void: _destruction = index)
	_hud.choice_selected.connect(_on_hud_choice_selected)
	_hud.hand_clicked.connect(_on_hand_clicked)
	_hud.hand_drag_started.connect(_on_hand_drag_started)
	_hud.hand_drag_moved.connect(_on_hand_drag_moved)
	_hud.hand_drag_ended.connect(_on_hand_drag_ended)
	_hud.hand_right_clicked.connect(_on_hand_right_clicked)
	_hud.hand_hovered.connect(_on_hand_hovered)
	_hud.inspector_dismissed.connect(func() -> void: _pinned_card_key = "")
	_hud.follower_display_changed.connect(_on_follower_display_changed)


func _on_follower_display_changed(side: int, value: int, animated: bool) -> void:
	if animated:
		life_changed.emit(side, clampf(float(value) / float(STARTING_FOLLOWERS), 0.0, 1.0))


# --- Board geometry & static visuals ----------------------------------------

func slot_position(side: int, row: int, lane: int) -> Vector3:
	var x := (float(LANE_COUNT - 1) * 0.5 - float(lane)) * LANE_PITCH
	return Vector3(x, BOARD_Y, float(ROW_Z[side][row]))


func _build_slot_marks() -> void:
	_slot_marks.clear()
	for side in range(2):
		var rows: Array = []
		for row in range(ROW_COUNT):
			var lanes: Array = []
			for lane in range(LANE_COUNT):
				var mark := _make_mark("Slot_%d_%d_%d" % [side, row, lane], Vector2(0.059, 0.094), 0, COLOR_SUMMON)
				mark.position = slot_position(side, row, lane) + Vector3.UP * 0.0018
				lanes.append(mark)
			rows.append(lanes)
		_slot_marks.append(rows)
		var direct := _make_mark(
			"DirectTarget_%d" % side,
			Vector2(DIRECT_ZONE_HALF_WIDTH * 2.0, DIRECT_ZONE_FAR_Z - DIRECT_ZONE_NEAR_Z),
			0,
			COLOR_DIRECT
		)
		var direct_z := (DIRECT_ZONE_NEAR_Z + DIRECT_ZONE_FAR_Z) * 0.5
		direct.position = Vector3(0.0, BOARD_Y + 0.0022, direct_z * (1.0 if side == 1 else -1.0))
		_direct_marks[side] = direct


func _make_mark(node_name: String, size: Vector2, pattern: int, tint: Color) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	var mark := MeshInstance3D.new()
	mark.name = node_name
	mark.mesh = quad
	mark.rotation_degrees.x = -90.0
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = MARK_SHADER
	mat.render_priority = 12
	mat.set_shader_parameter("pattern", pattern)
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("intensity", 0.9)
	mark.material_override = mat
	mark.hide()
	_zone_marks_root.add_child(mark)
	return mark


func _build_deck_stacks() -> void:
	for child in _deck_stacks_root.get_children():
		_deck_stacks_root.remove_child(child)
		child.queue_free()
	_deck_layers = [[], []]
	for side in range(2):
		var base: Vector3 = DECK_BASES[side]
		var stack: Array[Node3D] = []
		var yaw := 0.0 if side == 0 else PI
		for index in range(DECK_STACK_MAX):
			var layer := OTHER_GODS_CARD.new()
			layer.name = "Deck_%d_%02d" % [side, index]
			layer.use_own_face_viewport = false
			layer.show_combat_badge = false
			layer.art_only = false
			layer.thickness_ratio = DECK_LAYER_THICKNESS_RATIO
			layer.bevel_ratio = 0.003
			layer.accent_color = Color(0.46, 0.72, 0.62) if side == 0 else Color(0.82, 0.60, 0.38)
			layer.ink_color = Color(0.045, 0.062, 0.056)
			layer.position = base + Vector3(0.0, float(index) * DECK_LAYER_STEP, 0.0)
			# Flip upside down so the card back faces up (+Y).
			layer.rotation = Vector3(0.0, yaw, PI)
			_deck_stacks_root.add_child(layer)
			var body := layer.get_node_or_null(^"CardBody") as MeshInstance3D
			if body != null and index > 0 and index < DECK_STACK_MAX - 1:
				body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			stack.append(layer)
		_deck_layers[side] = stack
		var mark := _make_mark("DeckMark_%d" % side, Vector2(0.064, 0.100), 0, COLOR_SELECTED if side == 0 else COLOR_MOVE)
		mark.position = base + Vector3(0.0, 0.002, 0.0)
		_deck_marks[side] = mark


func _update_deck_stacks() -> void:
	for side in range(2):
		var count: int = _decks[side].size()
		var stack: Array = _deck_layers[side]
		for index in range(stack.size()):
			var layer := stack[index] as Node3D
			if layer != null:
				layer.visible = index < count
		var mark := _deck_marks[side]
		if mark != null:
			var top_y: float = DECK_BASES[side].y + float(maxi(count - 1, 0)) * DECK_LAYER_STEP + 0.0025
			mark.position.y = top_y


func _deck_top_node(side: int) -> Node3D:
	var count: int = _decks[side].size()
	if count <= 0:
		return null
	var stack: Array = _deck_layers[side]
	var idx := mini(count - 1, stack.size() - 1)
	return stack[idx] as Node3D


func _deck_top_position(side: int) -> Vector3:
	var node := _deck_top_node(side)
	if node != null:
		return node.global_position
	return to_global(DECK_BASES[side])


func _deck_screen_geometry(side: int) -> Dictionary:
	var camera := get_viewport().get_camera_3d()
	var top_pos := _deck_top_position(side)
	if camera == null:
		var fb := get_viewport().get_visible_rect().size
		return {
			"center": Vector2(fb.x * (0.86 if side == 0 else 0.14), fb.y * (0.78 if side == 0 else 0.16)),
			"size": Vector2(72.0, 116.0),
			"rotation": 0.0,
		}
	var center := camera.unproject_position(top_pos)
	var hw := CARD_SIZE.x * 0.5
	var hh := CARD_SIZE.y * 0.5
	var right_pt := camera.unproject_position(top_pos + Vector3(-hw, 0.0, 0.0))
	var left_pt := camera.unproject_position(top_pos + Vector3(hw, 0.0, 0.0))
	var top_pt := camera.unproject_position(top_pos + Vector3(0.0, 0.0, hh))
	var bottom_pt := camera.unproject_position(top_pos + Vector3(0.0, 0.0, -hh))
	var w := maxf(32.0, left_pt.distance_to(right_pt))
	var h := maxf(52.0, top_pt.distance_to(bottom_pt))
	return {"center": center, "size": Vector2(w, h), "rotation": 0.0}


func _deck_at(screen_point: Vector2) -> int:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return -1
	var origin := camera.project_ray_origin(screen_point)
	var direction := camera.project_ray_normal(screen_point)
	for side in range(2):
		if _decks[side].is_empty():
			continue
		var top_y: float = DECK_BASES[side].y + float(maxi(_decks[side].size() - 1, 0)) * DECK_LAYER_STEP
		var center_world := to_global(Vector3(DECK_BASES[side].x, top_y, DECK_BASES[side].z))
		var hit: Variant = Plane(Vector3.UP, center_world).intersects_ray(origin, direction)
		if hit == null:
			continue
		var local := to_local(hit as Vector3)
		if absf(local.x - DECK_BASES[side].x) <= CARD_SIZE.x * 0.62 and absf(local.z - DECK_BASES[side].z) <= CARD_SIZE.y * 0.62:
			return side
	return -1


func _animate_draw_card(side: int, card, delay: float = 0.0, duration_override: float = -1.0) -> void:
	if card == null:
		return
	_play_sound(DRAW_SOUND, 1.0 if side == 0 else 1.08, -5.0)
	var geom := _deck_screen_geometry(side)
	if side == 0:
		_hud.play_draw_animation(card.uid, card.def_id, geom.center, geom.size, float(geom.rotation), delay, duration_override)
	else:
		_hud.play_opponent_draw_animation(geom.center, geom.size, float(geom.rotation))


func _show_deck_contents(side: int) -> void:
	if _waiting_prompt or _game_over:
		return
	var count: int = _decks[side].size()
	if side == 1:
		_waiting_prompt = true
		_hud.show_choice(
			"Bot Deck",
			"%d card(s) remaining in the opponent's deck." % count,
			[{"id": "close", "label": "Close"}],
			&"deck_inspect"
		)
		return
	var counts: Dictionary = {}
	for card in _decks[0]:
		var name_str: String = card.display_name()
		counts[name_str] = int(counts.get(name_str, 0)) + 1
	var names: Array = counts.keys()
	names.sort()
	var lines: PackedStringArray = PackedStringArray()
	for n in names:
		lines.append("%dx %s" % [int(counts[n]), str(n)])
	var summary := "Empty deck." if lines.is_empty() else "\n".join(lines)
	_waiting_prompt = true
	_hud.show_choice(
		"Your Deck (%d remaining)" % count,
		summary + "\n(Order is shuffled and hidden.)",
		[{"id": "close", "label": "Close"}],
		&"deck_inspect"
	)


func _grave_position(side: int) -> Vector3:
	var marker := get_parent().get_node_or_null(GRAVE_MARKERS[side]) as Marker3D
	if marker != null:
		return to_local(marker.global_position)
	return GRAVE_POSITIONS[side]


func _clear_grave_display(side: int) -> void:
	var display := _grave_displays[side]
	if display != null:
		_grave_cards_root.remove_child(display)
		display.queue_free()
		_grave_displays[side] = null


func _settle_grave_card(card: OTHER_GODS_CARD, side: int) -> void:
	_clear_grave_display(side)
	var display := card.make_grave_display()
	display.name = "GraveCardNear" if side == 0 else "GraveCardFar"
	var rim := _grave_position(side)
	var settled_y := rim.y - GRAVE_FLOOR_DROP + card.get_thickness() * GRAVE_CARD_SCALE * 0.5
	display.position = rim
	display.basis = Basis(Vector3.UP, PI * 0.5 if side == 0 else -PI * 0.5) * display.basis
	display.scale = Vector3.ONE * GRAVE_CARD_SCALE
	_grave_cards_root.add_child(display)
	# The grave owns the printed face after the game removes the defeated unit.
	var face_viewport := card.get_face_viewport()
	if face_viewport != null:
		face_viewport.reparent(display, false)
		var face := display.get_surface_override_material(0) as ShaderMaterial
		face.set_shader_parameter("face", face_viewport.get_texture())
	_grave_displays[side] = display
	var fall := display.create_tween()
	fall.tween_property(display, "position:y", settled_y, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await fall.finished


# --- Match lifecycle --------------------------------------------------------

func set_rng_seed(seed_value: int) -> void:
	_rng.seed = seed_value


func start_new_match() -> void:
	_clear_match_nodes()
	_reset_board_array()
	_all_cards.clear()
	_decks = [[], []]
	_hands = [[], []]
	_graves = [[], []]
	_next_uid = 1
	_followers = [STARTING_FOLLOWERS, STARTING_FOLLOWERS]
	_mana = [0, 2]
	_turn_number = 2
	_active_side = 0
	_normal_summon_used = false
	_has_resolved_attack = false
	_game_over = false
	_busy = false
	_waiting_prompt = false
	_selected_hand_uid = -1
	_selected_board_card = null
	_hovered_board_card = null
	_dragging_hand_uid = -1
	_dragging_board_card = null
	_board_press_card = null
	_hover_drop_target.clear()
	_pinned_card_key = ""
	_pending_summon.clear()
	_pending_attack.clear()
	_pending_stance_card = null
	_pending_intercept.clear()
	_drag_arrow.hide()
	_grave_ghosts.clear()
	_hud.reset_ui()

	for side in range(2):
		var list: Array = CATALOG.deck_list(side)
		_shuffle_array(list)
		for def_id in list:
			var card = CARD_DATA.new()
			card.setup(_next_uid, str(def_id), side)
			_next_uid += 1
			_all_cards[card.uid] = card
			_decks[side].append(card)
		_seed_frontline(side)
		for _i in range(STARTING_HAND):
			_draw_card(side)
		life_changed.emit(side, 1.0)

	_update_deck_stacks()
	_sync_hud()
	for i in range(_hands[0].size()):
		_animate_draw_card(0, _hands[0][i], 0.08 + float(i) * 0.11, 0.85)
	_hud.add_log("Forest test starts on turn 2 with creatures on both frontlines.")
	_begin_turn(0)


func _seed_frontline(side: int) -> void:
	var lineup: Array = STARTING_FRONTLINE[side]
	for index in range(lineup.size()):
		var definition: String = lineup[index]
		var deck: Array = _decks[side]
		var deck_index := deck.find_custom(func(entry) -> bool: return entry.def_id == definition)
		if deck_index < 0:
			continue
		var card = deck.pop_at(deck_index)
		card.in_hand = false
		card.row = 0
		card.lane = 2 + index * 2
		_board[side][card.row][card.lane] = card
		card.node = _create_board_card_node(card)


func _clear_match_nodes() -> void:
	for child in _board_cards_root.get_children():
		_board_cards_root.remove_child(child)
		child.queue_free()
	for side in range(2):
		_clear_grave_display(side)
	_hide_all_marks()


func _reset_board_array() -> void:
	_board = []
	for _side in range(2):
		var rows: Array = []
		for _row in range(ROW_COUNT):
			var lanes: Array = []
			for _lane in range(LANE_COUNT):
				lanes.append(null)
			rows.append(lanes)
		_board.append(rows)


func _shuffle_array(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func _draw_card(side: int):
	if _decks[side].is_empty():
		return null
	var card = _decks[side].pop_back()
	card.in_hand = true
	card.in_grave = false
	card.row = -1
	card.lane = -1
	_hands[side].append(card)
	_update_deck_stacks()
	return card


func _begin_turn(side: int) -> void:
	if _game_over:
		return
	_active_side = side
	_normal_summon_used = false
	_has_resolved_attack = false
	_selected_hand_uid = -1
	_selected_board_card = null
	_phase_text = "UPKEEP"

	for card in _get_board_cards(side):
		card.reset_turn_actions()

	# Fatigue from turn 98 onward.
	if _turn_number >= FATIGUE_START_TURN:
		@warning_ignore("integer_division")
		var fatigue := 7 * (1 + int((_turn_number - FATIGUE_START_TURN) / 7))
		_change_followers(side, -fatigue)
		_hud.add_log("Turn %d Fatigue: %s loses %d Followers." % [_turn_number, _side_name(side), fatigue])
		if _check_game_over():
			return

	# Automatic +1 mana on upkeep except turn 1.
	if _turn_number > 1:
		_mana[side] += 1
		_hud.add_log("Turn %d — %s gains +1 automatic Mana." % [_turn_number, _side_name(side)])
	else:
		_hud.add_log("Turn %d — %s goes first (no auto Mana, no attacks)." % [_turn_number, _side_name(side)])

	_sync_hud()
	_refresh_highlights()

	if side == 0:
		_show_upkeep_prompt()
	else:
		_run_bot_turn()


func _show_upkeep_prompt() -> void:
	_waiting_prompt = true
	var deck_empty: bool = _decks[0].is_empty()
	var choices := [
		{"id": "mana", "label": "+4 Mana  (now %d → %d)" % [_mana[0], _mana[0] + 4]},
		{"id": "draw", "label": "Draw 1 Card  (%d in deck)" % _decks[0].size(), "disabled": deck_empty},
	]
	_hud.set_hint("Upkeep: click your deck on the board (bottom-right) or choose +4 Mana / Draw 1 Card.")
	_hud.show_choice("Turn %d Upkeep" % _turn_number, "Choose your upkeep bonus (or click your deck to draw):", choices, &"upkeep")
	_sync_hud()
	_refresh_highlights()


func _apply_upkeep_choice(side: int, choice_id: StringName) -> void:
	if choice_id == &"draw" and not _decks[side].is_empty():
		var drawn = _draw_card(side)
		_hud.add_log("%s draws a card%s." % [_side_name(side), (": " + drawn.display_name()) if side == 0 and drawn != null else ""])
		_phase_text = "MAIN / COMBAT"
		_sync_hud()
		_animate_draw_card(side, drawn)
	else:
		_mana[side] += 4
		_hud.add_log("%s takes +4 Mana (%d total)." % [_side_name(side), _mana[side]])
		_phase_text = "MAIN / COMBAT"
		_sync_hud()
	if side == 0:
		_hud.set_hint("Drag a hand card to summon, click badge switch for stance, drag Frontline creatures to attack.")
	_refresh_highlights()


func _on_end_turn_requested() -> void:
	if _game_over or _busy or _waiting_prompt or _active_side != 0:
		return
	_selected_hand_uid = -1
	_selected_board_card = null
	_hide_all_marks()
	_begin_end_phase(0)


func _begin_end_phase(side: int) -> void:
	if _game_over:
		return
	_phase_text = "END PHASE"
	_sync_hud()
	if _hands[side].size() > HAND_LIMIT:
		if side == 0:
			_show_discard_prompt()
			return
		else:
			_bot_discard_to_limit()
	_turn_number += 1
	_begin_turn(1 - side)


func _show_discard_prompt() -> void:
	_waiting_prompt = true
	var excess: int = _hands[0].size() - HAND_LIMIT
	var choices: Array = []
	for card in _hands[0]:
		choices.append({
			"id": str(card.uid),
			"label": "Discard %s (Cost %d, STR %d / RES %d / SPD %d)" % [
				card.display_name(), card.mana_cost(), card.strength(), card.resilience(), card.speed()
			],
		})
	_hud.set_hint("Hand limit is 7. Discard %d more card(s)." % excess)
	_hud.show_choice("End Phase — Discard", "Select a card to discard down to %d (%d over)." % [HAND_LIMIT, excess], choices, &"discard")


func _discard_card_from_hand(side: int, card) -> void:
	if card == null:
		return
	_hands[side].erase(card)
	card.in_hand = false
	card.in_grave = true
	_graves[side].append(card)
	_hud.add_log("%s discards %s." % [_side_name(side), card.display_name()])
	_sync_hud()


func _change_followers(side: int, delta: int) -> void:
	_followers[side] = maxi(0, _followers[side] + delta)
	life_changed.emit(side, float(_followers[side]) / float(STARTING_FOLLOWERS))


func _check_game_over() -> bool:
	if _game_over:
		return true
	var p0_dead := _followers[0] <= 0
	var p1_dead := _followers[1] <= 0
	if not p0_dead and not p1_dead:
		return false
	_game_over = true
	_waiting_prompt = false
	_busy = false
	_hide_all_marks()
	_drag_arrow.hide()
	var title := "DRAW"
	var sub := "Both sides fell to 0 Followers on turn %d." % _turn_number
	var victory := false
	if p1_dead and not p0_dead:
		title = "VICTORY"
		sub = "You reduced the Bot's Followers to 0 on turn %d (%d remaining)." % [_turn_number, _followers[0]]
		victory = true
	elif p0_dead and not p1_dead:
		title = "DEFEAT"
		sub = "Your Followers fell to 0 on turn %d (Bot had %d remaining)." % [_turn_number, _followers[1]]
	_hud.add_log("=== " + title + " ===")
	_hud.show_game_over(title, sub, victory)
	_sync_hud()
	return true


# --- Card node creation & visual sync ---------------------------------------

func _create_board_card_node(card, hide_identity: bool = false) -> Node3D:
	var node := OTHER_GODS_CARD.new()
	node.name = "Card_%d_%s" % [card.uid, card.def_id]
	var cfg: Dictionary = CATALOG.face_config(card.def_id, hide_identity)
	node.card_name = str(cfg.get("card_name", ""))
	node.type_line = str(cfg.get("type_line", ""))
	node.art_texture = cfg.get("art_texture")
	node.art_region = cfg.get("art_region", Rect2(0, 0, 1, 1))
	node.art_only = false
	node.level = int(cfg.get("level", 0))
	node.attack = int(cfg.get("attack", 0))
	node.defense = int(cfg.get("defense", 0))
	node.accent_color = cfg.get("accent", Color(0.42, 0.70, 0.98))
	node.ink_color = cfg.get("ink", Color(0.045, 0.060, 0.085))
	node.show_combat_badge = not hide_identity
	node.native_stats = true
	node.preview_details = CATALOG.make_stealth_details() if hide_identity else CATALOG.make_details(card.def_id)
	node.position = slot_position(card.side, card.row, card.lane)
	node.rotation = _home_rotation(card.side)
	_board_cards_root.add_child(node)
	node.set_face_mode(OTHER_GODS_CARD.FaceMode.LIT_BEVEL)
	node.set_combat_base_stats(card.strength(), card.resilience())
	node.set_defending(card.mode != Mode.AGGRESSIVE)
	node.set_stealth(card.mode == Mode.STEALTH)
	return node


func _reveal_stealth_card(card, new_mode: int) -> void:
	var was_stealth: bool = card.mode == Mode.STEALTH
	card.mode = new_mode
	if card.node == null:
		return
	if was_stealth and card.side == 1:
		# Rebuild node with real printed face and combat badge once enemy Stealth is revealed.
		var old_node: Node3D = card.node
		card.node = _create_board_card_node(card, false)
		_board_cards_root.remove_child(old_node)
		old_node.queue_free()
	else:
		card.node.call("set_stealth", false)
		card.node.call("set_defending", new_mode != Mode.AGGRESSIVE)


func _home_rotation(side: int) -> Vector3:
	return Vector3.ZERO if side == 0 else Vector3(0.0, PI, 0.0)


func _card_is_hidden_to_human(card) -> bool:
	return card != null and card.side == 1 and card.mode == Mode.STEALTH


func _card_inspector_key(card) -> String:
	return "card_%d_%s" % [card.uid, "hidden" if _card_is_hidden_to_human(card) else "open"]


# --- Rules queries ----------------------------------------------------------

func _get_board_cards(side: int) -> Array:
	var out: Array = []
	for row in range(ROW_COUNT):
		for lane in range(LANE_COUNT):
			var c = _board[side][row][lane]
			if c != null:
				out.append(c)
	return out


func _get_card_at(side: int, row: int, lane: int):
	if side < 0 or side > 1 or row < 0 or row >= ROW_COUNT or lane < 0 or lane >= LANE_COUNT:
		return null
	return _board[side][row][lane]


func _can_summon_card(side: int, card) -> bool:
	if _game_over or _normal_summon_used or side != _active_side or card == null:
		return false
	return _mana[side] >= card.mana_cost() and not _get_empty_slots(side).is_empty()


func _get_empty_slots(side: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for row in range(ROW_COUNT):
		for lane in range(LANE_COUNT):
			if _board[side][row][lane] == null:
				out.append(Vector2i(row, lane))
	return out


func _get_adjacent_empty_slots(card) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if card == null or not card.is_on_board() or not card.can_take_minor():
		return out
	var other_row: int = 1 - card.row
	for delta in [-1, 1]:
		var lane: int = card.lane + delta
		if lane >= 0 and lane < LANE_COUNT and _board[card.side][card.row][lane] == null:
			out.append(Vector2i(card.row, lane))
	for delta in [-1, 0, 1]:
		var lane: int = card.lane + delta
		if lane >= 0 and lane < LANE_COUNT and _board[card.side][other_row][lane] == null:
			out.append(Vector2i(other_row, lane))
	return out


func _can_card_attack(card, allow_auto_stance_switch: bool = true) -> bool:
	if _game_over or card == null or not card.is_on_board():
		return false
	if card.side != _active_side or _turn_number <= 1:
		return false
	if card.row != 0 or card.summoned_after_attack or not card.can_take_major():
		return false
	if card.mode == Mode.AGGRESSIVE:
		return true
	return allow_auto_stance_switch and not card.minor_used


func _get_eligible_uf_allies(primary) -> Array:
	var out: Array = []
	if primary == null:
		return out
	for card in _get_board_cards(primary.side):
		if card == primary:
			continue
		if _can_card_attack(card, false):
			out.append(card)
	return out


func _get_eligible_interceptors(defender_side: int, target_card, attack_speed: int) -> Array:
	var target_depth := 2 if target_card == null else int(target_card.row)
	var out: Array = []
	for card in _get_board_cards(defender_side):
		if card == target_card or not card.can_take_major():
			continue
		var row_distance := target_depth - int(card.row)
		if card.mode == Mode.AGGRESSIVE:
			if row_distance < 2:
				continue
			if card.speed() < attack_speed:
				continue
		elif card.mode == Mode.STEALTH:
			if row_distance < 1:
				continue
			if card.speed() < attack_speed:
				continue
		else:
			# Face-up Defensive intercepts regardless of Speed.
			if row_distance < 1:
				continue
		out.append(card)
	return out


func _attack_speed_of(attackers: Array) -> int:
	var min_speed := 999
	for card in attackers:
		min_speed = mini(min_speed, card.speed())
	return 0 if min_speed == 999 else min_speed


func _attack_strength_of(attackers: Array) -> int:
	var total := 0
	for card in attackers:
		total += card.strength()
	return total


# --- Actions: Summon, Move, Stance, Attack ----------------------------------

func execute_summon(side: int, card, row: int, lane: int, mode: int) -> bool:
	if not _can_summon_card(side, card):
		return false
	if row < 0 or row >= ROW_COUNT or lane < 0 or lane >= LANE_COUNT:
		return false
	if _board[side][row][lane] != null:
		return false
	_mana[side] -= card.mana_cost()
	_hands[side].erase(card)
	card.in_hand = false
	card.row = row
	card.lane = lane
	card.mode = mode
	card.summoned_after_attack = _has_resolved_attack
	if mode == Mode.STEALTH:
		card.minor_used = true
		card.major_used = true
	else:
		card.minor_used = true
		card.major_used = false
	_board[side][row][lane] = card
	card.node = _create_board_card_node(card, side == 1 and mode == Mode.STEALTH)
	# Subtle drop-in animation.
	var end_pos := slot_position(side, row, lane)
	card.node.position = end_pos + Vector3.UP * 0.055
	var tween: Tween = card.node.create_tween()
	tween.tween_property(card.node, "position", end_pos, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_normal_summon_used = true
	var mode_name := "Aggressive" if mode == Mode.AGGRESSIVE else ("Defensive" if mode == Mode.DEFENSIVE else "Stealth")
	var shown_name: String = "a Stealth creature" if (side == 1 and mode == Mode.STEALTH) else card.display_name()
	_hud.add_log("%s summons %s (%s, %s %d)." % [
		_side_name(side), shown_name, mode_name, "Frontline" if row == 0 else "Reserve", lane + 1
	])
	_sync_hud()
	_refresh_highlights()
	return true


func execute_move(card, row: int, lane: int) -> bool:
	if card == null or not card.is_on_board() or not card.can_take_minor():
		return false
	if row < 0 or row >= ROW_COUNT or lane < 0 or lane >= LANE_COUNT:
		return false
	if _board[card.side][row][lane] != null:
		return false
	var adjacent := _get_adjacent_empty_slots(card)
	if not adjacent.has(Vector2i(row, lane)):
		return false
	_board[card.side][card.row][card.lane] = null
	card.row = row
	card.lane = lane
	_board[card.side][row][lane] = card
	card.spend_minor()
	if card.node != null:
		var end_pos := slot_position(card.side, row, lane)
		var tween: Tween = card.node.create_tween()
		tween.tween_property(card.node, "position", end_pos, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var shown: String = "a Stealth creature" if _card_is_hidden_to_human(card) else card.display_name()
	_hud.add_log("%s moves %s to %s %d." % [_side_name(card.side), shown, "Frontline" if row == 0 else "Reserve", lane + 1])
	_refresh_highlights()
	return true


func execute_stance_change(card, new_mode: int) -> bool:
	if card == null or not card.is_on_board() or not card.can_take_minor():
		return false
	if card.mode == new_mode:
		return false
	if card.mode == Mode.STEALTH:
		_reveal_stealth_card(card, new_mode)
	else:
		card.mode = new_mode
		if card.node != null:
			card.node.call("set_defending", new_mode != Mode.AGGRESSIVE)
	card.spend_minor()
	var mode_name := "Aggressive" if new_mode == Mode.AGGRESSIVE else "Defensive"
	_hud.add_log("%s switches %s to %s." % [_side_name(card.side), card.display_name(), mode_name])
	_refresh_highlights()
	return true


# --- Human input (3D raycast + hand drag + clicks) --------------------------

func _process(_delta: float) -> void:
	if _game_over:
		_set_combat_hover(null)
		_hovered_deck = -1
		return
	var viewport := get_viewport()
	var mouse := viewport.get_mouse_position()
	var deck_hover := _deck_at(mouse) if (not _hud.is_point_over_hand(mouse) and not _hud.is_point_over_inspector(mouse)) else -1
	if deck_hover != _hovered_deck:
		_hovered_deck = deck_hover
		_refresh_highlights()
	if _waiting_prompt:
		_set_combat_hover(null)
		return
	if _hud.is_point_over_hand(mouse) or _hud.is_point_over_inspector(mouse):
		_set_combat_hover(null)
		return
	var hovered = _board_card_at(mouse)
	_set_combat_hover(hovered)
	if hovered != null and _dragging_board_card == null and _dragging_hand_uid < 0 and not _hud.is_inspector_pinned():
		var hidden := _card_is_hidden_to_human(hovered)
		var cfg: Dictionary = CATALOG.face_config(hovered.def_id, hidden)
		var details: Resource = CATALOG.make_stealth_details() if hidden else CATALOG.make_details(hovered.def_id)
		var screen_x := _card_screen_x(hovered.node)
		_hud.hover_inspector(_card_inspector_key(hovered), cfg, details, screen_x)
	elif hovered == null and not _hud.is_inspector_pinned() and _dragging_hand_uid < 0 and _dragging_board_card == null:
		# Clear hover inspector only if the current key came from a board card.
		if _hovered_board_card == null:
			_clear_board_hover_inspector()


var _last_hover_key := ""


func _set_combat_hover(card) -> void:
	if card == _hovered_board_card:
		return
	if _hovered_board_card != null and is_instance_valid(_hovered_board_card.node):
		_hovered_board_card.node.call("set_combat_hovered", false)
		if not _last_hover_key.is_empty():
			_hud.clear_hover_inspector(_last_hover_key)
			_last_hover_key = ""
	_hovered_board_card = card
	if card != null and is_instance_valid(card.node):
		card.node.call("set_combat_hovered", true)
		_last_hover_key = _card_inspector_key(card)


func _clear_board_hover_inspector() -> void:
	if not _last_hover_key.is_empty():
		_hud.clear_hover_inspector(_last_hover_key)
		_last_hover_key = ""


func _card_screen_x(node: Node3D) -> float:
	var camera := get_viewport().get_camera_3d()
	if camera == null or node == null:
		return get_viewport().get_visible_rect().size.x * 0.5
	return camera.unproject_position(node.global_position).x


func _board_card_at(screen_point: Vector2):
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return null
	var origin := camera.project_ray_origin(screen_point)
	var direction := camera.project_ray_normal(screen_point)
	for side in range(2):
		for row in range(ROW_COUNT):
			for lane in range(LANE_COUNT):
				var card = _board[side][row][lane]
				if card == null or card.node == null or not card.node.visible:
					continue
				var normal: Vector3 = card.node.global_basis.y.normalized()
				var hit: Variant = Plane(normal, card.node.global_position).intersects_ray(origin, direction)
				if hit == null:
					continue
				var local: Vector3 = card.node.to_local(hit as Vector3)
				if absf(local.x) <= CARD_SIZE.x * 0.52 and absf(local.z) <= CARD_SIZE.y * 0.52:
					return card
	return null


func _board_plane_hit(screen_point: Vector2) -> Variant:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return null
	var plane := Plane(Vector3.UP, to_global(Vector3(0.0, BOARD_Y, 0.0)))
	var hit: Variant = plane.intersects_ray(camera.project_ray_origin(screen_point), camera.project_ray_normal(screen_point))
	if hit == null:
		return null
	return to_local(hit as Vector3)


func _slot_at(screen_point: Vector2) -> Dictionary:
	var hit: Variant = _board_plane_hit(screen_point)
	if hit == null:
		return {}
	var p := hit as Vector3
	var best_dist := 0.056
	var result: Dictionary = {}
	for side in range(2):
		for row in range(ROW_COUNT):
			for lane in range(LANE_COUNT):
				var sp := slot_position(side, row, lane)
				var dx := absf(p.x - sp.x)
				var dz := absf(p.z - sp.z)
				if dx <= 0.031 and dz <= 0.049:
					var d := Vector2(dx, dz).length()
					if d < best_dist:
						best_dist = d
						result = {"kind": "slot", "side": side, "row": row, "lane": lane, "point": sp}
	if not result.is_empty():
		return result
	# Direct attack drop zone: the whole band beyond the far field row.
	var enemy_end: Vector3 = PLAYER_ENDS[1]
	if absf(p.x) <= DIRECT_ZONE_HALF_WIDTH and p.z >= DIRECT_ZONE_NEAR_Z and p.z <= DIRECT_ZONE_FAR_Z:
		return {"kind": "direct", "side": 1, "point": enemy_end}
	return {}


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if _hud.is_inspector_pinned():
				_hud.dismiss_inspector()
			elif _selected_hand_uid >= 0 or _selected_board_card != null:
				_selected_hand_uid = -1
				_selected_board_card = null
				_hud.set_selected_hand(-1)
				_refresh_highlights()
			get_viewport().set_input_as_handled()
			return
	if _game_over:
		return
	# Allow clicking your 3D deck directly during the upkeep prompt (just like OG).
	if _waiting_prompt:
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and (event as InputEventMouseButton).pressed:
			if _hud.get_prompt_context() == &"upkeep" and _active_side == 0 and not _decks[0].is_empty():
				if _deck_at((event as InputEventMouseButton).position) == 0:
					_hud.hide_prompt()
					_waiting_prompt = false
					_apply_upkeep_choice(0, &"draw")
					get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			var card = _board_card_at(mb.position)
			if card != null:
				var hidden := _card_is_hidden_to_human(card)
				var key := _card_inspector_key(card)
				if _hud.is_inspector_pinned() and _hud.get_inspector_pinned_key() == key:
					_hud.dismiss_inspector()
				else:
					_pinned_card_key = key
					_hud.pin_inspector(
						key,
						CATALOG.face_config(card.def_id, hidden),
						CATALOG.make_stealth_details() if hidden else CATALOG.make_details(card.def_id),
						_card_screen_x(card.node)
					)
			else:
				_hud.dismiss_inspector()
			get_viewport().set_input_as_handled()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if _busy or _active_side != 0:
				return
			if mb.pressed:
				_handle_board_left_press(mb.position)
			else:
				_handle_board_left_release(mb.position)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _board_press_card != null and not _busy and _active_side == 0:
			if _dragging_board_card == null and mm.position.distance_to(_board_press_pos) >= DRAG_THRESHOLD:
				_dragging_board_card = _board_press_card
				_selected_hand_uid = -1
				_hud.set_selected_hand(-1)
				_selected_board_card = _dragging_board_card
				_refresh_highlights()
			if _dragging_board_card != null:
				_hover_drop_target = _slot_at(mm.position)
				_update_drag_arrow_from_card(_dragging_board_card, mm.position)
				_refresh_highlights()


func _handle_board_left_press(screen_pos: Vector2) -> void:
	var deck_side := _deck_at(screen_pos)
	if deck_side >= 0 and _selected_hand_uid < 0 and _selected_board_card == null:
		_show_deck_contents(deck_side)
		get_viewport().set_input_as_handled()
		return
	var card = _board_card_at(screen_pos)
	var camera := get_viewport().get_camera_3d()
	# Check stance switch button on badge first.
	if card != null and card.side == 0 and camera != null and card.node != null:
		if card.node.call("is_stance_switch_at", camera, screen_pos):
			_try_human_stance_switch(card)
			get_viewport().set_input_as_handled()
			return
	if card != null and card.side == 0:
		_board_press_card = card
		_board_press_pos = screen_pos
		get_viewport().set_input_as_handled()
		return
	# Click on empty slot or enemy card to complete a selected hand/board action.
	if _selected_hand_uid >= 0:
		var target := _slot_at(screen_pos)
		if target.get("kind", "") == "slot" and int(target.get("side", -1)) == 0:
			_request_human_summon(_selected_hand_uid, int(target.row), int(target.lane))
			get_viewport().set_input_as_handled()
			return
		_selected_hand_uid = -1
		_hud.set_selected_hand(-1)
		_refresh_highlights()
		return
	if _selected_board_card != null:
		var target := _slot_at(screen_pos)
		if _try_execute_human_board_drop(_selected_board_card, target):
			get_viewport().set_input_as_handled()
			return
		_selected_board_card = null
		_refresh_highlights()
		return
	_hud.dismiss_inspector()


func _handle_board_left_release(screen_pos: Vector2) -> void:
	if _dragging_board_card != null:
		var dragged = _dragging_board_card
		var target := _slot_at(screen_pos)
		_dragging_board_card = null
		_board_press_card = null
		_hover_drop_target.clear()
		_drag_arrow.hide()
		if not _try_execute_human_board_drop(dragged, target):
			_selected_board_card = null
		_refresh_highlights()
		get_viewport().set_input_as_handled()
		return
	if _board_press_card != null:
		var clicked = _board_press_card
		_board_press_card = null
		if _selected_board_card == clicked:
			_selected_board_card = null
		else:
			_selected_hand_uid = -1
			_hud.set_selected_hand(-1)
			_selected_board_card = clicked
		_refresh_highlights()
		get_viewport().set_input_as_handled()


func _try_execute_human_board_drop(source, target: Dictionary) -> bool:
	if source == null or target.is_empty():
		return false
	var kind := str(target.get("kind", ""))
	if kind == "direct" and int(target.get("side", -1)) == 1:
		if _can_card_attack(source, true):
			_initiate_human_attack(source, null)
			return true
		return false
	if kind == "slot":
		var t_side := int(target.get("side", -1))
		var t_row := int(target.get("row", -1))
		var t_lane := int(target.get("lane", -1))
		if t_side == 0 and _board[0][t_row][t_lane] == null:
			if execute_move(source, t_row, t_lane):
				_selected_board_card = null
				return true
		elif t_side == 1 and _board[1][t_row][t_lane] != null:
			if _can_card_attack(source, true):
				_initiate_human_attack(source, _board[1][t_row][t_lane])
				return true
	return false


func _try_human_stance_switch(card) -> void:
	if not card.can_take_minor():
		_hud.show_callout("No Minor Action", Color(0.95, 0.72, 0.56))
		return
	if card.mode == Mode.STEALTH:
		_pending_stance_card = card
		_waiting_prompt = true
		_hud.show_choice(
			"Reveal " + card.display_name(),
			"Choose stance after revealing from Stealth (spends Minor Action):",
			[
				{"id": "aggressive", "label": "Reveal to Aggressive (STR %d)" % card.strength()},
				{"id": "defensive", "label": "Reveal to Defensive (RES %d)" % card.resilience()},
				{"id": "cancel", "label": "Stay in Stealth"},
			],
			&"stance"
		)
	else:
		var next_mode := Mode.DEFENSIVE if card.mode == Mode.AGGRESSIVE else Mode.AGGRESSIVE
		execute_stance_change(card, next_mode)


# --- Hand card signals ------------------------------------------------------

func _on_hand_clicked(uid: int) -> void:
	if _game_over or _busy or _waiting_prompt or _active_side != 0:
		return
	var card = _all_cards.get(uid)
	if card == null or not _can_summon_card(0, card):
		if _normal_summon_used:
			_hud.show_callout("Already summoned", Color(0.95, 0.72, 0.56))
		elif card != null and _mana[0] < card.mana_cost():
			_hud.show_callout("Need %d Mana" % card.mana_cost(), Color(0.95, 0.72, 0.56))
		return
	_selected_board_card = null
	_selected_hand_uid = -1 if _selected_hand_uid == uid else uid
	_hud.set_selected_hand(_selected_hand_uid)
	_refresh_highlights()


func _on_hand_drag_started(uid: int, screen_pos: Vector2) -> void:
	if _game_over or _busy or _waiting_prompt or _active_side != 0:
		return
	var card = _all_cards.get(uid)
	if card == null or not _can_summon_card(0, card):
		return
	_dragging_hand_uid = uid
	_selected_board_card = null
	_selected_hand_uid = uid
	_hud.set_selected_hand(uid)
	_hover_drop_target = _slot_at(screen_pos)
	_update_drag_arrow_from_hand(screen_pos)
	_refresh_highlights()


func _on_hand_drag_moved(uid: int, screen_pos: Vector2) -> void:
	if _dragging_hand_uid != uid:
		return
	_hover_drop_target = _slot_at(screen_pos)
	_update_drag_arrow_from_hand(screen_pos)
	_refresh_highlights()


func _on_hand_drag_ended(uid: int, screen_pos: Vector2) -> void:
	if _dragging_hand_uid != uid:
		return
	var target := _slot_at(screen_pos)
	_dragging_hand_uid = -1
	_hover_drop_target.clear()
	_drag_arrow.hide()
	if target.get("kind", "") == "slot" and int(target.get("side", -1)) == 0:
		_request_human_summon(uid, int(target.row), int(target.lane))
	else:
		_selected_hand_uid = -1
		_hud.set_selected_hand(-1)
		_refresh_highlights()


func _on_hand_right_clicked(uid: int, _screen_pos: Vector2) -> void:
	var card = _all_cards.get(uid)
	if card == null:
		return
	var key := "hand_%d" % uid
	if _hud.is_inspector_pinned() and _hud.get_inspector_pinned_key() == key:
		_hud.dismiss_inspector()
		return
	_pinned_card_key = key
	_hud.pin_inspector(key, CATALOG.face_config(card.def_id), CATALOG.make_details(card.def_id), _hud.get_hand_card_center_x(uid))


func _on_hand_hovered(uid: int, entered: bool) -> void:
	var key := "hand_%d" % uid
	if not entered:
		_hud.clear_hover_inspector(key)
		return
	var card = _all_cards.get(uid)
	if card == null:
		return
	_hud.hover_inspector(key, CATALOG.face_config(card.def_id), CATALOG.make_details(card.def_id), _hud.get_hand_card_center_x(uid))


func _request_human_summon(uid: int, row: int, lane: int) -> void:
	var card = _all_cards.get(uid)
	if card == null or not _can_summon_card(0, card):
		return
	if _board[0][row][lane] != null:
		return
	_pending_summon = {"uid": uid, "row": row, "lane": lane}
	_waiting_prompt = true
	var note := " (summoned after attack — cannot attack this turn)" if _has_resolved_attack else ""
	_hud.show_choice(
		"Summon %s" % card.display_name(),
		"Place in %s %d (Cost %d Mana)%s:" % ["Frontline" if row == 0 else "Reserve", lane + 1, card.mana_cost(), note],
		[
			{"id": "aggressive", "label": "Aggressive — STR %d (spends Minor)" % card.strength()},
			{"id": "defensive", "label": "Defensive — RES %d (spends Minor)" % card.resilience()},
			{"id": "stealth", "label": "Stealth — Face-down (spends Minor + Major)"},
			{"id": "cancel", "label": "Cancel"},
		],
		&"summon"
	)


# --- Drag arrow & zone highlights -------------------------------------------

func _update_drag_arrow_from_card(card, screen_pos: Vector2) -> void:
	var hit: Variant = _board_plane_hit(screen_pos)
	if hit == null or card == null or card.node == null:
		_drag_arrow.hide()
		return
	var start: Vector3 = card.node.position + Vector3.UP * 0.018
	var end: Vector3 = (hit as Vector3) + Vector3.UP * 0.018
	var color := COLOR_MOVE
	if not _hover_drop_target.is_empty():
		var kind := str(_hover_drop_target.get("kind", ""))
		if kind == "direct":
			color = COLOR_DIRECT
		elif int(_hover_drop_target.get("side", 0)) == 1:
			color = COLOR_ATTACK
	_draw_arrow_ribbon(start, end, color)


func _update_drag_arrow_from_hand(screen_pos: Vector2) -> void:
	var hit: Variant = _board_plane_hit(screen_pos)
	if hit == null:
		_drag_arrow.hide()
		return
	var end: Vector3 = (hit as Vector3) + Vector3.UP * 0.018
	var start := Vector3(end.x, BOARD_Y + 0.018, -0.245)
	_draw_arrow_ribbon(start, end, COLOR_SUMMON)


func _draw_arrow_ribbon(start: Vector3, end: Vector3, color: Color) -> void:
	var span := end - start
	if span.length() < 0.01:
		_drag_arrow.hide()
		return
	_drag_arrow_mesh.clear_surfaces()
	var across := Vector3.UP.cross(span).normalized()
	_drag_arrow_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(17):
		var t := float(i) / 16.0
		var center := start.lerp(end, t) + Vector3.UP * (0.032 * sin(t * PI))
		var half_w := lerpf(0.005, 0.011, t) if t < 0.85 else lerpf(0.016, 0.001, (t - 0.85) / 0.15)
		var c := Color(color, lerpf(0.35, 0.92, t))
		_drag_arrow_mesh.surface_set_color(c)
		_drag_arrow_mesh.surface_add_vertex(center - across * half_w)
		_drag_arrow_mesh.surface_add_vertex(center + across * half_w)
	_drag_arrow_mesh.surface_end()
	_drag_arrow.show()


func _hide_all_marks() -> void:
	for side in range(2):
		for row in range(ROW_COUNT):
			for lane in range(LANE_COUNT):
				(_slot_marks[side][row][lane] as MeshInstance3D).hide()
		_direct_marks[side].hide()
		if _deck_marks[side] != null:
			_deck_marks[side].hide()


func _set_mark(mark: MeshInstance3D, tint: Color, intensity: float = 0.92) -> void:
	var mat := mark.material_override as ShaderMaterial
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("intensity", intensity)
	mark.show()


func _refresh_highlights() -> void:
	_hide_all_marks()
	if _game_over:
		return
	# Highlight physical deck stacks on hover or when ready to draw during upkeep.
	var upkeep_draw_ready: bool = _waiting_prompt and _hud.get_prompt_context() == &"upkeep" and _active_side == 0 and not _decks[0].is_empty()
	if upkeep_draw_ready and _deck_marks[0] != null:
		_set_mark(_deck_marks[0], COLOR_HOVER if _hovered_deck == 0 else COLOR_SELECTED, 1.0)
	elif _hovered_deck >= 0 and _deck_marks[_hovered_deck] != null and not _decks[_hovered_deck].is_empty():
		_set_mark(_deck_marks[_hovered_deck], COLOR_HOVER, 0.78)
	if _active_side != 0 or _busy or _waiting_prompt:
		return
	if _selected_hand_uid >= 0:
		var hcard = _all_cards.get(_selected_hand_uid)
		if _can_summon_card(0, hcard):
			for slot in _get_empty_slots(0):
				var is_hover: bool = (
					_hover_drop_target.get("kind", "") == "slot"
					and int(_hover_drop_target.get("side", -1)) == 0
					and int(_hover_drop_target.get("row", -1)) == slot.x
					and int(_hover_drop_target.get("lane", -1)) == slot.y
				)
				_set_mark(_slot_marks[0][slot.x][slot.y], COLOR_HOVER if is_hover else COLOR_SUMMON, 1.0 if is_hover else 0.78)
		return
	if _selected_board_card != null and _selected_board_card.is_on_board():
		var card = _selected_board_card
		_set_mark(_slot_marks[0][card.row][card.lane], COLOR_SELECTED, 1.0)
		for slot in _get_adjacent_empty_slots(card):
			var is_hover: bool = (
				_hover_drop_target.get("kind", "") == "slot"
				and int(_hover_drop_target.get("side", -1)) == 0
				and int(_hover_drop_target.get("row", -1)) == slot.x
				and int(_hover_drop_target.get("lane", -1)) == slot.y
			)
			_set_mark(_slot_marks[0][slot.x][slot.y], COLOR_HOVER if is_hover else COLOR_MOVE, 1.0 if is_hover else 0.72)
		if _can_card_attack(card, true):
			for enemy in _get_board_cards(1):
				var is_hover: bool = (
					_hover_drop_target.get("kind", "") == "slot"
					and int(_hover_drop_target.get("side", -1)) == 1
					and int(_hover_drop_target.get("row", -1)) == enemy.row
					and int(_hover_drop_target.get("lane", -1)) == enemy.lane
				)
				_set_mark(_slot_marks[1][enemy.row][enemy.lane], COLOR_HOVER if is_hover else COLOR_ATTACK, 1.0 if is_hover else 0.85)
			var direct_hover: bool = _hover_drop_target.get("kind", "") == "direct"
			_set_mark(_direct_marks[1], COLOR_HOVER if direct_hover else COLOR_DIRECT, 1.0 if direct_hover else 0.85)


# --- Human prompt dispatcher ------------------------------------------------

func _on_hud_choice_selected(choice_id: StringName, context: StringName) -> void:
	_waiting_prompt = false
	match context:
		&"upkeep":
			_apply_upkeep_choice(0, choice_id)
		&"summon":
			var info := _pending_summon
			_pending_summon = {}
			if choice_id != &"cancel" and not info.is_empty():
				var card = _all_cards.get(int(info.uid))
				var mode := Mode.AGGRESSIVE
				if choice_id == &"defensive":
					mode = Mode.DEFENSIVE
				elif choice_id == &"stealth":
					mode = Mode.STEALTH
				execute_summon(0, card, int(info.row), int(info.lane), mode)
			_selected_hand_uid = -1
			_hud.set_selected_hand(-1)
			_refresh_highlights()
		&"stance":
			var scard = _pending_stance_card
			_pending_stance_card = null
			if scard != null and choice_id == &"aggressive":
				execute_stance_change(scard, Mode.AGGRESSIVE)
			elif scard != null and choice_id == &"defensive":
				execute_stance_change(scard, Mode.DEFENSIVE)
		&"united_front":
			var atk := _pending_attack
			_pending_attack = {}
			if choice_id == &"cancel" or atk.is_empty():
				_selected_board_card = null
				_refresh_highlights()
				return
			var attackers: Array = [atk.primary]
			if choice_id != &"solo":
				var ally = _all_cards.get(int(str(choice_id)))
				if ally != null:
					attackers.append(ally)
			_execute_attack(attackers, atk.target)
		&"intercept":
			var cb := _prompt_resolve
			_prompt_resolve = Callable()
			_last_prompt_choice = choice_id
			if cb.is_valid():
				cb.call(choice_id)
		&"discard":
			var dcard = _all_cards.get(int(str(choice_id)))
			if dcard != null:
				_discard_card_from_hand(0, dcard)
			if _hands[0].size() > HAND_LIMIT:
				_show_discard_prompt()
			else:
				_turn_number += 1
				_begin_turn(1)
		&"deck_inspect":
			_refresh_highlights()


# --- Attack initiation, United Front, Interception & Combat -----------------

func _initiate_human_attack(primary, target) -> void:
	_selected_board_card = null
	_hide_all_marks()
	var allies := _get_eligible_uf_allies(primary)
	if not allies.is_empty():
		_pending_attack = {"primary": primary, "target": target}
		_waiting_prompt = true
		var target_name: String = "Direct Followers" if target == null else ("Stealth Creature" if _card_is_hidden_to_human(target) else target.display_name())
		var choices: Array = [{"id": "solo", "label": "Attack solo (%s — STR %d, SPD %d)" % [primary.display_name(), primary.strength(), primary.speed()]}]
		for ally in allies:
			choices.append({
				"id": str(ally.uid),
				"label": "United Front with %s (Combined STR %d, SPD %d)" % [
					ally.display_name(),
					primary.strength() + ally.strength(),
					mini(primary.speed(), ally.speed()),
				],
			})
		choices.append({"id": "cancel", "label": "Cancel Attack"})
		_hud.show_choice("Declare Attack", "%s → %s" % [primary.display_name(), target_name], choices, &"united_front")
		return
	_execute_attack([primary], target)


func _execute_attack(attackers: Array, original_target) -> void:
	if attackers.is_empty() or _busy or _game_over:
		return
	var primary = attackers[0]
	var attacker_side: int = primary.side
	var defender_side: int = 1 - attacker_side
	_busy = true
	_hud.set_busy(true)
	_hide_all_marks()

	# Dragging a Defensive or Stealth creature to attack switches it to Aggressive first (Minor Action).
	if primary.mode != Mode.AGGRESSIVE:
		if not primary.can_take_minor():
			_busy = false
			_hud.set_busy(false)
			return
		execute_stance_change(primary, Mode.AGGRESSIVE)

	for card in attackers:
		card.spend_major()

	var attack_speed := _attack_speed_of(attackers)
	var total_str := _attack_strength_of(attackers)
	var target = original_target

	var names := PackedStringArray()
	for card in attackers:
		names.append(card.display_name())
	var atk_label := " + ".join(names)
	var target_label: String = "Followers" if target == null else ("Stealth Creature" if _card_is_hidden_to_human(target) else target.display_name())
	_hud.add_log("%s attacks %s with %s (STR %d, SPD %d)." % [_side_name(attacker_side), target_label, atk_label, total_str, attack_speed])

	# Interception check.
	var eligible := _get_eligible_interceptors(defender_side, target, attack_speed)
	if not eligible.is_empty():
		var interceptor = null
		if defender_side == 0:
			interceptor = await _ask_human_intercept(eligible, atk_label, total_str, attack_speed, target_label)
		else:
			interceptor = _bot_choose_intercept(attackers, target, eligible)
		if interceptor != null:
			interceptor.spend_major()
			if interceptor.mode == Mode.STEALTH:
				_reveal_stealth_card(interceptor, Mode.DEFENSIVE)
				_hud.add_log("%s reveals %s from Stealth to intercept!" % [_side_name(defender_side), interceptor.display_name()])
			else:
				_hud.add_log("%s intercepts with %s!" % [_side_name(defender_side), interceptor.display_name()])
			target = interceptor
			_hud.show_callout("Intercept!", Color(0.75, 0.90, 1.0))

	# Reveal a face-down Stealth defender when struck.
	if target != null and target.mode == Mode.STEALTH:
		_reveal_stealth_card(target, Mode.DEFENSIVE)
		_hud.add_log("%s is revealed in Defense (RES %d)." % [target.display_name(), target.resilience()])

	# Compute OG combat outcome.
	var outcome := _resolve_combat_math(attackers, target)
	var damage_tweens: Array = await _play_attack_animation(attackers, target, outcome)
	for damage_tween in damage_tweens:
		if damage_tween is Tween and (damage_tween as Tween).is_valid() and (damage_tween as Tween).is_running():
			await (damage_tween as Tween).finished

	# Apply Followers changes & destruction.
	var f_deltas: Array = outcome.follower_deltas
	for s in range(2):
		if int(f_deltas[s]) != 0:
			_change_followers(s, int(f_deltas[s]))
	var defeated: Array = outcome.defeated
	for card in defeated:
		_remove_card_to_grave(card)

	_has_resolved_attack = true
	_sync_hud()
	_busy = false
	_hud.set_busy(false)
	if not _check_game_over():
		_refresh_highlights()


func _ask_human_intercept(eligible: Array, atk_label: String, total_str: int, attack_speed: int, target_label: String):
	var choices: Array = []
	for card in eligible:
		var mode_tag := "DEF RES %d" % card.resilience() if card.mode != Mode.AGGRESSIVE else "AGG STR %d" % card.strength()
		choices.append({
			"id": str(card.uid),
			"label": "%s (%s, SPD %d)" % [card.display_name(), mode_tag, card.speed()],
		})
	choices.append({"id": "none", "label": "Do not intercept"})
	var result_box := {"choice": &"none"}
	_waiting_prompt = true
	_prompt_resolve = func(cid: StringName) -> void:
		result_box.choice = cid
	_hud.show_choice(
		"Intercept Attack?",
		"%s (STR %d, SPD %d) attacks %s." % [atk_label, total_str, attack_speed, target_label],
		choices,
		&"intercept"
	)
	while _waiting_prompt:
		await get_tree().process_frame
	if result_box.choice == &"none":
		return null
	return _all_cards.get(int(str(result_box.choice)))


func _resolve_combat_math(attackers: Array, target) -> Dictionary:
	var atk_side: int = attackers[0].side
	var def_side: int = 1 - atk_side
	var atk_str := _attack_strength_of(attackers)
	var direct := target == null
	var guarding: bool = not direct and target.mode != Mode.AGGRESSIVE
	var deltas := [0, 0]
	var defeated: Array = []
	var blocked := false
	var log_msg := ""

	if direct:
		deltas[def_side] = -atk_str
		log_msg = "Direct strike! %s loses %d Followers." % [_side_name(def_side), atk_str]
	elif guarding:
		var diff := atk_str - int(target.resilience())
		if diff > 0:
			defeated.append(target)
			log_msg = "%s breaks %s's Defense (RES %d)!" % [attackers[0].display_name(), target.display_name(), target.resilience()]
		elif diff < 0:
			blocked = true
			var amount := absi(diff)
			deltas[atk_side] = -amount
			deltas[def_side] = amount
			log_msg = "Blocked! %s loses %d and %s gains %d Followers." % [_side_name(atk_side), amount, _side_name(def_side), amount]
		else:
			blocked = true
			log_msg = "Stalemate against %s's Defense (RES %d)." % [target.display_name(), target.resilience()]
	else:
		var diff := atk_str - int(target.strength())
		if diff > 0:
			defeated.append(target)
			deltas[def_side] = -diff
			log_msg = "%s is destroyed! %s loses %d Followers." % [target.display_name(), _side_name(def_side), diff]
		elif diff < 0:
			blocked = true
			var amount := absi(diff)
			for card in attackers:
				defeated.append(card)
			deltas[atk_side] = -amount
			log_msg = "Counter-destroyed! %s loses %d Followers." % [_side_name(atk_side), amount]
		else:
			defeated.append(target)
			for card in attackers:
				defeated.append(card)
			log_msg = "Mutual destruction! Equal STR %d." % atk_str

	return {
		"direct": direct,
		"guarding": guarding,
		"blocked": blocked,
		"attacker_str": atk_str,
		"follower_deltas": deltas,
		"defeated": defeated,
		"log": log_msg,
	}


func _remove_card_to_grave(card) -> void:
	if card == null or not card.is_on_board():
		return
	_board[card.side][card.row][card.lane] = null
	card.row = -1
	card.lane = -1
	card.in_grave = true
	_graves[card.side].append(card)
	if card.node != null and is_instance_valid(card.node):
		card.node.queue_free()
		card.node = null


# --- Attack animation & VFX pipeline (reused from Forest compact demo) ------

func _element_for_card(card) -> StringName:
	if card == null:
		return &"dve"
	var culture: String = card.culture()
	match culture:
		"Norse":
			return &"wtr" if card.def_id == "hrimgrimmnir" else &"lit"
		"Ancient":
			return &"fie" if card.def_id in ["gallu", "warrior_dragon", "anzu"] else &"dve"
		"Nahuatl":
			return &"wid"
		"Atlanitan":
			return &"eah"
		"Tian":
			return &"dak"
	return &"dve"


func _play_attack_animation(attackers: Array, target, outcome: Dictionary) -> Array:
	var damage_tweens: Array = []
	var primary = attackers[0]
	var source: Node3D = primary.node
	if source == null or not is_instance_valid(source):
		_hud.add_log(str(outcome.log))
		return damage_tweens
	var atk_side: int = primary.side
	var def_side: int = 1 - atk_side
	var direct := bool(outcome.direct)
	var blocked := bool(outcome.blocked)
	var total_str := int(outcome.attacker_str)
	var heavy := total_str >= HEAVY_ATTACK_STR
	var destination: Vector3 = PLAYER_ENDS[def_side] if direct else target.node.position
	var home: Vector3 = source.position
	var home_rot: Vector3 = source.rotation
	var direction := (destination - home).normalized()
	if direct:
		_hud.show_callout("Direct strike", Color(1.0, 0.88, 0.62))

	_play_sound(CHARGE)
	var windup_dist := 0.42 if heavy else 0.24
	var lift := 0.062 if heavy else 0.034
	var windup_time := 0.42 if heavy else 0.25
	var lunge_time := 0.21 if heavy else 0.19
	var pitch := -0.58 if heavy else 0.0
	var bank := 0.34 if heavy else 0.22
	var roll := bank * -signf(direction.x)
	var windup := home - (destination - home) * windup_dist + Vector3.UP * lift
	var strike_end := home.lerp(destination, 0.8) + Vector3.UP * 0.015
	var card_top := (source.basis * Vector3(0.0, 0.0, 1.0)).slide(Vector3.UP).normalized()
	var heading := direction.slide(Vector3.UP).normalized()
	var yaw := home_rot.y + card_top.signed_angle_to(heading, Vector3.UP)

	var attribute := _element_for_card(primary)
	_prepare_reference_trail(windup, strike_end, attribute, heavy)
	var windup_tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	windup_tween.tween_property(source, "position", windup, windup_time)
	windup_tween.tween_property(source, "rotation", Vector3(pitch, yaw, roll), windup_time)
	windup_tween.tween_callback(_start_reference_trail).set_delay(0.16 if heavy else 0.0)
	if heavy:
		_stages.show_heavy_charge(home, windup_time)

	# Any United Front ally lunges in parallel alongside the primary attacker.
	var ally_homes: Array[Dictionary] = []
	for idx in range(1, attackers.size()):
		var ally_node: Node3D = attackers[idx].node
		if ally_node == null or not is_instance_valid(ally_node):
			continue
		var a_home := ally_node.position
		var a_rot := ally_node.rotation
		var a_windup := a_home - (destination - a_home) * (windup_dist * 0.8) + Vector3.UP * (lift * 0.85)
		ally_homes.append({"node": ally_node, "home": a_home, "rot": a_rot, "windup": a_windup})
		windup_tween.tween_property(ally_node, "position", a_windup, windup_time)

	await windup_tween.finished

	_stages.launch()
	_play_sound(RUSH, 0.78 if heavy else 1.0)
	var camera := get_viewport().get_camera_3d()
	var camera_home := camera.v_offset if camera != null else 0.0
	var lunge := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	lunge.tween_method(_lunge.bind(source, windup, strike_end), 0.0, 1.0, lunge_time)
	lunge.tween_property(source, "rotation", Vector3(0.0, yaw, 0.0), lunge_time)
	for ah in ally_homes:
		var a_end := (ah.home as Vector3).lerp(destination, 0.68) + Vector3.UP * 0.015
		lunge.tween_method(_lunge_ally.bind(ah.node, ah.windup, a_end), 0.0, 1.0, lunge_time)
	if direct and camera != null:
		var nudge := 0.024 if def_side == 1 else -0.024
		lunge.tween_property(camera, "v_offset", camera_home + nudge, lunge_time)
	await lunge.finished

	# Impact FX.
	_stages.hit(heavy)
	var tint := Color(0.68, 0.83, 1.0) if blocked else Color(TRAIL_PALETTES[attribute][1])
	if blocked:
		_stages.show_guard(destination)
		_hud.show_callout("Guard", Color(0.79, 0.88, 1.0))
		_play_sound(GUARD_HIT)
		_show_impact(destination, Color(0.57, 0.75, 0.98), 0.65)
	elif direct:
		_play_sound(DIRECT_HITS[def_side])
		_show_impact(destination, Color(1.0, 0.62, 0.34), 1.58 if heavy else 1.28)
	elif heavy:
		_play_sound(STRIKE, 0.76, -2.0)
		_stages.show_heavy_impact(destination)
		_show_impact(destination, Color(1.0, 0.67, 0.28), 1.62)
	else:
		_play_sound(STRIKE)
		_show_impact(destination, Color(1.0, 0.71, 0.38))
	_mdpro4_effects.show_hit(destination, tint, heavy)
	if not direct and not blocked and target != null and is_instance_valid(target.node):
		_recoil(target.node, direction)

	var f_deltas: Array = outcome.follower_deltas
	for s in range(2):
		var delta := int(f_deltas[s])
		if delta < 0:
			_stages.react_to_damage(PLAYER_ENDS[s])
			_play_sound(BATTLE_METERS[s])
			var damage_origin := _follower_damage_origin(s, attackers, target, outcome, destination)
			var damage_tween: Tween = _hud.animate_follower_damage(s, absi(delta), damage_origin, direct)
			if damage_tween != null:
				damage_tweens.append(damage_tween)

	_hud.add_log(str(outcome.log))
	await get_tree().create_timer(0.24 if heavy else 0.16).timeout

	# Recover attackers home.
	var recover := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	recover.tween_property(source, "position", home, 0.28)
	recover.tween_property(source, "rotation", home_rot, 0.28)
	for ah in ally_homes:
		recover.tween_property(ah.node, "position", ah.home, 0.28)
		recover.tween_property(ah.node, "rotation", ah.rot, 0.28)
	if direct and camera != null:
		recover.tween_property(camera, "v_offset", camera_home, 0.28)
	await recover.finished
	await _finish_reference_trail()

	var defeated: Array = outcome.defeated
	for card in defeated:
		if card != null and is_instance_valid(card.node):
			await _play_destruction(card.node, card.side)
			await _settle_grave_card(card.node, card.side)
	return damage_tweens


## Screen-space launch point for the −N follower readout: the losing creature's
## combat stat box, or the direct-strike impact point on the far/near end.
func _follower_damage_origin(side: int, attackers: Array, target, outcome: Dictionary, destination: Vector3) -> Vector2:
	var camera := get_viewport().get_camera_3d()
	var direct := bool(outcome.get("direct", false))
	var attacker_side: int = int(attackers[0].side)
	var focus: Node3D = null
	if side == attacker_side:
		focus = attackers[0].node
	elif not direct and target != null:
		focus = target.node
	var point := destination
	if focus != null and is_instance_valid(focus) and focus.is_inside_tree():
		if focus.has_method(&"combat_stat_center"):
			point = focus.call(&"combat_stat_center")
		else:
			point = focus.global_position
	elif direct:
		point += Vector3.UP * 0.03
	if camera != null and not camera.is_position_behind(point):
		return camera.unproject_position(point)
	var view := get_viewport().get_visible_rect().size
	return Vector2(view.x * 0.5, view.y * (0.70 if side == 0 else 0.30))


func _flight_position(progress: float, start: Vector3, end: Vector3) -> Vector3:
	return start.lerp(end, progress) + Vector3.UP * (0.046 * sin(progress * PI))


func _lunge(progress: float, source: Node3D, start: Vector3, end: Vector3) -> void:
	if is_instance_valid(source):
		source.position = _flight_position(progress, start, end)
	_update_reference_trail(progress)
	_stages.draw_flight(progress, start, end)


func _lunge_ally(progress: float, ally: Node3D, start: Vector3, end: Vector3) -> void:
	if is_instance_valid(ally):
		ally.position = _flight_position(progress, start, end)


func _prepare_reference_trail(start: Vector3, end: Vector3, attribute: StringName, heavy: bool) -> void:
	var key := StringName("%s_%s" % [attribute, "s2" if heavy else "s1"])
	_ref_animation_name = StringName("%s/%s" % [TRAIL_LIBRARY, key])
	var clip := REFERENCE_TRAILS.get_animation(key)
	_active_ref_layers = clip.get_track_count()
	_ref_entry_time = 0.0
	if heavy and attribute in [&"dve", &"wid"]:
		_ref_entry_time = clip.track_get_key_time(0, 2)
	var across := Vector3.UP.cross(end - start).normalized()
	var palette: Array = TRAIL_PALETTES[attribute]
	var width := 0.025 if heavy else 0.015
	var trail_texture: Texture2D = MDPRO4_DIVINE_TRAIL if attribute == &"dve" else TRAIL_TEXTURES[attribute]
	for index in _active_ref_layers:
		var layer := _reference_layers[index]
		var mesh := layer.mesh as ImmediateMesh
		mesh.clear_surfaces()
		var ratio := float(index) / maxf(_active_ref_layers - 1, 1)
		var opacity := lerpf(0.75, 0.56, ratio)
		_add_trail_strip(mesh, start, end, across, width * lerpf(1.0, 0.32, ratio), Color(Color.WHITE, opacity))
		if _active_ref_layers == 1:
			_add_trail_strip(mesh, start, end, across, width * 0.32, Color(Color.WHITE, 0.64))
		var mat := layer.material_override as ShaderMaterial
		var earth_secondary := attribute == &"eah" and index == 1
		mat.set_shader_parameter("trail_mask", EARTH_SECONDARY if earth_secondary else trail_texture)
		mat.set_shader_parameter("outer_color", palette[0])
		mat.set_shader_parameter("core_color", Color(1.0, 0.16, 0.08) if earth_secondary else palette[1])
		mat.set_shader_parameter("tip", 0.0)


func _start_reference_trail() -> void:
	if not _trail_animation.has_animation(_ref_animation_name):
		return
	_trail_animation.play(_ref_animation_name)
	if _ref_entry_time > 0.0:
		_trail_animation.seek(_ref_entry_time, true)
	else:
		_trail_animation.advance(0.0)


func _update_reference_trail(progress: float) -> void:
	for index in _active_ref_layers:
		var layer := _reference_layers[index]
		var mat := layer.material_override as ShaderMaterial
		mat.set_shader_parameter("tip", progress)
		layer.show()


func _finish_reference_trail() -> void:
	if _trail_animation.is_playing():
		await _trail_animation.animation_finished
	for layer in _reference_layers:
		layer.hide()
	_active_ref_layers = 0


func _add_trail_strip(mesh: ImmediateMesh, start: Vector3, end: Vector3, across: Vector3, width: float, color: Color) -> void:
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for index in range(TRAIL_STEPS + 1):
		var ratio := float(index) / TRAIL_STEPS
		var center := _flight_position(ratio, start, end) - Vector3.UP * 0.006
		var edge := across * width * (0.65 + 0.35 * sin(ratio * PI * 0.83))
		mesh.surface_set_color(color)
		mesh.surface_set_uv(Vector2(ratio, 0.0))
		mesh.surface_add_vertex(center - edge)
		mesh.surface_set_uv(Vector2(ratio, 1.0))
		mesh.surface_add_vertex(center + edge)
	mesh.surface_end()


func _show_impact(point: Vector3, tint: Color, strength: float = 1.0) -> void:
	_impact.position = Vector3(point.x, 0.016, point.z)
	(_flash.material_override as ShaderMaterial).set_shader_parameter("tint", tint)
	_flash.scale = Vector3.ONE * sqrt(strength)
	_set_impact_progress(0.0)
	_flash.show()
	_sparks.restart()
	_sparks.emitting = true
	_light.light_color = tint.lightened(0.15)
	_light.light_energy = 0.071 * strength
	var tween := create_tween()
	tween.tween_method(_set_impact_progress, 0.0, 1.0, 0.45)
	tween.parallel().tween_property(_light, "light_energy", 0.0, 0.20)
	tween.tween_callback(_flash.hide)


func _set_impact_progress(progress: float) -> void:
	(_flash.material_override as ShaderMaterial).set_shader_parameter("progress", progress)


func _recoil(target: Node3D, direction: Vector3) -> void:
	var home := target.position
	var recoil := create_tween()
	recoil.tween_property(target, "position", home + direction * 0.017 + Vector3.UP * 0.013, 0.075)
	recoil.tween_property(target, "position", home, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _play_destruction(target: OTHER_GODS_CARD, side: int) -> void:
	var grave := _grave_position(side)
	match _destruction:
		Destruction.OTHER_GODS:
			await _play_other_gods_destruction(target, grave)
		Destruction.GLASS_CRACK:
			_play_sound(BREAK)
			var dissolve := create_tween().set_parallel()
			dissolve.tween_method(target.set_crack, 0.0, 1.0, 0.25)
			dissolve.tween_method(target.set_dissolve, 0.0, 1.0, 0.25)
			await dissolve.finished
			target.hide()
			_play_sound(TRANSFER)
			await _stages.send_to_grave(target.position + Vector3.UP * 0.026, grave,
				target.get_face_texture(), _on_grave_arrival.bind(grave), true)
		_:
			var variant := _destruction - Destruction.MDPRO4_GRAVE_1 + 1
			_play_sound(TRANSFER)
			await _mdpro4_effects.send_to_grave(target, grave, variant, _on_grave_arrival.bind(grave))


func _on_grave_arrival(grave: Vector3) -> void:
	_play_sound(WELL_ARRIVAL)
	_grave_ghosts.play(grave)


func _play_other_gods_destruction(target: Node3D, grave: Vector3) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or not is_instance_valid(target):
		return
	var fx := OTHER_GODS_FX.new()
	fx.name = "OtherGodsDestruction"
	add_child(fx)
	var half_size := CARD_SIZE * 0.5
	var corners := PackedVector2Array()
	for corner in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var world_corner := target.to_global(Vector3(-corner.x * half_size.x, 0.0, corner.y * half_size.y))
		corners.append(camera.unproject_position(world_corner))
	var texture := target.call("get_face_texture") as Texture2D
	target.hide()
	fx.arrived.connect(_on_grave_arrival.bind(grave), CONNECT_ONE_SHOT)
	fx.play(texture, corners, camera.unproject_position(to_global(grave)))
	await fx.finished
	fx.queue_free()


func _play_sound(stream: AudioStream, pitch: float = 1.0, volume: float = -4.0) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.pitch_scale = pitch
	player.volume_db = volume
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


# --- Bot AI (Side 1) --------------------------------------------------------

func _run_bot_turn() -> void:
	if _game_over:
		return
	_busy = true
	_hud.set_busy(true)
	_hud.set_hint("Bot is thinking...")
	await get_tree().create_timer(0.35).timeout
	if _game_over:
		return

	# 1. Upkeep choice.
	var want_draw: bool = not _decks[1].is_empty() and _hands[1].size() < 4 and _has_affordable_hand_card(1)
	_apply_upkeep_choice(1, &"draw" if want_draw else &"mana")
	await get_tree().create_timer(0.35).timeout

	# 2. Best affordable summon.
	_bot_summon_best()
	await get_tree().create_timer(0.35).timeout

	# 3. Advance Reserve creatures to empty Frontline lanes.
	for card in _get_board_cards(1):
		if card.row == 1 and card.can_take_minor():
			var empty_front := -1
			for l in [card.lane] + BOT_LANE_PRIORITY:
				if l >= 0 and l < LANE_COUNT and _board[1][0][l] == null:
					var adj := _get_adjacent_empty_slots(card)
					if adj.has(Vector2i(0, l)):
						empty_front = l
						break
			if empty_front >= 0:
				execute_move(card, 0, empty_front)
				await get_tree().create_timer(0.22).timeout

	# 4. Declare beneficial attacks.
	if _turn_number > 1:
		var safety := 0
		while safety < 8 and not _game_over:
			safety += 1
			var plan := _bot_pick_attack()
			if plan.is_empty():
				break
			_busy = false
			await _execute_attack(plan.attackers, plan.target)
			if _game_over:
				return
			_busy = true
			_hud.set_busy(true)
			await get_tree().create_timer(0.25).timeout

	_busy = false
	_hud.set_busy(false)
	_begin_end_phase(1)


func _has_affordable_hand_card(side: int) -> bool:
	for card in _hands[side]:
		if card.mana_cost() <= _mana[side]:
			return true
	return false


func _bot_summon_best() -> void:
	var best_card = null
	var best_score := -999
	for card in _hands[1]:
		if not _can_summon_card(1, card):
			continue
		var score: int = int(card.strength()) * 2 + int(card.resilience()) + int(card.speed()) * 3
		if score > best_score:
			best_score = score
			best_card = card
	if best_card == null:
		return
	var row := -1
	var lane := -1
	for r in [0, 1]:
		for l in [2, 1, 3, 0, 4]:
			if _board[1][r][l] == null:
				row = r
				lane = l
				break
		if row >= 0:
			break
	if row < 0:
		return
	var mode := Mode.AGGRESSIVE
	if best_card.resilience() > best_card.strength() + 5 and _followers[1] < 50:
		mode = Mode.DEFENSIVE
	execute_summon(1, best_card, row, lane, mode)


func _bot_pick_attack() -> Dictionary:
	var best_plan: Dictionary = {}
	var best_score := 0.0
	var candidates: Array = []
	for card in _get_board_cards(1):
		if _can_card_attack(card, true):
			candidates.append(card)
	if candidates.is_empty():
		return {}
	var targets: Array = [null]
	for enemy in _get_board_cards(0):
		targets.append(enemy)
	for primary in candidates:
		for target in targets:
			var s := _evaluate_bot_attack([primary], target)
			if s > best_score:
				best_score = s
				best_plan = {"attackers": [primary], "target": target}
			# Consider United Front pair.
			for ally in candidates:
				if ally == primary or ally.mode != Mode.AGGRESSIVE:
					continue
				var s2 := _evaluate_bot_attack([primary, ally], target)
				if s2 > best_score + 6.0:
					best_score = s2
					best_plan = {"attackers": [primary, ally], "target": target}
	return best_plan


func _evaluate_bot_attack(attackers: Array, target) -> float:
	var math := _resolve_combat_math(attackers, target)
	var score := float(math.follower_deltas[1]) - float(math.follower_deltas[0])
	for card in math.defeated:
		score += 24.0 if card.side == 0 else -28.0
	# Mild caution if human has a stronger face-up interceptor.
	var atk_speed := _attack_speed_of(attackers)
	for interceptor in _get_eligible_interceptors(0, target, atk_speed):
		if interceptor.mode == Mode.STEALTH:
			continue
		var imath := _resolve_combat_math(attackers, interceptor)
		var iscore := float(imath.follower_deltas[1]) - float(imath.follower_deltas[0])
		for card in imath.defeated:
			iscore += 24.0 if card.side == 0 else -28.0
		score = minf(score, iscore)
	return score


func _bot_choose_intercept(attackers: Array, target, eligible: Array):
	var base := _resolve_combat_math(attackers, target)
	var base_score := _score_for_side(base, 1)
	var best_card = null
	var best_score := base_score
	for card in eligible:
		var m := _resolve_combat_math(attackers, card)
		var s := _score_for_side(m, 1)
		if s > best_score + 2.0:
			best_score = s
			best_card = card
	return best_card


func _score_for_side(math: Dictionary, side: int) -> float:
	var opp := 1 - side
	var score := float(math.follower_deltas[side]) - float(math.follower_deltas[opp])
	for card in math.defeated:
		score += 24.0 if card.side == opp else -26.0
	return score


func _bot_discard_to_limit() -> void:
	while _hands[1].size() > HAND_LIMIT:
		var worst = _hands[1][0]
		for card in _hands[1]:
			if card.mana_cost() > _mana[1] + 4 or card.strength() + card.resilience() < worst.strength() + worst.resilience():
				worst = card
		_discard_card_from_hand(1, worst)


# --- HUD sync & helpers -----------------------------------------------------

func _side_name(side: int) -> String:
	return "You" if side == 0 else "Bot"


func _sync_hud() -> void:
	_hud.update_state({
		"followers": _followers,
		"mana": _mana,
		"hand": [_hands[0].size(), _hands[1].size()],
		"deck": [_decks[0].size(), _decks[1].size()],
		"board": [_get_board_cards(0).size(), _get_board_cards(1).size()],
	})
	_hud.set_hand_cards(_hands[0])
	_hud.set_turn_state(_turn_number, _active_side, _phase_text, _active_side == 0 and not _waiting_prompt and not _busy and not _game_over)
