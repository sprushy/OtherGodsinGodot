extends CreatureCard
class_name AgainWalker

const RESURRECTION_COST := 1

func _init() -> void:
	super._init()
	card_name = "Again-Walker"
	card_types = ["Undead", "Draug", "Warrior"]
	level = 2
	mana_cost = 0
	sacrifice_cost = 0
	speed = 1
	resilience = 10
	strength = 15
	# flavor_text = "Death is never the end for those who walk again."
	flavor_text = ""
	ability_text = "[b]Again[/b] %d mana: If [b]Slain[/b], [b]Resurrect[/b] Again-Walker to your reserve line in aggressive stance at End of Turn." % RESURRECTION_COST
	culture = "Norse"
	art_path = "res://images/card_art/creatures/Again-Walker(web) - Copy.jpg"

func get_resurrection_mana_cost(game_manager: GameManager) -> int:
	return RESURRECTION_COST + game_manager.get_creature_summon_mana_cost(card_owner, self, null, true)

func is_again_suppressed() -> bool:
	# Hidden creatures can still trigger Slain abilities, but Again is non-passive.
	return abilities_suppressed_by_effects() or has_status_effect(Card.NON_PASSIVE_MUTED_STATUS)
