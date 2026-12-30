extends ActiveGodCard
class_name DellingrActive

const LINKED_GOD_NAME := "Dellingr, the Dayspring"
const ART_PATH := "res://images/card_art/gods/Dellingr(web).jpg"
const REVEAL_SOURCE := "Dellingr Active - Radiate"

func _init() -> void:
	super._init()
	linked_god_name = LINKED_GOD_NAME
	card_name = "Dellingr, Active God"
	card_types = ["Active God", "Divine Manifestation", "God"]
	level = 7
	mana_cost = 11
	speed = 3
	resilience = 32
	strength = 30
	culture = "Norse"
	# flavor_text = "Dellingr's radiance strips away every shadow and leaves hostile magic dormant."
	flavor_text = ""
	ability_text = "[b]Radiate[/b] ([b]Impact[/b]): [b]Reveal[/b] all of your opponent's cards, but prevent their [b]Reveal[/b] abilities. Magical cards revealed on the field or in the hand cannot activate while Dellingr is face-up on the field."
	art_path = ART_PATH
	name_at_bottom = true
	artist = "Ricardo Zoppello"

func on_impact(game_manager: GameManager) -> void:
	if game_manager == null:
		return
	var opponent := _get_opponent(game_manager)
	if opponent == null:
		return
	var hidden_cards := _get_hidden_opponent_cards(opponent)
	if hidden_cards.is_empty():
		game_manager.note_player_feedback("%s radiates, but your opponent has no hidden cards to reveal." % card_name)
		return

	var revealed_count := 0
	var locked_count := 0
	for target in hidden_cards:
		if target == null:
			continue
		var on_field_or_in_hand := _is_hand_card(target) or (target.current_zone != null and target.current_zone.is_in_play_zone())
		_reveal_without_triggering_reveal_ability(target, game_manager)
		revealed_count += 1
		if on_field_or_in_hand and target.is_magical_card():
			target.add_status_effect("activation_locked", REVEAL_SOURCE, self, card_owner, {"requires_face_up_source": true})
			locked_count += 1

	var feedback := "%s reveals %d hidden opposing card(s)." % [card_name, revealed_count]
	if locked_count > 0:
		feedback += " %d magical card(s) cannot be activated." % locked_count
	game_manager.note_player_feedback(feedback)

func resolve_radiate_reveal_choices(_game_manager: GameManager, _chosen_uids: Array) -> void:
	# Legacy command compatibility: Radiate never resolves revealed abilities.
	pass

func _get_opponent(game_manager: GameManager) -> Player:
	if game_manager == null or card_owner == null:
		return null
	return game_manager.get_opponent(card_owner)

func _get_hidden_opponent_cards(opponent: Player) -> Array[Card]:
	var hidden_cards: Array[Card] = []
	if opponent == null:
		return hidden_cards

	for card in opponent.hand_zone.cards:
		if card != null and not card.is_revealed_in_hand():
			hidden_cards.append(card)
	for card in opponent.deck_zone.cards:
		if card != null and not opponent.deck_zone.is_deck_card_publicly_known(card):
			hidden_cards.append(card)

	for zone in [opponent.god_zone] + opponent.power_zones + opponent.frontline_zones + opponent.reserve_zones:
		for card in zone.cards:
			if _is_hidden_board_card(card):
				hidden_cards.append(card)

	return hidden_cards

func _is_hidden_board_card(card: Card) -> bool:
	if card == null or card.current_zone == null:
		return false
	if card.is_publicly_identified():
		return false
	var publicly_revealed_power := card is PowerCard and (card as PowerCard).is_publicly_revealed
	var hidden_face_down := (card.is_face_down or card.is_prepared) and not publicly_revealed_power
	return card.is_stealth or hidden_face_down

func _reveal_without_triggering_reveal_ability(target: Card, game_manager: GameManager) -> void:
	if target == null or game_manager == null:
		return
	if target.current_zone == null:
		return
	if target.current_zone.zone_type == Zone.ZoneType.DECK:
		var deck := target.current_zone
		if deck.get_deck_placement(target) == Zone.DeckPlacement.UNKNOWN:
			deck.reveal_deck_card(target)
		else:
			deck.set_deck_identity_public(target, true)
		game_manager.notify_card_revealed_by_effect(target, self)
		return
	if _is_hand_card(target):
		target.remove_status_effects_by_name("temporarily_revealed")
		target.remove_status_effects_by_name("revealed_in_hand")
		target.add_status_effect(
			"revealed_in_hand",
			REVEAL_SOURCE,
			self,
			card_owner,
			{"clear_on_card_move": true}
		)
		if game_manager.has_method("notify_card_revealed_by_effect"):
			game_manager.notify_card_revealed_by_effect(target, self)
		return
	if target.card_type == Card.CardType.CREATURE and (target.is_stealth or target.is_face_down):
		target.reveal()
		game_manager.notify_card_revealed_by_effect(target, self)
		return
	target.remove_status_effects_by_name("temporarily_revealed")
	target.add_status_effect(
		"temporarily_revealed",
		REVEAL_SOURCE,
		self,
		card_owner,
		{
			"clear_on_card_move": true,
			"clear_when_hidden_state_ends": true,
		}
	)
	if game_manager.has_method("notify_card_revealed_by_effect"):
		game_manager.notify_card_revealed_by_effect(target, self)

func _is_hand_card(card: Card) -> bool:
	return card != null and card.current_zone != null and card.current_zone.zone_type == Zone.ZoneType.HAND
