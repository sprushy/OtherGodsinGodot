extends ActiveGodCard
class_name BaldrActive

const LINKED_GOD_NAME := "Baldr"
const ART_PATH := "res://images/card_art/gods/BaldrAIEdit.png"
const DIVINE_RESILIENCE_STATUS := "blessed_ward"

func _init() -> void:
	super._init()
	linked_god_name = LINKED_GOD_NAME
	card_name = "Baldr, Active God"
	card_types = ["Active God", "Divine Manifestation", "God"]
	level = 7
	mana_cost = 11
	speed = 2
	resilience = 15
	strength = 25
	culture = "Norse"
	# flavor_text = "Baldr's radiance turns every blow against the faithful into renewed devotion."
	flavor_text = ""
	ability_text = "[b]Divine Resilience[/b] ([b]Passive[/b]): [b]Immortal[/b] and [b]Immune[/b] to all creatures higher than Lvl 1.\n[b]Radiant Wisdom[/b] ([b]Passive[/b]): Halve follower damage and [b]Convert[/b] instead."
	art_path = ART_PATH
	name_at_bottom = true
	artist = "Ricardo Zoppello"

func get_follower_damage_conversion_amount(damage: int, _game_manager: GameManager = null) -> int:
	# Follower-damage halving rounds down (see docs/new-player-rules.md).
	@warning_ignore("integer_division")
	return damage / 2

func converts_follower_damage_to_conversion(_game_manager: GameManager = null) -> bool:
	return _passives_are_active()

func on_summon(_game_manager: GameManager) -> void:
	_refresh_divine_resilience()

func on_turn_start(_game_manager: GameManager) -> void:
	_refresh_divine_resilience()

func on_removed(_game_manager: GameManager) -> void:
	_clear_divine_resilience()

func on_muted(_game_manager: GameManager) -> void:
	_clear_divine_resilience()

func on_unmuted(_game_manager: GameManager) -> void:
	_refresh_divine_resilience()

func on_reveal(_game_manager: GameManager) -> void:
	_refresh_divine_resilience()

func on_any_card_moved(_game_manager: GameManager, _moved_card: Card, _from_zone: Zone, _to_zone: Zone) -> void:
	_refresh_divine_resilience()

func _passives_are_active() -> bool:
	return not abilities_suppressed() \
		and current_zone != null \
		and current_zone.is_board_zone() \
		and not is_face_down \
		and not is_stealth

func has_immortality_against(source: Card) -> bool:
	if not _passives_are_active():
		return false
	return source == null or source.card_type != Card.CardType.CREATURE \
		or source.is_god or source.get_effective_level() != 1

func is_immune_to_creature_ability(source: Card) -> bool:
	return _passives_are_active() and source != null \
		and source.card_type == Card.CardType.CREATURE and not source.is_god \
		and source.get_ability_immunity_tag() == "creature_abilities" \
		and source.get_effective_level() >= 2

func _refresh_divine_resilience() -> void:
	_clear_divine_resilience()

func _clear_divine_resilience() -> void:
	remove_status_effects_from_source_card(self, DIVINE_RESILIENCE_STATUS)
