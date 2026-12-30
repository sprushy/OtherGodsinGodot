extends PowerCard
class_name GiantsDisdain

const ART_PATH := "res://images/card_art/powers/giants_disdain.png"

func _init() -> void:
	super._init()
	card_name = "Giant's Disdain"
	mana_cost = 4
	culture = "Neutral"
	card_types = ["Class Buff", "Giant"]
	ability_text = "Giants you control treat non-Giant opponents' stats as [b]Halved[/b] when calculating follower damage and can intercept them regardless of speed."
	art_path = ART_PATH

func on_unlock(_game_manager: GameManager) -> void:
	print(card_name + " unlocked.")
