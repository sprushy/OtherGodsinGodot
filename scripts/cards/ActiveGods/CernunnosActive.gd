extends ActiveGodCard
class_name CernunnosActive

func _init() -> void:
	super._init()
	linked_god_name = "Cernunnos"
	card_name = "Cernunnos, Active God"
	card_types = ["Active God", "Divine Manifestation", "God", "Nature", "Sex", "Hunt"]
	mana_cost = 11
	strength = 15
	resilience = 40
	speed = 2
	culture = "Triskelion"
	ability_text = "[b]Reclaimed by Nature[/b] ([b]Impact[/b]): Destroy all Structures and Equipment on the field. You may [b]Acquire[/b] 2 Plants, Animals, or Hybrids whose combined levels do not exceed the total levels of the cards destroyed this way."
	art_path = "res://images/card_art/gods/CernunnosActive.png"
	name_at_bottom = true

func on_impact(game_manager: GameManager) -> void:
	game_manager.decision_requested.emit(get_controller(), "reclaimed_by_nature", {
		"source_uid": uid,
		"queue_with_priority": true,
		"resolve_method": "resolve_reclaimed_by_nature",
	})

func resolve_reclaimed_by_nature(game_manager: GameManager) -> void:
	var controller := get_controller()
	var doomed_cards: Array[Card] = []
	var levels := {}
	for card in game_manager.get_field_cards():
		if card.card_type not in [CardType.STRUCTURE, CardType.EQUIPMENT]:
			continue
		if game_manager.is_immune_to_source(card, self, false):
			continue
		doomed_cards.append(card)
		levels[card] = card.get_effective_level()
	game_manager.request_send_cards_to_graveyard(doomed_cards, func(_destroyed_count: int) -> void:
		var level_budget := 0
		for card in doomed_cards:
			if game_manager.reached_public_destroyed_destination(card):
				level_budget += int(levels[card])
		_request_acquire_choice(game_manager, controller, level_budget)
	, false, true)

func _request_acquire_choice(game_manager: GameManager, controller: Player, level_budget: int) -> void:
	game_manager.note_player_feedback("Reclaimed by Nature has a level budget of %d." % level_budget)
	if level_budget < 2 or not game_manager.can_player_add_to_hand_now(controller):
		return
	var candidates: Array[Card] = []
	for card in controller.deck_zone.cards:
		if is_acquire_candidate(card, controller):
			candidates.append(card)
	var target_uids: Array[String] = []
	for card in candidates:
		if not get_acquire_partners(candidates, card, level_budget).is_empty():
			target_uids.append(card.uid)
	if not target_uids.is_empty():
		game_manager.decision_requested.emit(controller, "reclaimed_by_nature", {
			"source_uid": uid,
			"level_budget": level_budget,
			"target_uids": target_uids,
		})

static func is_acquire_candidate(card: Card, player: Player) -> bool:
	return card != null and card.current_zone == player.deck_zone \
		and (card.has_type("Plant") or card.has_type("Animal") or card.has_type("Hybrid"))

static func get_acquire_partners(cards: Array[Card], first: Card, level_budget: int) -> Array[Card]:
	var partners: Array[Card] = []
	var remaining_levels := level_budget - first.get_effective_level()
	for card in cards:
		if card.uid != first.uid and card.get_effective_level() <= remaining_levels:
			partners.append(card)
	return partners
