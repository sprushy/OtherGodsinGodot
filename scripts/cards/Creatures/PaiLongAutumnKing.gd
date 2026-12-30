extends CreatureCard
class_name PaiLongAutumnKing

const ART_PATH := "res://images/card_art/creatures/TheDragonKingEdit.png"
const ALT_ART_PATH := "res://images/card_art/creatures/pai_long_autumn_king_alt.png"

func _init() -> void:
	super._init()
	card_name = "Pai Long, Autumn King"
	card_types = ["Dragon", "Long", "Mage", "King", "Aerial"]
	level = 6
	mana_cost = 9
	sacrifice_cost = 0
	speed = 3
	resilience = 25
	strength = 36
	ability_text = "[b]Stormcloud[/b] ([b]Impact[/b]): [b]Acquire[/b] a [b]Weather[/b] spell from your deck.\n[b]Weather King[/b] ([b]Passive[/b]): Pai Long is immune to weather effects that do not increase its stats."
	flavor_text = ""
	culture = "Tian"
	artist = "David Revoy"
	art_path = ART_PATH
	art_variants = [ART_PATH, ALT_ART_PATH]

## The creature's Stormcloud is an Impact. Only its ascended God form has
## the activated weather-discard ability.
func get_activation_label() -> String:
	return "Discard Weather to Acquire"

func get_weather_draw_discards() -> Array[Card]:
	var result: Array[Card] = []
	var controller := get_controller()
	if controller == null:
		return result
	for card in controller.hand_zone.cards:
		if card.card_type == Card.CardType.SPELL and card.has_type("Weather"):
			result.append(card)
	return result

func get_activation_failure_reason(game_manager: GameManager) -> String:
	var controller := get_controller()
	if not is_god or controller == null or current_zone != controller.god_zone:
		return "Pai Long's Weather draw requires its ascended God form."
	if game_manager == null or controller != game_manager.current_player:
		return "Pai Long can only use its ability on your turn."
	if non_passive_abilities_suppressed() or is_activation_locked(game_manager):
		return "Pai Long cannot use its ability right now."
	if not game_manager.can_player_add_to_hand_now(controller):
		return "Pai Long cannot add a card to hand right now."
	if get_weather_draw_discards().is_empty():
		return "Pai Long needs a Weather spell in hand."
	if controller.deck_zone.cards.is_empty():
		return "Pai Long cannot draw; deck is empty."
	return ""

func can_activate(game_manager: GameManager) -> bool:
	return get_activation_failure_reason(game_manager).is_empty()

func get_weather_draw_command_failure_reason(game_manager: GameManager, command: Dictionary) -> String:
	var reason := get_activation_failure_reason(game_manager)
	if not reason.is_empty():
		return reason
	var discard := game_manager.get_card_by_uid(str(command.get("discard_uid", "")))
	var drawn := game_manager.get_card_by_uid(str(command.get("draw_uid", "")))
	if discard == null or discard not in get_weather_draw_discards():
		return "Pai Long requires a valid Weather spell to discard."
	if drawn == null or drawn.current_zone != get_controller().deck_zone:
		return "Pai Long requires a valid card in your deck."
	return ""

func activate_from_command(game_manager: GameManager, command: Dictionary) -> void:
	var reason := get_weather_draw_command_failure_reason(game_manager, command)
	if not reason.is_empty():
		game_manager.note_player_feedback(reason)
		return
	var controller := get_controller()
	var discard := game_manager.get_card_by_uid(str(command.get("discard_uid", "")))
	var drawn := game_manager.get_card_by_uid(str(command.get("draw_uid", "")))
	controller.move_card(discard, controller.graveyard_zone)
	controller.move_card(drawn, controller.hand_zone)
	game_manager.notify_god_power_activated(controller, self)
	# Do not expose the identity of the selected hidden deck card in the log.
	game_manager.note_player_feedback("Pai Long discarded %s and added a card from the deck to hand." % discard.card_name)

func on_impact(game_manager: GameManager) -> void:
	var valid_targets := get_valid_targets(game_manager)
	if valid_targets.is_empty():
		var no_target_text := resolve_no_weather_targets()
		if game_manager != null:
			game_manager.note_player_feedback(no_target_text)
		return

	var target_uids: Array[String] = []
	for target in valid_targets:
		if target != null:
			target_uids.append(target.uid)
	game_manager.decision_requested.emit(get_controller(), "pai_long_autumn_king_impact", {
		"source_uid": uid,
		"target_uids": target_uids,
		"queue_with_priority": true,
		"event_name": "pai_long_autumn_king_impact",
	})

func get_valid_targets(_game_manager: GameManager) -> Array[Card]:
	var valid_targets: Array[Card] = []
	var controller := get_controller()
	if controller == null or controller.deck_zone == null:
		return valid_targets
	for card in controller.deck_zone.cards:
		if _is_valid_weather_target(card, controller):
			valid_targets.append(card)
	return valid_targets

func resolve_stormcloud_impact(game_manager: GameManager, target: Card) -> String:
	var controller := get_controller()
	if controller == null:
		return card_name + " has no controller for Stormcloud."
	var valid_targets := get_valid_targets(game_manager)
	if target == null or target not in valid_targets:
		return card_name + " found no valid Weather spell to add."

	controller.move_card(target, controller.hand_zone)
	if target.current_zone != controller.hand_zone:
		return "%s could not move %s to hand." % [card_name, target.card_name]
	target.card_owner = controller
	_shuffle_deck(controller)
	return "%s added %s from the deck to %s's hand." % [
		card_name,
		target.card_name,
		controller.player_name
	]

func resolve_stormcloud_cancel(_game_manager: GameManager) -> String:
	var controller := get_controller()
	if controller != null:
		_shuffle_deck(controller)
	return "%s searched the deck but took no Weather spell." % card_name

func resolve_no_weather_targets() -> String:
	var controller := get_controller()
	if controller != null:
		_shuffle_deck(controller)
	return "%s searched the deck but found no Weather spells." % card_name

func blocks_weather_effect(source_card: Card, str_bonus: int = 0, res_bonus: int = 0, spd_bonus: int = 0) -> bool:
	if not _weather_king_is_active():
		return false
	if source_card == null or not source_card.has_type("Weather"):
		return false
	return str_bonus <= 0 and res_bonus <= 0 and spd_bonus <= 0

func _weather_king_is_active() -> bool:
	if current_zone == null or not current_zone.is_board_zone():
		return false
	if is_enslaved() or is_muted or is_petrified():
		return false
	for status in active_statuses:
		if status.get("name", "") != Card.ABILITY_NEGATED_STATUS:
			continue
		var source_card := status.get("source_card", null) as Card
		if source_card != null and source_card.has_type("Weather"):
			continue
		return false
	return true

func _shuffle_deck(controller: Player) -> void:
	if controller == null or controller.deck_zone == null:
		return
	controller.deck_zone.shuffle_deck()

func _is_valid_weather_target(card: Card, controller: Player) -> bool:
	return card != null \
		and controller != null \
		and card.current_zone == controller.deck_zone \
		and card.card_type == Card.CardType.SPELL \
		and card.has_type("Weather")

