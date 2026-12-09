extends PowerCard
class_name SupplyDisruption

const UNLOCK_COST := 5
const UNLOCK_COUNTERS := 4
const SHUFFLE_COST := 1
const PREVENT_UPKEEP_COST := 4
const SHUFFLE_OWN_DECK := "shuffle_own_deck"
const SHUFFLE_OPPONENT_DECK := "shuffle_opponent_deck"
const PREVENT_UPKEEP_CHOICE := "prevent_upkeep_choice"

var tactic_counters: int = 0

func _init() -> void:
	super._init()
	has_activated_ability = true
	card_name = "Supply Disruption"
	culture = "Tian"
	level = 0
	mana_cost = UNLOCK_COST
	card_types = ["Power"]
	ability_text = "[b]Unlock[/b]: Gain %d tactic counters.\n[b]Activate[/b]: Spend %d tactic counter to shuffle either player's deck, or spend %d to prevent your opponent's next upkeep choice. They still gain their automatic turn mana." % [UNLOCK_COUNTERS, SHUFFLE_COST, PREVENT_UPKEEP_COST]
	art_path = "res://images/card_art/powers/supply_disruption.png"

func on_unlock(game_manager: GameManager) -> void:
	tactic_counters += UNLOCK_COUNTERS
	_emit_visual_state_changed()
	game_manager.note_player_feedback("%s gains %d tactic counters." % [card_name, UNLOCK_COUNTERS])

func can_activate(game_manager: GameManager) -> bool:
	return game_manager != null and card_owner != null \
		and current_zone in card_owner.power_zones \
		and tactic_counters >= SHUFFLE_COST \
		and super.can_activate(game_manager)

func can_activate_mode(game_manager: GameManager, mode: String) -> bool:
	if not can_activate(game_manager):
		return false
	var opponent := game_manager.get_opponent(card_owner)
	match mode:
		SHUFFLE_OWN_DECK:
			return true
		SHUFFLE_OPPONENT_DECK:
			return opponent != null
		PREVENT_UPKEEP_CHOICE:
			return opponent != null and not opponent.upkeep_choice_prevented \
				and tactic_counters >= PREVENT_UPKEEP_COST
	return false

func activate_from_command(game_manager: GameManager, command: Dictionary) -> void:
	var mode := str(command.get("mode", ""))
	if not can_activate_mode(game_manager, mode):
		game_manager.note_player_feedback("%s could not resolve the chosen effect." % card_name)
		return
	var opponent := game_manager.get_opponent(card_owner)
	if mode == PREVENT_UPKEEP_CHOICE:
		tactic_counters -= PREVENT_UPKEEP_COST
		opponent.upkeep_choice_prevented = true
		game_manager.note_player_feedback("%s prevents %s's next upkeep choice." % [card_name, opponent.player_name])
	else:
		tactic_counters -= SHUFFLE_COST
		var deck_owner := card_owner if mode == SHUFFLE_OWN_DECK else opponent
		deck_owner.deck_zone.shuffle_deck()
		game_manager.note_player_feedback("%s shuffles %s's deck." % [card_name, deck_owner.player_name])
	_emit_visual_state_changed()

func on_removed(_game_manager: GameManager) -> void:
	tactic_counters = 0
	_emit_visual_state_changed()

func get_serialized_state() -> Dictionary:
	var state := super.get_serialized_state()
	state["tactic_counters"] = tactic_counters
	return state

func apply_serialized_state(state: Dictionary) -> void:
	super.apply_serialized_state(state)
	tactic_counters = int(state.get("tactic_counters", 0))
	_emit_visual_state_changed()

func get_effect_summary_lines() -> Array[String]:
	var lines := super.get_effect_summary_lines()
	if not is_face_down:
		lines.append("Tactic counters: %d" % tactic_counters)
	return lines
