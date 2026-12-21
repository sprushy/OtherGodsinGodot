extends SpellCard
class_name Feast

const ART_PATH := "res://images/card_art/spells/feast.jpg"
const FOLLOWERS_GAINED := 30

func _init() -> void:
	super._init()
	card_name = "Feast"
	culture = "Neutral"
	card_types = ["Feast"]
	level = 2
	mana_cost = 0
	speed = 1
	is_legendary = false
	sacrifice_cost = 0
	flavor_text = ""
	artist = "User provided"
	art_path = ART_PATH
	ability_text = "Gain %d followers." % FOLLOWERS_GAINED

func resolve(game_manager: GameManager, _target = null) -> void:
	if card_owner == null:
		return
	card_owner.gain_followers(FOLLOWERS_GAINED)
	if game_manager != null:
		game_manager.note_player_feedback(
			"%s gained %d followers from %s." % [card_owner.player_name, FOLLOWERS_GAINED, card_name]
		)
