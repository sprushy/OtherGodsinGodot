extends RefCounted
## One Other Gods creature instance in the Forest compact scenario.

const CATALOG := preload("res://assets/forest_card_test/duel/og_scenario/og_catalog.gd")

enum Mode { AGGRESSIVE = 0, DEFENSIVE = 1, STEALTH = 2 }

var uid := 0
var def_id := ""
var side := 0
var row := -1
var lane := -1
var mode := Mode.AGGRESSIVE
var minor_used := false
var major_used := false
var summoned_after_attack := false
var node: Node3D
var in_hand := true
var in_grave := false


func setup(p_uid: int, p_def_id: String, p_side: int) -> void:
	uid = p_uid
	def_id = p_def_id
	side = p_side


func definition() -> Dictionary:
	return CATALOG.get_def(def_id)


func display_name() -> String:
	return str(definition().get("name", def_id))


func strength() -> int:
	return int(definition().get("strength", 0))


func resilience() -> int:
	return int(definition().get("resilience", 0))


func speed() -> int:
	return int(definition().get("speed", 0))


func level() -> int:
	return int(definition().get("level", 0))


func mana_cost() -> int:
	return int(definition().get("mana_cost", 0))


func culture() -> String:
	return str(definition().get("culture", ""))


func is_on_board() -> bool:
	return node != null and row >= 0 and not in_hand and not in_grave


func is_face_up_aggressive() -> bool:
	return mode == Mode.AGGRESSIVE and not in_grave


func reset_turn_actions() -> void:
	minor_used = false
	major_used = false
	summoned_after_attack = false


func can_take_minor() -> bool:
	return not minor_used or not major_used


func can_take_major() -> bool:
	return not major_used


func spend_minor() -> void:
	if not minor_used:
		minor_used = true
	elif not major_used:
		major_used = true


func spend_major() -> void:
	major_used = true
