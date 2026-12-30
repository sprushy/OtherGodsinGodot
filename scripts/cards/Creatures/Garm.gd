extends CreatureCard
class_name GarmWatchdogOfHel

const ART_PATH := "res://images/card_art/creatures/garm_watchdog_of_hel.png"

func _init() -> void:
	super._init()
	card_name = "Scion of Garm"
	card_types = ["Animal", "Canine"]
	level = 3
	mana_cost = 0
	sacrifice_cost = 0
	speed = 2
	resilience = 18
	strength = 20
	ability_text = "[b]Watchbeast[/b] ([b]Passive[/b]): While Scion of Garm is in play, effects used from the Grave and effects that affect the Grave are [b]Muted[/b]."
	flavor_text = ""
	culture = "Norse"
	artist = "Ricarrdo Zoppello"
	art_path = ART_PATH

# Used by GameManager._is_watchbeast_active() to identify this passive.
func is_watchbeast() -> bool:
	return true
