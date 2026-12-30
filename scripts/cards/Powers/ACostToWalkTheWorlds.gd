extends PowerCard
class_name ACostToWalkTheWorlds

const UNLOCK_COST := 4
const LOSS_AMOUNT := 7

func _init() -> void:
	super._init()
	card_name = "A Cost to Walk the Worlds"
	mana_cost = UNLOCK_COST
	culture = "Ancient"
	card_types = ["Worship", "Blasphemy"]
	ability_text = "[b]Unlock[/b] 4: When a creature is [b]Void[/b]ed, its owner loses 7 followers."
	art_path = "res://images/card_art/powers/ACosttoWalktheWorldsAI1.png"

func on_unlock(_game_manager: GameManager) -> void:
	print(card_name + " unlocked.")

func on_creature_sent_to_void(creature: Card, _game_manager: GameManager) -> void:
	if creature == null or creature.card_owner == null:
		return
	creature.card_owner.lose_followers(LOSS_AMOUNT, self)
	print("%s: %s loses %d followers." % [card_name, creature.card_owner.player_name, LOSS_AMOUNT])
