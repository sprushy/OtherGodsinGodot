extends CharmCard
class_name FifaTheMagicalArrow

const STR_BONUS := 5
const BUYBACK_COST := 4
const BUFF_SOURCE := "Fifa the Magical Arrow"

var _buyback_archer: Card = null
var _buyback_turn_number: int = -1
var _buyback_archer_entry: int = -1
var _earned_buyback_turn_from_snapshot: int = -1

func _init() -> void:
	super._init()
	card_name = "Fifa the Magical Arrow"
	culture = "Norse"
	card_types = ["Steel", "Warrior Buff"]
	if "Targeting" not in card_types:
		card_types.append("Targeting")
	level = 3
	mana_cost = 0
	speed = 6
	is_legendary = false
	targets = true
	flavor_text = ""
	ability_text = "A [b]Friendly[/b] Warrior gains +%d Str, Mage, and [b]Ranged[/b] until its next combat resolves. If used by an Archer, %d mana: [b]Acquire[/b] Fifa from your Grave." % [STR_BONUS, BUYBACK_COST]
	artist = "Lorinda Tomko"
	art_path = "res://images/card_art/charms/FifaAIEdit.png"

func get_valid_targets(_game_manager: GameManager) -> Array[Card]:
	var valid_targets: Array[Card] = []
	if card_owner == null:
		return valid_targets
	for zone in card_owner.frontline_zones + card_owner.reserve_zones:
		var creature := zone.get_creature()
		if is_valid_target(creature):
			valid_targets.append(creature)
	return valid_targets

func is_valid_target(target: Card) -> bool:
	return target != null \
		and target.card_type == Card.CardType.CREATURE \
		and not target.is_god \
		and target.current_zone != null \
		and target.current_zone.is_board_zone() \
		and target.get_controller() == card_owner \
		and target.has_type("Warrior")

func resolve(game_manager: GameManager, target: Card = null) -> void:
	_clear_buyback_state()
	if not is_valid_target(target):
		print(card_name + " requires a friendly Warrior.")
		return
	if game_manager == null:
		return

	target.add_buff(
		BUFF_SOURCE,
		STR_BONUS,
		0,
		0,
		self,
		card_owner,
		"charm_buff",
		{"expires_after_combat": true, "granted_types": ["Mage"], "grants_ranged": true}
	)

	var viewer: Player = game_manager.get_feedback_viewer()
	var target_name: String = target.get_target_log_display_name(viewer)
	var feedback: String = "%s gives %s +%d Str until the end of its next combat." % [
		card_name,
		target_name,
		STR_BONUS
	]

	if target.has_type("Archer"):
		_arm_buyback(target, game_manager)
		feedback += " After that Archer's next combat, %s can return from the graveyard for %d mana." % [
			card_name,
			BUYBACK_COST
		]

	game_manager.note_player_feedback(feedback)
	print(feedback)

func has_pending_buyback_offer(game_manager: GameManager = null) -> bool:
	return can_activate_from_graveyard(game_manager)

func get_buyback_mana_cost() -> int:
	return BUYBACK_COST

func get_buyback_prompt_text() -> String:
	return "Pay %d mana to return %s from the graveyard to your hand?" % [BUYBACK_COST, card_name]

func can_show_graveyard_hand_proxy(_game_manager: GameManager) -> bool:
	return false

func get_graveyard_hand_proxy_mana_cost() -> int:
	return BUYBACK_COST

func can_activate_from_graveyard(game_manager: GameManager) -> bool:
	if not _has_buyback_window(game_manager):
		return false
	if not _buyback_condition_met(game_manager):
		return false
	return card_owner != null and card_owner.mana >= BUYBACK_COST and game_manager.can_player_add_to_hand_now(card_owner)

func activate_from_graveyard(game_manager: GameManager) -> String:
	if not _has_buyback_window(game_manager):
		return card_name + " can only return immediately after the Archer's combat."
	if not _buyback_condition_met(game_manager):
		return card_name + " has no eligible Archer buyback."
	if card_owner == null:
		return card_name + " has no owner to return it."
	if card_owner.mana < BUYBACK_COST:
		return card_name + " needs %d mana to return." % BUYBACK_COST
	card_owner.spend_mana(BUYBACK_COST)
	card_owner.move_card(self, card_owner.hand_zone)
	_clear_buyback_state()
	return "%s returns from the graveyard to %s's hand for %d mana." % [
		card_name,
		card_owner.player_name,
		BUYBACK_COST
	]

func on_archer_combat_resolved(game_manager: GameManager, combatant: Card) -> void:
	if _buyback_archer == null or _buyback_archer != combatant:
		return
	var original_entry := _buyback_archer_entry
	_clear_buyback_state()
	# A slain Archer has already left the board; a re-summoned Archer is a new use.
	if combatant.board_entry_order >= 0 and combatant.board_entry_order != original_entry:
		return
	_buyback_turn_number = game_manager.turn_number
	if not can_activate_from_graveyard(game_manager):
		_clear_buyback_state()
		return
	game_manager.decision_requested.emit(card_owner, "fifa_buyback", {"card_uid": uid})

func decline_buyback() -> void:
	_clear_buyback_state()

func get_serialized_state() -> Dictionary:
	var state := super.get_serialized_state()
	var game_manager := card_owner.game_manager if card_owner != null else null
	# The client only needs to know whether the Archer earned the return.
	if _buyback_condition_met(game_manager):
		state["earned_buyback_turn"] = game_manager.turn_number
	return state

func apply_serialized_state(state: Dictionary) -> void:
	super.apply_serialized_state(state)
	_earned_buyback_turn_from_snapshot = int(state.get("earned_buyback_turn", -1))

func _arm_buyback(target: Card, game_manager: GameManager) -> void:
	if game_manager == null or target == null:
		return
	_buyback_archer = target
	_buyback_archer_entry = target.board_entry_order

func _clear_buyback_state() -> void:
	_buyback_archer = null
	_buyback_turn_number = -1
	_buyback_archer_entry = -1
	_earned_buyback_turn_from_snapshot = -1

func _has_buyback_window(game_manager: GameManager) -> bool:
	return game_manager != null \
		and not game_manager.is_game_over \
		and card_owner != null \
		and current_zone == card_owner.graveyard_zone \
		and (_earned_buyback_turn_from_snapshot == game_manager.turn_number \
			or _buyback_turn_number == game_manager.turn_number)

func _buyback_condition_met(game_manager: GameManager) -> bool:
	if not _has_buyback_window(game_manager):
		return false
	return true
