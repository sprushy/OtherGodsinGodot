extends SpellCard
class_name Snowball

const ART_PATH := "res://images/card_art/spells/snowball.png"
const STRENGTH_REDUCTION := 4
const DEBUFF_EFFECT_TYPE := "snowball_debuff"

func _init() -> void:
	super._init()
	card_name = "Celestial Snowball"
	culture = "Neutral"
	card_types = ["Targeting"]
	level = 1
	mana_cost = 0
	speed = 1
	targets = true
	artist = "User provided"
	art_path = ART_PATH
	ability_text = "[color=#b02028][b]Reduce[/b][/color] a creature's Str by [color=#b02028][b]4[/b][/color] until end of turn."

func resolve(game_manager: GameManager, target = null) -> void:
	_resolve_hit(game_manager, target as Card, false)

func resolve_from_command(game_manager: GameManager, command: Dictionary) -> void:
	var target := game_manager.get_card_by_uid(str(command.get("target_uid", "")))
	var launch_from_hand: bool = command.get("snowball_from_hand", false) == true \
		and current_zone != null and current_zone.zone_type == Zone.ZoneType.HAND
	_resolve_hit(game_manager, target, launch_from_hand)

func _resolve_hit(game_manager: GameManager, creature: Card, launch_from_hand: bool) -> void:
	if not is_valid_target(game_manager, creature):
		if game_manager != null:
			game_manager.note_player_feedback("Celestial Snowball fizzles: choose a creature on the field.")
		return
	creature.add_buff(
		card_name,
		-STRENGTH_REDUCTION,
		0,
		0,
		self,
		card_owner,
		DEBUFF_EFFECT_TYPE,
		{"expires_turn": game_manager.turn_number}
	)
	game_manager.request_card_effect("snowball_from_hand" if launch_from_hand else "snowball", creature, self)
	var target_name := creature.get_target_log_display_name(game_manager.get_feedback_viewer())
	game_manager.note_player_feedback(
		"Celestial Snowball reduced %s's Str by %d until end of turn." % [target_name, STRENGTH_REDUCTION]
	)

func can_be_played(game_manager: GameManager, player: Player) -> bool:
	if not super.can_be_played(game_manager, player):
		return false
	return not get_valid_targets(game_manager).is_empty()

func get_play_failure_reason(game_manager: GameManager, player: Player) -> String:
	var base_reason := super.get_play_failure_reason(game_manager, player)
	if not base_reason.is_empty():
		return base_reason
	if get_valid_targets(game_manager).is_empty():
		return "Celestial Snowball has no valid targets."
	return ""

func get_valid_targets(game_manager: GameManager) -> Array[Card]:
	var valid_targets: Array[Card] = []
	if game_manager == null:
		return valid_targets
	for player in game_manager.players:
		if player == null:
			continue
		for zone in player.frontline_zones + player.reserve_zones:
			for card in zone.cards:
				if is_valid_target(game_manager, card):
					valid_targets.append(card)
	return valid_targets

func is_valid_target(game_manager: GameManager, target: Card) -> bool:
	return target != null \
		and target.card_type == Card.CardType.CREATURE \
		and target.current_zone != null \
		and target.current_zone.is_board_zone() \
		and not game_manager.is_immune_to_source(target, self)