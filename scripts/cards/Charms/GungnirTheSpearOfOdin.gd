extends CharmCard
class_name GungnirTheSpearOfOdin

const ART_PATH := "res://images/card_art/charms/gungnir_the_spear_of_odin.png"

func _init() -> void:
	super._init()
	card_name = "Gungnir, the Spear of Odin"
	culture = "Norse"
	card_types = ["Combat Aid", "Runic", "Destruction", "Targeting"]
	level = 3
	mana_cost = 1
	speed = 3
	is_legendary = false
	targets = false
	flavor_text = ""
	ability_text = "When one of your Norse creatures attacks, destroy its attack target."
	artist = "Lorinda Tomko"
	art_path = ART_PATH

func requires_priority_target_selection() -> bool:
	return false

func get_priority_targets(game_manager: GameManager, action: CardAction) -> Array[Card]:
	var target := _get_combat_target(action) if action != null else null
	if target == null or (game_manager != null and game_manager.is_guardian_protected(target, self)):
		return []
	return [target]

func can_respond_to_action(action: CardAction, game_manager: GameManager = null) -> bool:
	if action == null or not action.is_attack_response_window():
		return false
	if action.get_attack_response_source() == null:
		return false
	if action.get_attack_response_source().get_controller() != card_owner:
		return false
	if not _is_norse_creature(action.get_attack_response_source()):
		return false
	if get_priority_targets(game_manager, action).is_empty():
		return false
	return get_effective_speed() >= action.get_timing_speed()

func resolve(game_manager: GameManager, _target = null) -> void:
	if game_manager == null:
		return

	# Find the triggering Norse creature attack on the stack.
	var combat_target: Card = null
	for action in game_manager.action_stack:
		if not action.is_attack_response_window():
			continue
		if action.get_attack_response_source() == null or action.get_attack_response_source().get_controller() != card_owner:
			continue
		if not _is_norse_creature(action.get_attack_response_source()):
			continue
		combat_target = _get_combat_target(action)
		break

	if combat_target == null or combat_target.current_zone == null or not combat_target.current_zone.is_board_zone():
		game_manager.note_player_feedback("%s fizzles: attack target not found." % card_name)
		return

	if game_manager.is_immune_to_source(combat_target, self):
		game_manager.note_player_feedback(
			"%s fizzles: %s is immune." % [card_name, combat_target.card_name]
		)
		return

	game_manager.note_player_feedback(
		"%s destroys %s." % [card_name, combat_target.card_name]
	)
	game_manager.request_send_to_graveyard(combat_target, Callable(), false, true, false, self)

func _is_norse_creature(card: Card) -> bool:
	if card == null or card.card_type != Card.CardType.CREATURE:
		return false
	return card.culture == "Norse"

func _get_combat_target(action: CardAction) -> Card:
	if action == null:
		return null
	var target: Card = null
	if action.interceptor != null:
		target = action.interceptor
	else:
		target = action.target as Card
	if target == null or target.current_zone == null or not target.current_zone.is_board_zone():
		return null
	return target
