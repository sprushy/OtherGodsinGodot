extends HexCard
class_name Banishment

func _init() -> void:
	super._init()
	card_name = "Banishment"
	level = 3
	mana_cost = 5
	speed = 7
	culture = "Ancient"
	card_types = ["Magical", "Silence", "Void"]
	if "Targeting" not in card_types:
		card_types.append("Targeting")
	ability_text = "[b]Mute[/b] and [b]Void[/b] an activating magical card.  [b]Or[/b]  [b]Void[/b] a player's Graveyard."
	flavor_text = ""
	artist = "Ricarrdo Zoppello"
	art_path = "res://images/card_art/hexes/BanishmentAIEdit.png"
	targets = true

func can_respond_to_action(action: CardAction) -> bool:
	if action == null or action.card == null:
		return false
	if action.type not in [CardAction.Type.SPELL, CardAction.Type.ABILITY, CardAction.Type.CHARM]:
		return false
	return action.card.is_magical_card() and action.card.can_be_negated(action)

func can_activate_prepared(game_manager: GameManager, player: Player) -> bool:
	if game_manager == null or player == null or player != card_owner or player != game_manager.current_player:
		return false
	return is_prepared and current_zone != null and current_zone.is_board_zone() \
		and game_manager.action_stack.is_empty() \
		and game_manager.prepared_hexes.get(self, game_manager.turn_number) < game_manager.turn_number \
		and not is_activation_locked(game_manager) \
		and game_manager.can_pay_prepared_card_activation_cost(self, player) \
		and not get_valid_targets(game_manager).is_empty()

func get_valid_targets(game_manager: GameManager) -> Array[Card]:
	var cards: Array[Card] = []
	if game_manager != null:
		for player in game_manager.players:
			cards.append_array(player.graveyard_zone.cards)
	return cards

func get_priority_targets(_game_manager: GameManager, action: CardAction) -> Array[Card]:
	if can_respond_to_action(action):
		return [action.card]
	return []

func requires_priority_target_selection() -> bool:
	return false

func on_activate_action(game_manager: GameManager, action: CardAction) -> void:
	var negated_action := action.response_to
	if negated_action == null and game_manager != null:
		var selected := action.target as Card
		if selected != null and selected.card_owner != null \
				and selected.current_zone == selected.card_owner.graveyard_zone:
			var grave_owner := selected.card_owner
			for card in grave_owner.graveyard_zone.cards.duplicate():
				game_manager.banish_card_with_hook(card)
		card_owner.move_card(self, card_owner.graveyard_zone)
		return
	if negated_action == null or negated_action.card == null:
		card_owner.move_card(self, card_owner.graveyard_zone)
		return
	print(card_name + " mutes " + negated_action.card.card_name + " and sends it to the abyss!")
	if game_manager != null:
		game_manager.note_player_feedback(card_name + " muted " + negated_action.card.card_name + " and sent it to the abyss.")
	if negated_action in game_manager.action_stack:
		game_manager.action_stack.erase(negated_action)
	game_manager.banish_card_with_hook(negated_action.card)
	card_owner.move_card(self, card_owner.graveyard_zone)

