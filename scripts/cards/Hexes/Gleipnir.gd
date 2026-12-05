extends PermanentHexCard
class_name Gleipnir

const ART_PATH := "res://images/card_art/hexes/GleipnirEdit.png"
const ATTACK_LOCK_STATUS := "cannot_attack"
const INTERCEPT_LOCK_STATUS := "cannot_intercept"
const STATUS_SOURCE := "Gleipnir"

func _init() -> void:
	super._init()
	card_name = "Gleipnir"
	is_legendary = true
	level = 5
	mana_cost = 0
	speed = 6
	culture = "Norse"
	card_types = ["Hex", "Permanent", "Binding", "Legendary", "Targeting"]
	ability_text = "Bind a face-up creature. It is [b]Paralyzed[/b] and [b]Quelled[/b]. Gleipnir stays on the field as long as the bound creature does."
	art_path = ART_PATH
	artist = "Lorinda Tomko"

func can_attach_to_target(_game_manager: GameManager, target: Card) -> bool:
	if target == null:
		return false
	if target.card_type != Card.CardType.CREATURE:
		return false
	if target.is_god:
		return false
	if target.is_face_down or target.is_prepared or target.is_stealth:
		return false
	return target.current_zone != null and target.current_zone.is_board_zone()

func can_respond_to_action(_action: CardAction) -> bool:
	return true

func get_priority_targets(game_manager: GameManager, _action: CardAction) -> Array[Card]:
	var valid_targets: Array[Card] = []
	if game_manager == null:
		return valid_targets
	for player in game_manager.players:
		for zone in player.frontline_zones + player.reserve_zones:
			var creature := zone.get_creature()
			if creature != null and can_activate_on_target(game_manager, creature):
				valid_targets.append(creature)
	return valid_targets

func can_activate_prepared(game_manager: GameManager, player: Player) -> bool:
	if game_manager == null or player == null:
		return false
	if player != game_manager.current_player:
		return false
	if card_owner != null and player != card_owner:
		return false
	if not is_prepared:
		return false
	if current_zone == null or not current_zone.is_board_zone():
		return false
	if not game_manager.action_stack.is_empty():
		return false
	if game_manager.prepared_hexes.get(self, game_manager.turn_number) >= game_manager.turn_number:
		return false
	if is_activation_locked(game_manager):
		return false
	if not game_manager.can_pay_prepared_card_activation_cost(self, player):
		return false
	return true

func on_activate_action(game_manager: GameManager, action: CardAction) -> void:
	var target := action.target as Card
	if not activate_on_target(game_manager, target):
		if game_manager != null:
			game_manager.note_player_feedback("%s fizzles: choose a creature." % card_name)
			game_manager.request_send_to_graveyard(self)
		elif card_owner != null:
			card_owner.move_card(self, card_owner.graveyard_zone)
		return
	if game_manager != null and target != null:
		var target_name := target.get_target_log_display_name(game_manager.get_feedback_viewer())
		if game_manager.is_immune_to_source(target, self):
			game_manager.note_player_feedback(
				"%s binds %s, but it has no effect while that creature remains protected from hexes."
				% [card_name, target_name]
			)
		else:
			game_manager.note_player_feedback(
				"%s binds %s. It is Paralyzed and Quelled while Gleipnir remains attached."
				% [card_name, target_name]
			)

func on_attached(_game_manager: GameManager, target: Card) -> void:
	_apply_binding_to_target(target)
	print("%s binds %s." % [card_name, target.card_name])

func on_turn_start(game_manager: GameManager) -> void:
	if attached_target == null:
		return
	if not _is_target_still_bound():
		_release_self(game_manager)

func on_any_card_moved(game_manager: GameManager, moved_card: Card, _from_zone: Zone, _to_zone: Zone) -> void:
	if moved_card != attached_target:
		return
	if not _is_target_still_bound():
		_release_self(game_manager)
		return

func on_removed(_game_manager: GameManager) -> void:
	if attached_target != null:
		attached_target.remove_status_effects_from_source_card(self, ATTACK_LOCK_STATUS)
		attached_target.remove_status_effects_from_source_card(self, INTERCEPT_LOCK_STATUS)
		attached_target.remove_status_effects_from_source_card(self, Card.ABILITY_NEGATED_STATUS)
		attached_target.remove_status_effects_from_source_card(self, Card.PARALYZED_STATUS)
	attached_target = null
	_pending_attach_target = null

func _apply_binding_to_target(target: Card) -> void:
	target.remove_status_effects_from_source_card(self, ATTACK_LOCK_STATUS)
	target.add_status_effect(
		ATTACK_LOCK_STATUS,
		STATUS_SOURCE,
		self,
		card_owner,
		{
			"display_name": "Cannot attack (Gleipnir)",
			"blocked_by_source_immunity": true,
		}
	)
	target.remove_status_effects_from_source_card(self, INTERCEPT_LOCK_STATUS)
	target.add_status_effect(
		INTERCEPT_LOCK_STATUS,
		STATUS_SOURCE,
		self,
		card_owner,
		{
			"display_name": "Cannot intercept (Gleipnir)",
			"blocked_by_source_immunity": true,
		}
	)
	target.remove_status_effects_from_source_card(self, Card.ABILITY_NEGATED_STATUS)
	target.add_status_effect(
		Card.ABILITY_NEGATED_STATUS,
		STATUS_SOURCE,
		self,
		card_owner,
		{
			"display_name": "Abilities negated (Gleipnir)",
			"blocked_by_source_immunity": true,
		}
	)
	target.remove_status_effects_from_source_card(self, Card.PARALYZED_STATUS)
	target.add_status_effect(
		Card.PARALYZED_STATUS,
		STATUS_SOURCE,
		self,
		card_owner,
		{
			"display_name": "Paralyzed (Gleipnir)",
			"blocked_by_source_immunity": true,
		}
	)

func _is_target_still_bound() -> bool:
	return attached_target != null \
		and is_instance_valid(attached_target) \
		and attached_target.current_zone != null \
		and attached_target.current_zone.is_board_zone()

func _release_self(game_manager: GameManager) -> void:
	if current_zone == null or game_manager == null:
		on_removed(game_manager)
		return
	game_manager.request_send_to_graveyard(self)
