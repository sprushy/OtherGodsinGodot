extends SpellCard
class_name CelestialMischief

const ART_PATH := "res://images/card_art/spells/CelestialMischief.png"
const FOLLOWERS_GAIN := 20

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
	ability_text = "Choose one. Add all Celestial Snowballs from your deck to your hand, or gain %d followers." % FOLLOWERS_GAIN

func resolve(game_manager: GameManager, _target = null) -> void:
	if game_manager == null or card_owner == null:
		return
	var options: Array = [
		{"label": "Add all Celestial Snowballs", "effect": "snowballs"},
		{"label": "Gain %d followers" % FOLLOWERS_GAIN, "effect": "followers"},
	]
	var prompt_player := get_controller()
	if prompt_player == null:
		prompt_player = card_owner
	if prompt_player == null:
		return
	game_manager.decision_requested.emit(prompt_player, "celestial_mischief", {
		"source_uid": uid,
		"options": options,
	})

func resolve_celestial_mischief_choice(game_manager: GameManager, chosen_option: Dictionary) -> String:
	if game_manager == null or card_owner == null:
		return "Celestial Mischief choice is no longer available."
	var chosen_effect := str(chosen_option.get("effect", "")).strip_edges()
	if chosen_effect == "followers":
		card_owner.gain_followers(FOLLOWERS_GAIN)
		return "%s gained %d followers from Celestial Mischief." % [card_owner.player_name, FOLLOWERS_GAIN]
	if chosen_effect != "snowballs":
		return "Celestial Mischief choice is no longer available."
	var snowballs: Array[Card] = []
	for card in card_owner.deck_zone.cards.duplicate():
		if card is Snowball and card.current_zone == card_owner.deck_zone:
			snowballs.append(card)
	if not snowballs.is_empty() and not game_manager.can_player_add_to_hand_now(card_owner):
		return "Laws of Civilization prevents adding cards to hand outside upkeep."
	var moved := 0
	for snowball in snowballs:
		if not game_manager.can_player_add_to_hand_now(card_owner):
			break
		card_owner.move_card(snowball, card_owner.hand_zone)
		moved += 1
	if moved == 0:
		return "Celestial Mischief found no Celestial Snowballs in your deck."
	return "Celestial Mischief added %d Celestial Snowball(s) to your hand." % moved