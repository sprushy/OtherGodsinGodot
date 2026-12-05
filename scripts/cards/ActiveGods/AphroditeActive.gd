extends ActiveGodCard
class_name AphroditeActive

const LOVING_PRESENCE_PENALTY := 7

func _init() -> void:
	super._init()
	linked_god_name = "Aphrodite"
	card_name = "Aphrodite, Active Goddess"
	card_types = ["Active God", "Divine Manifestation", "God", "Love", "Sex", "War"]
	mana_cost = 9
	strength = 17
	resilience = 17
	speed = 2
	culture = "Olympic"
	ability_text = "[b]Loving Presence[/b]: During combat, opposing creatures Aphrodite engages have −%d STR and −%d RES. If she would destroy one in combat and you have an open lane, take control of it instead." % [LOVING_PRESENCE_PENALTY, LOVING_PRESENCE_PENALTY]
	art_path = "res://images/card_art/gods/AphroditeActive.png"
	artist = "User-provided"
	name_at_bottom = true

func matches_linked_god_name(god_name: String) -> bool:
	return god_name in ["Aphrodite Areia", "Aphrodite Skotia"] or super.matches_linked_god_name(god_name)

func loving_presence_affects(game_manager: GameManager, target: Card) -> bool:
	var controller := get_controller()
	return controller != null and target != null and target.is_creature_card() \
		and not target.is_god and not target.is_petrified() and target.get_controller() != controller \
		and not game_manager.is_immune_to_source(target, self, false)
