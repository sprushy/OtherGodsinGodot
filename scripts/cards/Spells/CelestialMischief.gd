extends SpellCard
class_name CelestialMischief

const ART_PATH := "res://images/card_art/spells/CelestialMischief.png"

func _init() -> void:
	super._init()
	card_name = "Celestial Mischief"
	culture = "Tian"
	card_types = ["Spell"]
	level = 1
	mana_cost = 2
	speed = 1
	artist = "User provided"
	art_path = ART_PATH
	ability_text = "Add all Celestial Snowballs from your deck to your hand."

func resolve(game_manager: GameManager, _target = null) -> void:
	if game_manager == null or card_owner == null:
		return
	var snowballs: Array[Card] = []
	for card in card_owner.deck_zone.cards.duplicate():
		if card is Snowball and card.current_zone == card_owner.deck_zone:
			snowballs.append(card)
	var moved := 0
	for snowball in snowballs:
		if not game_manager.can_player_add_to_hand_now(card_owner):
			break
		card_owner.move_card(snowball, card_owner.hand_zone)
		moved += 1
	if moved == 0:
		game_manager.note_player_feedback("Celestial Mischief found no Celestial Snowballs in your deck.")
	else:
		game_manager.note_player_feedback("Celestial Mischief added %d Celestial Snowball(s) to your hand." % moved)