extends CreatureCard
class_name MalinalxochitlAcolyte

const ART_PATH := "res://images/card_art/creatures/MalinalxochitalAcolyteEdit2.png"
const POISON_STATUS := "poison"
const POISON_SOURCE := "Malinalxochitl Acolyte Poison Glands"
const POISON_EFFECT_TYPE := "poison_tick"
const POISON_RES_LOSS := 5

func _init() -> void:
	super._init()
	card_name = "Malinalxochitl Acolyte"
	card_types = ["Divine Acolyte", "Monster", "Insect", "Warrior", "Archer"]
	level = 4
	mana_cost = 2
	sacrifice_cost = 0
	speed = 1
	resilience = 16
	strength = 27
	flavor_text = ""
	ranged = true
	ability_text = "[b]Ranged[/b]\n[b]Poison Glands[/b] ([b]Passive[/b]): Friendly Insects inflict [b]Poison[/b] in combat."
	culture = "Nahuatl"
	artist = ""
	art_path = ART_PATH

func on_creature_enters_combat(game_manager: GameManager, attacker: Card, defender: Card) -> void:
	var friendly_creature := attacker if attacker != null and attacker.get_controller() == get_controller() else defender
	var opposing_card := defender if friendly_creature == attacker else attacker
	if game_manager == null or friendly_creature == null or opposing_card == null:
		return
	if abilities_suppressed():
		return
	if current_zone == null or not current_zone.is_board_zone():
		return
	if friendly_creature.get_controller() != get_controller():
		return
	if friendly_creature.card_type != Card.CardType.CREATURE:
		return
	if not friendly_creature.has_type("Insect"):
		return
	if opposing_card.card_type != Card.CardType.CREATURE:
		return
	if opposing_card.get_controller() == get_controller():
		return
	if opposing_card.current_zone == null or not opposing_card.current_zone.is_board_zone():
		return
	if game_manager.is_immune_to_source(opposing_card, self):
		return
	if opposing_card.is_immune_to_poison():
		return

	apply_poison(game_manager, opposing_card, POISON_SOURCE, self, card_owner, friendly_creature)
	game_manager.note_player_feedback(
		"%s infects %s after combat with %s." % [
			card_name,
			opposing_card.get_combat_log_display_name(game_manager.get_feedback_viewer()),
			friendly_creature.card_name
		]
	)

static func process_persistent_poison_turn_start(game_manager: GameManager, starting_player: Player) -> void:
	if game_manager == null or starting_player == null:
		return
	var poisoned_targets: Array[Card] = []
	var zones_to_check: Array = starting_player.frontline_zones + starting_player.reserve_zones
	if starting_player.hand_zone != null:
		zones_to_check.append(starting_player.hand_zone)
	for zone in zones_to_check:
		for card in zone.cards:
			if _get_poison_stack_count_for_source(card, game_manager.turn_number).is_empty():
				continue
			poisoned_targets.append(card)
	for target in poisoned_targets:
		_apply_persistent_poison_tick(game_manager, target)

static func _get_poison_stack_count_for_source(card: Card, current_turn: int = -1) -> Dictionary:
	var counts: Dictionary = {}
	if card == null:
		return counts
	for status in card._get_effective_statuses():
		if status.get("name", "") != POISON_STATUS:
			continue
		if current_turn >= 0:
			var applied_turn := int(status.get("applied_turn", -999999))
			# Poison ticks at the start of the poisoned card owner's turn, but not on the same turn it was applied.
			if applied_turn == current_turn:
				continue
		var source_card := status.get("source_card", null) as Card
		var source_key := _get_poison_source_key(status)
		if source_key == "":
			continue
		if not counts.has(source_key):
			counts[source_key] = {
				"count": 0,
				"source_card": source_card,
				"source": get_poison_effect_source(status),
			}
		var entry: Dictionary = counts[source_key]
		entry["count"] = int(entry.get("count", 0)) + 1
		if entry.get("source_card", null) == null and source_card != null:
			entry["source_card"] = source_card
		counts[source_key] = entry
	return counts

static func _apply_persistent_poison_tick(game_manager: GameManager, target: Card) -> void:
	if game_manager == null or target == null or target.current_zone == null:
		return
	if not target.current_zone.is_board_zone() and target.current_zone.zone_type != Zone.ZoneType.HAND:
		return
	var counts := _get_poison_stack_count_for_source(target, game_manager.turn_number)
	if counts.is_empty():
		return
	var viewer := game_manager.get_feedback_viewer()
	var target_name := target.get_target_log_display_name(viewer)
	var lethal_source: Card = null
	var applied_poison_tick := false
	if target.is_immune_to_poison():
		return
	for source_key in counts.keys():
		var entry: Dictionary = counts[source_key]
		var stack_count := int(entry.get("count", 0))
		if stack_count <= 0:
			continue
		var poison_source_card := entry.get("source_card", null) as Card
		if game_manager.is_immune_to_source(target, poison_source_card):
			continue
		applied_poison_tick = true
		var resilience_before_tick := target.get_unclamped_effective_resilience()
		var source_owner := poison_source_card.card_owner if poison_source_card != null else null
		var source := str(entry["source"])
		# Multiple poison stacks do not multiply the turn-start tick; poison functions as normal poison.
		var tick_count := 1
		for _i in range(tick_count):
			target.add_buff(
				source,
				0,
				-POISON_RES_LOSS,
				0,
				poison_source_card,
				source_owner,
				POISON_EFFECT_TYPE
			)
		var total_loss := POISON_RES_LOSS * tick_count
		if resilience_before_tick > 0 and target.get_unclamped_effective_resilience() <= 0:
			lethal_source = poison_source_card
		var source_label := _get_poison_log_source(source, poison_source_card)
		game_manager.note_player_feedback(
			"%s poisons %s for %d Res at the start of %s's turn." % [
				source_label,
				target_name,
				total_loss,
				_get_player_turn_label(target.get_controller())
			]
		)
	if applied_poison_tick and target.get_unclamped_effective_resilience() <= 0:
		game_manager.request_send_to_graveyard(target, func() -> void:
			if game_manager.reached_public_destroyed_destination(target):
				var destroyed_name := game_manager.get_resolved_destruction_log_name(target, viewer, target_name)
				game_manager.note_player_feedback("%s dies from poison." % destroyed_name)
		, false, true, false, lethal_source)

static func apply_poison(game_manager: GameManager, target: Card, source: String, source_card: Card, source_owner: Player, visual_source: Card = null) -> void:
	if game_manager == null or target == null:
		return
	if target.current_zone == null:
		return
	if not target.current_zone.is_board_zone() and target.current_zone.zone_type != Zone.ZoneType.HAND:
		return
	if target.is_immune_to_poison():
		return
	if game_manager.is_immune_to_source(target, source_card):
		return
	var previous_status_count := target.active_statuses.size()
	target.add_status_effect(POISON_STATUS, source, source_card, source_owner, {"applied_turn": game_manager.turn_number})
	if target.active_statuses.size() > previous_status_count:
		game_manager.poison_effect_requested.emit(target, visual_source if visual_source != null else source_card)
	var viewer := game_manager.get_feedback_viewer()
	var target_name := target.get_target_log_display_name(viewer)
	var source_label := _get_poison_log_source(source, source_card)
	game_manager.note_player_feedback(
		"%s poisons %s for %d Res." % [source_label, target_name, POISON_RES_LOSS]
	)
	target.add_buff(
		source,
		0,
		-POISON_RES_LOSS,
		0,
		source_card,
		source_owner,
		POISON_EFFECT_TYPE
	)
	if target.get_unclamped_effective_resilience() <= 0:
		game_manager.request_send_to_graveyard(target, func() -> void:
			if game_manager.reached_public_destroyed_destination(target):
				var destroyed_name := game_manager.get_resolved_destruction_log_name(target, viewer, target_name)
				game_manager.note_player_feedback("%s dies from poison." % destroyed_name)
		, false, true, false, source_card)

static func _get_poison_source_key(status: Dictionary) -> String:
	var source_card := status.get("source_card", null) as Card
	if source_card != null and source_card.uid != "":
		return source_card.uid
	return str(status.get("source", ""))

static func get_poison_effect_source(effect: Dictionary) -> String:
	var source := str(effect.get("source", "Poison"))
	# Older Afanc effects used the Poison Glands label but kept the actual source card.
	if source == POISON_SOURCE and effect.get("source_card") is Afanc:
		return Afanc.POISON_SOURCE
	return source

static func _get_poison_log_source(source: String, source_card: Card) -> String:
	if source_card != null and source_card.card_name.strip_edges() != "":
		return source_card.card_name
	return source

static func _get_player_turn_label(player: Player) -> String:
	if player == null or player.player_name.strip_edges() == "":
		return "that player"
	return player.player_name
