extends PowerCard
class_name Myrkwood

const UNLOCK_COST := 5
const ART_PATH := "res://images/card_art/powers/MyrkwoodEdit.png"

var _extra_animal_summon_spent_turn: int = -1

func _init() -> void:
	super._init()
	card_name = "Myrkwood"
	culture = "Norse"
	level = 0
	mana_cost = UNLOCK_COST
	card_types = ["Swarm", "Animal"]
	ability_text = "Players may summon an Animal to their reserve line as an additional normal summon."
	artist = "Ricardo Zoppello"
	art_path = ART_PATH

func can_grant_extra_normal_summon(
	player: Player, card: Card, target_zone: Zone, game_manager: GameManager
) -> bool:
	if not is_effectively_active() or game_manager == null or player == null:
		return false
	if game_manager.current_player != player or _extra_animal_summon_spent_turn == game_manager.turn_number:
		return false
	if card == null or card.card_type != Card.CardType.CREATURE or not card.has_type("Animal"):
		return false
	if card.current_zone != player.hand_zone and card.current_zone != target_zone:
		return false
	return target_zone != null and target_zone in player.reserve_zones

func consume_extra_normal_summon(
	player: Player, card: Card, target_zone: Zone, game_manager: GameManager
) -> void:
	if not can_grant_extra_normal_summon(player, card, target_zone, game_manager):
		return
	_extra_animal_summon_spent_turn = game_manager.turn_number
	game_manager.note_player_feedback("%s lets %s be normal summoned to the reserve line." % [card_name, card.card_name])

func is_ui_ready(game_manager: GameManager) -> bool:
	return is_effectively_active() and game_manager != null and _extra_animal_summon_spent_turn != game_manager.turn_number

func get_serialized_state() -> Dictionary:
	return {"extra_animal_summon_spent_turn": _extra_animal_summon_spent_turn}

func apply_serialized_state(state: Dictionary) -> void:
	_extra_animal_summon_spent_turn = int(state.get("extra_animal_summon_spent_turn", -1))
