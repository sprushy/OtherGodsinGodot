extends CharmCard
class_name Exorcism

const EFFECT_SOURCE := "Exorcism"
const ART_PATH := "res://images/card_art/charms/Exorcism.jpg"

func _init() -> void:
	super._init()
	card_name = "Exorcism"
	culture = "Ancient"
	card_types = ["Healing"]
	if "Targeting" not in card_types:
		card_types.append("Targeting")
	level = 3
	mana_cost = 0
	speed = 3
	targets = true
	ability_text = "Cannot be Silenced. Remove all effects from a creature. Silence ongoing effects and destroy their sources."
	artist = "Riccardo Zoppello"
	art_path = ART_PATH

func can_be_negated(_action: CardAction = null) -> bool:
	return false

func get_valid_targets(game_manager: GameManager) -> Array[Card]:
	var valid_targets: Array[Card] = []
	if game_manager == null:
		return valid_targets
	for player in game_manager.players:
		if player == null:
			continue
		for zone in player.frontline_zones + player.reserve_zones:
			var creature := zone.get_creature()
			if is_valid_target(creature):
				valid_targets.append(creature)
	return valid_targets

func is_valid_target(target: Card) -> bool:
	return target != null \
		and target.card_type == Card.CardType.CREATURE \
		and not target.is_god \
		and target.current_zone != null \
		and target.current_zone.is_board_zone()

func resolve(game_manager: GameManager, target = null) -> void:
	if not is_valid_target(target):
		print(card_name + " requires a creature.")
		return
	if game_manager == null:
		return

	# Capture the sources before clearing the effects that identify them.
	var sources := get_ongoing_effect_sources(game_manager, target)
	target.clear_effects_except_equipment()
	target.add_status_effect(
		Card.EXTERNAL_EFFECT_NEGATION_STATUS,
		EFFECT_SOURCE,
		self,
		card_owner,
		{
			"allow_while_negated": true,
		}
	)

	var viewer: Player = game_manager.get_feedback_viewer()
	var target_name: String = target.get_target_log_display_name(viewer)
	game_manager.request_send_cards_to_graveyard(sources, func(_count: int) -> void:
		var feedback: String = "%s exorcised %s, clearing effects and silencing ongoing effects." % [card_name, target_name]
		var names: Array[String] = []
		for source in sources:
			if game_manager.reached_public_destroyed_destination(source):
				names.append(game_manager.get_resolved_destruction_log_name(source, viewer, source.card_name))
		if not names.is_empty():
			feedback += " Destroyed: " + ", ".join(names) + "."
		game_manager.note_player_feedback(feedback)
		print(feedback)
	, false, true)

func _get_cleared_effect_labels(entries: Array) -> Array[String]:
	var labels: Array[String] = []
	var seen_status_names := {}
	for entry_value in entries:
		var entry := entry_value as Dictionary
		if entry.is_empty():
			continue
		if entry.has("name"):
			var status_name := str(entry.get("name", ""))
			if status_name == "" or seen_status_names.has(status_name):
				continue
			seen_status_names[status_name] = true
			labels.append(status_name.capitalize())
			continue
		var stat_parts: Array[String] = []
		var str_change := int(entry.get("str", 0))
		var res_change := int(entry.get("res", 0))
		var spd_change := int(entry.get("spd", 0))
		var lvl_change := int(entry.get("lvl", 0))
		if str_change != 0:
			stat_parts.append("%+d STR" % str_change)
		if res_change != 0:
			stat_parts.append("%+d RES" % res_change)
		if spd_change != 0:
			stat_parts.append("%+d SPD" % spd_change)
		if lvl_change != 0:
			stat_parts.append("%+d LVL" % lvl_change)
		if not stat_parts.is_empty():
			var stat_label := " ".join(stat_parts)
			if stat_label not in labels:
				labels.append(stat_label)
	return labels

func get_ongoing_effect_sources(game_manager: GameManager, target: Card) -> Array[Card]:
	var sources: Array[Card] = []
	if game_manager == null or target == null:
		return sources
	for entry in target._get_effective_statuses() + target._get_effective_buffs():
		var source := entry.get("source_card", null) as Card
		if source == null or source == target or source == self or source in sources:
			continue
		if not _is_continuing_source_effect(source, entry):
			continue
		if (source.current_zone != null and source.current_zone.is_in_play_zone()) or game_manager.is_card_on_field(source):
			sources.append(source)
	for equipment_card in target.equipment:
		if equipment_card != null and equipment_card not in sources:
			sources.append(equipment_card)
	var type_aura := game_manager.get_metamorphosis_aura(target)
	if type_aura != null and type_aura not in sources:
		sources.append(type_aura)
	for card in game_manager.get_field_cards():
		if card != target and card is EnkiLordOfEridu \
				and card in target.get_controller_passive_cards() \
				and card.protects_from_hex(target) and card not in sources:
			sources.append(card)
		if card != target and card is TheChainedGhostOfAthens \
				and card.get_controller() != target.get_controller() \
				and card.is_activation_lock_active() and card not in sources:
			sources.append(card)
		if not (card is PermanentHexCard):
			continue
		var attached_hex := card as PermanentHexCard
		if not _same_card(attached_hex.attached_target, target):
			continue
		if attached_hex not in sources:
			sources.append(attached_hex)
	return sources

func _is_continuing_source_effect(source: Card, entry: Dictionary) -> bool:
	# Timed effects and Poison can outlast their creator; removing those does
	# not destroy that creator. These effects instead depend on the source.
	if entry.get("requires_face_up_source", false):
		return true
	if source is Alu or source is SleepOfTheDuat:
		return entry.get("name", "") == "sleep"
	return source is HeavySnow or source is Storm or source is SummonedSap \
		or source is Thor or source is ThorActive or source is Cernunnos \
		or source is ThirdSageEnmedugga or source is GududPriest

func _same_card(candidate, target: Card, target_uid: String = "") -> bool:
	if not (candidate is Card) or target == null:
		return false
	var candidate_card := candidate as Card
	if candidate_card == target:
		return true
	var resolved_target_uid := target_uid if target_uid != "" else str(target.uid).strip_edges()
	return resolved_target_uid != "" and str(candidate_card.uid).strip_edges() == resolved_target_uid
