extends SpellCard
class_name HeavySnow

const CONTINUOUS_SLEEP_FLAG := "continuous_weather_sleep"

func _init() -> void:
	super._init()
	card_name = "Heavy Snow"
	culture = "Neutral"
	card_types = ["Weather", "Aura", "Permanent"]
	level = 3
	mana_cost = 0
	speed = 1
	sacrifice_cost = 0
	flavor_text = ""
	artist = ""
	art_path = "res://images/card_art/charms/HeavySnowArt.jpg"
	ability_text = "Destroy other face-up [b]Weather[/b] spells. Creatures must be summoned on the reserve line. All [b]Anguine[/b] and [b]Amphibious[/b] creatures [b]Sleep[/b] while Heavy Snow is face-up."

func should_go_to_graveyard() -> bool:
	return false

func resolve(game_manager: GameManager, _target = null) -> void:
	if game_manager == null:
		return
	_destroy_face_up_weather_spells(game_manager)
	_refresh_weather_lock(game_manager)
	game_manager.note_player_feedback(card_name + " blankets the field in deadly winter.")

func on_any_card_moved(game_manager: GameManager, moved_card: Card, _from_zone: Zone, _to_zone: Zone) -> void:
	if game_manager == null:
		return
	if moved_card == null:
		return
	if moved_card is Metamorphosis:
		_refresh_weather_lock(game_manager)
		return
	if moved_card.card_type != Card.CardType.CREATURE:
		return
	if _from_zone != null and _from_zone.is_board_zone() and (_to_zone == null or not _to_zone.is_board_zone()):
		_remove_weather_lock(moved_card)
		return
	if current_zone == null or not current_zone.is_board_zone():
		return
	if not _is_active():
		return
	if _to_zone != null and _to_zone.is_board_zone():
		_refresh_weather_lock(game_manager)

func on_creature_shapeshifted(game_manager: GameManager, _creature: Card, _source: Card) -> void:
	_refresh_weather_lock(game_manager)

func on_turn_upkeep(game_manager: GameManager) -> void:
	_refresh_weather_lock(game_manager)

func on_opponent_turn_upkeep(game_manager: GameManager, _player: Player) -> void:
	_refresh_weather_lock(game_manager)

func on_removed(game_manager: GameManager) -> void:
	_clear_weather_lock(game_manager)

func on_muted(game_manager: GameManager) -> void:
	_clear_weather_lock(game_manager)

func on_unmuted(game_manager: GameManager) -> void:
	if game_manager == null:
		return
	if _is_active():
		_refresh_weather_lock(game_manager)

func _destroy_face_up_weather_spells(game_manager: GameManager) -> void:
	if game_manager == null:
		return
	var doomed_cards: Array[Card] = []
	for player in game_manager.players:
		for card in game_manager.get_field_cards(player):
			if card == null or card == self:
				continue
			if not (card is SpellCard):
				continue
			if card.is_face_down or not card.has_type("Weather"):
				continue
			doomed_cards.append(card)
	game_manager.request_send_cards_to_graveyard(doomed_cards)

func _refresh_weather_lock(game_manager: GameManager) -> void:
	if game_manager == null:
		return
	for creature in game_manager.get_field_cards():
		if creature == null or creature.card_type != Card.CardType.CREATURE:
			continue
		refresh_creature_sleep(creature)

func refresh_creature_sleep(creature: Card) -> void:
	if _is_active() and affects_creature(creature):
		_apply_weather_lock(creature)
	else:
		_remove_weather_lock(creature)

func _clear_weather_lock(game_manager: GameManager) -> void:
	if game_manager == null:
		return
	for creature in game_manager.get_field_cards():
		if creature == null or creature.card_type != Card.CardType.CREATURE:
			continue
		_remove_weather_lock(creature)

func _apply_weather_lock(creature: Card) -> void:
	if creature == null:
		return
	# Normal Sleep changes stance to defensive, never to stealth.
	if creature.current_zone != null and creature.current_zone.is_board_zone():
		creature.creature_mode = Card.CreatureMode.DEFENSIVE
	for status in creature.active_statuses:
		if status.get("name", "") == "sleep" and status.get("source_card", null) == self and status.get(CONTINUOUS_SLEEP_FLAG, false):
			return
	creature.remove_status_effects_from_source_card(self, "sleep")
	creature.add_status_effect("sleep", card_name, self, card_owner, {CONTINUOUS_SLEEP_FLAG: true})

func _remove_weather_lock(creature: Card) -> void:
	if creature != null:
		creature.remove_status_effects_from_source_card(self, "sleep")

func _is_active() -> bool:
	return current_zone != null and current_zone.is_board_zone() and not is_face_down and not abilities_suppressed()

func affects_creature(card: Card) -> bool:
	return card != null and card.card_type == Card.CardType.CREATURE \
		and (card.has_type("Anguine") or card.has_type("Amphibious")) \
		and not card.is_immune_to_sleep() and not card.negates_external_effects() \
		and not _weather_effect_is_blocked(card)

func _weather_effect_is_blocked(creature: Card) -> bool:
	return creature != null \
		and creature.has_method("blocks_weather_effect") \
		and creature.blocks_weather_effect(self, 0, 0, 0)
