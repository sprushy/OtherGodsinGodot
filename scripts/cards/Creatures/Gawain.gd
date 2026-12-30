extends CreatureCard
class_name Gawain

const ART_PATH := "res://images/card_art/creatures/gawain.png"
const SUN_BLESSING_SOURCE := "Gawain Sun Blessing"
const HEALING_HANDS_COST := 2

# Status names that are internal/friendly buffs and should not be removable.
const _NON_REMOVABLE_STATUSES: Array[String] = [
	"temporarily_revealed",
	"berserker_rage_guard",
	"berserker_mead_guard",
	"en_hedu_anna_exaltation_guard",
	"gala_tura_graveward",
]

func _init() -> void:
	super._init()
	card_name = "Gawain"
	card_types = ["Human", "Warrior", "Knight"]
	level = 5
	mana_cost = 3
	sacrifice_cost = 0
	speed = 2
	resilience = 7
	strength = 10
	targets = true
	ability_text = "[b]Sun Blessing[/b] ([b]Passive[/b]): During your turn, Gawain's base Str and Res are tripled until your first attack resolves.\n[b]Healing Hands[/b] %d mana: Remove an effect from a [b]Friendly[/b] creature." % HEALING_HANDS_COST
	flavor_text = ""
	culture = "Triskelion"
	artist = "Riccardo Zoppello"
	art_path = ART_PATH

# ── Sun Blessing ─────────────────────────────────────────────────────────────

func on_summon(game_manager: GameManager) -> void:
	if get_controller() == game_manager.current_player:
		_apply_sun_blessing()

func on_reveal(game_manager: GameManager) -> void:
	if get_controller() == game_manager.current_player:
		_apply_sun_blessing()

func on_turn_start(_game_manager: GameManager) -> void:
	_apply_sun_blessing()

func on_after_combat(_game_manager: GameManager, _opposing_card: Card) -> void:
	_remove_sun_blessing()

func on_turn_end(_game_manager: GameManager) -> void:
	_remove_sun_blessing()

func on_removed(_game_manager: GameManager) -> void:
	_remove_sun_blessing()

func on_muted(_game_manager: GameManager) -> void:
	_remove_sun_blessing()

func on_unmuted(game_manager: GameManager) -> void:
	if get_controller() == game_manager.current_player:
		_apply_sun_blessing()

func _apply_sun_blessing() -> void:
	_remove_sun_blessing()
	if abilities_suppressed():
		return
	if current_zone == null or not current_zone.is_board_zone():
		return
	add_buff(
		SUN_BLESSING_SOURCE,
		strength * 2,
		resilience * 2,
		0,
		self,
		card_owner,
		"sun_blessing",
		{"expires_after_combat": true}
	)

func _remove_sun_blessing() -> void:
	clear_buffs_from(SUN_BLESSING_SOURCE)

# ── Healing Hands ─────────────────────────────────────────────────────────────

func get_activation_label() -> String:
	return "Healing Hands"

func can_activate(game_manager: GameManager) -> bool:
	if game_manager == null:
		return false
	if get_controller() != game_manager.current_player:
		return false
	if current_zone == null or not current_zone.is_board_zone():
		return false
	if non_passive_abilities_suppressed() or is_activation_locked(game_manager):
		return false
	if is_sleeping:
		return false
	var controller := get_controller()
	if controller == null or controller.mana < HEALING_HANDS_COST:
		return false
	return not get_valid_targets(game_manager).is_empty()

func get_valid_targets(game_manager: GameManager) -> Array[Card]:
	var valid_targets: Array[Card] = []
	if game_manager == null:
		return valid_targets
	var controller := get_controller()
	if controller == null:
		return valid_targets
	for zone in controller.frontline_zones + controller.reserve_zones:
		for card in zone.cards:
			if card == null or card.card_type != Card.CardType.CREATURE:
				continue
			if get_removable_statuses(card).is_empty():
				continue
			if game_manager.is_immune_to_source(card, self):
				continue
			valid_targets.append(card)
	return valid_targets

func get_removable_statuses(target: Card) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if target == null:
		return result
	for status in target.active_statuses:
		if str(status.get("name", "")) not in _NON_REMOVABLE_STATUSES and not status.get("continuous_weather_sleep", false):
			result.append({"kind": "status", "entry": status})
	for buff in target.active_buffs:
		result.append({"kind": "buff", "entry": buff})
	return result

func activate(game_manager: GameManager, target: Card = null) -> void:
	if not can_activate(game_manager):
		return
	if target == null or target not in get_valid_targets(game_manager):
		if game_manager != null:
			game_manager.note_player_feedback(
				"%s: choose a friendly creature with an effect." % card_name
			)
		return
	if game_manager.is_immune_to_source(target, self):
		game_manager.note_player_feedback("%s: %s is immune to creature abilities." % [card_name, target.card_name])
		return
	var removable := get_removable_statuses(target)
	if removable.is_empty():
		if game_manager != null:
			game_manager.note_player_feedback("%s: %s has no removable effects." % [card_name, target.card_name])
		return

	var controller := get_controller()
	if controller == null or not controller.spend_mana(HEALING_HANDS_COST):
		if game_manager != null:
			game_manager.note_player_feedback("%s: not enough mana for Healing Hands." % card_name)
		return

	if removable.size() == 1:
		game_manager.note_player_feedback(resolve_healing_hands(game_manager, target, removable[0]))
		return

	# Ask the player which effect to remove.
	game_manager.decision_requested.emit(get_controller(), "gawain_healing_hands", {
		"source_uid": uid,
		"target_uid": target.uid,
		"statuses": serialize_healing_hands_statuses(target),
	})

func resolve_healing_hands(game_manager: GameManager, target: Card, effect: Dictionary) -> String:
	if game_manager == null or target == null or effect.is_empty():
		return card_name + " cannot remove an effect right now."
	var entry := effect.get("entry", {}) as Dictionary
	var entries: Array = target.active_statuses if effect.get("kind") == "status" else target.active_buffs
	var index := entries.find(entry)
	if index < 0:
		return card_name + " cannot remove an effect right now."
	if effect.get("kind") == "status":
		target._restore_removed_status_side_effects([entry])
	entries.remove_at(index)
	target._sync_status_flags()
	target._emit_visual_state_changed()
	return "%s removed %s from %s." % [card_name, entry.get("source", entry.get("name", "effect")), target.card_name]

func serialize_healing_hands_statuses(target: Card) -> Array[Dictionary]:
	var serialized: Array[Dictionary] = []
	var removable := get_removable_statuses(target)
	for idx in range(removable.size()):
		var entry := removable[idx].get("entry", {}) as Dictionary
		serialized.append({
			"index": idx,
			"label": _healing_hands_effect_label(entry, str(removable[idx].get("kind", "effect"))),
		})
	return serialized

func _healing_hands_effect_label(entry: Dictionary, kind: String) -> String:
	var source := str(entry.get("source", entry.get("name", "Effect")))
	if kind == "status":
		return "%s - %s" % [source, str(entry.get("display_name", entry.get("name", "status"))).capitalize()]
	var changes: Array[String] = []
	for stat in ["str", "res", "spd", "lvl"]:
		var amount := int(entry.get(stat, 0))
		if amount != 0:
			changes.append("%+d %s" % [amount, stat.capitalize()])
	return "%s (%s)" % [source, ", ".join(changes) if not changes.is_empty() else kind]

func resolve_healing_hands_by_index(game_manager: GameManager, target: Card, status_index: int) -> String:
	var removable := get_removable_statuses(target)
	if status_index < 0 or status_index >= removable.size():
		return card_name + " cannot remove an effect right now."
	return resolve_healing_hands(game_manager, target, removable[status_index])

