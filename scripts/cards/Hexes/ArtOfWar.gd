extends HexCard
class_name ArtOfWar

const STARTING_COUNTERS := 3
const TACTIC_COST := 1
const MOVE := "move"
const CHANGE_STANCE := "change_stance"

var tactic_counters: int = 0
var _aura_active: bool = false

func _init() -> void:
	super._init()
	card_name = "Art of War"
	culture = "Tian"
	level = 4
	mana_cost = 1
	is_legendary = true
	card_types = ["Hex", "Legendary", "Aura", "Permanent", "Targeting"]
	targets = true
	ability_text = "When this Hex resolves, gain %d tactic counters.\n[b]Activate[/b]: Spend %d tactic counter to move a face-up creature to an adjacent empty slot or switch its stance." % [STARTING_COUNTERS, TACTIC_COST]
	art_path = "res://images/card_art/hexes/art_of_war.png"

func can_activate_prepared(game_manager: GameManager, player: Player) -> bool:
	return game_manager != null and player != null \
		and player == card_owner and player == game_manager.current_player \
		and is_prepared and current_zone != null and current_zone.is_board_zone() \
		and game_manager.action_stack.is_empty() \
		and game_manager.prepared_hexes.get(self, game_manager.turn_number) < game_manager.turn_number \
		and not abilities_suppressed_by_effects() and not is_activation_locked(game_manager) \
		and game_manager.can_pay_prepared_card_activation_cost(self, player)

func on_activate_action(_game_manager: GameManager, action: CardAction) -> void:
	if _aura_active or is_face_down or is_prepared or current_zone == null or not current_zone.is_board_zone():
		return
	_aura_active = true
	tactic_counters += STARTING_COUNTERS
	_emit_visual_state_changed()
	action.resolution_text = "%s gains %d tactic counters." % [card_name, STARTING_COUNTERS]

func can_activate_tactics(game_manager: GameManager) -> bool:
	return game_manager != null and not game_manager.is_game_over \
		and get_controller() == game_manager.current_player \
		and _aura_active and tactic_counters >= TACTIC_COST \
		and current_zone != null and current_zone.is_board_zone() \
		and not is_face_down and not is_prepared \
		and not abilities_suppressed() and not is_activation_locked(game_manager)

func get_valid_tactic_targets(game_manager: GameManager) -> Array[Card]:
	var targets: Array[Card] = []
	if not can_activate_tactics(game_manager):
		return targets
	for player in game_manager.players:
		for zone in player.frontline_zones + player.reserve_zones:
			var creature := zone.get_creature()
			if _is_valid_tactic_target(game_manager, creature):
				targets.append(creature)
	return targets

func get_valid_move_zones(creature: Card) -> Array[Zone]:
	var zones: Array[Zone] = []
	if creature == null or creature.current_zone == null or creature.has_status_effect("cannot_move"):
		return zones
	var controller := creature.get_controller()
	if controller == null:
		return zones
	for zone in controller.get_adjacent_zones(creature.current_zone):
		if zone.cards.is_empty():
			zones.append(zone)
	return zones

func can_use_tactic(game_manager: GameManager, creature: Card, mode: String, destination: Zone) -> bool:
	if not can_activate_tactics(game_manager) or not _is_valid_tactic_target(game_manager, creature):
		return false
	match mode:
		MOVE:
			return destination in get_valid_move_zones(creature)
		CHANGE_STANCE:
			return destination == null
	return false

func resolve_tactic(game_manager: GameManager, creature: Card, mode: String, destination: Zone) -> void:
	if not can_use_tactic(game_manager, creature, mode, destination):
		game_manager.note_player_feedback("%s could not resolve the chosen tactic." % card_name)
		return

	tactic_counters -= TACTIC_COST
	_emit_visual_state_changed()
	var creature_name := creature.get_target_log_display_name(game_manager.get_feedback_viewer())
	if mode == MOVE:
		creature.card_owner.move_card(creature, destination)
		game_manager.note_player_feedback("%s moves %s." % [card_name, creature_name])
	else:
		var old_mode := creature.creature_mode
		creature.creature_mode = Card.CreatureMode.DEFENSIVE if old_mode == Card.CreatureMode.AGGRESSIVE else Card.CreatureMode.AGGRESSIVE
		game_manager.notify_creature_stance_changed(creature, old_mode)
		var stance_name := "Defensive" if creature.creature_mode == Card.CreatureMode.DEFENSIVE else "Aggressive"
		game_manager.note_player_feedback("%s switches %s to %s stance." % [card_name, creature_name, stance_name])

func _is_valid_tactic_target(game_manager: GameManager, creature: Card) -> bool:
	return creature != null and creature.is_creature_card() and creature.card_owner != null \
		and creature.current_zone != null and creature.current_zone.is_board_zone() \
		and not creature.is_face_down and not creature.is_stealth and not creature.is_prepared \
		and not creature.is_paralyzed() \
		and not game_manager._is_hex_immune(creature, self)

func on_removed(_game_manager: GameManager) -> void:
	_aura_active = false
	tactic_counters = 0
	_emit_visual_state_changed()

func get_serialized_state() -> Dictionary:
	var state := super.get_serialized_state()
	state["aura_active"] = _aura_active
	state["tactic_counters"] = tactic_counters
	return state

func apply_serialized_state(state: Dictionary) -> void:
	super.apply_serialized_state(state)
	_aura_active = bool(state.get("aura_active", false))
	tactic_counters = int(state.get("tactic_counters", 0))
	_emit_visual_state_changed()

func get_effect_summary_lines() -> Array[String]:
	var lines := super.get_effect_summary_lines()
	if _aura_active and not is_face_down:
		lines.append("Tactic counters: %d" % tactic_counters)
	return lines
