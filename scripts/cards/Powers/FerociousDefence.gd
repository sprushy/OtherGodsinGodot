extends PowerCard
class_name FerociousDefence

const UNLOCK_COST := 5
const ART_PATH := "res://images/card_art/powers/ferocious_defence.jpg"

func _init() -> void:
	super._init()
	card_name = "Ferocious Defence"
	mana_cost = UNLOCK_COST
	culture = "Neutral"
	card_types = ["Creature Buff"]
	ability_text = "[b]Friendly[/b] creatures in defensive stance destroy creatures in combat as though they were in aggressive stance."
	art_path = ART_PATH

func on_unlock(_game_manager: GameManager) -> void:
	print(card_name + " unlocked.")
