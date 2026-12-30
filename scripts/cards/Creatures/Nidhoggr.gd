extends CreatureCard
class_name Nidhoggr

const ART_PATH := "res://images/card_art/creatures/nidhoggr.png"
const ALT_ART_PATH := "res://images/card_art/creatures/nidhoggr_alt_art.png"
const CONSUME_BUFF_SOURCE := "Nidhoggr Consume"
const CONSUME_ABILITY_NAME := "Consume"
const CONSUME_MANA_COST := 2
const CONSUME_MAX_CREATURES := 2
const CONSUME_STRENGTH_GAIN := 5
const CONSUME_RESILIENCE_GAIN := 5
const CONSUME_FOLLOWER_GAIN := 10
const RAVENING_ABILITY_NAME := "Ravening"
const RAVENING_MAX_CREATURES := 6
const GOD_CORPSE_DREDGE_ABILITY_NAME := "Corpse Dredge"
const GOD_MILL_COUNT := 20

func _init() -> void:
	super._init()
	card_name = "Níðhöggr"
	card_types = ["Dragon", "Anguine"]
	if "Targeting" not in card_types:
		card_types.append("Targeting")
	level = 6
	mana_cost = 0
	sacrifice_cost = 2
	speed = 2
	resilience = 23
	strength = 25
	targets = true
	ability_text = "[b]Ravening[/b] ([b]Impact[/b]): [b]Void[/b] up to %d creatures from either player's grave and summon a [b]Corpse[/b] token for each.\n[b]Consume[/b] (once per turn, %d mana): [b]Void[/b] up to %d of your creatures; gain +%d Str, +%d Res, and [color=#23753b][b]%d[/b][/color] followers for each." % [
		RAVENING_MAX_CREATURES,
		CONSUME_MANA_COST,
		CONSUME_MAX_CREATURES,
		CONSUME_STRENGTH_GAIN,
		CONSUME_RESILIENCE_GAIN,
		CONSUME_FOLLOWER_GAIN,
	]
	flavor_text = "The Malice Striker gnaws the roots of the World Tree, stringing the dead beneath its wings."
	culture = "Norse"
	artist = "User provided"
	art_path = ART_PATH
	art_variants = [ART_PATH, ALT_ART_PATH]

func get_activation_label() -> String:
	if is_god:
		return GOD_CORPSE_DREDGE_ABILITY_NAME
	return CONSUME_ABILITY_NAME

func can_activate(game_manager: GameManager) -> bool:
	if game_manager == null:
		return false
	if is_god:
		return _can_activate_corpse_dredge(game_manager)
	return _can_activate_consume(game_manager)

func get_activation_failure_reason(game_manager: GameManager) -> String:
	if game_manager == null:
		return card_name + " cannot activate right now."
	if is_god:
		return _get_corpse_dredge_failure_reason(game_manager)
	return _get_consume_failure_reason(game_manager)

func activate(game_manager: GameManager, payload = null) -> void:
	if is_god:
		_activate_corpse_dredge(game_manager, payload as Card)
		return
	_activate_consume(game_manager, payload)

# ---------------------------------------------------------------------------
# Ravening: on-summon Impact that voids grave creatures and raises Corpses.
# ---------------------------------------------------------------------------

func on_impact(game_manager: GameManager) -> void:
	if game_manager == null:
		return
	var controller := get_controller()
	if controller == null:
		game_manager.note_player_feedback(resolve_ravening(game_manager))
		return
	var valid_targets := get_valid_ravening_targets(game_manager)
	if valid_targets.is_empty():
		game_manager.note_player_feedback(resolve_ravening(game_manager))
		return
	var target_uids: Array[String] = []
	for target in valid_targets:
		if target != null:
			target_uids.append(target.uid)
	game_manager.decision_requested.emit(controller, "nidhoggr_ravening", {
		"source_uid": uid,
		"target_uids": target_uids,
		"max_count": RAVENING_MAX_CREATURES,
		"queue_with_priority": true,
		"event_name": "nidhoggr_ravening_impact",
	})

func get_valid_ravening_targets(game_manager: GameManager) -> Array[Card]:
	var valid_targets: Array[Card] = []
	if game_manager == null:
		return valid_targets
	for player in game_manager.players:
		if player == null or player.graveyard_zone == null:
			continue
		for card in player.graveyard_zone.cards:
			if _is_valid_grave_creature(card):
				valid_targets.append(card)
	return valid_targets

func get_selected_ravening_targets(game_manager: GameManager, target_data) -> Array[Card]:
	var selected: Array[Card] = []
	var raw_choices: Array = []
	if target_data is Array:
		raw_choices = target_data
	elif target_data is Dictionary:
		raw_choices = target_data.get("chosen_uids", target_data.get("target_uids", []))
	var valid_targets := get_valid_ravening_targets(game_manager)
	for entry in raw_choices:
		var card: Card = null
		if entry is Card:
			card = entry as Card
		elif game_manager != null:
			card = game_manager.get_card_by_uid(str(entry))
		if card == null or card in selected or card not in valid_targets:
			continue
		selected.append(card)
	return selected

func resolve_ravening(game_manager: GameManager, chosen_targets: Array[Card] = []) -> String:
	if game_manager == null:
		return card_name + " cannot feast right now."
	var valid_targets := get_valid_ravening_targets(game_manager)
	var sanitized_targets: Array[Card] = []
	for card in chosen_targets:
		if card == null or card not in valid_targets or card in sanitized_targets:
			continue
		sanitized_targets.append(card)
		if sanitized_targets.size() >= RAVENING_MAX_CREATURES:
			break

	if sanitized_targets.is_empty():
		return "%s chooses no targets for %s." % [card_name, RAVENING_ABILITY_NAME]

	var controller := get_controller()
	if controller == null:
		return card_name + " has no controller for Ravening."

	var viewer := game_manager.get_feedback_viewer()
	var voided_names: Array[String] = []
	var summoned_corpses := 0
	for target in sanitized_targets:
		if target.current_zone == null or target.current_zone.zone_type != Zone.ZoneType.GRAVEYARD:
			continue
		var owner := target.card_owner
		if owner == null:
			continue
		owner.move_card(target, owner.abyss_zone)
		if target.current_zone != owner.abyss_zone:
			continue
		voided_names.append(target.get_target_log_display_name(viewer))
		if _summon_corpse_token(game_manager, controller):
			summoned_corpses += 1

	if voided_names.is_empty():
		return "%s could not void any chosen creatures." % card_name
	var feedback := "%s voided %d creature(s) from the graves: %s." % [
		card_name,
		voided_names.size(),
		", ".join(voided_names)
	]
	if summoned_corpses > 0:
		feedback += " Summoned %d Corpse token(s)." % summoned_corpses
	else:
		feedback += " No open zone remained for a Corpse token."
	return feedback

# ---------------------------------------------------------------------------
# Consume: creature-form activated ability.
# ---------------------------------------------------------------------------

func _can_activate_consume(game_manager: GameManager) -> bool:
	if game_manager == null:
		return false
	if get_controller() != game_manager.current_player:
		return false
	if current_zone == null or not current_zone.is_board_zone():
		return false
	if is_face_down or is_stealth or is_prepared:
		return false
	if abilities_suppressed() or is_activation_locked(game_manager):
		return false
	if is_sleeping:
		return false
	if is_used:
		return false
	if card_owner == null or card_owner.mana < CONSUME_MANA_COST:
		return false
	return not get_valid_consume_targets(game_manager).is_empty()

func _get_consume_failure_reason(game_manager: GameManager) -> String:
	if game_manager == null:
		return card_name + " cannot activate right now."
	if get_controller() != game_manager.current_player:
		return "It is not your turn to act."
	if current_zone == null or not current_zone.is_board_zone():
		return card_name + " must be on the field to consume."
	if is_used:
		return "Consume has already been used this turn."
	if card_owner == null or card_owner.mana < CONSUME_MANA_COST:
		return card_name + " needs %d mana to consume." % CONSUME_MANA_COST
	if get_valid_consume_targets(game_manager).is_empty():
		return card_name + " has no other friendly creatures to consume."
	return card_name + " cannot activate right now."

func get_valid_consume_targets(game_manager: GameManager) -> Array[Card]:
	var valid_targets: Array[Card] = []
	var controller := get_controller()
	if game_manager == null or controller == null:
		return valid_targets
	for zone in controller.frontline_zones + controller.reserve_zones:
		for card in zone.cards:
			if _is_valid_consume_target(card):
				valid_targets.append(card)
	return valid_targets

func get_selected_consume_targets(game_manager: GameManager, target_data) -> Array[Card]:
	var selected: Array[Card] = []
	var raw_choices: Array = []
	if target_data is Array:
		raw_choices = target_data
	elif target_data is Dictionary:
		raw_choices = target_data.get("target_uids", [])
	var valid_targets := get_valid_consume_targets(game_manager)
	for entry in raw_choices:
		var card: Card = null
		if entry is Card:
			card = entry as Card
		elif game_manager != null:
			card = game_manager.get_card_by_uid(str(entry))
		if card == null or card in selected or card not in valid_targets:
			continue
		selected.append(card)
		if selected.size() >= CONSUME_MAX_CREATURES:
			break
	return selected

func _activate_consume(game_manager: GameManager, payload = null) -> void:
	if not _can_activate_consume(game_manager):
		if game_manager != null:
			game_manager.note_player_feedback(_get_consume_failure_reason(game_manager))
		return
	var chosen_targets := get_selected_consume_targets(game_manager, payload)
	if chosen_targets.is_empty():
		game_manager.note_player_feedback("%s fizzles: choose up to %d of your other creatures to consume." % [card_name, CONSUME_MAX_CREATURES])
		return
	if not card_owner.spend_mana(CONSUME_MANA_COST):
		game_manager.note_player_feedback("%s needs %d mana to consume." % [card_name, CONSUME_MANA_COST])
		return

	var controller := get_controller()
	var viewer := game_manager.get_feedback_viewer()
	var consumed_names: Array[String] = []
	for target in chosen_targets:
		if target == null or target.current_zone == null or not target.current_zone.is_board_zone():
			continue
		if target.get_controller() != controller:
			continue
		var target_is_token: bool = target.is_token
		game_manager._send_to_abyss_with_hook(target)
		# Tokens cease to exist when they leave the field instead of landing in the Abyss.
		var was_voided := target.current_zone == target.card_owner.abyss_zone \
			or (target_is_token and target.current_zone == null)
		if not was_voided:
			continue
		consumed_names.append(target.get_target_log_display_name(viewer))

	if consumed_names.is_empty():
		game_manager.note_player_feedback("%s could not consume any chosen creatures." % card_name)
		return

	var consumed_count := consumed_names.size()
	add_buff(
		CONSUME_BUFF_SOURCE,
		CONSUME_STRENGTH_GAIN * consumed_count,
		CONSUME_RESILIENCE_GAIN * consumed_count,
		0,
		self,
		card_owner,
		"nidhoggr_consume"
	)
	controller.gain_followers(CONSUME_FOLLOWER_GAIN * consumed_count)
	is_used = true
	game_manager.note_player_feedback(
		"%s consumed %s: +%d Str, +%d Res, and %d followers." % [
			card_name,
			", ".join(consumed_names),
			CONSUME_STRENGTH_GAIN * consumed_count,
			CONSUME_RESILIENCE_GAIN * consumed_count,
			CONSUME_FOLLOWER_GAIN * consumed_count,
		]
	)

# ---------------------------------------------------------------------------
# God form: ascension mill and Corpse Dredge.
# ---------------------------------------------------------------------------

func on_ascended(game_manager: GameManager) -> void:
	if game_manager == null:
		return
	var milled_counts: Array[int] = []
	for player in game_manager.players:
		if player == null or player.deck_zone == null or player.graveyard_zone == null:
			continue
		var milled := 0
		for _i in range(GOD_MILL_COUNT):
			if player.deck_zone.cards.is_empty():
				break
			var milled_card := player.deck_zone.cards[0] as Card
			player.move_card(milled_card, player.graveyard_zone)
			milled += 1
		milled_counts.append(milled)
	if milled_counts.size() == 2:
		game_manager.note_player_feedback(
			"%s's ascension milled %d card(s) from %s and %d card(s) from %s." % [
				card_name,
				milled_counts[0],
				game_manager.players[0].player_name,
				milled_counts[1],
				game_manager.players[1].player_name,
			]
		)
	else:
		game_manager.note_player_feedback("%s's ascension milled the decks." % card_name)

func _can_activate_corpse_dredge(game_manager: GameManager) -> bool:
	if game_manager == null:
		return false
	if not is_god:
		return false
	if card_owner == null or current_zone != card_owner.god_zone:
		return false
	if is_muted:
		return false
	if card_owner != game_manager.current_player:
		return false
	if is_used:
		return false
	if _find_open_summon_zone(card_owner) == null:
		return false
	return not get_valid_corpse_dredge_targets(game_manager).is_empty()

func _get_corpse_dredge_failure_reason(game_manager: GameManager) -> String:
	if game_manager == null:
		return card_name + " cannot activate right now."
	if not is_god or card_owner == null or current_zone != card_owner.god_zone:
		return card_name + " cannot activate right now."
	if is_muted:
		return card_name + " is muted."
	if card_owner != game_manager.current_player:
		return "It is not your turn to act."
	if is_used:
		return "Corpse Dredge has already been used this turn."
	if _find_open_summon_zone(card_owner) == null:
		return "Corpse Dredge needs an open zone for a Corpse token."
	if get_valid_corpse_dredge_targets(game_manager).is_empty():
		return "Corpse Dredge needs a creature in either player's grave."
	return card_name + " cannot activate right now."

func get_valid_corpse_dredge_targets(game_manager: GameManager) -> Array[Card]:
	return get_valid_ravening_targets(game_manager)

func _activate_corpse_dredge(game_manager: GameManager, target: Card = null) -> void:
	if not _can_activate_corpse_dredge(game_manager):
		if game_manager != null:
			game_manager.note_player_feedback(_get_corpse_dredge_failure_reason(game_manager))
		return
	var valid_targets := get_valid_corpse_dredge_targets(game_manager)
	if target == null or target not in valid_targets:
		game_manager.note_player_feedback("%s fizzles: choose a creature from either player's grave." % card_name)
		return
	var owner := target.card_owner
	if owner == null:
		game_manager.note_player_feedback(card_name + " could not void " + target.card_name + ".")
		return
	owner.move_card(target, owner.abyss_zone)
	if target.current_zone != owner.abyss_zone:
		game_manager.note_player_feedback(card_name + " could not void " + target.card_name + ".")
		return
	is_used = true
	var controller := card_owner
	var summoned := _summon_corpse_token(game_manager, controller)
	var viewer := game_manager.get_feedback_viewer()
	if summoned:
		game_manager.note_player_feedback(
			"%s dredges %s from the grave and summons a Corpse token." % [
				card_name,
				target.get_target_log_display_name(viewer),
			]
		)
	else:
		game_manager.note_player_feedback(
			"%s dredges %s from the grave, but no open zone remained for a Corpse token." % [
				card_name,
				target.get_target_log_display_name(viewer),
			]
		)

# ---------------------------------------------------------------------------
# Shared helpers.
# ---------------------------------------------------------------------------

func get_valid_targets(game_manager: GameManager) -> Array[Card]:
	if is_god:
		return get_valid_corpse_dredge_targets(game_manager)
	return get_valid_consume_targets(game_manager)

func on_turn_upkeep(_game_manager: GameManager) -> void:
	is_used = false

func on_turn_end(_game_manager: GameManager) -> void:
	is_used = false

func _summon_corpse_token(game_manager: GameManager, controller: Player) -> bool:
	if game_manager == null or controller == null:
		return false
	var summon_zone := _find_open_summon_zone(controller)
	if summon_zone == null:
		return false
	var token := NidhoggrCorpseToken.new()
	token.card_owner = controller
	return game_manager.summon_creature_by_effect(
		controller,
		token,
		summon_zone,
		Card.CreatureMode.DEFENSIVE,
		false,
		false,
		self,
		false,
		false,
		false
	)

func _find_open_summon_zone(controller: Player) -> Zone:
	if controller == null:
		return null
	for zone in controller.get_creature_summon_frontline_zones():
		if zone.cards.is_empty():
			return zone
	for zone in controller.reserve_zones:
		if zone.cards.is_empty():
			return zone
	return null

func _is_valid_consume_target(card: Card) -> bool:
	return card != null \
		and card != self \
		and card.card_type == Card.CardType.CREATURE \
		and card.current_zone != null \
		and card.current_zone.is_board_zone() \
		and card.get_controller() == get_controller()

func _is_valid_grave_creature(card: Card) -> bool:
	return card != null \
		and card.current_zone != null \
		and card.current_zone.zone_type == Zone.ZoneType.GRAVEYARD \
		and card.card_type == Card.CardType.CREATURE \
		and not card.is_god \
		and not card.is_token
