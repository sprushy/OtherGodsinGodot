extends CreatureCard
class_name LowLightTroll

const ART_PATH := "res://images/card_art/creatures/LowLightTrollEdit.png"
const PARTIAL_PETRIFICATION_SOURCE := "Low-Light Troll Partial Petrification"
const PARTIAL_PETRIFICATION_EFFECT_TYPE := "low_light_troll_partial_petrification"
const PARTIAL_PETRIFICATION_STR_DELTA := -2
const PARTIAL_PETRIFICATION_RES_DELTA := 5

func _init() -> void:
	super._init()
	card_name = "Low-Light Troll"
	card_types = ["Monster", "Troll"]
	level = 2
	mana_cost = 0
	sacrifice_cost = 0
	speed = 1
	resilience = 23
	strength = 10
	flavor_text = ""
	ability_text = "[b]Partial Petrification[/b] ([b]Passive[/b]): When a card is revealed, Low-Light Troll loses 2 Str. If it does, it gains 5 Res."
	culture = "Norse"
	artist = "CC0"
	art_path = ART_PATH

func on_card_revealed_by_effect(game_manager: GameManager, revealed_card: Card, _source_card: Card) -> void:
	if game_manager == null or revealed_card == null:
		return
	if abilities_suppressed():
		return
	if current_zone == null or not current_zone.is_board_zone():
		return
	if get_effective_strength() < -PARTIAL_PETRIFICATION_STR_DELTA:
		return
	add_buff(
		PARTIAL_PETRIFICATION_SOURCE,
		PARTIAL_PETRIFICATION_STR_DELTA,
		0,
		0,
		self,
		card_owner,
		PARTIAL_PETRIFICATION_EFFECT_TYPE
	)
	add_buff(PARTIAL_PETRIFICATION_SOURCE, 0, PARTIAL_PETRIFICATION_RES_DELTA, 0, self, card_owner, PARTIAL_PETRIFICATION_EFFECT_TYPE)
	game_manager.note_player_feedback(
		"%s loses 2 Str and gains 5 Res when %s is revealed." % [
			card_name,
			revealed_card.get_target_log_display_name(game_manager.get_feedback_viewer())
		]
	)
