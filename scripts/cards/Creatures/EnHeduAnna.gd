extends CreatureCard
class_name EnHeduAnna

const EXALTATION_COST := 1
const EXALTATION_SOURCE := "En-hedu-anna Exaltation"
const EXALTATION_GUARD_STATUS := "en_hedu_anna_exaltation_guard"

var _god_power_activated_while_face_up_this_turn: bool = false

func _init() -> void:
	super._init()
	card_name = "En-hedu-anna"
	card_types = ["Human", "Mage", "Priest"]
	level = 4
	mana_cost = 2
	speed = 1
	resilience = 12
	strength = 12
	sacrifice_cost = 0
	culture = "Ancient"
	artist = "Ricardo Zoppello"
	art_path = "res://images/card_art/creatures/EnHeduAnnaAIEdit.png"
	ability_text = "[b]Exaltation[/b] %d mana ([b]Major Action[/b]): On your turn, when you use your God's power, gain +7 Res, +7 Str, and +1 Spd. Until your [b]Upkeep[/b], En-hedu-anna is [b]Immortal[/b] and can't be targeted." % EXALTATION_COST

func on_friendly_god_power_activated(game_manager: GameManager, _god: Card, _target: Card = null) -> void:
	if game_manager == null or get_controller() != game_manager.current_player:
		return
	if current_zone == null or not current_zone.is_board_zone():
		return
	if is_face_down or is_stealth or is_prepared or non_passive_abilities_suppressed():
		return
	_god_power_activated_while_face_up_this_turn = true
	_emit_visual_state_changed()

func get_activation_label() -> String:
	return "Exaltation"

func can_activate(game_manager: GameManager) -> bool:
	return game_manager != null \
		and get_controller() != null and get_controller() == game_manager.current_player \
		and current_zone != null and current_zone.is_board_zone() \
		and not is_face_down and not is_stealth and not is_prepared and not is_sleeping \
		and not non_passive_abilities_suppressed() and not is_activation_locked(game_manager) \
		and can_take_major_creature_action() and _god_power_activated_while_face_up_this_turn \
		and get_controller().mana >= EXALTATION_COST

func should_emphasize_ability_badge(game_manager: GameManager) -> bool:
	return can_activate(game_manager)

func get_activation_failure_reason(_game_manager: GameManager) -> String:
	if not _god_power_activated_while_face_up_this_turn:
		return "Your God's power must resolve this turn while En-hedu-anna is face-up."
	if not can_take_major_creature_action():
		return card_name + " has already used its Major Action."
	if get_controller() != null and get_controller().mana < EXALTATION_COST:
		return card_name + " needs 1 mana to use Exaltation."
	return card_name + " cannot use Exaltation right now."

func activate(game_manager: GameManager, _target: Card = null) -> void:
	if not can_activate(game_manager):
		if game_manager != null:
			game_manager.note_player_feedback(get_activation_failure_reason(game_manager))
		return
	if not get_controller().spend_mana(EXALTATION_COST):
		return
	_god_power_activated_while_face_up_this_turn = false
	spend_major_creature_action()
	clear_buffs_from(EXALTATION_SOURCE)
	add_buff(EXALTATION_SOURCE, 7, 7, 1, self, card_owner, "exaltation")
	remove_status_effects_from_source_card(self, EXALTATION_GUARD_STATUS)
	add_status_effect(EXALTATION_GUARD_STATUS, EXALTATION_SOURCE, self, card_owner, {
		"applied_turn": game_manager.turn_number,
	})
	game_manager.note_player_feedback("%s gains +7 Res, +7 Str, and +1 Spd. She is Immortal and cannot be targeted until her next upkeep." % card_name)

func on_turn_upkeep(game_manager: GameManager) -> void:
	if game_manager == null:
		return
	var guard := get_status_effect(EXALTATION_GUARD_STATUS)
	if not guard.is_empty() and int(guard.get("applied_turn", -1)) < game_manager.turn_number:
		remove_status_effects_from_source_card(self, EXALTATION_GUARD_STATUS)

func on_turn_end(game_manager: GameManager) -> void:
	super.on_turn_end(game_manager)
	_god_power_activated_while_face_up_this_turn = false
	_emit_visual_state_changed()

func get_serialized_state() -> Dictionary:
	var state := super.get_serialized_state()
	state["god_power_activated_while_face_up_this_turn"] = _god_power_activated_while_face_up_this_turn
	return state

func apply_serialized_state(state: Dictionary) -> void:
	super.apply_serialized_state(state)
	_god_power_activated_while_face_up_this_turn = bool(state.get("god_power_activated_while_face_up_this_turn", false))

func on_removed(_game_manager: GameManager) -> void:
	_god_power_activated_while_face_up_this_turn = false
	clear_buffs_from(EXALTATION_SOURCE)
	remove_status_effects_from_source_card(self, EXALTATION_GUARD_STATUS)
