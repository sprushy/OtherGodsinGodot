extends StructureCard
class_name AnointingStatue

const CLEANSE_USES_PER_TURN := 1
const ART_PATH := "res://images/card_art/structures/anointing_statue.png"

var cleanse_uses_this_turn := 0

func _init() -> void:
	super._init()
	card_name = "Anointing Statue"
	card_types = ["Altar"]
	level = 2
	mana_cost = 0
	resilience = 25
	speed = 1
	strength = 0
	sacrifice_cost = 0
	ability_text = "Once per turn, remove all [b]Status[/b] changes from a creature or structure."
	culture = "Triskelion"
	art_path = ART_PATH

func can_activate(game_manager: GameManager, target: Card = null) -> bool:
	if game_manager == null:
		return false
	if card_owner != game_manager.current_player:
		return false
	if cleanse_uses_this_turn >= CLEANSE_USES_PER_TURN:
		return false
	if target == null:
		return false
	if target.card_type != Card.CardType.CREATURE and target.card_type != Card.CardType.STRUCTURE:
		return false
	if target.current_zone == null or not target.current_zone.is_board_zone():
		return false
	return true

func activate(game_manager: GameManager, target: Card = null) -> void:
	if not can_activate(game_manager, target):
		print("Anointing Statue: Cannot activate.")
		return
	cleanse_uses_this_turn += 1
	_remove_all_effects(target, game_manager)
	print("Anointing Statue: Removed all status changes from " + target.card_name + ".")

func on_turn_upkeep(_game_manager: GameManager) -> void:
	cleanse_uses_this_turn = 0

func _remove_all_effects(target: Card, game_manager: GameManager) -> void:
	target.clear_all_effects()
	if target.is_muted:
		target.mute_for_turns(0, game_manager)
