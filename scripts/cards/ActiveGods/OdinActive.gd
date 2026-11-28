extends ActiveGodCard
class_name OdinActive

func _init() -> void:
	super._init()
	linked_god_name = "Odin, the Allfather"
	card_name = "Odin, Active God"
	card_types = ["Active God", "Divine Manifestation", "God", "Ecstasy", "Wisdom", "Sorcery", "Death"]
	discard_cost = 3
	speed = 2
	culture = "Norse"
	ability_text = "Odin's base STR and RES each equal the total Followers you have lost this match.\n[b]The Unkindness[/b] ([b]Impact[/b]): You may pay 1 mana per Raven to Summon that many Ravens from your deck."
	art_path = "res://images/card_art/gods/OdinActive.png"
	artist = "User-provided"
	name_at_bottom = true

func _get_followers_lost() -> int:
	var controller := get_controller()
	return controller.followers_lost if controller != null else 0

func get_base_strength() -> int:
	return _get_followers_lost() if card_type == CardType.CREATURE else strength

func get_base_resilience() -> int:
	return _get_followers_lost()

func on_impact(game_manager: GameManager) -> void:
	game_manager.decision_requested.emit(get_controller(), "odin_unkindness", {
		"source_uid": uid,
		"queue_with_priority": true,
		"resolve_method": "request_unkindness_choice",
	})

func request_unkindness_choice(game_manager: GameManager) -> String:
	var controller := get_controller()
	if controller == null:
		return "The Unkindness found no player to summon Ravens."
	var target_uids: Array[String] = []
	for card in controller.deck_zone.cards:
		if is_unkindness_raven(card, controller):
			target_uids.append(card.uid)
	var limit := mini(target_uids.size(), get_unkindness_limit(controller))
	if limit == 0:
		return "The Unkindness could not summon any Ravens."
	game_manager.decision_requested.emit(controller, "odin_unkindness", {
		"source_uid": uid,
		"target_uids": target_uids,
		"summon_limit": limit,
	})
	return "The Unkindness is awaiting a Raven choice."

static func is_unkindness_raven(card: Card, player: Player) -> bool:
	return card != null and card.current_zone == player.deck_zone \
		and card.card_type == CardType.CREATURE and card.has_type("Raven")

func get_unkindness_limit(player: Player) -> int:
	return mini(player.mana, _get_open_lanes(player).size())

func summon_unkindness_ravens(game_manager: GameManager, player: Player, ravens: Array[Card]) -> String:
	var summoned := 0
	for raven in ravens:
		var lanes := _get_open_lanes(player)
		if lanes.is_empty() or not is_unkindness_raven(raven, player):
			break
		if not game_manager.summon_creature_by_effect(
			player, raven, lanes[0], CreatureMode.AGGRESSIVE, false, false, self,
			false, false, true, false, 1
		):
			break
		summoned += 1
	player.deck_zone.shuffle_deck()
	return "The Unkindness spent %d mana to summon %d Raven(s)." % [summoned, summoned]

func _get_open_lanes(player: Player) -> Array[Zone]:
	var lanes: Array[Zone] = []
	for zone in player.frontline_zones + player.reserve_zones:
		if zone.cards.is_empty():
			lanes.append(zone)
	return lanes
