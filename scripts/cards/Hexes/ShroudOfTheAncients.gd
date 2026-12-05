extends HexCard
class_name ShroudOfTheAncients

const STEALTH_MODE := Card.CreatureMode.DEFENSIVE

func _init() -> void:
	super._init()
	card_name = "Shroud of the Ancients"
	level = 3
	mana_cost = 2
	speed = 4
	culture = "Ancient"
	card_types = ["Cloak", "Stealth"]
	ability_text = "Change all creatures to stealth stance and exhaust their minor actions. If a side has multiple creatures in Stealth afterward, that player may swap their positions; if a side has only one Stealth creature that was face-up, it is revealed."
	flavor_text = ""
	artist = ""
	art_path = "res://images/card_art/hexes/ShroudoftheAncientsArt.jpg"
	targets = false

func can_respond_to_action(action: CardAction) -> bool:
	return action != null

func can_activate_prepared(game_manager: GameManager, player: Player) -> bool:
	if game_manager == null or player == null:
		return false
	if player != game_manager.current_player:
		return false
	if card_owner != null and player != card_owner:
		return false
	if not is_prepared:
		return false
	if current_zone == null or not current_zone.is_board_zone():
		return false
	if not game_manager.action_stack.is_empty():
		return false
	if game_manager.prepared_hexes.get(self, game_manager.turn_number) >= game_manager.turn_number:
		return false
	if is_activation_locked(game_manager):
		return false
	if not game_manager.can_pay_prepared_card_activation_cost(self, player):
		return false
	return true

func on_activate_action(game_manager: GameManager, _action: CardAction) -> void:
	if game_manager == null:
		if card_owner != null:
			card_owner.move_card(self, card_owner.graveyard_zone)
		return

	var affected_count := 0
	var immune_count := 0
	var previously_face_up: Dictionary = {}
	var affected_creatures: Array[Card] = []
	for player in game_manager.players:
		if player == null:
			continue
		for zone in player.frontline_zones + player.reserve_zones:
			for creature in zone.cards:
				if not _is_valid_creature(creature):
					continue
				previously_face_up[creature] = (not creature.is_stealth and not creature.is_face_down)
				if game_manager.is_immune_to_source(creature, self):
					immune_count += 1
					continue
				_apply_stealth_stance(creature)
				affected_count += 1
				affected_creatures.append(creature)

	# Reveal a side's lone Stealth creature when it was previously face-up and
	# no other Stealth creature exists on that side to create ambiguity.
	for player in game_manager.players:
		if player == null:
			continue
		var stealth_creatures: Array[Card] = []
		for zone in player.frontline_zones + player.reserve_zones:
			for creature in zone.cards:
				if _is_valid_creature(creature) and creature.is_stealth:
					stealth_creatures.append(creature)
		if stealth_creatures.size() != 1:
			continue
		var lone: Card = stealth_creatures[0]
		if not affected_creatures.has(lone):
			continue
		if not bool(previously_face_up.get(lone, false)):
			continue
		lone.remove_status_effects_by_name("publicly_revealed")
		lone.add_status_effect("publicly_revealed", card_name, self, player, {"remove_when_leaves_board": true})
		if game_manager.has_method("notify_card_revealed_by_effect"):
			game_manager.notify_card_revealed_by_effect(lone, self)

	if affected_count <= 0:
		var no_effect_feedback := "%s settled over the field, but no creatures were changed to stealth stance." % card_name
		if immune_count > 0:
			no_effect_feedback += " %d creature(s) were immune." % immune_count
		game_manager.note_player_feedback(no_effect_feedback)
	else:
		var feedback := "%s changed %d creature(s) to stealth stance and exhausted their minor actions." % [card_name, affected_count]
		if immune_count > 0:
			feedback += " %d creature(s) were immune." % immune_count
		game_manager.note_player_feedback(feedback)

	if card_owner != null:
		card_owner.move_card(self, card_owner.graveyard_zone)

func _is_valid_creature(card: Card) -> bool:
	return card != null \
		and card.card_type == Card.CardType.CREATURE \
		and card.current_zone != null \
		and card.current_zone.is_board_zone()

func _apply_stealth_stance(creature: Card) -> void:
	creature.is_face_down = true
	creature.is_stealth = true
	creature.creature_mode = STEALTH_MODE
	var unspent_minor_actions := maxi(0, creature.get_max_minor_creature_actions_per_turn() - creature.creature_minor_actions_used)
	for _i in range(unspent_minor_actions):
		creature.spend_minor_creature_action()
