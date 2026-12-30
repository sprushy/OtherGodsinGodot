extends CreatureCard
class_name Thiazi

const ART_PATH := "res://images/card_art/creatures/ThiaziEdit.png"
const ANIMAL_FORM_SPEED_BONUS := 2
const ANIMAL_FORM_RESILIENCE_DELTA := -11
const ANIMAL_FORM_STRENGTH_BONUS := 3

var in_animal_form: bool = false

func _init() -> void:
	super._init()
	card_name = "Thiazi"
	card_types = _get_giant_form_types()
	level = 4
	mana_cost = 4
	sacrifice_cost = 0
	speed = 1
	resilience = 26
	strength = 24
	ability_text = "[b]Shift[/b]"
	flavor_text = ""
	culture = "Norse"
	artist = "Lorinda Tomko"
	art_path = ART_PATH

func get_activation_label() -> String:
	return "Shift"

func can_activate(game_manager: GameManager) -> bool:
	if game_manager == null:
		return false
	if get_controller() != game_manager.current_player:
		return false
	if current_zone == null or not current_zone.is_board_zone():
		return false
	if non_passive_abilities_suppressed():
		return false
	if is_shapeshift_locked():
		return false
	if is_sleeping:
		return false
	return can_take_minor_creature_action() and can_use_shift_ability_this_turn()

func get_tonal_extraction_spirit_profile() -> Dictionary:
	return {
		"card_name": card_name + " Spirit",
		"level": level,
		"speed": speed if in_animal_form else speed + ANIMAL_FORM_SPEED_BONUS,
		"resilience": resilience if in_animal_form else resilience + ANIMAL_FORM_RESILIENCE_DELTA,
		"strength": strength if in_animal_form else strength + ANIMAL_FORM_STRENGTH_BONUS,
		"card_types": _get_giant_form_types() if in_animal_form else _get_animal_form_types(),
		"culture": culture,
		"artist": artist,
		"art_path": art_path,
	}

func activate(game_manager: GameManager, _target = null) -> void:
	if not can_activate(game_manager):
		return
	shift_forms()
	spend_minor_creature_action()
	spend_shift_ability_use()
	if game_manager != null:
		game_manager.notify_creature_shapeshifted(self, self)
		game_manager.note_player_feedback("%s shifts into %s." % [card_name, _get_current_form_label()])

func shift_forms() -> void:
	in_animal_form = not in_animal_form
	card_types = _get_animal_form_types() if in_animal_form else _get_giant_form_types()

func get_serialized_state() -> Dictionary:
	return {
		"in_animal_form": in_animal_form,
	}

func apply_serialized_state(state: Dictionary) -> void:
	if state.is_empty():
		in_animal_form = card_types.has("Avian")
	else:
		in_animal_form = bool(state.get("in_animal_form", false))
	card_types = _get_animal_form_types() if in_animal_form else _get_giant_form_types()

func get_effective_speed(speed_delta: int = 0) -> int:
	var total := super.get_effective_speed(speed_delta)
	if in_animal_form:
		total += ANIMAL_FORM_SPEED_BONUS
	return clampi(total, 1, 7)

func get_effective_resilience(resilience_delta: int = 0) -> int:
	var total := super.get_effective_resilience(resilience_delta)
	if in_animal_form:
		total += ANIMAL_FORM_RESILIENCE_DELTA
	return max(0, total)

func get_effective_strength(strength_delta: int = 0) -> int:
	var total := super.get_effective_strength(strength_delta)
	if in_animal_form:
		total += ANIMAL_FORM_STRENGTH_BONUS
	return max(0, total)

func get_hover_detail_lines(_viewer: Player = null) -> Array[String]:
	var active_form := _get_animal_form_types() if in_animal_form else _get_giant_form_types()
	var inactive_form := _get_giant_form_types() if in_animal_form else _get_animal_form_types()
	return [
		BaseCard.format_shapeshifter_form_summary(active_form, inactive_form),
		"[b]Animal Form[/b]: SPD 3 / RES 15 / STR 27.",
	]

func _get_current_form_label() -> String:
	return "Animal, Mage, Avian, Aerial" if in_animal_form else "Giant, Mage, Shapeshifter"

func _get_giant_form_types() -> Array[String]:
	return [
		"Giant",
		"Mage",
		"Shapeshifter",
	]

func _get_animal_form_types() -> Array[String]:
	return [
		"Animal",
		"Mage",
		"Avian",
		"Aerial",
		"Shapeshifter",
	]

func get_face_type_runs() -> Array[Dictionary]:
	var shared: Array[String] = ["Shapeshifter"]
	var first: Array[String] = _get_giant_form_types()
	var second: Array[String] = _get_animal_form_types()
	return BaseCard.shapeshifter_type_runs(shared, first, second)

func get_face_stat_previews() -> Dictionary:
	var spd := get_effective_speed()
	var atk := get_effective_strength()
	var res := get_effective_resilience()
	var direction := -1 if in_animal_form else 1
	return BaseCard.color_shifter_stat_previews({
		"spd": {"current": spd, "target": clampi(spd + direction * ANIMAL_FORM_SPEED_BONUS, 1, 7)},
		"str": {"current": atk, "target": maxi(0, atk + direction * ANIMAL_FORM_STRENGTH_BONUS)},
		"res": {"current": res, "target": maxi(0, res + direction * ANIMAL_FORM_RESILIENCE_DELTA)},
	}, in_animal_form)
