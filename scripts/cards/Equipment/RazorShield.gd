extends EquipmentCard
class_name RazorShield

const ART_PATH := "res://images/card_art/equipment/razor_shield.png"

func _init() -> void:
	super._init()
	card_name = "Razor Shield"
	culture = "Triskelion"
	card_types = ["Armour", "Shield"]
	level = 2
	mana_cost = 0
	resilience_modifier = 5
	ability_text = "The equipped creature gains +5 RES. While it is in combat, its STR is treated as equal to its RES."
	flavor_text = ""
	artist = "User provided art"
	art_path = ART_PATH

func get_combat_strength_override_for_equipped_creature(creature: Card) -> Variant:
	if creature == null or creature != equipped_on:
		return null
	if not _is_actively_equipped() or abilities_suppressed():
		return null
	return creature.get_effective_resilience()

func get_effect_summary_lines() -> Array[String]:
	var lines := super.get_effect_summary_lines()
	if _is_actively_equipped() and not abilities_suppressed():
		lines.append("Equipped creature's STR is treated as equal to its RES in combat")
	return lines
