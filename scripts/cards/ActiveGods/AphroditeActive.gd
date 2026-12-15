extends ActiveGodCard
class_name AphroditeActive

const LOVING_PRESENCE_PENALTY := 7

func _init() -> void:
	super._init()
	linked_god_name = "Aphrodite"
	card_name = "Aphrodite, Active Goddess"
	card_types = ["Active God", "Divine Manifestation", "God", "Love", "Sex", "War"]
	mana_cost = 10
	strength = 17
	resilience = 17
	speed = 2
	culture = "Olympic"
	ability_text = "[b]Loving Presence[/b]: During combat, opposing creatures Aphrodite engages have −%d STR and −%d RES. If she would destroy one in combat and you have an open lane, take control of it instead.\n[b]Subjugation of the Heart[/b]: After combat, she takes control of any engaged creature that survives, even if she dies, if you have an open lane." % [LOVING_PRESENCE_PENALTY, LOVING_PRESENCE_PENALTY]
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

func on_after_combat(game_manager: GameManager, opposing_creature: Card) -> void:
	if game_manager == null or abilities_suppressed():
		return
	var controller := get_controller()
	if controller == null or opposing_creature == null or not opposing_creature.is_creature_card():
		return
	if opposing_creature.is_god or opposing_creature.is_petrified():
		return
	if opposing_creature.get_controller() == controller:
		return
	if not game_manager.is_card_on_field(opposing_creature):
		return
	if game_manager.is_immune_to_source(opposing_creature, self, false):
		return
	var replacement_zone: Zone = opposing_creature.get_self_graveyard_replacement_zone(game_manager, true, true, false)
	if replacement_zone != null and replacement_zone == opposing_creature.current_zone:
		return
	if game_manager.grant_control_of_creature(opposing_creature, controller):
		game_manager.note_player_feedback("Loving Presence converted %s." % opposing_creature.get_public_combat_log_display_name())
