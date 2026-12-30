extends GodCard
class_name Cernunnos

const PASSIVE_SOURCE := "Cernunnos Master of the Deep Wood"
const BUFF_STRENGTH := 2
const BUFF_SPEED := 2

func _init() -> void:
	super._init()
	card_name = "Cernunnos"
	card_types = ["Nature", "Sex", "Hunt"]
	mana_cost = 0
	culture = "Triskelion"
	flavor_text = ""
	ability_text = "[b]Master of the Deep Wood[/b] ([b]Passive[/b]): Animals over Lvl 4 gain +2 Spd and +2 Str. Triskelion Animals lose all [b]Status[/b]es during their [b]Upkeep[/b]."
	art_path = "res://images/card_art/gods/CernunnosEdit2.png"
	name_at_bottom = true
	artist = "Ricardo Zoppello"

func applies_to(card: Card, level_delta: int = 0) -> bool:
	return (
		not is_muted
		and card != null
		and card.card_type == Card.CardType.CREATURE
		and card.has_type("Animal")
		and card.get_effective_level(level_delta) >= 5
		and card.counts_as_on_field()
	)

func on_turn_upkeep(game_manager: GameManager) -> void:
	if game_manager != null:
		_clear_animal_statuses(game_manager, game_manager.current_player)

func on_opponent_turn_upkeep(game_manager: GameManager, turn_player: Player) -> void:
	_clear_animal_statuses(game_manager, turn_player)

func _clear_animal_statuses(game_manager: GameManager, turn_player: Player) -> void:
	if game_manager == null or turn_player == null or abilities_suppressed():
		return
	for creature in game_manager.get_field_cards(turn_player):
		if creature.card_type != Card.CardType.CREATURE or creature.get_controller() != turn_player:
			continue
		if creature.culture != "Triskelion" or not creature.has_type("Animal"):
			continue
		creature.clear_all_effects()
		if creature.is_muted:
			creature.mute_for_turns(0, game_manager)
	# Status removal also clears applied stat modifiers; restore the ongoing passive.
	apply_passive_to_board(game_manager)

func apply_passive_to_board(game_manager: GameManager) -> void:
	if game_manager == null:
		return
	remove_passive_from_board(game_manager)
	if is_muted:
		return
	for card in game_manager.get_field_cards():
		if applies_to(card):
			card.add_buff(PASSIVE_SOURCE, BUFF_STRENGTH, 0, BUFF_SPEED, self, card_owner, "passive")

func remove_passive_from_board(game_manager: GameManager) -> void:
	if game_manager == null:
		return
	for card in game_manager.get_field_cards():
		card.clear_buffs_from(PASSIVE_SOURCE)

func on_summon(game_manager: GameManager) -> void:
	apply_passive_to_board(game_manager)

func on_turn_start(game_manager: GameManager) -> void:
	apply_passive_to_board(game_manager)

func on_removed(game_manager: GameManager) -> void:
	remove_passive_from_board(game_manager)

func on_muted(game_manager: GameManager) -> void:
	remove_passive_from_board(game_manager)

func on_unmuted(game_manager: GameManager) -> void:
	apply_passive_to_board(game_manager)

func on_any_card_moved(game_manager: GameManager, _moved_card: Card, _from_zone: Zone, _to_zone: Zone) -> void:
	apply_passive_to_board(game_manager)
