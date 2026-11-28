extends ActiveGodCard
class_name ManannanMacLirActive

func _init() -> void:
	super._init()
	linked_god_name = "Manannán mac Lir"
	card_name = "Manannán mac Lir, Active God"
	card_types = ["Active God", "Divine Manifestation", "God", "Sea", "Guardian"]
	strength = 28
	resilience = 28
	mana_cost = 10
	speed = 3
	culture = "Triskelion"
	ability_text = "[b]The Returning Tide[/b] ([b]Impact[/b]): Return all other face-up creatures to their owners' hands."
	art_path = "res://images/card_art/gods/ManannanMacLirActive.png"
	artist = "User-provided"
	name_at_bottom = true

func on_impact(game_manager: GameManager) -> void:
	game_manager.decision_requested.emit(get_controller(), "the_returning_tide", {
		"source_uid": uid,
		"queue_with_priority": true,
		"resolve_method": "resolve_returning_tide",
	})

func resolve_returning_tide(game_manager: GameManager) -> String:
	var affected := 0
	for creature in game_manager.get_field_cards():
		if creature == self or not creature.is_creature_card() or creature.is_face_down:
			continue
		if not creature.counts_as_on_field(game_manager) or game_manager.is_immune_to_source(creature, self, false):
			continue
		var owner := creature.card_owner
		if owner == null:
			continue
		owner.move_card(creature, owner.hand_zone)
		if not creature.counts_as_on_field(game_manager):
			affected += 1
	return "The Returning Tide removed %d creature(s) from the field." % affected
