extends RefCounted
## Ability affordances for the live Forest board. The legacy board's artwork is
## shared, but no legacy zone controls are mounted. Match handlers own execution.

static func _entry(texture: Texture2D, action: String, label: String, ready: bool, option: String = "") -> Dictionary:
	return {"texture": texture, "action": action, "label": label, "ready": ready, "option": option}

static func _label(card: Card) -> String:
	if card.has_method("get_activation_label"):
		return str(card.call("get_activation_label"))
	return "Use " + card.card_name

static func entries(card: Card, gm: GameManager, priority_response: bool) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if card == null or gm == null or card.current_zone == null:
		return result
	var on_turn := card.get_controller() == gm.current_player
	var normal_ready := on_turn and not card.abilities_suppressed() and not card.is_activation_locked(gm)
	var creature_ready := normal_ready and gm.get_creature_ability_activation_block_reason(card).is_empty()
	var generic_texture := BoardZoneUI.POWER_PLACEHOLDER_BADGE_TEXTURE
	if card is PowerCard:
		var power := card as PowerCard
		# The gate itself is already the unlock control.
		if not power.is_face_down and power.has_activated_ability:
			result.append(_entry(BoardZoneUI._get_board_card_custom_ability_badge_texture(card), "power", _label(card), priority_response or power.can_activate(gm)))
		return result
	if card.is_god:
		if card is GodCard and (card as GodCard).has_champions_call():
			result.append(_entry(BoardZoneUI.CHAMPIONS_CALL_BADGE_TEXTURE, "champions_call", "Champion's Call", (card as GodCard).can_use_champions_call(gm)))
		if card is HermesPsychopompus:
			var hermes := card as HermesPsychopompus
			result.append(_entry(BoardZoneUI.HERMES_CALL_OF_THE_CROSSING_BADGE_TEXTURE, "god_ability_option", HermesPsychopompus.CALL_OF_THE_CROSSING, hermes.can_summon_ghost(gm), HermesPsychopompus.CALL_OF_THE_CROSSING))
			result.append(_entry(BoardZoneUI.HERMES_ABILITY_BADGE_TEXTURE, "god_ability_option", HermesPsychopompus.WINGS_OF_THE_DEPARTED, hermes.can_boost_speed(gm), HermesPsychopompus.WINGS_OF_THE_DEPARTED))
			return result
		if card.has_method("get_necoc_yaotl_sacrifices"):
			var count: int = card.call("get_necoc_yaotl_sacrifices").size()
			var required := BoardZoneUI.TEZ_REQUIRED_SACRIFICES
			var ready: bool = normal_ready and (bool(card.call("can_resolve_necoc_yaotl_summon", gm)) if count >= required else bool(card.call("can_activate", gm)) and not card.call("get_valid_targets", gm).is_empty())
			result.append(_entry(BoardZoneUI.SMOKING_MIRROR_BADGE_TEXTURE if count >= required else BoardZoneUI.TEZ_SACRIFICE_BADGE_TEXTURE, "tez_necoc_yaotl", "Summon Tezcatlipoca, Active God" if count >= required else "Necoc Yaotl (%d/%d sacrifices)" % [count, required], ready))
			return result
		var god_texture := BoardZoneUI._get_god_custom_ability_badge_texture(card)
		if card.has_method("can_activate") and (card.has_method("activate") or card.has_method("activate_from_command")) and (god_texture != null or result.is_empty()):
			var ready := normal_ready and bool(card.call("can_activate", gm))
			var label := _label(card)
			if card is GuanYu:
				ready = normal_ready and bool(card.call("_can_use_tactical_break", gm))
				label = "Tactical Break"
			if card is Fenrir:
				ready = ready and not card.call("get_valid_devour_targets", gm).is_empty()
			result.append(_entry(god_texture if god_texture != null else generic_texture, "god_ability", label, priority_response or ready))
		return result
	if card is E2Abzu:
		var structure := card as E2Abzu
		result.append(_entry(BoardZoneUI.E2_ABZU_RETURN_BADGE_TEXTURE, "e2_abzu", "Return from Void", normal_ready and not structure.get_valid_void_targets(gm).is_empty(), "return"))
		result.append(_entry(BoardZoneUI.E2_ABZU_VOID_BADGE_TEXTURE, "e2_abzu", "Send to Void", priority_response or (normal_ready and not structure.get_valid_field_targets(gm).is_empty()), "void"))
		return result
	if card is Nimue:
		var nimue := card as Nimue
		result.append(_entry(BoardZoneUI.NIMUE_ENTOMB_BADGE_TEXTURE, "nimue", "Entomb", creature_ready and nimue.can_activate_entomb(gm), "entomb"))
		result.append(_entry(BoardZoneUI.NIMUE_PRESENT_BADGE_TEXTURE, "nimue", "Present", creature_ready and nimue.can_activate_present(gm), "present"))
		return result
	if card is TheWhiteSerpent:
		var serpent := card as TheWhiteSerpent
		result.append(_entry(BoardZoneUI.SHIFT_ABILITY_BADGE_TEXTURE, "creature_ability_option", "Shift", creature_ready and serpent.can_activate_shift(gm), "shift"))
		result.append(_entry(BoardZoneUI.WHITE_SERPENT_MEDICINE_BADGE_TEXTURE, "creature_ability_option", "Medicine", priority_response or (creature_ready and serpent.can_activate_medicine(gm)), "medicine"))
		return result
	if card.card_type not in [Card.CardType.CREATURE, Card.CardType.STRUCTURE, Card.CardType.EQUIPMENT]:
		return result
	# Fenrir's creature Devour is an Impact, not a clickable activated ability.
	if card is Fenrir or not card.has_method("can_activate") or not card.has_method("activate"):
		return result
	var texture := BoardZoneUI._get_creature_ability_badge_texture(card) if card.card_type == Card.CardType.CREATURE else BoardZoneUI._get_board_card_custom_ability_badge_texture(card)
	var ready := false
	if card is AnointingStatue:
		for player in gm.players:
			for zone in player.frontline_zones + player.reserve_zones:
				for target in zone.cards:
					if (card as AnointingStatue).can_activate(gm, target):
						ready = true
	else:
		ready = bool(card.call("can_activate", gm))
	ready = priority_response or (creature_ready and ready)
	result.append(_entry(texture if texture != null else generic_texture, "creature_ability", _label(card), ready))
	return result
