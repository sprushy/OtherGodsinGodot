extends CreatureCard
class_name RedCap

const ART_PATH := "res://images/card_art/creatures/RedCapEdit.png"
const FRESH_BLOOD_ABILITY := "Fresh Blood!"

var _attacked_this_turn: bool = false

func _init() -> void:
	super._init()
	card_name = "Red Cap"
	card_types = ["Fairy", "Warrior"]
	level = 2
	mana_cost = 0
	sacrifice_cost = 0
	speed = 3
	resilience = 16
	strength = 20
	ability_text = "[b]Fresh Blood![/b] ([b]Passive[/b]): Red Cap cannot be prevented from attacking. If Red Cap did not attack on your turn, destroy it."
	flavor_text = ""
	culture = "Triskelion"
	artist = "Ricardo Zoppello"
	art_path = ART_PATH

func on_turn_start(game_manager: GameManager) -> void:
	if game_manager == null:
		return
	if get_controller() != game_manager.current_player:
		return
	_attacked_this_turn = false

func cannot_be_prevented_from_attacking() -> bool:
	return not (abilities_suppressed() or is_face_down or is_prepared)

func on_attack(_game_manager: GameManager, _target) -> void:
	_attacked_this_turn = true

func on_turn_end(game_manager: GameManager) -> void:
	if game_manager == null or abilities_suppressed():
		return
	if current_zone == null or not current_zone.is_board_zone():
		return
	if get_controller() != game_manager.current_player:
		return
	if _attacked_this_turn:
		return
	game_manager.note_player_feedback("%s is destroyed by %s." % [card_name, FRESH_BLOOD_ABILITY])
	game_manager.request_send_to_graveyard(self, Callable(), false, true, false, self)

func on_removed(_game_manager: GameManager) -> void:
	_attacked_this_turn = false

func get_serialized_state() -> Dictionary:
	var state := super.get_serialized_state()
	state["attacked_this_turn"] = _attacked_this_turn
	return state

func apply_serialized_state(state: Dictionary) -> void:
	super.apply_serialized_state(state)
	_attacked_this_turn = bool(state.get("attacked_this_turn", false))
