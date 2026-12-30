extends CreatureCard
class_name JormungandrTheWorldSerpent

const ART_PATH := "res://images/card_art/creatures/jormungandr_the_world_serpent.png"
const POISON_SOURCE := "Jörmungandr's Nature of Eitr"
const GOD_POISON_SOURCE := "Jörmungandr's World of Eitr"
const POISON_STACKS := 3

func _init() -> void:
	super._init()
	card_name = "Jörmungandr, the World Serpent"
	card_types = ["Anguine", "Monster", "Beast"]
	level = 6
	mana_cost = 0
	sacrifice_cost = 2
	speed = 2
	resilience = 33
	strength = 33
	flavor_text = ""
	ability_text = "[b]Nature of Eitr[/b] ([b]Impact[/b]): Put %d stacks of [b]Poison[/b] on all other creatures on the field and in hand." % POISON_STACKS
	culture = "Norse"
	artist = ""
	art_path = ART_PATH

func on_impact(game_manager: GameManager) -> void:
	if game_manager == null:
		return
	if not is_active_creature_form():
		return
	var poisoned_count := 0
	for target in _get_nature_of_eitr_targets(game_manager):
		for _i in range(POISON_STACKS):
			if target == null or not is_instance_valid(target):
				break
			if target.current_zone == null:
				break
			MalinalxochitlAcolyte.apply_poison(
				game_manager,
				target,
				POISON_SOURCE,
				self,
				get_controller()
			)
		poisoned_count += 1
	if poisoned_count > 0:
		game_manager.note_player_feedback(
			"%s's Nature of Eitr poisons %d other creature(s)." % [card_name, poisoned_count]
		)
	else:
		game_manager.note_player_feedback("%s's Nature of Eitr finds no other creatures to poison." % card_name)

func on_any_card_moved(game_manager: GameManager, moved_card: Card, from_zone: Zone, to_zone: Zone) -> void:
	if game_manager == null or moved_card == null:
		return
	if not _is_god_form_active():
		return
	if abilities_suppressed() or is_muted:
		return
	if to_zone == null or not to_zone.is_board_zone():
		return
	if from_zone != null and from_zone.is_board_zone():
		return
	if moved_card == self:
		return
	if moved_card.card_type != Card.CardType.CREATURE:
		return
	MalinalxochitlAcolyte.apply_poison(
		game_manager,
		moved_card,
		GOD_POISON_SOURCE,
		self,
		get_controller()
	)

func _is_god_form_active() -> bool:
	if is_god:
		return true
	return level >= 7 and has_type("Active God")

func is_active_creature_form() -> bool:
	return not _is_god_form_active()

func _get_nature_of_eitr_targets(game_manager: GameManager) -> Array[Card]:
	var eitr_targets: Array[Card] = []
	if game_manager == null:
		return eitr_targets
	for player in game_manager.players:
		if player == null:
			continue
		var zones: Array = player.frontline_zones + player.reserve_zones
		if player.hand_zone != null:
			zones.append(player.hand_zone)
		for zone in zones:
			if zone == null:
				continue
			for card in zone.cards.duplicate():
				if card == null or card == self:
					continue
				if card.card_type != Card.CardType.CREATURE:
					continue
				if card.current_zone == null:
					continue
				if not (card.current_zone.is_board_zone() or card.current_zone.zone_type == Zone.ZoneType.HAND):
					continue
				eitr_targets.append(card)
	return eitr_targets
