extends ActiveGodCard
class_name AphroditeActive

func _init() -> void:
	super._init()
	linked_god_name = "Aphrodite"
	card_name = "Aphrodite, Active Goddess"
	card_types = ["Active God", "Divine Manifestation", "God", "Love", "Sex", "War"]
	mana_cost = 9
	strength = 21
	resilience = 21
	speed = 2
	culture = "Olympic"
	ability_text = "[b]Subjugation of the Heart[/b]: During combat damage calculation, mark each opposing creature Aphrodite engages. After combat, take control of each marked creature that survives, even if Aphrodite dies, if you have an open lane for it.\n[b]Dominion of Love[/b] ([b]Passive[/b]): You cannot lose Followers while Aphrodite is face up on your side of the field."
	art_path = "res://images/card_art/gods/AphroditeActive.png"
	artist = "User-provided"
	name_at_bottom = true

func matches_linked_god_name(god_name: String) -> bool:
	return god_name in ["Aphrodite Areia", "Aphrodite Skotia"] or super.matches_linked_god_name(god_name)

func protects_followers(player: Player) -> bool:
	return get_controller() == player and not is_face_down and not abilities_suppressed()

func get_combat_damage_followup(game_manager: GameManager, opposing_creature: Card) -> Callable:
	var controller := get_controller()
	if controller == null or opposing_creature.get_controller() == controller \
			or game_manager.is_immune_to_source(opposing_creature, self, false):
		return Callable()
	return func() -> void:
		if game_manager.grant_control_of_creature(opposing_creature, controller):
			game_manager.note_player_feedback("Subjugation of the Heart converted %s." % opposing_creature.get_public_combat_log_display_name())
