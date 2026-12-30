extends CreatureCard
class_name HariiFransiscan

func _init() -> void:
	super._init()
	card_name = "Harii Fransiscan"
	card_types = ["Human", "Warrior"]
	level = 2
	mana_cost = 0
	speed = 3
	resilience = 5
	strength = 17
	sacrifice_cost = 0
	ability_text = "[b]Restless Tempo[/b]: Has an additional minor action per turn."
	culture = "Norse"
	artist = "Ricardo Zoppello"
	art_path = "res://images/card_art/creatures/HariiFransiscanEdit.png"

func get_max_minor_creature_actions_per_turn() -> int:
	var base_minor_actions := super.get_max_minor_creature_actions_per_turn()
	if abilities_suppressed() or base_minor_actions == 0:
		return base_minor_actions
	return base_minor_actions + 1

func get_max_minor_creature_actions_before_major() -> int:
	if abilities_suppressed():
		return super.get_max_minor_creature_actions_before_major()
	return get_max_minor_creature_actions_per_turn()
