extends "res://assets/forest_card_test/duel/og_scenario/og_duel_scenario.gd"
## Forest Duel visual surfaces; Other Gods remains the sole rules authority.
const DETAILS := preload("res://assets/forest_card_test/duel/other_gods_card/card_preview_details.gd")
const UI := preload("res://scripts/ui/ForestMatchUI.gd")
const SELECTED_ART := preload("res://scripts/ui/SelectedCardArtwork.gd")
const CACHE := preload("res://scripts/ui/UITextureCache.gd")
const PROFILE := preload("res://assets/forest_card_test/duel/player_panel/player_panel.gd")
const KEYHOLE_BACK := preload("res://images/ui/deck/card_back_painted.png")
const KEYHOLE_GLOW := preload("res://images/ui/deck/keyhole_glow.png")
const WELL := preload("res://scripts/ui/ManaWellButton.gd")
const ABILITY_BADGES := preload("res://scripts/ui/ForestAbilityBadges.gd")
const DIRECTED_POISON := preload("res://scripts/ui/DirectedPoisonStrike3D.gd")
const DELUGE_WAVE := preload("res://scripts/ui/DelugeWave3D.gd")
const SLEEP_GLYPHS := preload("res://assets/forest_card_test/duel/other_gods_card/sleep_glyphs.gd")
const FOREST_TORCH_META := &"other_gods_forest_torch_active"

var host: Control
var match_surface: Control
var _live_players: Array[Player] = [null, null]
var _live_nodes: Dictionary = {}
var _live_signatures: Dictionary = {}
var _live_identity_signatures: Dictionary = {}
var _live_hand: Dictionary = {}
var _hand_signature := ""
var _hand_detail_signatures: Dictionary = {}
# During one sync_match poll the authoritative match cannot change, so card
# debuffs and permanent-hex bindings are computed at most once per card.
var _poll_active := false
var _poll_debuffs: Dictionary = {}
var _poll_bindings: Dictionary = {}
var _profile_signature := ""
var _profiles: Array[Control] = []
var _ability_badge_layer: Control
var _ability_badge_buttons: Dictionary = {}
var _well: Button
var _choice_bar: HBoxContainer
var _choice_signature := ""
var _enemy_hand_strip: HBoxContainer
var _enemy_hand_signature := ""
var _forfeit_match: Button
var _priority_modes: HBoxContainer
var _auto_pass_button: Button
var _fast_forward_button: Button
var _full_control_button: Button
var _pressed_card: Card
var _press_point := Vector2.ZERO
var _hand_drag_uid := -1
var _hand_drag_defensive := false
var _hand_drag_stealth := false
var _hover_key := ""
var _sync_elapsed := 0.0
var _last_log := ""
var _last_deck_counts := [-1, -1]
var _grave_uids := ["", ""]
var _cost_regex := RegEx.new()
const PORTAL_POSITIONS := [Vector3(-0.256, 0.02, -0.095), Vector3(0.256, 0.02, 0.091)]
var _deck_back_style := ""
var _back_settings_tick := 0.0

# The original board lighting controller handles torch placement, shadows, and
# canopy fade. This bridge only tells it where the embedded pointer is.
var _torch_owns_cursor := false

# Attack presentation. Combat resolves instantly in the rules; the Forest
# attack sequence replays it afterwards while these nodes are held.
var _attached_match_manager = null
var _presented_followers := [-1, -1]
var _combat_hold: Dictionary = {}
var _poison_target_hold: Dictionary = {}
var _poison_batch: MultiMeshInstance3D
var _projectile_sync_queued := false
var _replay_queue: Array[Dictionary] = []
var _replay_running := false
var _replay_linger_held := false

# The Deluge keeps the cards it destroys on the board just long enough for the
# wave to sweep them away, then retires only the victims.
var _deluge_hold: Dictionary = {}
var _deluge_victims: Dictionary = {}
var _deluge_wave = null
var _deluge_linger_held := false


## Duck type of og_duel_card.gd for the Forest attack pipeline: the printed
## state of a real Card bound to its live board node.
class Combatant extends RefCounted:
	var card: Card
	var node: Node3D
	var side := 0
	var mode := 0
	var def_id := ""

	func display_name() -> String:
		return card.get_display_name_for_control()

	func culture() -> String:
		return str(card.culture)

	func speed() -> int:
		return card.get_effective_speed()

	func strength() -> int:
		return card.get_effective_strength()

	func resilience() -> int:
		return card.get_effective_resilience()

func _ready() -> void:
	_poison_batch = DIRECTED_POISON.new()
	_poison_batch.name = "DirectedPoisonBatch"
	add_child(_poison_batch)
	_cost_regex.compile("(?i)pay\\s+(\\d+)\\s+mana")
	_trail.mesh = _trail_mesh
	_init_reference_trails()
	_init_drag_arrow()
	_build_slot_marks()
	_build_deck_stacks()
	_hide_all_marks()
	_hud.end_turn_requested.connect(_end_or_pass)
	_hud.back_requested.connect(func(): host.call("_on_forfeit_button_pressed"))
	_hud.hand_clicked.connect(_hand_clicked)
	_hud.hand_right_clicked.connect(_hand_right_clicked)
	_hud.hand_drag_ended.connect(_hand_dropped)
	_hud.hand_hovered.connect(_hand_hovered)
	_hud.follower_display_changed.connect(_on_follower_display_changed)
	_hud.hand_drag_moved.connect(func(_uid: int, pos: Vector2):
		_mark_drop(pos)
		_update_drag_arrow_from_hand(pos))
	_hud.hand_drag_started.connect(_hand_drag_started)
	for side in range(2):
		var profile := PROFILE.new()
		profile.mirrored = side == 1
		_hud._surface.add_child(profile)
		_profiles.append(profile)
		_hud.register_live_profile(side, profile)
		if side == 1:
			_hud.live_opponent_panel = profile
		profile.god_selected.connect(func(): _profile_click_slot(side, 0))
		profile.god_right_clicked.connect(func():
			if side == 0 and _live_players[side] != null:
				var god := _card_on(_live_players[side].god_zone)
				if god != null:
					host.call("_on_god_right_clicked", god))
		profile.god_hovered.connect(func(entered: bool): _profile_hover_slot(side, 0, entered))
		profile.power_selected.connect(func(index: int, _title: String): _profile_click_slot(side, index + 1))
		profile.power_hovered.connect(func(index: int, entered: bool): _profile_hover_slot(side, index + 1, entered))

	_well = WELL.new()
	_well.text = "+4 mana"
	_well.pressed.connect(func(): host.call("_on_mana_button_pressed"))
	_hud._surface.add_child(_well)
	_choice_bar = HBoxContainer.new()
	_choice_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud._surface.add_child(_choice_bar)
	_enemy_hand_strip = HBoxContainer.new()
	_enemy_hand_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_enemy_hand_strip.add_theme_constant_override("separation", 4)
	_hud._surface.add_child(_enemy_hand_strip)
	_forfeit_match = _hud._make_button("Forfeit Match", Callable(host, "_on_forfeit_match_button_pressed"))
	_hud._surface.add_child(_forfeit_match)
	_forfeit_match.hide()
	# Priority auto-pass modes. The legacy board keeps these on a corner
	# panel; here they sit above the mana well and drive the same handlers.
	_priority_modes = HBoxContainer.new()
	_priority_modes.name = "PriorityModes"
	_priority_modes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_priority_modes.add_theme_constant_override("separation", 4)
	_hud._surface.add_child(_priority_modes)
	_auto_pass_button = _make_priority_mode_button(">",
		"Pass automatically when you have no offered responses. Shift-click to keep this on across turns.",
		"_on_priority_play_button_pressed")
	_fast_forward_button = _make_priority_mode_button(">>",
		"Pass priority automatically on every priority window. Shift-click to keep this on across turns.",
		"_on_priority_fast_forward_button_pressed")
	_full_control_button = _make_priority_mode_button("II",
		"Pause auto-pass and show all priority windows. Hold Ctrl for the same full-control mode; Shift-click keeps it on across turns.",
		"_on_priority_pause_button_pressed")
	_ability_badge_layer = Control.new()
	_ability_badge_layer.name = "LiveAbilityBadges"
	_ability_badge_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud._surface.add_child(_ability_badge_layer)
	_ability_badge_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ability_badge_layer.z_index = 5
	get_viewport().size_changed.connect(_layout_live)
	call_deferred("_layout_live")
	_bind_forest_torch()
	set_meta("forest_live_ready", true)

func _make_priority_mode_button(glyph: String, tooltip: String, handler: String) -> Button:
	var button: Button = _hud._make_button(glyph, func() -> void: host.call(handler))
	button.toggle_mode = true
	button.custom_minimum_size = Vector2(44.0, 34.0)
	button.tooltip_text = tooltip
	_priority_modes.add_child(button)
	return button

func _exit_tree() -> void:
	_set_forest_cursor_owner(false)
	_release_replay_linger()
	_release_deluge_linger()
	_deluge_hold.clear()
	_deluge_victims.clear()
	_deluge_wave = null

func _process(delta: float) -> void:
	if host == null or not is_instance_valid(host) or not host.call("_uses_forest_presentation"):
		_set_forest_cursor_owner(false)
		return
	_back_settings_tick += delta
	if _back_settings_tick >= 0.5 or _deck_back_style.is_empty():
		_back_settings_tick = 0.0
		_sync_back_style()
	_sync_elapsed += delta
	if _sync_elapsed >= 0.1:
		_sync_elapsed = 0.0
		sync_match()

# --- Native Forest torch pointer bridge ---------------------------------------

func _bind_forest_torch() -> void:
	var board := get_parent().get_node_or_null(^"Board")
	if board == null:
		return
	board.set("embedded_pointer_provider", Callable(self, "_forest_pointer_state"))
	var overlay: Control = _hud.get("_live_preview_overlay")
	if overlay != null and overlay.has_method("set_board_torch"):
		overlay.call("set_board_torch", board.call("get_torch_cursor"))


func _forest_pointer_state() -> Dictionary:
	var active := is_instance_valid(host) and is_instance_valid(match_surface) \
		and match_surface.is_visible_in_tree() and host.is_visible_in_tree() \
		and bool(host.call("_uses_forest_presentation")) and get_window().has_focus()
	if active and (host.call("_has_active_modal_prompt") or not str(host.call("_get_selection_cursor_mode")).is_empty()):
		active = false
	var pointer := get_viewport().get_mouse_position()
	active = active and get_viewport().get_visible_rect().has_point(pointer)
	var hovered := get_viewport().gui_get_hovered_control()
	# The full-board GUI surface handles pointer events but is not part of
	# the HUD. Only actual controls should switch the torch to screen art.
	var over_interface := hovered != null and hovered != match_surface
	_set_forest_cursor_owner(active)
	return {"active": active, "pointer": pointer, "over_interface": over_interface}


func _set_forest_cursor_owner(active: bool) -> void:
	if _torch_owns_cursor == active:
		return
	_torch_owns_cursor = active
	if not is_instance_valid(host) or not is_inside_tree():
		return
	for viewport in [get_tree().root, host.get_viewport()]:
		if not is_instance_valid(viewport):
			continue
		if active:
			viewport.set_meta(FOREST_TORCH_META, {"owner": self})
		elif viewport.has_meta(FOREST_TORCH_META) and viewport.get_meta(FOREST_TORCH_META).get("owner") == self:
			viewport.remove_meta(FOREST_TORCH_META)

# --- Attack presentation ------------------------------------------------------

## The host creates its MatchManager after this view exists, so bind when it appears.
func _attach_match_events() -> void:
	var manager = host.get("match_manager")
	if manager == null or manager == _attached_match_manager:
		return
	if _attached_match_manager != null and is_instance_valid(_attached_match_manager) \
			and _attached_match_manager.action_resolved.is_connected(_on_action_resolved):
		_attached_match_manager.action_resolved.disconnect(_on_action_resolved)
	_attached_match_manager = manager
	manager.action_resolved.connect(_on_action_resolved)

func _make_combatant(card: Card) -> Combatant:
	if card == null or not _live_nodes.has(str(card.uid)):
		return null
	var node = _live_nodes[str(card.uid)]
	if not is_instance_valid(node):
		return null
	var combatant := Combatant.new()
	combatant.card = card
	combatant.node = node
	combatant.def_id = str(card.uid)
	combatant.side = 0 if card.get_controller() == _live_players[0] else 1
	if card.is_stealth:
		combatant.mode = CARD_DATA.Mode.STEALTH
	elif card.is_in_attacking_stance():
		combatant.mode = CARD_DATA.Mode.AGGRESSIVE
	else:
		combatant.mode = CARD_DATA.Mode.DEFENSIVE
	return combatant

## Combat is already applied when the authority reports the attack resolved.
## Freeze every participant's node before the next sync can act on the result.
func _on_action_resolved(action: CardAction) -> void:
	if action == null or action.type != CardAction.Type.ATTACK or _live_players[0] == null:
		return
	var participants: Array[Card] = []
	for combatant in [action.attacker, action.united_front_partner, action.interceptor, action.target]:
		if combatant is Card and not participants.has(combatant):
			participants.append(combatant as Card)
	var attackers: Array = []
	for combatant in [action.attacker, action.united_front_partner]:
		var adapter := _make_combatant(combatant as Card)
		if adapter != null:
			attackers.append(adapter)
	var target_card: Card = action.interceptor if action.interceptor is Card else action.target as Card
	var manager = host.get("match_manager")
	var text := str(manager.get("last_resolution_text")) if manager != null else ""
	_queue_attack_replay(participants, attackers, target_card, text)

## Remote clients and spectators never receive MatchManager.action_resolved.
## The authority sends this uid-only summary alongside the resolved full_state;
## call it before the next sync retires the defeated cards' live nodes.
func _on_network_attack_resolved(attack: Dictionary, log_text: String) -> void:
	if attack.is_empty() or _live_players[0] == null or not is_instance_valid(host):
		return
	var gm: GameManager = host.game_manager
	if gm == null:
		return
	_live_players[0] = host.call("_get_display_player")
	_live_players[1] = host.call("_get_display_opponent")
	var attacker: Card = gm.get_card_by_uid(str(attack.get("attacker_uid", "")))
	var partner: Card = gm.get_card_by_uid(str(attack.get("partner_uid", "")))
	var interceptor: Card = gm.get_card_by_uid(str(attack.get("interceptor_uid", "")))
	var target: Card = gm.get_card_by_uid(str(attack.get("target_uid", "")))
	var participants: Array[Card] = []
	for combatant in [attacker, partner, interceptor, target]:
		if combatant is Card and not participants.has(combatant):
			participants.append(combatant as Card)
	var attackers: Array = []
	for combatant in [attacker, partner]:
		var adapter := _make_combatant(combatant as Card)
		if adapter != null:
			attackers.append(adapter)
	var target_card: Card = interceptor if interceptor != null else target
	_queue_attack_replay(participants, attackers, target_card, log_text)

func _queue_attack_replay(participants: Array[Card], attackers: Array, target_card: Card, text: String) -> void:
	if attackers.is_empty():
		return
	var target: Combatant = null
	if target_card != null:
		target = _make_combatant(target_card)
	for card in participants:
		_combat_hold[str(card.uid)] = true
	var deltas := [0, 0]
	for side in range(2):
		if _live_players[side] != null:
			if _presented_followers[side] < 0:
				_presented_followers[side] = _live_players[side].followers
			# Measured against what the last sync showed, so a second attack that
			# resolves while the first still replays reports only its own loss.
			deltas[side] = _live_players[side].followers - _presented_followers[side]
			_presented_followers[side] = _live_players[side].followers
	if text.strip_edges().is_empty():
		text = "%s attacks %s." % [attackers[0].display_name(), target.display_name() if target != null else "Followers"]
	_replay_queue.append({
		"attackers": attackers,
		"target": target,
		"defending": target != null and target.mode != CARD_DATA.Mode.AGGRESSIVE,
		"follower_deltas": deltas,
		"log": text,
	})
	if not _replay_running:
		_run_attack_replays()

func _run_attack_replays() -> void:
	_replay_running = true
	_hud.set_busy(true)
	if not _replay_linger_held and is_instance_valid(host):
		_replay_linger_held = true
		host.call("_begin_visual_linger")
	while not _replay_queue.is_empty():
		await _play_attack_replay(_replay_queue.pop_front())
		if not is_inside_tree():
			_replay_running = false
			return
	_replay_running = false
	_hud.set_busy(false)
	_combat_hold.clear()
	_release_replay_linger()
	if is_inside_tree():
		sync_match()

func _release_replay_linger() -> void:
	if not _replay_linger_held:
		return
	_replay_linger_held = false
	if is_instance_valid(host):
		host.call("_end_visual_linger")

## Runs one resolved attack through the Forest sequence: wind-up, lunge,
## impact and recovery, then the break-and-grave flight of whatever died.
func _play_attack_replay(replay: Dictionary) -> void:
	var attackers: Array = []
	for attacker in replay.attackers:
		if is_instance_valid(attacker.node) and attacker.node.is_inside_tree():
			attackers.append(attacker)
	var target = replay.target
	if attackers.is_empty() or (target != null and not is_instance_valid(target.node)):
		return
	var defeated: Array = []
	var defender_lost := false
	for combatant in attackers + ([target] if target != null else []):
		var zone: Zone = combatant.card.current_zone
		if zone == null or not zone.is_board_zone():
			defeated.append(combatant)
			if combatant == target:
				defender_lost = true
	var total := 0
	for attacker in attackers:
		total += attacker.strength()
	# A defender that survived an attack on it absorbed the hit.
	var damage_tweens: Array = await _play_attack_animation(attackers, target, {
		"direct": target == null,
		"guarding": bool(replay.defending),
		"blocked": target != null and not defender_lost,
		"attacker_str": total,
		"follower_deltas": replay.follower_deltas,
		"defeated": [],
		"log": str(replay.log),
	})
	for combatant in defeated:
		if is_instance_valid(combatant.node):
			await _play_destruction(combatant.node, combatant.side)
			_retire_live_node(str(combatant.card.uid))
	for damage_tween in damage_tweens:
		if damage_tween is Tween and (damage_tween as Tween).is_valid() and (damage_tween as Tween).is_running():
			await (damage_tween as Tween).finished

func _retire_live_node(uid: String) -> void:
	var node = _live_nodes.get(uid)
	if is_instance_valid(node):
		_board_cards_root.remove_child(node)
		node.queue_free()
	_live_nodes.erase(uid)
	_live_signatures.erase(uid)
	_live_identity_signatures.erase(uid)

func _sync_back_style() -> void:
	var style: String = host.call("_get_saved_string_setting", "combat", "forest_deck_back", "keyhole")
	if style not in ["keyhole", "celestial", "sun", "moon"]:
		style = "keyhole"
	if style == _deck_back_style:
		return
	_deck_back_style = style
	_hud.live_back_style = style
	for side in range(2):
		for node in _deck_layers[side]:
			_apply_back_style(node, side)
	for side in range(2):
		if _live_players[side] == null:
			continue
		for zone in _live_players[side].frontline_zones + _live_players[side].reserve_zones:
			var card := _card_on(zone)
			if card != null and _live_nodes.has(card.uid):
				_apply_back_style(_live_nodes[card.uid], side)

func _apply_back_style(node: Node3D, side: int) -> void:
	var material: ShaderMaterial = node.get_back_material()
	if material == null:
		return
	material.set_shader_parameter("use_keyhole", _deck_back_style in ["", "keyhole"])
	material.set_shader_parameter("keyhole_back", KEYHOLE_BACK)
	material.set_shader_parameter("keyhole_glow", KEYHOLE_GLOW)
	var sun := _deck_back_style == "sun" or (_deck_back_style == "celestial" and side == 1)
	material.set_shader_parameter("sun_motif", sun)
	material.set_shader_parameter("accent", Color(0.82, 0.60, 0.38) if sun else Color(0.46, 0.72, 0.62))

func _layout_live() -> void:
	var view := get_viewport().get_visible_rect().size
	if view.x < 10 or _profiles.size() != 2:
		return
	var factor := clampf(minf(view.x * 0.25 / 464.0, view.y * 0.32 / 410.0), 0.48, 0.93)
	for profile in _profiles:
		profile.scale = Vector2.ONE * factor
	_profiles[0].position = Vector2(10, view.y - 410.0 * factor - 10)
	_profiles[1].position = Vector2(view.x - 464.0 * factor - 10, 10)

	_well.scale = Vector2.ONE * clampf(view.y / 1500.0, 0.32, 0.65)
	_well.position = Vector2(view.x - _well.size.x * _well.scale.x - 15, view.y - _well.size.y * _well.scale.y - 20)
	_choice_bar.position = Vector2(view.x * 0.5 - 130, 113)
	_enemy_hand_strip.position = Vector2(view.x * 0.5 - _enemy_hand_strip.size.x * 0.5, 65)
	_forfeit_match.position = Vector2(12, view.y - 85)
	_priority_modes.reset_size()
	_priority_modes.position = Vector2(
		view.x - _priority_modes.size.x - 15.0,
		_well.position.y - _priority_modes.size.y - 10.0
	)
	_profile_signature = ""

func _visible_identity(card: Card, side: int) -> bool:
	if card == null:
		return false
	var viewer: Player = host.game_manager.get_feedback_viewer()
	if viewer != null:
		return not card.is_hidden_from_viewer(viewer)
	return (side == 0 and not host.get("_is_observer_mode")) or (not card.is_face_down and not card.is_prepared and not card.is_stealth) or card.is_revealed_to_all()

func _unlanded_snowball_buffs(card: Card) -> Array[Dictionary]:
	if is_instance_valid(host):
		return host.call("_get_unlanded_snowball_buffs", card)
	return []


func _display_strength(card: Card) -> int:
	return CardDetailContentBuilder.get_displayed_strength(card, _unlanded_snowball_buffs(card))


func _display_resilience(card: Card) -> int:
	var hold: Dictionary = _poison_target_hold.get(str(card.uid), {})
	if not hold.is_empty() and not bool(hold.get("landed", false)):
		return int(hold["snapshot"].get("resilience", card.get_effective_resilience()))
	return card.get_effective_resilience()


func _face(card: Card) -> Dictionary:
	var art_path := SELECTED_ART.display_path(card)
	var art: Texture2D = CACHE.get_texture(art_path) if not art_path.is_empty() else null
	var face_types := CardDetailContentBuilder.display_type_tags(card.get_subtypes())
	return {
		"card_name": card.get_display_name_for_control(),
		"type_line": " · ".join(face_types),
		"art_texture": art,
		"art_region": Rect2(Vector2.ZERO, art.get_size()) if art != null else Rect2(),
		"art_only": false,
		"accent": UI.COPPER,
		"ink": UI.INK,
		"level": card.get_effective_level(),
		"attack": _display_strength(card),
		"defense": _display_resilience(card),
	}

func _details(card: Card) -> Resource:
	var d := DETAILS.new()
	d.display_name = card.get_display_name_for_control()
	d.card_type = str(Card.CardType.keys()[card.card_type]).capitalize()
	d.card_types = PackedStringArray(CardSubtypes.visible_subtypes(card.get_subtypes()))
	if card.has_method("get_face_type_runs"):
		d.type_runs = card.call("get_face_type_runs")
	if card.has_method("get_face_stat_previews"):
		d.stat_previews = card.call("get_face_stat_previews")
	d.culture = card.culture
	d.level = card.get_effective_level()
	d.level_symbol = LevelSymbolRow.get_symbol_texture_for_card(card)
	d.sacrifice_cost = card.sacrifice_cost
	d.discard_cost = card.discard_cost
	d.mana_cost = card.get_unlock_display_mana_cost(host.game_manager) if card is PowerCard else card.mana_cost
	d.speed = card.get_effective_speed()
	d.strength = _display_strength(card)
	d.resilience = _display_resilience(card)
	d.base_strength = card.get_base_strength()
	d.base_resilience = card.get_base_resilience()
	d.show_stat_modifiers = true
	if card.current_zone != null and (card.current_zone.is_board_zone() or card.current_zone.zone_type == Zone.ZoneType.HAND):
		d.buff_badges = _board_boosts(card)
		d.debuff_badges = _board_debuffs(card)
	d.ability_text = card.get_display_ability_text(host.game_manager)

	return d

func _zone(hit: Dictionary) -> Zone:
	if hit.get("kind") != "slot":
		return null
	var player := _live_players[int(hit.side)]
	if player == null:
		return null
	var zones := player.frontline_zones if int(hit.row) == 0 else player.reserve_zones
	var lane := int(hit.lane)
	return zones[lane] if lane < zones.size() else null

func _card_on(zone: Zone) -> Card:
	return zone.cards[0] if zone != null and not zone.cards.is_empty() else null

func _board_debuffs(card: Card) -> Array:
	# Inside one poll the match cannot change, so each card's badges are
	# worked out once. A shallow copy keeps callers from sharing the list.
	if not _poll_active:
		return _compute_board_debuffs(card)
	var key := str(card.uid)
	if not _poll_debuffs.has(key):
		_poll_debuffs[key] = _compute_board_debuffs(card)
	return (_poll_debuffs[key] as Array).duplicate()

func _compute_board_debuffs(card: Card) -> Array:
	# Match the legacy source badges, grouping effects from the same card.
	var entries: Array = []
	var groups := {}
	for status in card._get_effective_statuses():
		var status_name := str(status.get("name", ""))
		if status_name in ["", "temporarily_revealed", "blessed_ward", Card.EXTERNAL_EFFECT_NEGATION_STATUS]:
			continue
		if status_name == "sleep":
			var sleep_source := status.get("source_card") as Card
			var sleep_source_name := sleep_source.card_name if sleep_source != null else str(status.get("source", ""))
			if sleep_source_name not in ["Gidim Ensi", "Gidim Ensi Guardian", "Alu"]:
				continue
		if status_name not in ["sleep", "poison", Card.ABILITY_NEGATED_STATUS, Card.NON_PASSIVE_MUTED_STATUS, "cannot_attack", "cannot_intercept", "cannot_move", "activation_locked", "silence", "paralyzed", "paralyze", "doomed", "petrified", "enslaved"] and not status_name.contains("poison"):
			continue
		_add_board_debuff(groups, status, status_name)
	var unlanded := _unlanded_snowball_buffs(card)
	for buff in card._get_effective_buffs():
		if buff in unlanded:
			unlanded.erase(buff)
			continue
		if int(buff.get("str", 0)) < 0 or int(buff.get("res", 0)) < 0 or int(buff.get("spd", 0)) < 0 or int(buff.get("lvl", 0)) < 0:
			if not str(buff.get("effect_type", "")).contains("poison"):
				_add_board_debuff(groups, buff, "debuff")
	if card.is_muted and not card.has_status_effect(Card.ABILITY_NEGATED_STATUS) and not card.has_status_effect("silence"):
		_add_board_debuff(groups, {"source": "Muted"}, "silence")
	if _poll_active:
		# Bindings were collected once at the start of the poll.
		for binding in _poll_bindings.get(card, []):
			_add_board_debuff(groups, {"source_card": binding}, "binding")
	else:
		for player in host.game_manager.players:
			for zone in player.frontline_zones + player.reserve_zones + player.power_zones:
				for binding in zone.cards:
					if binding is PermanentHexCard and binding.attached_target == card:
						_add_board_debuff(groups, {"source_card": binding}, "binding")
	for entry in groups.values():
		entries.append(entry)
	return entries

func _add_board_debuff(groups: Dictionary, effect: Dictionary, fallback: String) -> void:
	var source := effect.get("source_card") as Card
	var source_name := source.card_name if source != null else str(effect.get("source", fallback))
	var key := source_name if not source_name.is_empty() else fallback
	var stack_key := "%s|%s|%s" % [fallback, effect.get("effect_type", ""), effect.get("source", "")]
	if groups.has(key):
		var existing: Dictionary = groups[key]
		var counts: Dictionary = existing["_counts"]
		counts[stack_key] = int(counts.get(stack_key, 0)) + 1
		existing["count"] = maxi(int(existing["count"]), int(counts[stack_key]))
		return
	var path := SELECTED_ART.display_path(source) if source != null else ""
	if path.is_empty() and fallback in ["silence", Card.ABILITY_NEGATED_STATUS]:
		path = "res://images/SilenceCursorPGN.png"
	groups[key] = {"path": path, "name": key, "count": 1, "_counts": {stack_key: 1}}

func _board_boosts(card: Card) -> Array:
	var entries: Array = []
	if card.card_type != Card.CardType.CREATURE or card.is_god:
		return entries
	var groups := {}
	for buff in card._get_effective_buffs():
		var changes := [int(buff.get("str", 0)), int(buff.get("res", 0)), int(buff.get("spd", 0)), int(buff.get("lvl", 0))]
		var effect_type := str(buff.get("effect_type", ""))
		if effect_type != "exaltation" and (changes.min() < 0 or changes.max() <= 0):
			continue
		var source := buff.get("source_card") as Card
		var key := "%s|%s|%s" % [source.card_name if source != null else "", effect_type, buff.get("source", "")]
		_add_board_boost(entries, groups, key, source, "EX" if effect_type == "exaltation" else "+")
	for status in card._get_effective_statuses():
		if str(status.get("name", "")) == "third_sage_good_fortune":
			var source := status.get("source_card") as Card
			var key := "fortune:%s" % (source.card_name if source != null else str(status.get("source", "")))
			# Both wards from one source share a badge.
			if not groups.has(key):
				_add_board_boost(entries, groups, key, source, "GF")
	return entries

func _add_board_boost(entries: Array, groups: Dictionary, key: String, source: Card, label: String) -> void:
	if groups.has(key):
		var entry: Dictionary = entries[groups[key]]
		entry["count"] = int(entry["count"]) + 1
		return
	groups[key] = entries.size()
	entries.append({"path": SELECTED_ART.display_path(source) if source != null else "", "label": label, "count": 1})

func _sync_board() -> Array:
	for held_uid in _poison_target_hold.keys():
		if _poison_target_held(str(held_uid)):
			_ensure_poison_visual(str(held_uid))
	var alive := {}
	var counts := [0, 0]
	for side in range(2):
		var player := _live_players[side]
		for row in range(2):
			var zones := player.frontline_zones if row == 0 else player.reserve_zones
			for lane in range(mini(zones.size(), LANE_COUNT)):
				var card := _card_on(zones[lane])
				if card == null:
					continue
				counts[side] += 1
				var uid := str(card.uid)
				alive[uid] = true
				# An attack replay or The Deluge owns this node until it finishes.
				if _combat_hold.has(uid) or _deluge_hold.has(uid) or _poison_target_held(uid):
					continue
				var known := _visible_identity(card, side)
				var display_art_path := SELECTED_ART.display_path(card) if known else ""
				var debuffs := _board_debuffs(card) if known else []
				var boosts := _board_boosts(card) if known else []
				var base_str := card.get_base_strength() if known else 0
				var base_res := card.get_base_resilience() if known else 0
				var signature := "%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s" % [known, display_art_path, card.get_effective_level() if known else 0, _display_strength(card) if known else 0, _display_resilience(card) if known else 0, card.get_effective_speed() if known else 0, card.is_face_down, base_str, base_res, str(debuffs), str(boosts)]
				var node: OTHER_GODS_CARD = _live_nodes.get(uid)
				var identity_signature := str([known, display_art_path, card.get_display_name_for_control() if known else "", card.card_type if known else -1, card.get_subtypes() if known else [], card.is_face_down])
				var needs_rebuild: bool = not is_instance_valid(node) or _live_identity_signatures.get(uid) != identity_signature
				var needs_refresh: bool = needs_rebuild or _live_signatures.get(uid) != signature
				if needs_rebuild:
					if is_instance_valid(node):
						_board_cards_root.remove_child(node)
						node.queue_free()
					node = OTHER_GODS_CARD.new()
					var cfg := _face(card) if known else CATALOG.face_config("", true)
					node.card_name = cfg.get("card_name", "")
					node.type_line = cfg.get("type_line", "")
					node.art_texture = cfg.get("art_texture")
					node.art_region = cfg.get("art_region", Rect2())
					node.art_only = true
					node.name_banner = true
					node.accent_color = cfg.get("accent", UI.COPPER)
					node.ink_color = cfg.get("ink", UI.INK)
					node.level = cfg.get("level", 0)
					node.attack = cfg.get("attack", 0)
					node.defense = cfg.get("defense", 0)
					node.native_stats = true
					node.show_combat_badge = known and card.card_type in [Card.CardType.CREATURE, Card.CardType.STRUCTURE]
					node.preview_details = _details(card) if known else CATALOG.make_stealth_details()
					# Place and register the card before any optional visual setup.
					node.position = slot_position(side, row, lane)
					node.rotation = _home_rotation(0)
					_board_cards_root.add_child(node)
					_live_nodes[uid] = node
					_live_identity_signatures[uid] = identity_signature
				node.position = slot_position(side, row, lane)
				node.rotation = _home_rotation(0)
				var res_only := known and (card.card_type == Card.CardType.STRUCTURE or card.is_petrified())
				node.set_defending(res_only or (known and card.card_type == Card.CardType.CREATURE and not card.is_in_attacking_stance()))
				node.set_stance_switch_enabled(known and card.card_type == Card.CardType.CREATURE and not card.is_petrified())
				node.set_stealth(card.is_stealth)
				node.set_prepared_magic(card.is_prepared and not card.is_stealth and card.card_type in [Card.CardType.SPELL, Card.CardType.HEX, Card.CardType.CHARM])
				if card.is_face_down and not card.is_stealth:
					node.rotation.z = PI
				_sync_sleep_glyphs(node, known and card.card_type == Card.CardType.CREATURE and card.is_sleeping, uid)
				if needs_refresh:
					if needs_rebuild:
						_refresh_board_card_visuals(node, side, base_str, base_res, debuffs, boosts)
					else:
						var old_details = node.get_preview_details()
						var details = _details(card) if known else CATALOG.make_stealth_details()
						node.set_stats(_display_strength(card) if known else 0, _display_resilience(card) if known else 0)
						node.set_level(card.get_effective_level() if known else 0)
						node.set_live_preview_details(details)
						node.set_combat_base_stats(base_str, base_res)
						if old_details == null or old_details.debuff_badges != debuffs:
							node.set_effect_badges(debuffs)
						if old_details == null or old_details.buff_badges != boosts:
							node.set_effect_badges(boosts, true)
					_live_signatures[uid] = signature
					if known and _hover_key == uid and not _hud.is_inspector_pinned():
						_hud._set_inspector_content(uid, _face(card), _details(card))
	for uid in _live_nodes.keys():
		if alive.has(uid) or _combat_hold.has(uid) or _poison_target_held(uid):
			continue
		if _deluge_hold.has(uid) and is_instance_valid(_deluge_wave):
			# The card just left the board while the wave is rolling:
			# hand its node to the wave instead of deleting it.
			if not _deluge_victims.has(uid):
				_deluge_victims[uid] = true
				_deluge_wave.call("adopt_victim", uid, _live_nodes[uid])
			continue
		var node = _live_nodes[uid]
		if is_instance_valid(node):
			_board_cards_root.remove_child(node)
			node.queue_free()
		_live_nodes.erase(uid)
		_live_signatures.erase(uid)
		_live_identity_signatures.erase(uid)
	return counts

func _sync_sleep_glyphs(node: OTHER_GODS_CARD, sleeping: bool, uid: String) -> void:
	var glyphs := node.get_node_or_null(^"SleepGlyphs")
	if not sleeping:
		if glyphs != null:
			node.remove_child(glyphs)
			glyphs.queue_free()
		return
	if glyphs == null:
		var effect := SLEEP_GLYPHS.new()
		effect.name = "SleepGlyphs"
		effect.card_width = node.width
		effect.phase_offset = float(posmod(uid.hash(), 3150)) / 1000.0
		node.add_child(effect)

func _refresh_board_card_visuals(node: OTHER_GODS_CARD, side: int, base_str: int, base_res: int, debuffs: Array, boosts: Array) -> void:
	node.set_face_mode(OTHER_GODS_CARD.FaceMode.LIT_BEVEL)
	node.set_combat_base_stats(base_str, base_res)
	_apply_back_style(node, side)
	node.set_effect_badges(debuffs)
	node.set_effect_badges(boosts, true)

func _begin_poll() -> void:
	_poll_active = true
	_poll_debuffs.clear()
	_poll_bindings.clear()
	for player in host.game_manager.players:
		for zone in player.frontline_zones + player.reserve_zones + player.power_zones:
			for card in zone.cards:
				if card is PermanentHexCard and card.attached_target != null:
					var target: Card = card.attached_target
					if not _poll_bindings.has(target):
						_poll_bindings[target] = []
					(_poll_bindings[target] as Array).append(card)

func _end_poll() -> void:
	_poll_active = false
	_poll_debuffs.clear()
	_poll_bindings.clear()

func sync_match() -> void:
	if host == null or host.game_manager == null or _profiles.size() != 2:
		return
	_live_players[0] = host.call("_get_display_player")
	_live_players[1] = host.call("_get_display_opponent")
	if _live_players[0] == null or _live_players[1] == null:
		return
	_begin_poll()
	var near := _live_players[0]
	var far := _live_players[1]
	var gm: GameManager = host.game_manager
	_attach_match_events()
	var controls: Dictionary = host.call("get_forest_match_controls")
	var board_counts := _sync_board()
	for side in range(2):
		var p := _live_players[side]
		_decks[side].resize(mini(p.deck_zone.get_card_count(), DECK_STACK_MAX))
		if _presented_followers[side] < 0:
			_presented_followers[side] = p.followers
		# A replay in flight presents the pre-combat totals until the blow lands.
		if _followers[side] != p.followers and _combat_hold.is_empty():
			_followers[side] = p.followers
			life_changed.emit(side, clampf(p.followers / 100.0, 0.0, 1.0))
	_update_deck_stacks()
	for side in range(2):
		var stack: Array = _deck_layers[side]
		var top_index: int = _decks[side].size() - 1
		for i in range(stack.size()):
			var mat: ShaderMaterial = stack[i].get_back_material()
			if mat != null:
				var available: bool = side == 0 and controls.draw_available
				mat.set_shader_parameter("keyhole_glow_amount", 0.65 if i == top_index and available else 0.0)
	_hud.update_state({"followers": [_followers[0], _followers[1]], "mana": [near.mana, far.mana], "hand": [near.hand_zone.get_card_count(), far.hand_zone.get_card_count()], "deck": [near.deck_zone.get_card_count(), far.deck_zone.get_card_count()], "board": board_counts})
	_hud._title_labels[0].text = host.call("_get_player_display_name_for_index", gm.players.find(far))
	_hud._title_labels[1].text = host.call("_get_player_display_name_for_index", gm.players.find(near))
	var priority: bool = controls.priority
	var can_pass_priority: bool = priority and bool(controls.priority_local)
	var blocking: bool = host.call("_is_visual_linger_active") or host.call("_has_active_modal_prompt")
	_hud.live_hand_interactive = not host.get("_is_observer_mode") and not host.get("_game_finished") and not blocking
	_hud.set_turn_state(gm.turn_number, 0 if gm.turn_player == near else 1, gm.get_phase_name(), can_pass_priority or controls.end_turn)
	_hud._end_turn_button.text = "Pass Priority" if can_pass_priority else ("Priority" if priority else "End Turn")
	if host.get("_move_timer_running"):
		var seconds := int(ceil(float(host.call("_get_move_timer_remaining_msec")) / 1000.0))
		@warning_ignore("integer_division")
		_hud._phase_label.text += "  ·  %d:%02d" % [seconds / 60, seconds % 60]
	_hud.set_hint(_priority_hint(controls) if priority else str(controls.message))
	_sync_priority_modes(controls)
	_forfeit_match.text = str(controls.forfeit_match_label)
	var logs: Array = host.call("_get_action_log_preview_messages")
	var log_text := "\n".join(logs)
	if log_text != _last_log:
		_hud.clear_log()
		for line in logs:
			_hud.add_log(str(line))
		_last_log = log_text
	var sig := PackedStringArray()
	var current_hand := {}
	var new_hand_uids: Array[int] = []
	var blot_choices: Array[Card] = []
	if host.call("_is_blot_selection_active"):
		blot_choices = host.call("_get_blot_valid_choices", host.get("_pending_blot_spell"))
	# Forest shows each card's cost; the cost breakdown lines are never read here.
	var render_entries: Array = host.call("_get_hand_render_entries", near, blot_choices, false)
	for entry in render_entries:
		var card: Card = entry.card
		var uid := card.get_instance_id()
		current_hand[uid] = card
		if not _live_hand.has(uid):
			new_hand_uids.append(uid)
		sig.append("%s:%s:%s" % [uid, SELECTED_ART.display_path(card), entry.get("display_mana_cost", card.mana_cost)])
	_live_hand = current_hand
	var signature := "|".join(sig)
	if signature != _hand_signature:
		_hand_signature = signature
		# Faces and preview details feed only set_hand_cards, so build them for
		# a changed hand instead of on every poll.
		var entries: Array = []
		for entry in render_entries:
			var card: Card = entry.card
			entries.append({"uid": card.get_instance_id(), "def_id": card.uid, "face_config": _face(card), "details": _details(card)})
		_hud.set_hand_cards(entries)
		_hand_detail_signatures.clear()
		if _last_deck_counts[0] > near.deck_zone.get_card_count():
			var geometry := _deck_screen_geometry(0)
			for i in range(mini(new_hand_uids.size(), _last_deck_counts[0] - near.deck_zone.get_card_count())):
				var uid := new_hand_uids[i]
				_hud.play_draw_animation(uid, str(_live_hand[uid].uid), geometry.center, geometry.size, 0.0, i * 0.10)
	for entry in render_entries:
		var card: Card = entry.card
		var uid := card.get_instance_id()
		var detail_signature := str([card.get_effective_level(), _display_strength(card),
			_display_resilience(card), card.get_effective_speed(), card.get_base_strength(),
			card.get_base_resilience(), _board_debuffs(card), _board_boosts(card)])
		if _hand_detail_signatures.get(uid, "") != detail_signature:
			_hand_detail_signatures[uid] = detail_signature
			var details := _details(card)
			_hud.update_hand_details(uid, details)
			if _hover_key == card.uid and not _hud.is_inspector_pinned():
				_hud._set_inspector_content(card.uid, _face(card), details)
	for uid in _hand_detail_signatures.keys():
		if not current_hand.has(uid):
			_hand_detail_signatures.erase(uid)
	if _last_deck_counts[1] > far.deck_zone.get_card_count():
		var geometry := _deck_screen_geometry(1)
		_hud.play_opponent_draw_animation(geometry.center, geometry.size)
	_last_deck_counts = [near.deck_zone.get_card_count(), far.deck_zone.get_card_count()]
	var selected: Card = host.get("selected_card")
	_hud.set_selected_hand(selected.get_instance_id() if selected != null and _live_hand.has(selected.get_instance_id()) else -1)
	_well.text = controls.mana_label
	_well.disabled = not controls.mana_available
	_well.call("set_available", not _well.disabled)
	_sync_profiles()
	_sync_ability_badges()
	_sync_graves()
	_sync_choices(controls.choices)
	_sync_enemy_hand_strip()
	_forfeit_match.visible = controls.forfeit_match
	_refresh_live_marks()
	_end_poll()


## The legacy board keeps the priority prompt on its seal's tooltip. Forest has
## no seal, so the window is spelled out in the hint line instead.
func _priority_hint(controls: Dictionary) -> String:
	var text := str(controls.priority_title).strip_edges()
	if text.is_empty():
		text = "Priority"
	var phase := str(controls.priority_phase)
	if not phase.is_empty():
		text += " (%s)" % phase
	var action := str(controls.priority_action).strip_edges()
	if not action.is_empty():
		text += " - " + action
	# Match feedback usually arrives as a finished sentence.
	var closing := "" if text.ends_with(".") or text.ends_with("!") or text.ends_with("?") else "."
	if not bool(controls.priority_local):
		return text + closing
	if bool(controls.priority_has_responses):
		return text + closing + " Click a highlighted card to respond, or Pass Priority."
	return text + closing + " No responses available; Pass Priority to continue."

## Mirrors the legacy priority panel: an active toggle shows its mode and a
## trailing * means Shift made it persist across turns.
func _sync_priority_modes(controls: Dictionary) -> void:
	if host == null or not is_instance_valid(host):
		return
	var observer: bool = host.get("_is_observer_mode")
	_priority_modes.visible = not observer
	if observer:
		return
	var permanent: bool = controls.priority_auto_mode_permanent
	_auto_pass_button.text = ">*" if controls.priority_play and permanent else ">"
	_auto_pass_button.set_pressed_no_signal(controls.priority_play and controls.priority_auto_mode_active)
	_fast_forward_button.text = ">>*" if controls.priority_fast_forward and permanent else ">>"
	_fast_forward_button.set_pressed_no_signal(controls.priority_fast_forward and controls.priority_auto_mode_active)
	_full_control_button.text = "II*" if controls.full_control_permanent else "II"
	_full_control_button.set_pressed_no_signal(controls.full_control)

func _sync_graves() -> void:
	for side in range(2):
		var cards := _live_players[side].graveyard_zone.cards
		var card: Card = cards.back() if not cards.is_empty() else null
		var uid := str(card.uid) if card != null else ""
		if uid == _grave_uids[side]:
			continue
		# Wait for the attack replay or Deluge wave to finish with its victims.
		if _combat_hold.has(uid) or _deluge_hold.has(uid) or _poison_target_held(uid):
			continue
		_grave_uids[side] = uid
		_clear_grave_display(side)
		if card != null:
			_display_grave_card(card, side)

func _display_grave_card(card: Card, side: int) -> void:
	var cfg := _face(card)
	var node := OTHER_GODS_CARD.new()
	node.card_name = cfg.card_name
	node.type_line = cfg.type_line
	node.art_texture = cfg.art_texture
	node.art_region = cfg.art_region
	node.level = cfg.level
	node.attack = cfg.attack
	node.defense = cfg.defense
	node.accent_color = cfg.accent
	node.ink_color = cfg.ink
	node.native_stats = true
	_board_cards_root.add_child(node)
	node.hide()
	await _settle_grave_card(node, side)
	if is_instance_valid(node):
		node.queue_free()

func _end_or_pass() -> void:
	if host.call("_is_priority_prompt_visible"):
		host.call("_on_priority_pass_pressed")
	else:
		host.call("_on_end_turn_button_pressed")

func _sync_choices(choices: Array) -> void:
	var signature := str(choices)
	if signature == _choice_signature:
		return
	_choice_signature = signature
	for child in _choice_bar.get_children():
		_choice_bar.remove_child(child)
		child.queue_free()
	for choice in choices:
		var b: Button = _hud._make_button(choice.text, Callable(host, "press_forest_choice").bind(choice.id))
		b.disabled = choice.disabled
		_choice_bar.add_child(b)

func _sync_enemy_hand_strip() -> void:
	var entries: Array = host.call("get_forest_enemy_hand_entries")
	var parts := PackedStringArray()
	for entry in entries:
		parts.append("%s:%s:%s" % [entry.uid, entry.card != null, entry.selectable])
	var signature := "|".join(parts)
	if signature == _enemy_hand_signature:
		return
	_enemy_hand_signature = signature
	for child in _enemy_hand_strip.get_children():
		_enemy_hand_strip.remove_child(child)
		child.queue_free()
	for entry in entries:
		var card: Card = entry.card
		var tile := TextureButton.new()
		tile.ignore_texture_size = true
		tile.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		tile.custom_minimum_size = Vector2(45, 70)
		var card_art_path := SELECTED_ART.display_path(card) if card != null else ""
		tile.texture_normal = CACHE.get_texture(card_art_path) if not card_art_path.is_empty() else KEYHOLE_BACK
		tile.set_meta("card_uid", str(entry.uid))
		tile.disabled = not entry.selectable
		if entry.selectable:
			tile.pressed.connect(Callable(host, "select_forest_enemy_hand_card").bind(entry.uid))
		if card != null:
			tile.mouse_entered.connect(func(): _hover(card, 1))
			tile.mouse_exited.connect(func(): _clear_hover(card.uid))
		_enemy_hand_strip.add_child(tile)
	_enemy_hand_strip.reset_size()
	_enemy_hand_strip.position.x = (get_viewport().get_visible_rect().size.x - entries.size() * 49.0) * 0.5

func hand_card_screen_rect(card: Card) -> Rect2:
	if card == null:
		return Rect2()
	if _live_hand.has(card.get_instance_id()):
		var geometry: Dictionary = _hud.get_hand_card_geometry(card.get_instance_id())
		if not geometry.is_empty():
			return Rect2(Vector2(geometry.center) - Vector2(geometry.size) * 0.5, geometry.size)
	if is_instance_valid(_enemy_hand_strip):
		for child in _enemy_hand_strip.get_children():
			if child is Control and str(child.get_meta("card_uid", "")) == str(card.uid):
				return child.get_global_rect()
	return Rect2()


func _poison_slot_world_position(zone: Zone) -> Vector3:
	if zone == null or _live_players[0] == null or _live_players[1] == null:
		return Vector3.INF
	var side := _live_players.find(zone.zone_owner)
	if side < 0:
		return Vector3.INF
	var player := _live_players[side]
	var row := 0 if zone in player.frontline_zones else 1
	var lanes := player.frontline_zones if row == 0 else player.reserve_zones
	var lane := lanes.find(zone)
	if lane < 0:
		return Vector3.INF
	var card := _card_on(zone)
	if card != null:
		var node: Node3D = _live_nodes.get(str(card.uid))
		if is_instance_valid(node):
			return node.global_position + Vector3.UP * (CARD_WIDTH * 0.015 + 0.001)
	return _board_cards_root.to_global(slot_position(side, row, lane)) + Vector3.UP * (CARD_WIDTH * 0.015 + 0.001)


func play_the_deluge_wave(source_uid: String) -> bool:
	if host == null or not is_instance_valid(host) or not bool(host.call("_uses_forest_presentation")):
		return false
	if _live_players[0] == null or _live_players[1] == null:
		sync_match()
		if _live_players[0] == null or _live_players[1] == null:
			return false
	if is_instance_valid(_deluge_wave):
		_finish_deluge()
	# Snapshot the board exactly as it stands when the hex triggers, including
	# the card whose summon set it off. The destruction lands later in the same
	# call, and the deferred sync below hands those nodes to the wave. The hex
	# itself leaves for the graveyard on its own and is not a wave victim.
	sync_match()
	var held := {}
	for side in range(2):
		var player := _live_players[side]
		for row in range(2):
			var zones := player.frontline_zones if row == 0 else player.reserve_zones
			for zone in zones:
				var card := _card_on(zone)
				if card != null and str(card.uid) != source_uid and _live_nodes.has(str(card.uid)):
					held[str(card.uid)] = true
	_deluge_hold = held
	_deluge_victims.clear()
	var wave = DELUGE_WAVE.new()
	wave.name = "DelugeWave3D"
	add_child(wave)
	wave.position = Vector3(0.0, BOARD_Y + 0.0015, 0.0)
	_deluge_wave = wave
	wave.wave_finished.connect(_on_deluge_wave_finished.bind(wave))
	wave.play()
	_hud.set_busy(true)
	if not _deluge_linger_held:
		_deluge_linger_held = true
		host.call("_begin_visual_linger")
	call_deferred("sync_match")
	return true


func _on_deluge_wave_finished(wave) -> void:
	if wave != _deluge_wave:
		return
	_finish_deluge()


func _finish_deluge() -> void:
	var wave = _deluge_wave
	_deluge_wave = null
	for uid in _deluge_victims.keys():
		_retire_live_node(str(uid))
	_deluge_victims.clear()
	_deluge_hold.clear()
	_hud.set_busy(_replay_running)
	_release_deluge_linger()
	if is_instance_valid(wave) and not wave.is_queued_for_deletion():
		wave.queue_free()
	if is_instance_valid(host) and is_inside_tree():
		sync_match()


func _release_deluge_linger() -> void:
	if not _deluge_linger_held:
		return
	_deluge_linger_held = false
	if is_instance_valid(host):
		host.call("_end_visual_linger")


func _poison_target_held(uid: String) -> bool:
	if not _poison_target_hold.has(uid):
		return false
	var entry: Dictionary = _poison_target_hold[uid]
	var zone: Zone = entry["zone"]
	# Never obscure a replacement creature. No occupant check for the hand.
	var occupant := _card_on(zone) if zone.zone_type in [Zone.ZoneType.FRONTLINE, Zone.ZoneType.RESERVE] else null
	if Time.get_ticks_msec() >= int(entry["until"]) or (occupant != null and str(occupant.uid) != uid):
		_poison_target_hold.erase(uid)
		return false
	return true


func hold_poison_target(zone: Zone, snapshot: Dictionary = {}) -> String:
	if zone == null:
		return ""
	var uid := str(snapshot.get("uid", ""))
	var target_card: Card = host.game_manager.get_card_by_uid(uid) if not uid.is_empty() else _card_on(zone)
	if uid.is_empty() and target_card != null:
		uid = str(target_card.uid)
	if uid.is_empty() or _poison_target_hold.has(uid):
		return uid
	var side := _live_players.find(zone.zone_owner)
	if side < 0:
		_live_players[0] = host.call("_get_display_player")
		_live_players[1] = host.call("_get_display_opponent")
		side = _live_players.find(zone.zone_owner)
	var known := bool(snapshot.get("known", false))
	if target_card != null and not known and side == 0 and _visible_identity(target_card, side):
		snapshot = GameEventBroadcaster.poison_visual_snapshot(target_card, true)
		known = true
	elif snapshot.is_empty() and target_card != null:
		snapshot = GameEventBroadcaster.poison_visual_snapshot(target_card, _visible_identity(target_card, side))
		known = bool(snapshot.get("known", false))
	_poison_target_hold[uid] = {"zone": zone, "snapshot": snapshot, "until": Time.get_ticks_msec() + 1800, "landed": false}
	var existing: OTHER_GODS_CARD = _live_nodes.get(uid)
	if known and is_instance_valid(existing):
		existing.set_stats(existing.attack, int(snapshot.get("resilience", existing.defense)))
	# A summon can be poisoned and destroyed before Forest's next poll. Materialize
	# that pre-hit face from the event even if the authoritative card is gone.
	_ensure_poison_visual.call_deferred(uid)
	return uid


func _ensure_poison_visual(uid: String) -> void:
	if not _poison_target_held(uid) or is_instance_valid(_live_nodes.get(uid)):
		return
	var hold: Dictionary = _poison_target_hold[uid]
	var zone: Zone = hold["zone"]
	var side := _live_players.find(zone.zone_owner)
	if side < 0 or zone.zone_type not in [Zone.ZoneType.FRONTLINE, Zone.ZoneType.RESERVE]:
		return
	var row := 0 if zone.zone_type == Zone.ZoneType.FRONTLINE else 1
	var lanes := zone.zone_owner.frontline_zones if row == 0 else zone.zone_owner.reserve_zones
	var lane := lanes.find(zone)
	if lane < 0:
		return
	var snap: Dictionary = hold["snapshot"]
	var known := bool(snap.get("known", false))
	var card: Card = host.game_manager.get_card_by_uid(uid)
	var cfg := CATALOG.face_config("", true)
	var details = CATALOG.make_stealth_details()
	if known:
		var texture: Texture2D = CACHE.get_texture(str(snap.get("art", "")))
		cfg = _face(card) if card != null else {"card_name": snap.get("name", ""), "art_texture": texture, "art_region": Rect2(Vector2.ZERO, texture.get_size()) if texture != null else Rect2()}
		if texture != null:
			cfg["art_texture"] = texture
			cfg["art_region"] = Rect2(Vector2.ZERO, texture.get_size())
		details = _details(card) if card != null else DETAILS.new()
		details.display_name = str(snap.get("name", ""))
		details.card_type = "Creature" if bool(snap.get("creature", true)) else details.card_type
		details.level = int(snap.get("level", 0))
		details.speed = int(snap.get("speed", 0))
		details.strength = int(snap.get("strength", 0))
		details.resilience = 0 if bool(hold.get("landed", false)) else int(snap.get("resilience", 0))
		details.base_strength = int(snap.get("base_strength", 0))
		details.base_resilience = int(snap.get("base_resilience", 0))
		details.debuff_badges = []
	var node := OTHER_GODS_CARD.new()
	node.card_name = cfg.get("card_name", "")
	node.type_line = cfg.get("type_line", "")
	node.art_texture = cfg.get("art_texture")
	node.art_region = cfg.get("art_region", Rect2())
	node.art_only = true
	node.name_banner = true
	node.native_stats = true
	node.accent_color = cfg.get("accent", UI.COPPER)
	node.ink_color = cfg.get("ink", UI.INK)
	node.level = details.level if known else 0
	node.attack = details.strength if known else 0
	node.defense = details.resilience if known else 0
	node.show_combat_badge = known and bool(snap.get("creature", true))
	node.preview_details = details
	node.position = slot_position(side, row, lane)
	node.rotation = _home_rotation(0)
	_board_cards_root.add_child(node)
	_live_nodes[uid] = node
	_live_signatures.erase(uid)
	_live_identity_signatures.erase(uid)
	node.set_defending(known and bool(snap.get("defending", false)))
	node.set_stealth(bool(snap.get("stealth", false)))
	if bool(snap.get("face_down", false)) and not bool(snap.get("stealth", false)):
		node.rotation.z = PI
	_refresh_board_card_visuals(node, side, details.base_strength, details.base_resilience, [], details.buff_badges)


func poison_impact_landed(uid: String) -> void:
	if _poison_target_held(uid):
		var hold: Dictionary = _poison_target_hold[uid]
		var card: Card = host.game_manager.get_card_by_uid(uid)
		var on_field := card != null and card.current_zone != null and card.current_zone.is_board_zone()
		if on_field or (card != null and card.current_zone != null and card.current_zone.zone_type == Zone.ZoneType.HAND):
			_poison_target_hold.erase(uid)
		else:
			# Show lethal RES loss at the impact itself, then retire the visual.
			hold["landed"] = true
			hold["until"] = Time.get_ticks_msec() + 180
			var node: OTHER_GODS_CARD = _live_nodes.get(uid)
			if is_instance_valid(node) and bool(hold["snapshot"].get("known", false)):
				node.set_stats(node.attack, 0)
	sync_after_projectile_impact()


func sync_after_projectile_impact() -> void:
	if not _projectile_sync_queued:
		_projectile_sync_queued = true
		_sync_projectile_impact.call_deferred()


func _sync_projectile_impact() -> void:
	_projectile_sync_queued = false
	sync_match()


func _poison_follow_target(uid: String) -> Vector3:
	var node: Node3D = _live_nodes.get(uid)
	if is_instance_valid(node):
		return node.global_position + Vector3.UP * (CARD_WIDTH * 0.015 + 0.001)
	return Vector3.INF


func play_directed_poison(source_zone: Zone, target_zone: Zone, visual_uid: String = "") -> bool:
	var origin := _poison_slot_world_position(source_zone)
	var target := _poison_slot_world_position(target_zone)
	if origin == Vector3.INF or target == Vector3.INF or not is_instance_valid(_poison_batch):
		return false
	_poison_batch.call("play", origin, target, CARD_WIDTH, Callable(self, "poison_impact_landed").bind(visual_uid), Callable(self, "_poison_follow_target").bind(visual_uid))
	return true


func zone_screen_rect(zone: Zone) -> Rect2:
	if zone == null or _live_players[0] == null or _live_players[1] == null:
		return Rect2()
	var side := _live_players.find(zone.zone_owner)
	if side < 0:
		return Rect2()
	var player := _live_players[side]
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return Rect2()
	if zone == player.god_zone:
		return _profiles[side].get_global_rect()
	if zone == player.deck_zone:
		var geometry := _deck_screen_geometry(side)
		return Rect2(geometry.center - geometry.size * 0.5, geometry.size)
	var center: Vector3
	if zone == player.graveyard_zone:
		center = _grave_position(side)
	elif zone == player.abyss_zone:
		center = PORTAL_POSITIONS[side]
	else:
		var row := 0 if zone in player.frontline_zones else 1
		var lanes := player.frontline_zones if row == 0 else player.reserve_zones
		var lane := lanes.find(zone)
		if lane < 0:
			return Rect2()
		center = slot_position(side, row, lane)
	var result := Rect2(camera.unproject_position(center), Vector2.ZERO)
	for x in [-1, 1]:
		for z in [-1, 1]:
			result = result.expand(camera.unproject_position(center + Vector3(x * CARD_SIZE.x * 0.5, 0, z * CARD_SIZE.y * 0.5)))
	return result

func _sync_profiles() -> void:
	for side in range(2):
		var p := _live_players[side]
		var profile = _profiles[side]
		profile.username = host.call("_get_player_display_name_for_index", host.game_manager.players.find(p))
		_hud.sync_live_follower(side, _followers[side])
		profile.mana = p.mana
	var sig := ""
	for side in range(2):
		var p := _live_players[side]
		for zone in [p.god_zone] + p.power_zones:
			var card := _card_on(zone)
			if card != null:
				sig += "%s:%s:%s:%s:%s|" % [card.uid, card.is_face_down, SELECTED_ART.display_path(card), _power_cost(card, side), _visible_identity(card, side)]
			else:
				sig += "-|"
	if sig == _profile_signature:
		return
	_profile_signature = sig
	for side in range(2):
		var p := _live_players[side]
		var profile = _profiles[side]
		var god := _card_on(p.god_zone)
		profile.set_god_art(CACHE.get_texture(SELECTED_ART.display_path(god)) if god != null and _visible_identity(god, side) else null)
		for index in range(3):
			var card := _card_on(p.power_zones[index])
			if card == null:
				profile.set_power(index, "", "neutral", "", null, true, "")
				continue
			var known := _visible_identity(card, side)
			var culture: String = {"ancient": "sumerian", "sumerian": "sumerian", "norse": "norse", "celtic": "celtic", "triskelion": "celtic", "tian": "tian", "nahuatl": "nahuatl", "olympic": "olympic"}.get(card.culture.to_lower(), "neutral")
			profile.set_power(index, str(card.uid), culture, card.get_display_name_for_control() if known else "", CACHE.get_texture(SELECTED_ART.display_path(card)) if known else null, card.is_face_down, _power_cost(card, side))

func _profile_card(side: int, index: int) -> Card:
	var p := _live_players[side]
	if p == null:
		return null
	return _card_on(p.god_zone if index == 0 else p.power_zones[index-1])

## The badges live on the native Forest HUD, not on the detached legacy board.
## Reconcile them by card UID and action so a frequent match sync cannot replace
## a button midway through a click (including during network state refreshes).
func _sync_ability_badges() -> void:
	if not is_instance_valid(_ability_badge_layer):
		return
	var used := {}
	var local := _live_players[0]
	var visible_now: bool = not host.get("_is_observer_mode") and not host.get("_game_finished") \
		and not host.call("_has_active_modal_prompt") and local != null and host.call("_is_player_local", local)
	if visible_now:
		var profile = _profiles[0]
		_sync_ability_badge_group(local.god_zone, profile._portrait.get_global_rect(), true, used)
		for i in range(local.power_zones.size()):
			_sync_ability_badge_group(local.power_zones[i], profile._gates[i].get_global_rect(), true, used)
		for zone in local.frontline_zones + local.reserve_zones:
			_sync_ability_badge_group(zone, zone_screen_rect(zone), false, used)
	for key in _ability_badge_buttons.keys():
		if not used.has(key):
			var button: TextureButton = _ability_badge_buttons[key]
			button.hide()
			button.queue_free()
			_ability_badge_buttons.erase(key)

func _sync_ability_badge_group(zone: Zone, rect: Rect2, profile_badge: bool, used: Dictionary) -> void:
	if zone == null or not rect.has_area():
		return
	var entries: Array[Dictionary] = []
	for card in zone.cards:
		if card == null or card.get_controller() != _live_players[0] or not _visible_identity(card, 0):
			continue
		# Hidden prepared magic uses the ordinary card click, not a visible
		# activated-ability badge. Own concealed creatures may still shift.
		if _combat_hold.has(card.uid) or _deluge_hold.has(card.uid):
			continue
		var priority_response: bool = host.call("_is_card_usable_for_priority", card)
		for entry in ABILITY_BADGES.entries(card, host.game_manager, priority_response):
			entry["uid"] = card.uid
			entries.append(entry)
	if entries.is_empty():
		return
	var extent := clampf(minf(rect.size.x, rect.size.y) * (0.32 if profile_badge else 0.36), 24.0, 56.0)
	extent = minf(extent, maxf(18.0, (rect.size.y - 4.0) / entries.size() - 3.0))
	var pointer := get_viewport().get_mouse_position()
	var hovered := rect.grow(5.0).has_point(pointer)
	var always_show := BoardZoneUI.get_always_show_ability_badges()
	var before_upkeep: bool = host.call("_is_turn_choice_pending")
	var transform := _ability_badge_layer.get_global_transform_with_canvas().affine_inverse()
	for i in range(entries.size()):
		var entry := entries[i]
		var key := "%s|%s|%s" % [entry.uid, entry.action, entry.option]
		var ready: bool = entry.ready and not before_upkeep
		var x := rect.position.x + 2.0 if profile_badge else rect.end.x - extent - 2.0
		var y := rect.position.y + 2.0 + i * (extent + 3.0)
		var badge_rect := Rect2(Vector2(x, y), Vector2.ONE * extent)
		var button: TextureButton = _ability_badge_buttons.get(key)
		# Match the existing setting: unavailable badges can be inspected on
		# hover; available badges stay readily accessible without a context menu.
		var selected: Card = host.get("selected_card")
		if not (always_show or ready or hovered or (selected != null and selected.uid == entry.uid)):
			continue
		# Never place a clickable badge over the card inspector or hand.
		if _hud.is_point_over_inspector(badge_rect.get_center()) or _hud.is_point_over_hand(badge_rect.get_center()):
			continue
		used[key] = true
		if not is_instance_valid(button):
			button = TextureButton.new()
			button.name = "AbilityBadge"
			button.ignore_texture_size = true
			button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
			button.focus_mode = Control.FOCUS_NONE
			button.mouse_filter = Control.MOUSE_FILTER_STOP
			button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			button.pressed.connect(_on_ability_badge_pressed.bind(str(entry.uid), str(entry.action), str(entry.option)))
			_ability_badge_layer.add_child(button)
			_ability_badge_buttons[key] = button
		button.texture_normal = entry.texture
		button.position = transform * badge_rect.position
		button.size = (transform * badge_rect.end) - button.position
		button.self_modulate = Color.WHITE if ready else Color(0.65, 0.65, 0.68, 0.88)
		button.tooltip_text = str(entry.label) if ready else str(entry.label) + "\nNot currently available."
		button.show()

func _on_ability_badge_pressed(uid: String, action: String, option: String) -> void:
	# A badge click is not a board drag or ordinary card activation. Resolve
	# the UID against the current authoritative state, not the rendered card.
	_pressed_card = null
	_drag_arrow.hide()
	host.call("forest_activate_ability_badge", uid, action, option)

func _profile_click_slot(side: int, index: int) -> void:
	var card := _profile_card(side, index)
	if card != null:
		_profile_clicked(card, side, index)

func _profile_hover_slot(side: int, index: int, entered: bool) -> void:
	var card := _profile_card(side, index)
	if card == null:
		return
	if entered:
		_hover(card, side)
	else:
		_clear_hover(card.uid)

func _power_cost(card: Card, side: int) -> String:
	if not card is PowerCard or not _visible_identity(card, side):
		return ""
	if card.is_face_down:
		var viewer: Player = host.game_manager.get_feedback_viewer()
		return card.get_unlock_display_cost_shorthand(host.game_manager, true) if side == 0 and viewer == card.get_controller() else ""
	var data: Dictionary = card.get_activation_cost_hover_data(host.game_manager)
	var amount := int(data.get("base_cost", 0))
	if amount > 0:
		amount = card.get_activation_mana_cost(amount, host.game_manager)
	elif card.has_activated_ability:
		var result := _cost_regex.search(card.get_display_ability_text(host.game_manager))
		if result != null:
			amount = int(result.get_string(1))
	return "%dM" % amount if amount > 0 or card.has_activated_ability else ""

func _profile_clicked(card: Card, side: int, index: int) -> void:
	if host.get("_is_observer_mode"):
		return
	if side == 1:
		if index == 0:
			host.call("_on_enemy_god_zone_pressed", _live_players[side].god_zone)
		else:
			host.call("_on_enemy_card_pressed", card)
	elif index == 0:
		host.call("_on_god_card_pressed", card)
	else:
		host.call("_on_power_slot_card_pressed", card)

func _hover(card: Card, side: int) -> void:
	if not _visible_identity(card, side):
		return
	_hover_key = card.uid
	_hud.hover_inspector(card.uid, _face(card), _details(card), 0)
	var node = _live_nodes.get(card.uid)
	if is_instance_valid(node):
		node.set_combat_hovered(true)

func _clear_hover(key: String) -> void:
	_hud.clear_hover_inspector(key)
	var node = _live_nodes.get(key)
	if is_instance_valid(node):
		node.set_combat_hovered(false)
	if _hover_key == key:
		_hover_key = ""

func _hand_clicked(uid: int) -> void:
	if _live_hand.has(uid):
		host.call("_on_hand_card_pressed", _live_hand[uid])

func _hand_right_clicked(uid: int, _pos: Vector2) -> void:
	if _live_hand.has(uid):
		host.call("_on_hand_card_right_clicked", _live_hand[uid])

func _hand_hovered(uid: int, entered: bool) -> void:
	if _live_hand.has(uid):
		var card: Card = _live_hand[uid]
		if entered:
			_hover(card, 0)
		else:
			_clear_hover(card.uid)

func _hand_drag_started(uid: int, _pos: Vector2) -> void:
	_hud.dismiss_inspector()
	_hand_drag_uid = uid
	_hand_drag_stealth = Input.is_key_pressed(KEY_S)
	_hand_drag_defensive = _hand_drag_stealth or Input.is_key_pressed(KEY_D) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if _live_hand.has(uid):
		var card: Card = _live_hand[uid]
		if card.card_type == Card.CardType.CREATURE:
			_hud.set_drag_stance_preview(_hand_drag_defensive, _hand_drag_stealth)
		elif card.card_type == Card.CardType.SPELL or card is CharmCard:
			_hand_drag_stealth = _hand_drag_defensive
			_hud.set_drag_prepare_preview(_hand_drag_stealth)
		elif card.card_type == Card.CardType.HEX:
			_hud.set_drag_prepare_preview(true)

func handle_hand_drag_stance_input(event: InputEvent) -> bool:
	if _hand_drag_uid == -1 or not _live_hand.has(_hand_drag_uid):
		return false
	var card: Card = _live_hand[_hand_drag_uid]
	var magical := card.card_type == Card.CardType.SPELL or card is CharmCard
	if card.card_type != Card.CardType.CREATURE and not magical:
		return false
	var stealth := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		pass
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_S or event.physical_keycode == KEY_S:
			stealth = true
		elif event.keycode != KEY_D and event.physical_keycode != KEY_D:
			return false
	else:
		return false
	if magical:
		_hand_drag_stealth = not _hand_drag_stealth
		_hud.set_drag_prepare_preview(_hand_drag_stealth)
		return true
	if stealth:
		_hand_drag_stealth = not _hand_drag_stealth
		_hand_drag_defensive = _hand_drag_stealth
	else:
		_hand_drag_defensive = not (_hand_drag_defensive and not _hand_drag_stealth)
		_hand_drag_stealth = false
	_hud.set_drag_stance_preview(_hand_drag_defensive, _hand_drag_stealth)
	return true

func _hand_dropped(uid: int, pos: Vector2) -> void:
	_drag_arrow.hide()
	var zone := _zone(_slot_at(pos))
	if zone != null and _live_hand.has(uid):
		var card: Card = _live_hand[uid]
		host.call("_on_card_dropped_to_zone", card, zone, _hand_drag_defensive, _hand_drag_stealth)
	_hand_drag_uid = -1
	_hand_drag_defensive = false
	_hand_drag_stealth = false
	_refresh_live_marks()

func _refresh_live_marks() -> void:
	_hide_all_marks()
	if host.call("_can_choose_turn_start_option"):
		_set_mark(_deck_marks[0], COLOR_SELECTED)
	var selected: Card = host.get("selected_card")
	var attacker: Card = host.get("selected_attacker")
	for side in range(2):
		for row in range(2):
			for lane in range(LANE_COUNT):
				var z := _zone({"kind": "slot", "side": side, "row": row, "lane": lane})
				var c := _card_on(z)
				if c != null and (c == selected or c == attacker):
					_set_mark(_slot_marks[side][row][lane], COLOR_SELECTED)
				elif side == 0 and c != null and host.call("_is_priority_prompt_visible") and host.call("_is_card_usable_for_priority", c):
					_set_mark(_slot_marks[side][row][lane], COLOR_SUMMON)
	if selected != null and selected.current_zone != null and selected.current_zone.zone_type == Zone.ZoneType.HAND:
		for row in range(2):
			for lane in range(LANE_COUNT):
				var z := _zone({"kind": "slot", "side": 0, "row": row, "lane": lane})
				if z != null and z.cards.is_empty():
					_set_mark(_slot_marks[0][row][lane], COLOR_SUMMON, 0.5)

func _mark_drop(pos: Vector2) -> void:
	_refresh_live_marks()
	var hit := _slot_at(pos)
	if hit.get("kind") == "slot":
		_set_mark(_slot_marks[int(hit.side)][int(hit.row)][int(hit.lane)], COLOR_HOVER)

func _unhandled_input(_event: InputEvent) -> void:
	# The board control receives the pointer before the old match's global
	# unhandled-input callbacks, without interfering with OG popup controls.
	pass

func handle_board_pointer(event: InputEvent) -> void:
	if host == null or not host.call("_uses_forest_presentation") or _live_players[0] == null or host.get("_game_finished"):
		return
	if host.call("_has_active_modal_prompt") or host.call("_is_visual_linger_active"):
		_pressed_card = null
		return
	if event is InputEventMouseMotion:
		var motion_hit := _slot_at(event.position)
		var motion_card := _card_on(_zone(motion_hit))
		if _pressed_card != null and event.position.distance_to(_press_point) > DRAG_THRESHOLD:
			_mark_drop(event.position)
			var source_node = _live_nodes.get(_pressed_card.uid)
			var destination: Variant = _board_plane_hit(event.position)
			if is_instance_valid(source_node) and destination != null:
				var tint := COLOR_MOVE if int(motion_hit.get("side", 0)) == 0 else COLOR_ATTACK
				_draw_arrow_ribbon(source_node.position + Vector3.UP * 0.018, (destination as Vector3) + Vector3.UP * 0.018, tint)
			return
		if motion_card != null and _visible_identity(motion_card, int(motion_hit.side)):
			if _hover_key != motion_card.uid:
				_clear_hover(_hover_key)
				_hover(motion_card, int(motion_hit.side))
		elif not _hover_key.is_empty() and not _hud.is_point_over_hand(event.position):
			_clear_hover(_hover_key)
		return
	if not event is InputEventMouseButton:
		return
	var pos: Vector2 = event.position
	var hit := _slot_at(pos)
	var zone := _zone(hit)
	var card := _card_on(zone)
	if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		if card != null and int(hit.side) == 0 and not host.get("_is_observer_mode"):
			host.call("_on_creature_right_clicked", card)
		elif _deck_at(pos) >= 0:
			host.call("_show_deck_contents", _deck_at(pos) == 1)
		elif card != null and _visible_identity(card, int(hit.side)):
			_hud.pin_inspector(card.uid, _face(card), _details(card), 0)
		else:
			var camera := get_viewport().get_camera_3d()
			for side in range(2):
				if camera.unproject_position(PORTAL_POSITIONS[side]).distance_to(pos) < 55.0:
					host.call("_show_zone_contents", "Abyss", _live_players[side].abyss_zone)
					break
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		_press_point = pos
		_pressed_card = card if card != null and int(hit.side) == 0 and not host.get("_is_observer_mode") else null
		return
	var source := _pressed_card
	_pressed_card = null
	_drag_arrow.hide()
	if source != null and pos.distance_to(_press_point) > DRAG_THRESHOLD:
		if zone != null or hit.get("kind") == "direct":
			host.call("forest_drop_board_card", source, zone, hit.get("kind") == "direct")
		return
	var deck_side := _deck_at(pos)
	if deck_side == 0:
		host.call("_on_local_deck_pressed")
	elif deck_side == 1:
		host.call("_show_deck_contents", true)
	elif hit.get("kind") == "direct":
		if not host.get("_is_observer_mode"):
			host.call("_on_enemy_god_zone_pressed", _live_players[1].god_zone)
	elif zone != null and not host.get("_is_observer_mode"):
		if card == null:
			host.call("_on_empty_zone_pressed", zone)
		elif int(hit.side) == 0:
			var node = _live_nodes.get(card.uid)
			if is_instance_valid(node) and node.is_stance_switch_at(get_viewport().get_camera_3d(), pos):
				if card.is_stealth:
					host.call("_on_creature_right_clicked", card)
				else:
					host.call("_on_creature_stance_switch_clicked", card, Card.CreatureMode.DEFENSIVE if card.is_in_attacking_stance() else Card.CreatureMode.AGGRESSIVE)
			else:
				host.call("_on_board_card_pressed", card)
		else:
			host.call("_on_enemy_card_pressed", card)
	else:
		for side in range(2):
			var camera := get_viewport().get_camera_3d()
			if camera.unproject_position(_grave_position(side)).distance_to(pos) < 30.0:
				host.call("_show_zone_contents", "Graveyard", _live_players[side].graveyard_zone)
				break
			if camera.unproject_position(PORTAL_POSITIONS[side]).distance_to(pos) < 36.0:
				host.call("_show_zone_contents", "Abyss", _live_players[side].abyss_zone)
				break
