# GameManager.gd - Complete Version with Robust Player Identification
extends RefCounted
class_name GameManager

signal game_ended(winner: Player, loser: Player)
signal doorway_choice_requested(structure: StructureCard, card: Card, combat_death: bool, destruction: bool)
signal decision_requested(player: Player, type: String, data: Dictionary)
signal turn_started(turn_number: int, player: Player)
signal turn_ended(turn_number: int, player: Player)
signal ascension_offered(creature: Card, player: Player)
signal controller_turn_started(turn_number: int, player: Player)
signal controller_turn_ended(turn_number: int, player: Player)
signal global_turn_started(turn_number: int, player: Player)
signal global_turn_ended(turn_number: int, player: Player)
signal turn_upkeep_started(turn_number: int, player: Player)
signal turn_upkeep_resolved(turn_number: int, player: Player)
signal phase_changed(old_phase: int, new_phase: int, turn_number: int, player: Player)
signal god_power_activated(turn_number: int, player: Player, god: Card, target: Card)
signal card_summoned(player: Player, card: Card, from_zone: Zone, to_zone: Zone, summon_source: Card, face_down: bool, stealth: bool)
signal hand_card_entered_play(player: Player, card: Card)
signal followers_converted(from_player: Player, to_player: Player, amount: int)
signal combat_follower_damage_dealt(losing_creature: Card, damaged_player: Player, amount: int)
@warning_ignore("unused_signal")
signal board_effect_requested(effect_name: String, target_player: Player)
signal card_effect_requested(effect_name: String, target_zone: Zone, source_zone: Zone, source_uid: String)
@warning_ignore("unused_signal")
signal poison_effect_requested(target: Card, source: Card)
@warning_ignore("unused_signal")
signal field_effect_requested(effect_name: String, source_card: Card)

enum GamePhase { MULLIGAN, MAIN, COMBAT, END }
const GAME_END_REASON_DEFEAT := "defeat"
const GAME_END_REASON_DRAW := "draw"
const GAME_END_REASON_MUTUAL_DRAW := "mutual_draw"
const GAME_END_REASON_FORFEIT := "forfeit"
const GAME_END_REASON_MATCH_FORFEIT := "match_forfeit"
const FOLLOWER_PROTECTION_EFFECT := "follower_protection"
const GOD_DEATH_FOLLOWER_LOSS := 7
const FATIGUE_START_TURN := 98
const FATIGUE_INITIAL_FOLLOWER_LOSS := 7
const FATIGUE_ESCALATION_TURNS := 7
const FATIGUE_ESCALATION_STEP := 7
const UPKEEP_AUTOMATIC_MANA_GAIN := 1
const UPKEEP_DRAW_MANA_GAIN := 0
const UPKEEP_MANA_GAIN := 4
const StructureBuildSoundPlayerScript = preload("res://scripts/audio/StructureBuildSoundPlayer.gd")
const AttackSoundPlayerScript = preload("res://scripts/audio/AttackSoundPlayer.gd")
const CreatureSacrificeSoundPlayerScript = preload("res://scripts/audio/CreatureSacrificeSoundPlayer.gd")
const CreatureDeathSoundPlayerScript = preload("res://scripts/audio/CreatureDeathSoundPlayer.gd")
const DrawCardSoundPlayerScript = preload("res://scripts/audio/DrawCardSoundPlayer.gd")
const PrimeCardSoundPlayerScript = preload("res://scripts/audio/PrimeCardSoundPlayer.gd")
const ShelveCardSoundPlayerScript = preload("res://scripts/audio/ShelveCardSoundPlayer.gd")
const ShuffleDeckSoundPlayerScript = preload("res://scripts/audio/ShuffleDeckSoundPlayer.gd")
const EquipmentBreakSoundPlayerScript = preload("res://scripts/audio/EquipmentBreakSoundPlayer.gd")
const EquipmentEquipSoundPlayerScript = preload("res://scripts/audio/EquipmentEquipSoundPlayer.gd")
const TurnStartSoundPlayerScript = preload("res://scripts/audio/TurnStartSoundPlayer.gd")
const MatchStatisticsScript = preload("res://scripts/Other/MatchStatistics.gd")

static func round_down_divide(amount: int, divisor: int) -> int:
	if divisor == 0:
		return 0
	return int(floor(float(amount) / float(divisor)))

var players: Array[Player] = []
var current_player: Player
var other_player: Player
var turn_player: Player
var feedback_viewer: Player
var current_phase: GamePhase = GamePhase.MULLIGAN
var is_game_over: bool = false
var winning_player: Player = null
var losing_player: Player = null
var game_end_reason: String = ""
var match_statistics = MatchStatisticsScript.new()
var match_result_stats: Dictionary = {}
var _game_end_resolution_pending: bool = false
var _pending_defeated_players: Array[Player] = []
var turn_number: int = 0
var upkeep_mana_enabled: bool = true
var action_stack: Array[CardAction] = []
var prepared_hexes: Dictionary = {}
var prepared_charms: Dictionary = {}
var attack_restrictions: Dictionary = {}# player -> turns remaining
var has_resolved_attack_this_turn: bool = false
var turn_destruction_wards: Dictionary = {} # player -> {expires_turn, source_card}
var turn_follower_loss_preventions: Dictionary = {} # player -> {expires_turn, source_card, public_source_name}
var turn_opponent_targeting_immunities: Dictionary = {} # player -> {expires_turn, source_card}
var died_this_turn: Array[Card] = []
var destroyed_this_turn: Array[Card] = []
var pending_resurrections: Array[Card] = []
var _pending_resurrection_choices: Array[Dictionary] = []
var combat_destroy_events_this_turn: Array[Dictionary] = []
var last_hex_resolution_text: String = ""
var last_player_feedback_text: String = ""
var _pending_player_feedback_texts: Array[String] = []
var _pending_ui_sound_cues: Array[String] = []
# False for authoritative game instances that are not rendered by this process
# (e.g. an in-process bot-match server on a hosting client), so their rule
# events do not play sounds over the locally rendered game.
var sfx_enabled: bool = true
var log_player_feedback: bool = true
var _upkeep_resolved_turn: int = -1
var _upkeep_started_turn: int = -1
var _temporary_summon_cost_modifiers: Array[Dictionary] = []
var _temporary_control_effects: Array[Dictionary] = []
var _next_board_entry_order: int = 0
var _metamorphosis_auras: Array[Metamorphosis] = []
var _pending_doorway_structure: StructureCard = null
var _pending_doorway_structures: Array[StructureCard] = []
var _pending_doorway_card: Card = null
var _pending_doorway_combat_death: bool = false
var _pending_doorway_destruction: bool = false
var _pending_doorway_ignore_self_combat_replacement: bool = false
var _pending_doorway_continue: Callable = Callable()
var _pending_doorway_effect_source: Card = null
var _queued_doorway_requests: Array[Callable] = []
var _pending_return_to_hand_card: Card = null
var _pending_return_to_hand_reason: String = ""
var _pending_return_to_hand_send_to_abyss: bool = false
var _pending_return_to_hand_continue: Callable = Callable()
var _pending_return_to_hand_steal_actor: Card = null
var _temporary_combat_follower_damage_halved: bool = false
var _temporary_combat_follower_damage_reversed: bool = false
var _combat_resolution_deferred: bool = false
var _deferred_combat_resume: Callable = Callable()
var _committed_combat_snapshots: Dictionary = {}

const INTERCEPT_COUNT_TURN_META := "intercept_count_turn"
const INTERCEPT_COUNT_VALUE_META := "intercept_count_value"

# Priority system
var priority_player: Player = null
var consecutive_passes: int = 0
var has_authoritative_priority_response_snapshot: bool = false
var authoritative_priority_response_uids: Dictionary = {}
var _effect_source_card_stack: Array[Card] = []
var resolving_stack_actions: Array[CardAction] = []

func get_phase_name(phase: int = -1) -> String:
	var resolved_phase: GamePhase = current_phase
	if phase >= 0:
		resolved_phase = phase as GamePhase
	var phase_names := GamePhase.keys()
	if resolved_phase < 0 or resolved_phase >= phase_names.size():
		return "UNKNOWN"
	return phase_names[resolved_phase]

func has_resolved_turn_upkeep(turn: int = -1) -> bool:
	var resolved_turn := turn_number if turn < 0 else turn
	return _upkeep_resolved_turn == resolved_turn

func _set_phase(new_phase: GamePhase) -> void:
	if current_phase == new_phase:
		return
	var old_phase := current_phase
	current_phase = new_phase
	phase_changed.emit(old_phase, new_phase, turn_number, current_player)

func push_to_stack(action: CardAction) -> void:
	if is_game_over:
		return
	if action != null and action.response_to != null:
		action.response_to.event_data.erase("priority_window_offered_player_indexes")
	action_stack.push_back(action)
	consecutive_passes = 0
	if action.initial_priority_player != null:
		priority_player = action.initial_priority_player
	else:
		priority_player = get_opponent(action.source_player)

func pass_priority() -> void:
	if is_game_over:
		return
	consecutive_passes += 1
	if consecutive_passes < 2:
		priority_player = get_opponent(priority_player)

func both_passed() -> bool:
	return consecutive_passes >= 2

func begin_stack_action_resolution(action: CardAction) -> void:
	if action == null or action in resolving_stack_actions:
		return
	resolving_stack_actions.append(action)

func end_stack_action_resolution(action: CardAction) -> void:
	if action == null:
		return
	resolving_stack_actions.erase(action)

func get_resolving_action_display_zone(source_card: Card = null) -> Zone:
	for i in range(resolving_stack_actions.size() - 1, -1, -1):
		var action := resolving_stack_actions[i]
		if action == null:
			continue
		if source_card != null and action.card != source_card:
			continue
		if action.display_zone != null:
			return action.display_zone
	return null

func request_card_effect(effect_name: String, target_card: Card, source_card: Card = null) -> void:
	if target_card == null or target_card.current_zone == null:
		return
	var source_zone: Zone = null
	var source_uid := ""
	if source_card != null:
		source_zone = get_resolving_action_display_zone(source_card)
		if source_zone == null:
			source_zone = source_card.current_zone
		source_uid = source_card.uid
	card_effect_requested.emit(effect_name, target_card.current_zone, source_zone, source_uid)

func _is_zone_in_play(zone: Zone) -> bool:
	if zone == null:
		return false
	return zone.is_board_zone() or zone.zone_type == Zone.ZoneType.GOD_SLOT or zone.zone_type == Zone.ZoneType.POWER_SLOT

func _is_hidden_board_card(card: Card) -> bool:
	return card != null \
		and card.current_zone != null \
		and card.current_zone.is_board_zone() \
		and (card.is_face_down or card.is_stealth or card.is_prepared)

func _action_is_stale(action: CardAction) -> bool:
	if action == null:
		return true
	match action.type:
		CardAction.Type.EVENT:
			if action.event_name == "summon":
				return action.card == null \
					or action.card.current_zone == null \
					or not action.card.current_zone.is_board_zone() \
					or action.card.is_face_down \
					or action.card.is_stealth \
					or action.card.is_prepared
			if action.event_name == "hand_play":
				return action.card == null \
					or action.card.current_zone == null \
					or not _is_zone_in_play(action.card.current_zone) \
					or action.card.is_face_down \
					or action.card.is_stealth \
					or action.card.is_prepared
			if action.event_name == "frontline_entry":
				return action.card == null \
					or action.card.current_zone == null \
					or action.card.current_zone.zone_type != Zone.ZoneType.FRONTLINE
			if action.event_name not in ["start_turn", "end_turn"] and _is_hidden_board_card(action.card):
				return true
		CardAction.Type.ATTACK:
			var attacker_active := _can_continue_declared_attack(action.attacker, action.target)
			var partner_active := _can_continue_declared_attack(action.united_front_partner, action.target)
			return not attacker_active and not partner_active
		CardAction.Type.SPELL, CardAction.Type.ABILITY, CardAction.Type.CHARM:
			if action.card == null or action.card.current_zone == null:
				return true
			if action.card.card_owner == null:
				return false
			return action.card.current_zone == action.card.card_owner.graveyard_zone \
				or action.card.current_zone == action.card.card_owner.abyss_zone
	return false

func get_top_live_stack_action() -> CardAction:
	for index in range(action_stack.size() - 1, -1, -1):
		var action := action_stack[index]
		if action != null and (action in resolving_stack_actions or not _action_is_stale(action)):
			return action
	return null

func prune_stale_stack_actions() -> void:
	_prune_stale_stack_actions()

func _prune_stale_stack_actions() -> void:
	if action_stack.is_empty() and resolving_stack_actions.is_empty():
		return
	var kept_actions: Array[CardAction] = []
	for action in action_stack:
		if action in resolving_stack_actions:
			kept_actions.append(action)
			continue
		if _action_is_stale(action):
			_cleanup_stale_stack_action(action)
			continue
		kept_actions.append(action)
	action_stack = kept_actions
	var kept_resolving: Array[CardAction] = []
	for action in resolving_stack_actions:
		if action != null and action in action_stack:
			kept_resolving.append(action)
	resolving_stack_actions = kept_resolving
	if action_stack.is_empty():
		priority_player = null
		consecutive_passes = 0

func _cleanup_stale_stack_action(action: CardAction) -> void:
	if action == null:
		return
	if action.type != CardAction.Type.ATTACK:
		return
	# A declared attack still counts as finalized if an effect removes every
	# attacker before combat resolves (for example, The Inferno destroying the
	# attacking player's Frontline). This also prevents queued turn actions from
	# treating the attack as if it never happened. Only the current turn
	# player's own attacks mark the turn's first resolved attack; compelled
	# attacks by the opponent's creatures (Foolish Optimism, Eris' Battle Cry)
	# do not.
	if action.source_player == null or action.source_player == current_player:
		note_attack_resolved()
	var declared_target: Card = action.interceptor
	if declared_target == null and action.target is Card:
		declared_target = action.target as Card
	if declared_target != null:
		_clear_combat_engagement_state(declared_target)

func note_player_feedback(text: String) -> void:
	var trimmed_text := text.strip_edges()
	if trimmed_text == "":
		return
	last_player_feedback_text = trimmed_text
	_pending_player_feedback_texts.append(trimmed_text)
	if log_player_feedback:
		print(trimmed_text)

func get_activation_mana_unavailable_text(card: Card = null) -> String:
	if card != null and str(card.card_name).strip_edges() != "":
		return "You do not have enough mana to activate " + card.card_name + "."
	return "You do not have enough mana to activate this card."

func has_insufficient_activation_mana(card: Card, prepared: bool = false, player: Player = null) -> bool:
	if card == null:
		return false
	var paying_player := player if player != null else card.card_owner
	if paying_player == null:
		return false
	var mana_required := get_prepared_card_activation_mana_cost(paying_player, card) if prepared else get_card_play_mana_cost(paying_player, card, false)
	return paying_player.mana < mana_required

func get_feedback_viewer() -> Player:
	if feedback_viewer != null:
		return feedback_viewer
	if turn_player != null:
		return turn_player
	return current_player

func _notify_player_god_visual_state_changed(player: Player) -> void:
	if player == null or player.god_zone == null or player.god_zone.cards.is_empty():
		return
	var god := player.god_zone.cards[0]
	if god != null and god.has_method("_emit_visual_state_changed"):
		god._emit_visual_state_changed()

func push_effect_source_card(source_card: Card) -> void:
	_effect_source_card_stack.append(source_card)

func pop_effect_source_card() -> void:
	if _effect_source_card_stack.is_empty():
		return
	_effect_source_card_stack.pop_back()

func get_effect_source_card() -> Card:
	if _effect_source_card_stack.is_empty():
		return null
	return _effect_source_card_stack.back()

func run_with_effect_source(source_card: Card, callback: Callable) -> void:
	var pushed := false
	if source_card != null:
		push_effect_source_card(source_card)
		pushed = true
	if callback.is_valid():
		callback.call()
	if pushed:
		pop_effect_source_card()

func grant_turn_destruction_ward(player: Player, source_card: Card = null, expires_turn: int = -1) -> void:
	if player == null:
		return
	var resolved_expires_turn := turn_number if expires_turn < 0 else expires_turn
	turn_destruction_wards[player] = {
		"expires_turn": resolved_expires_turn,
		"source_card": source_card,
	}

func has_turn_destruction_ward(player: Player) -> bool:
	if player == null:
		return false
	var ward_data: Variant = turn_destruction_wards.get(player, null)
	if not (ward_data is Dictionary):
		return false
	var expires_turn := int((ward_data as Dictionary).get("expires_turn", -1))
	return expires_turn >= turn_number

func is_warded_from_combat_destruction(victim: Card, killer: Card) -> bool:
	return victim != null and victim.card_type == Card.CardType.CREATURE \
		and has_turn_destruction_ward(victim.get_controller()) \
		and (_is_full_turn_immortality(victim.get_controller()) or killer == null or not killer.can_destroy_combat_protected_creatures(victim))

func get_creature_ability_activation_block_source(card: Card) -> Card:
	if card == null or card.card_type != Card.CardType.CREATURE:
		return null
	var controller := card.get_controller()
	if controller == null:
		return null
	var opponent := get_opponent(controller)
	if opponent == null:
		return null
	for field_card in get_field_cards(opponent):
		if field_card is TheChainedGhostOfAthens and field_card.is_activation_lock_active():
			return field_card
	return null

func get_creature_ability_activation_block_reason(card: Card) -> String:
	if card != null and card.card_type == Card.CardType.CREATURE and card.has_status_effect(Card.NON_PASSIVE_MUTED_STATUS):
		return card.card_name + " cannot activate while its non-passive abilities are muted."
	var source := get_creature_ability_activation_block_source(card)
	if source == null:
		return ""
	return source.card_name + " prevents you from activating creature abilities."

func get_turn_destruction_ward_activation_block_reason(source_card: Card, chosen_target = null) -> String:
	if source_card == null:
		return ""
	for protected_key in turn_destruction_wards.keys():
		var protected_player := protected_key as Player
		if protected_player == null or not has_turn_destruction_ward(protected_player):
			continue
		if _would_activation_break_turn_destruction_ward(source_card, protected_player, chosen_target):
			return "%s cannot be activated: %s's creatures are warded from opposing destruction effects this turn." % [
				source_card.card_name,
				protected_player.player_name
			]
	return ""

func _clear_expired_turn_destruction_wards(current_turn: int) -> void:
	for player in turn_destruction_wards.keys().duplicate():
		var ward_data: Variant = turn_destruction_wards.get(player, null)
		if not (ward_data is Dictionary):
			turn_destruction_wards.erase(player)
			continue
		var expires_turn := int((ward_data as Dictionary).get("expires_turn", -1))
		if expires_turn <= current_turn:
			turn_destruction_wards.erase(player)

func grant_turn_follower_loss_prevention(
	player: Player, source_card: Card = null, expires_turn: int = -1, public_source_name: String = ""
) -> void:
	if player == null:
		return
	var resolved_expires_turn := turn_number if expires_turn < 0 else expires_turn
	turn_follower_loss_preventions[player] = {
		"expires_turn": resolved_expires_turn,
		"source_card": source_card,
		"public_source_name": public_source_name,
	}

func has_turn_follower_loss_prevention(player: Player) -> bool:
	if player == null:
		return false
	var prevention_data: Variant = turn_follower_loss_preventions.get(player, null)
	if not (prevention_data is Dictionary):
		return false
	var expires_turn := int((prevention_data as Dictionary).get("expires_turn", -1))
	return expires_turn >= turn_number

func can_player_lose_followers_now(player: Player) -> bool:
	return player != null and not has_turn_follower_loss_prevention(player)

func get_follower_protection_names(player: Player) -> PackedStringArray:
	var names := PackedStringArray()
	if has_turn_follower_loss_prevention(player):
		var source_name := str(turn_follower_loss_preventions[player].get("public_source_name", ""))
		if not source_name.is_empty():
			names.append(source_name)
	return names

func grant_turn_opponent_targeting_immunity(player: Player, source_card: Card = null, expires_turn: int = -1) -> void:
	if player == null:
		return
	var resolved_expires_turn := turn_number if expires_turn < 0 else expires_turn
	turn_opponent_targeting_immunities[player] = {
		"expires_turn": resolved_expires_turn,
		"source_card": source_card,
	}

func has_turn_opponent_targeting_immunity(player: Player) -> bool:
	if player == null:
		return false
	var immunity_data: Variant = turn_opponent_targeting_immunities.get(player, null)
	if not (immunity_data is Dictionary):
		return false
	var expires_turn := int((immunity_data as Dictionary).get("expires_turn", -1))
	return expires_turn >= turn_number

func _clear_expired_turn_follower_loss_preventions(current_turn: int) -> void:
	for player in turn_follower_loss_preventions.keys().duplicate():
		var prevention_data: Variant = turn_follower_loss_preventions.get(player, null)
		if not (prevention_data is Dictionary):
			turn_follower_loss_preventions.erase(player)
			continue
		var expires_turn := int((prevention_data as Dictionary).get("expires_turn", -1))
		if expires_turn <= current_turn:
			turn_follower_loss_preventions.erase(player)

func _clear_expired_turn_opponent_targeting_immunities(current_turn: int) -> void:
	for player in turn_opponent_targeting_immunities.keys().duplicate():
		var immunity_data: Variant = turn_opponent_targeting_immunities.get(player, null)
		if not (immunity_data is Dictionary):
			turn_opponent_targeting_immunities.erase(player)
			continue
		var expires_turn := int((immunity_data as Dictionary).get("expires_turn", -1))
		if expires_turn <= current_turn:
			turn_opponent_targeting_immunities.erase(player)

func _would_activation_break_turn_destruction_ward(source_card: Card, protected_player: Player, chosen_target = null) -> bool:
	if source_card == null or protected_player == null:
		return false
	var source_controller := source_card.get_controller()
	if source_controller == null:
		source_controller = source_card.card_owner
	if source_controller == null or source_controller == protected_player:
		return false
	if source_card.has_method("would_destroy_creature_of_player"):
		return source_card.would_destroy_creature_of_player(self, protected_player, chosen_target)
	var targeted_card := chosen_target as Card
	return targeted_card != null \
		and targeted_card.card_type == Card.CardType.CREATURE \
		and targeted_card.get_controller() == protected_player \
		and _card_has_destruction_theme(source_card)

func _card_has_destruction_theme(source_card: Card) -> bool:
	if source_card == null:
		return false
	for raw_type in source_card.get_subtypes():
		if str(raw_type).findn("destruction") >= 0:
			return true
	return false

func record_interception(interceptor: Card) -> void:
	if interceptor == null:
		return
	var recorded_turn := int(interceptor.get_meta(INTERCEPT_COUNT_TURN_META, -1))
	var count := int(interceptor.get_meta(INTERCEPT_COUNT_VALUE_META, 0))
	if recorded_turn != turn_number:
		recorded_turn = turn_number
		count = 0
	count += 1
	interceptor.set_meta(INTERCEPT_COUNT_TURN_META, recorded_turn)
	interceptor.set_meta(INTERCEPT_COUNT_VALUE_META, count)

func get_interception_count_this_turn(card: Card) -> int:
	if card == null:
		return 0
	if int(card.get_meta(INTERCEPT_COUNT_TURN_META, -1)) != turn_number:
		return 0
	return int(card.get_meta(INTERCEPT_COUNT_VALUE_META, 0))

func get_creatures_with_intercepts_this_turn(player: Player, minimum_count: int = 1) -> Array[Card]:
	var matching_creatures: Array[Card] = []
	if player == null:
		return matching_creatures
	for zone in player.frontline_zones + player.reserve_zones:
		for card in zone.cards:
			if card == null or card.card_type != Card.CardType.CREATURE:
				continue
			if get_interception_count_this_turn(card) >= minimum_count:
				matching_creatures.append(card)
	return matching_creatures

func consume_player_feedback() -> String:
	var text := " ".join(_pending_player_feedback_texts)
	if text.strip_edges() == "":
		text = last_player_feedback_text
	last_player_feedback_text = ""
	_pending_player_feedback_texts.clear()
	return text

func note_ui_sound_cue(cue_name: String) -> void:
	var normalized_cue := cue_name.strip_edges()
	if normalized_cue == "":
		return
	_pending_ui_sound_cues.append(normalized_cue)

func consume_ui_sound_cues() -> Array[String]:
	var cues := _pending_ui_sound_cues.duplicate()
	_pending_ui_sound_cues.clear()
	return cues

func note_creature_sacrifice(card: Card) -> void:
	if card == null or not card.is_creature_card():
		return
	if sfx_enabled:
		CreatureSacrificeSoundPlayerScript.play_sound()
	note_ui_sound_cue("creature_sacrifice")

func note_creature_death(card: Card, was_aerial: bool) -> void:
	if card == null or not card.is_creature_card() or card.has_meta("creature_sacrifice_in_progress"):
		return
	if sfx_enabled:
		CreatureDeathSoundPlayerScript.play_sound(was_aerial)
	note_ui_sound_cue("creature_death_aerial" if was_aerial else "creature_death")

func get_game_result_message(winner: Player = winning_player, loser: Player = losing_player, reason: String = "") -> String:
	var resolved_reason := reason.strip_edges()
	if resolved_reason == "":
		resolved_reason = game_end_reason
	if resolved_reason == GAME_END_REASON_FORFEIT:
		if winner != null and loser != null:
			return "%s wins the game! %s forfeited." % [winner.player_name, loser.player_name]
		if loser != null:
			return "Game over! %s forfeited." % [loser.player_name]
		if winner != null:
			return winner.player_name + " wins by forfeit!"
	if resolved_reason == GAME_END_REASON_MATCH_FORFEIT:
		if winner != null and loser != null:
			return "%s wins the match! %s forfeited the match." % [winner.player_name, loser.player_name]
		if loser != null:
			return "Match over! %s forfeited the match." % [loser.player_name]
		if winner != null:
			return winner.player_name + " wins the match by forfeit!"
	if resolved_reason == GAME_END_REASON_DRAW:
		return "Draw! Both players reached 0 followers."
	if resolved_reason == GAME_END_REASON_MUTUAL_DRAW:
		return "Draw! Both players agreed to end the game in a draw."
	if winner != null and loser != null:
		return "%s wins the game! %s reached 0 followers." % [winner.player_name, loser.player_name]
	if loser != null:
		return "Game over! %s reached 0 followers." % [loser.player_name]
	if winner != null:
		return winner.player_name + " wins the game!"
	return "Game over!"

func set_temporary_combat_follower_damage_halved(halved: bool) -> void:
	_temporary_combat_follower_damage_halved = halved

func set_temporary_combat_follower_damage_reversed(reversed: bool) -> void:
	_temporary_combat_follower_damage_reversed = reversed

static func combat_follower_damage_halving_sources(
	attacker: Card, defender: Card = null, partner: Card = null, damage_from_defender: bool = false
) -> PackedStringArray:
	var sources := PackedStringArray()
	for combatant: Card in [attacker, partner]:
		if combatant != null:
			sources.append_array(combatant.get_combat_follower_damage_halving_sources(not damage_from_defender))
	if defender != null:
		sources.append_array(defender.get_combat_follower_damage_halving_sources(damage_from_defender))
	return sources

static func combat_follower_damage_halvings(
	attacker: Card, defender: Card = null, partner: Card = null, damage_from_defender: bool = false
) -> int:
	return combat_follower_damage_halving_sources(attacker, defender, partner, damage_from_defender).size()

static func apply_follower_damage_halvings(amount: int, halvings: int) -> int:
	# For nonnegative integers, shifting right divides by a power of two and rounds down.
	return maxi(0, amount) >> clampi(halvings, 0, 63)

func _apply_follower_damage_reductions(
	damaged_player: Player, amount: int, halving_sources: PackedStringArray, starting_calculation: String
) -> int:
	var halvings := halving_sources.size() + int(_temporary_combat_follower_damage_halved)
	var adjusted := apply_follower_damage_halvings(amount, halvings)
	var remaining := damaged_player.absorb_guard_damage(adjusted)
	var guard_absorbed := adjusted - remaining
	var calculation := starting_calculation
	for source in halving_sources:
		calculation += " ÷ 2 (%s)" % source
	if _temporary_combat_follower_damage_halved:
		calculation += " ÷ 2 (attack effect)"
	if guard_absorbed > 0:
		if halvings > 0:
			calculation += " → %d (rounded down)" % adjusted
		calculation += " − %d (Guard) = %d" % [guard_absorbed, remaining]
	elif halvings > 0:
		calculation += " = %d, rounded down" % adjusted
	var label := "Follower damage after Guard" if guard_absorbed > 0 else "Follower damage"
	if remaining > 0 and not can_player_lose_followers_now(damaged_player):
		board_effect_requested.emit(FOLLOWER_PROTECTION_EFFECT, damaged_player)
		note_player_feedback("%s (%s). Follower loss prevented." % [label, calculation])
		return 0
	note_player_feedback("%s (%s)." % [label, calculation])
	return remaining

func get_card_by_uid(uid: String) -> Card:
	if uid == "":
		return null
		
	for p in players:
		# Check hand
		for c in p.hand_zone.cards:
			if c.get("uid") == uid: return c
		# Check deck
		for c in p.deck_zone.cards:
			if c.get("uid") == uid: return c
		# Check graveyard
		for c in p.graveyard_zone.cards:
			if c.get("uid") == uid: return c
		# Check abyss
		for c in p.abyss_zone.cards:
			if c.get("uid") == uid: return c
		# Check god zone
		for c in p.god_zone.cards:
			if c.get("uid") == uid: return c
		# Check board zones (frontline, reserve, power)
		for zones in [p.frontline_zones, p.reserve_zones, p.power_zones]:
			for zone in zones:
				for c in zone.cards:
					var found_card := _find_card_by_uid_recursive(c, uid)
					if found_card != null:
						return found_card
					
	return null

func _find_card_by_uid_recursive(card: Card, uid: String) -> Card:
	if card == null:
		return null
	if card.get("uid") == uid:
		return card
	for nested_value in card.get_hover_stored_cards():
		var nested_card := nested_value as Card
		if nested_card == null:
			continue
		var found_card := _find_card_by_uid_recursive(nested_card, uid)
		if found_card != null:
			return found_card
	return null

func get_incorporeal_attack_block_feedback(attacker: Card, defender: Card) -> Dictionary:
	if attacker == null or defender == null or attacker.can_ignore_attack_targeting_restrictions(defender):
		return {}
	if defender.incorporeal and not defender.can_be_engaged_by_incorporeal_rules(attacker):
		return {
			"card": defender,
			"message": "This card is Incorporeal and cannot be attacked by %s." % attacker.card_name,
		}
	if attacker.incorporeal and not attacker.can_engage_by_incorporeal_rules(defender):
		return {
			"card": attacker,
			"message": "This card is Incorporeal and cannot attack %s." % defender.card_name,
		}
	return {}

func can_cards_engage_each_other(attacker: Card, defender: Card, check_structures: bool = true) -> bool:
	if attacker == null or defender == null:
		return false
	if check_structures and is_attack_blocked_by_active_structure(attacker, defender):
		return false
	var ignore_targeting_limits := attacker.can_ignore_attack_targeting_restrictions(defender)
	if not ignore_targeting_limits and attacker.has_method("can_engage") and not attacker.can_engage(defender):
		return false
	if not ignore_targeting_limits and defender.has_method("can_be_engaged_by") and not defender.can_be_engaged_by(attacker):
		return false
	return true

func can_interceptor_engage_attacker(interceptor: Card, attacker: Card) -> bool:
	if interceptor == null or attacker == null:
		return false
	if interceptor.has_method("can_engage") and not interceptor.can_engage(attacker):
		return false
	# Intercepting engages the attacker without attacking it, so "cannot be
	# attacked" restrictions (Dodge, Wingfoot) do not block the interceptor.
	if attacker.has_method("can_be_engaged_by_interceptor") and not attacker.can_be_engaged_by_interceptor(interceptor):
		return false
	return true

# Returns eligible speed-2+ responses the given player can play against the top stack action.
func get_priority_responses(player: Player) -> Array:
	var responses: Array = []
	var seen_response_ids: Dictionary = {}
	_prune_stale_stack_actions()
	if action_stack.is_empty():
		return responses
	for card in player.god_zone.cards:
		_append_unique_priority_response(responses, seen_response_ids, card, player)
	for zone in player.power_zones + player.frontline_zones + player.reserve_zones:
		for card in zone.cards:
			_append_unique_priority_response(responses, seen_response_ids, card, player)
	for hex in prepared_hexes.keys().duplicate():
		_append_unique_priority_response(responses, seen_response_ids, hex, player)
	for charm in prepared_charms.keys().duplicate():
		_append_unique_priority_response(responses, seen_response_ids, charm, player)
	for c in player.hand_zone.cards:
		_append_unique_priority_response(responses, seen_response_ids, c, player)
	return responses

func _append_unique_priority_response(responses: Array, seen_response_ids: Dictionary, card: Card, player: Player) -> void:
	if card == null or not is_instance_valid(card) or not can_card_respond_to_priority(card, player):
		return
	var card_id := card.get_instance_id()
	if seen_response_ids.has(card_id):
		return
	seen_response_ids[card_id] = true
	responses.append(card)

func _get_priority_response_targets(card: Card, action: CardAction) -> Array:
	if card == null or not is_instance_valid(card):
		return []
	if card is HexCard:
		return get_priority_hex_targets(card as HexCard, action)
	if card.has_method("get_priority_targets"):
		return card.get_priority_targets(self, action)
	if card.has_method("get_priority_field_targets"):
		return card.get_priority_field_targets(self, action)
	if card.has_method("get_valid_targets"):
		return card.get_valid_targets(self)
	return []

func _priority_response_has_required_targets(card: Card, action: CardAction) -> bool:
	if card == null or action == null:
		return false
	if not is_targeting_source(card):
		return true
	return not _get_priority_response_targets(card, action).is_empty()

func is_targeting_source(card: Card) -> bool:
	return card != null and (card.targets or card.has_type("Targeting"))

func can_card_respond_to_priority(card: Card, player: Player = null) -> bool:
	if action_stack.is_empty():
		return false
	return can_card_respond_to_action(card, action_stack.back(), player)

func has_authoritative_priority_response(card: Card) -> bool:
	if not has_authoritative_priority_response_snapshot:
		return false
	if card == null or not ("uid" in card):
		return false
	return bool(authoritative_priority_response_uids.get(str(card.uid), false))

# Also used for read-only planning before an action is placed on the stack.
func can_card_respond_to_action(card: Card, top: CardAction, player: Player = null) -> bool:
	if card == null or not is_instance_valid(card) or top == null:
		return false
	var responding_player := player if player != null else priority_player
	# Temporary control can move a creature to another player's board, so its
	# ability responses belong to the controller rather than the owner.
	var responding_card_player := card.get_controller()
	if responding_card_player == null:
		responding_card_player = card.card_owner
	if responding_player == null or responding_card_player != responding_player:
		return false
	if card.is_magical_card() and card.is_activation_locked(self):
		return false
	if not _can_hand_card_respond_to_priority(card, top):
		return false
	if (card.is_power or card.is_god) and not can_player_use_powers(card.card_owner):
		return false
	if card.card_type == Card.CardType.SPELL and card.current_zone == card.card_owner.hand_zone and spells_must_be_prepared():
		return false
	if top.type == CardAction.Type.EVENT and top.event_name == "frontline_entry":
		if not card.has_method("can_respond_to_frontline_entry"):
			return false
		if not card.can_respond_to_frontline_entry(top):
			return false
	if top.type == CardAction.Type.EVENT and top.event_name == "destroyed":
		if not card.has_method("can_respond_to_destroyed_event"):
			return false
		if not card.can_respond_to_destroyed_event(top, self):
			return false
	var top_speed := top.get_timing_speed()
	if card is HexCard:
		if not prepared_hexes.has(card):
			return false
		if not card.is_prepared:
			return false
		if card.current_zone == null or not card.current_zone.is_board_zone():
			return false
		if prepared_hexes.get(card, turn_number) >= turn_number:
			return false
		if card.is_activation_locked(self):
			return false
		if _has_pending_stack_action_for_card(card):
			return false
		if not can_pay_prepared_card_activation_cost(card, responding_player):
			return false
		var hex_speed := card.get_effective_speed()
		if hex_speed < 2:
			return false
		if top_speed > 0 and hex_speed < top_speed:
			return false
		var typed_hex := card as HexCard
		if typed_hex.has_method("can_respond_after_upkeep") and not typed_hex.can_respond_after_upkeep(self):
			return false
		if typed_hex.has_method("can_respond_to_action") and typed_hex.can_respond_to_action(top):
			if typed_hex.has_method("get_priority_targets"):
				return not get_priority_hex_targets(typed_hex, top).is_empty()
			return true
		var is_attack_or_celestial := (top.type == CardAction.Type.ATTACK and top.attacker != null) or (top.event_name == "gugalanna_celestial_charge" and top.card != null)
		return is_attack_or_celestial and not get_attack_hex_targets(top, typed_hex).is_empty()
	if card is CharmCard:
		var typed_charm := card as CharmCard
		if card.current_zone == card.card_owner.hand_zone:
			if not typed_charm.can_activate_from_hand(self, top):
				return false
		elif not typed_charm.can_activate_prepared(self, top):
			return false
		return _priority_response_has_required_targets(card, top)
	if card.has_method("can_respond_to_priority_action"):
		if not get_creature_ability_activation_block_reason(card).is_empty():
			return false
		if _has_pending_stack_action_for_card(card):
			return false
		var response_speed := card.get_effective_speed()
		if card.has_method("get_priority_response_speed"):
			response_speed = int(card.get_priority_response_speed())
		if response_speed < 2:
			return false
		if top_speed > 0 and response_speed < top_speed:
			return false
		if not card.can_respond_to_priority_action(top, self):
			return false
		return _priority_response_has_required_targets(card, top)
	if card.current_zone != responding_player.hand_zone:
		return false
	if _has_pending_stack_action_for_card(card):
		return false
	if card.card_type != Card.CardType.SPELL:
		return false
	if card.get_effective_speed() < 2:
		return false
	if top_speed > 0 and card.get_effective_speed() < top_speed:
		return false
	if not can_play_card(responding_player, card, null):
		return false
	return _priority_response_has_required_targets(card, top)

func _can_hand_card_respond_to_priority(card: Card, action: CardAction) -> bool:
	if card == null or card.card_owner == null:
		return false
	if card.current_zone != card.card_owner.hand_zone:
		return true
	if card.card_owner == current_player:
		return true
	if card.has_method("can_respond_from_hand_on_opponent_turn"):
		return bool(card.can_respond_from_hand_on_opponent_turn(action, self))
	return false

func get_priority_hex_targets(hex: HexCard, action: CardAction) -> Array[Card]:
	var valid_targets: Array[Card] = []
	if hex == null or action == null:
		return valid_targets
	if hex.has_method("get_priority_targets"):
		return filter_guardian_targets(hex.get_priority_targets(self, action), hex)
	if action.type == CardAction.Type.ATTACK:
		return get_attack_hex_targets(action, hex)
	return valid_targets

# Drops targets that Guardian shields from this source. Kept in one place so
# every hex target list honours Asaruludu without each card re-checking.
func filter_guardian_targets(targets: Array, source: Card) -> Array[Card]:
	var filtered: Array[Card] = []
	for target in targets:
		if not (target is Card):
			continue
		var target_card := target as Card
		if is_guardian_protected(target_card, source):
			continue
		filtered.append(target_card)
	return filtered

func get_attack_hex_targets(action: CardAction, hex: HexCard) -> Array[Card]:
	var valid_targets: Array[Card] = []
	if action == null or hex == null:
		return valid_targets
	if action.type != CardAction.Type.ATTACK and action.event_name != "gugalanna_celestial_charge":
		return valid_targets
	var defender: Card = action.interceptor if action.interceptor != null else (action.target if action.target is Card else null)
	var attacker_card: Card = action.attacker if action.attacker != null else action.card
	var candidates: Array[Card] = []
	if attacker_card != null:
		candidates.append(attacker_card)
	if action.united_front_partner != null:
		candidates.append(action.united_front_partner)
	for candidate in candidates:
		if candidate == null or candidate in valid_targets:
			continue
		if candidate.current_zone == null or not candidate.current_zone.is_board_zone():
			continue
		if candidate.get_controller() != action.source_player:
			continue
		if hex.can_activate(candidate, defender) and not is_guardian_protected(candidate, hex):
			valid_targets.append(candidate)
	return valid_targets

func _has_pending_stack_action_for_card(card: Card) -> bool:
	for action in action_stack:
		if action.card == card:
			return true
	return false

func is_prepared_charm_ready(charm: CharmCard, _triggering_action: CardAction = null) -> bool:
	if charm == null:
		return false
	if not prepared_charms.has(charm):
		return false
	var prepared_turn: int = int(prepared_charms.get(charm, turn_number))
	return prepared_turn < turn_number

func setup_game() -> void:
	match_statistics = MatchStatisticsScript.new()
	match_result_stats.clear()
	if not card_summoned.is_connected(_record_match_summon):
		card_summoned.connect(_record_match_summon)
	is_game_over = false
	winning_player = null
	losing_player = null
	game_end_reason = ""
	_game_end_resolution_pending = false
	_pending_defeated_players.clear()
	for player in players:
		player.game_manager = self
		player.followers_lost = 0
		var starting_cards := player.current_deck if not player.current_deck.is_empty() else player.deck_zone.cards
		player.starting_deck_has_heroic_stand = starting_cards.any(func(card: Card) -> bool: return card is HeroicStand)
		player.record_starting_creature_typings(starting_cards)
		if not player.card_moved.is_connected(_on_player_card_moved):
			player.card_moved.connect(_on_player_card_moved)
		var defeat_callback := Callable(self, "_on_player_defeated")
		if not player.defeated.is_connected(defeat_callback):
			player.defeated.connect(defeat_callback)
	
	if players.size() == 2:
		current_player = players[0]
		other_player = players[1]
		turn_player = current_player
		current_player.is_turn_player = true

# --- NEW ROBUST HELPER FUNCTION ---
# This is the state-independent way to find a player's opponent,
# essential for reliable card effects like Warding Stone.
func get_opponent(player: Player) -> Player:
	for p in players:
		if p != player:
			return p
	# Should not happen in a 2-player game
	return null

# Turn lifecycle order is intentionally explicit:
# 1. Officially begin the new turn and increment turn_number.
# 2. Reset once-per-turn state for the active player.
# 3. Open the upkeep window and resolve upkeep hooks with no priority window.
# 4. Later, when the player chooses a mana/card upkeep option or another upkeep option,
#    mark upkeep complete and then fire turn-start hooks/effects.
func start_turn() -> void:
	if is_game_over:
		return
	if sfx_enabled:
		TurnStartSoundPlayerScript.play_sound()
	note_ui_sound_cue("turn_start")
	_prune_stale_stack_actions()
	turn_player = current_player
	turn_number += 1
	_set_phase(GamePhase.MAIN)
	has_resolved_attack_this_turn = false
	died_this_turn.clear()
	destroyed_this_turn.clear()
	pending_resurrections.clear()
	_pending_resurrection_choices.clear()
	combat_destroy_events_this_turn.clear()
	for player in players:
		_notify_player_god_visual_state_changed(player)
	_temporary_summon_cost_modifiers.clear()

	current_player.reset_creature_actions()
	
	for zone in current_player.frontline_zones + current_player.reserve_zones:
		for card in zone.cards:
			if card.card_type == Card.CardType.CREATURE:
				card.summoned_this_turn = false

	_begin_turn_upkeep()
	if not is_game_over and current_player.upkeep_choice_prevented:
		current_player.upkeep_choice_prevented = false
		note_player_feedback("Supply Disruption prevents %s's upkeep choice this turn." % current_player.player_name)
		player_chooses_upkeep_only()

func _begin_turn_upkeep() -> void:
	if _upkeep_started_turn == turn_number:
		return
	_upkeep_started_turn = turn_number
	if is_player_under_god_death(current_player):
		current_player.lose_followers(GOD_DEATH_FOLLOWER_LOSS)
		note_player_feedback(
			"[b]God Death[/b]: %s loses %d followers and gains no automatic upkeep mana." % [
				current_player.player_name,
				GOD_DEATH_FOLLOWER_LOSS
			]
		)
		if is_game_over:
			return
	var fatigue_loss := get_fatigue_follower_loss()
	if fatigue_loss > 0:
		current_player.lose_followers(fatigue_loss)
		note_player_feedback(
			"[b]Fatigue[/b]: %s loses %d followers." % [
				current_player.player_name,
				fatigue_loss
			]
		)
		if is_game_over:
			return
	var automatic_mana := get_automatic_upkeep_mana_gain(current_player)
	if automatic_mana > 0:
		current_player.gain_mana(automatic_mana, false)
	for card in _get_sorted_upkeep_cards_for_player(current_player, "on_turn_upkeep"):
		card.on_turn_upkeep(self)
		if is_game_over:
			return
	var opponent := get_opponent(current_player)
	if opponent != null:
		for card in _get_sorted_upkeep_cards_for_player(opponent, "on_opponent_turn_upkeep"):
			card.on_opponent_turn_upkeep(self, current_player)
			if is_game_over:
				return
	turn_upkeep_started.emit(turn_number, current_player)

func _resolve_turn_upkeep() -> void:
	if _upkeep_resolved_turn == turn_number:
		return
	_begin_turn_upkeep()
	_upkeep_resolved_turn = turn_number
	turn_upkeep_resolved.emit(turn_number, current_player)
	_notify_controller_turn_start(current_player)
	_notify_global_turn_start(current_player)
	turn_started.emit(turn_number, current_player)

func has_target_immunity(target: Card, source: Card, immunity_kind: String) -> bool:
	if target == null or source == null:
		return false
	for status in target.active_statuses:
		var status_name := str(status.get("name", ""))
		if status_name == "blessed_ward":
			if status.get("ward_kind", "") != immunity_kind:
				continue
			return true
		if status_name == "third_sage_good_fortune":
			if status.get("ward_kind", "") != immunity_kind:
				continue
			if _is_third_sage_good_fortune_active(target, status):
				return true
	if immunity_kind == "hexes":
		var controller := target.get_controller()
		if controller == null:
			return false
		for passive_card in target.get_controller_passive_cards():
			if passive_card is EnkiLordOfEridu and (passive_card as EnkiLordOfEridu).protects_from_hex(target):
				return true
	return false

func _is_third_sage_good_fortune_active(target: Card, status: Dictionary) -> bool:
	if target == null:
		return false
	var source_card := status.get("source_card", null) as Card
	if source_card == null:
		return false
	if source_card.abilities_suppressed():
		return false
	if source_card.is_face_down or source_card.is_stealth:
		return false
	if source_card.current_zone == null or not source_card.current_zone.is_board_zone():
		return false
	var expected_board_entry_order := int(status.get("source_board_entry_order", source_card.board_entry_order))
	if expected_board_entry_order >= 0 and source_card.board_entry_order != expected_board_entry_order:
		return false
	return true

func _is_watchbeast_active() -> bool:
	for player in players:
		if player == null:
			continue
		for zone in player.frontline_zones + player.reserve_zones:
			for card in zone.cards:
				if card != null and not card.abilities_suppressed() \
						and card.has_method("is_watchbeast") and card.is_watchbeast():
					return true
	return false

func _has_gala_tura_graveward(target: Card, source: Card) -> bool:
	if target == null or source == null:
		return false
	if target.current_zone == null or target.current_zone.zone_type != Zone.ZoneType.GRAVEYARD:
		return false
	if target.card_owner == null:
		return false
	var source_controller := source.get_controller()
	if source_controller == null:
		source_controller = source.card_owner
	if source_controller == null or source_controller == target.card_owner:
		return false
	for status in target.active_statuses:
		if status.get("name", "") != "gala_tura_graveward":
			continue
		var source_card := status.get("source_card", null) as Card
		if source_card == null:
			continue
		if source_card.abilities_suppressed():
			continue
		if source_card.current_zone == null or not source_card.current_zone.is_board_zone():
			continue
		if source_card.get_controller() != target.card_owner:
			continue
		return true
	return false

func is_immune_to_source(target: Card, source: Card, include_guardian: bool = true) -> bool:
	if target == null or source == null:
		return false
	if target is BaldrActive and target.is_immune_to_creature_ability(source):
		return true
	# Guardian is a targeting restriction, so route it through the same
	# immunity check most card target lists already use.
	if include_guardian and is_guardian_protected(target, source):
		return true
	if _has_gala_tura_graveward(target, source):
		return true
	var target_controller := target.get_controller()
	if target_controller == null:
		target_controller = target.card_owner
	var source_controller := source.get_controller()
	if source_controller == null:
		source_controller = source.card_owner
	if target_controller != null \
			and source_controller != null \
			and target_controller != source_controller \
			and is_targeting_source(source) \
			and has_turn_opponent_targeting_immunity(target_controller):
		return true
	if target.current_zone != null \
			and target.current_zone.zone_type == Zone.ZoneType.GRAVEYARD \
			and _is_watchbeast_active():
		return true
	var immunity_kind := source.get_ability_immunity_tag() if source.has_method("get_ability_immunity_tag") else ""
	if immunity_kind == "":
		return false
	return has_target_immunity(target, source, immunity_kind)

func _is_hex_immune(target: Card, source: Card = null) -> bool:
	if target == null:
		return false
	if source != null and is_immune_to_source(target, source):
		return true
	var controller := target.get_controller()
	if controller == null:
		return false
	for passive_card in target.get_controller_passive_cards():
		if passive_card is EnkiLordOfEridu and (passive_card as EnkiLordOfEridu).protects_from_hex(target):
			return true
	if controller.god_zone != null:
		for god_card in controller.god_zone.cards:
			if god_card != null and god_card.is_god and str(god_card.card_name).strip_edges() == "Enki":
				return true
	return false

func activate_hex(hex: HexCard, attacker: Card, defender: Card) -> bool:
	print(hex.card_name + " triggers!")
	last_hex_resolution_text = ""
	if hex != null and hex.is_prepared and not activate_prepared_card(hex, hex.card_owner):
		last_hex_resolution_text = get_activation_mana_unavailable_text(hex) if has_insufficient_activation_mana(hex, true, hex.card_owner) else "Cannot afford %s!" % hex.card_name
		return false
	prepared_hexes.erase(hex)
	for affected_card in hex.get_affected_cards(attacker, defender):
		if is_guardian_protected(affected_card, hex):
			var target_name := affected_card.get_target_log_display_name(get_feedback_viewer())
			last_hex_resolution_text = "%s triggered, but Guardian protected %s." % [hex.card_name, target_name]
			hex.on_immune_activate(self, attacker, defender)
			return true
		if _is_hex_immune(affected_card, hex):
			print(hex.card_name + " fizzles against " + affected_card.card_name + " due to hex immunity.")
			last_hex_resolution_text = "%s triggered, but %s was immune to hexes." % [hex.card_name, affected_card.card_name]
			hex.on_immune_activate(self, attacker, defender)
			return true
	hex.on_activate(self, attacker, defender)
	return true

func check_and_trigger_hexes(_attacker: Card = null, _defender: Card = null) -> void:
	pass

func player_chooses_draw() -> void:
	if is_game_over:
		return
	if not is_player_in_upkeep_window(current_player):
		return
	_begin_turn_upkeep()
	current_player.draw_card()
	_resolve_turn_upkeep()

func player_chooses_mana() -> void:
	if is_game_over:
		return
	if not is_player_in_upkeep_window(current_player):
		return
	_begin_turn_upkeep()
	_gain_upkeep_choice_mana(get_base_upkeep_mana_gain())
	_resolve_turn_upkeep()

func _gain_upkeep_choice_mana(amount: int) -> void:
	if amount <= 0 or current_player == null:
		return
	var effective_amount := get_effective_upkeep_mana_gain(amount, current_player)
	if effective_amount <= 0:
		return
	current_player.gain_mana(effective_amount)

func get_upkeep_choice_feedback(choice: String) -> String:
	match choice:
		"draw":
			return "Drew a card."
		"mana":
			var mana_gain := get_effective_upkeep_mana_gain(get_base_upkeep_mana_gain(), current_player)
			return "No upkeep mana gained." if mana_gain <= 0 else "Gained %d mana." % mana_gain
		"skip":
			return "Skipped upkeep choice."
	return ""

func is_first_game_turn() -> bool:
	return turn_number == 1

# Fatigue is an unavoidable upkeep penalty that kicks in deep into long games.
# Turn 98 costs 7 followers; every 7 more turns the cost grows by another 7.
func is_fatigue_active(turn: int = -1) -> bool:
	var target_turn := turn_number if turn < 0 else turn
	return target_turn >= FATIGUE_START_TURN

func get_fatigue_follower_loss(turn: int = -1) -> int:
	var target_turn := turn_number if turn < 0 else turn
	if target_turn < FATIGUE_START_TURN:
		return 0
	var escalation_steps := round_down_divide(target_turn - FATIGUE_START_TURN, FATIGUE_ESCALATION_TURNS)
	return FATIGUE_INITIAL_FOLLOWER_LOSS + escalation_steps * FATIGUE_ESCALATION_STEP

func get_base_upkeep_draw_mana_gain() -> int:
	return UPKEEP_DRAW_MANA_GAIN

func get_base_upkeep_mana_gain() -> int:
	return UPKEEP_MANA_GAIN

func get_automatic_upkeep_mana_gain(player: Player = null, turn: int = -1) -> int:
	if not upkeep_mana_enabled:
		return 0
	var target_player := player if player != null else current_player
	var target_turn := turn_number if turn < 0 else turn
	if target_turn == 1 or is_player_under_god_death(target_player):
		return 0
	return UPKEEP_AUTOMATIC_MANA_GAIN

func get_effective_upkeep_mana_gain(base_amount: int, _player: Player = null) -> int:
	# Automatic mana is already granted at upkeep entry. Choices have no God Death penalty.
	if not upkeep_mana_enabled:
		return 0
	return maxi(base_amount, 0)

func player_chooses_upkeep_only() -> void:
	if is_game_over:
		return
	if not is_player_in_upkeep_window(current_player):
		return
	_resolve_turn_upkeep()

func add_temporary_summon_cost_modifier(
	player: Player,
	amount: int,
	source: Card = null,
	excluded_card: Card = null
) -> void:
	if player == null or amount == 0:
		return
	var excluded_cards: Array[Card] = []
	if excluded_card != null:
		excluded_cards.append(excluded_card)
	_temporary_summon_cost_modifiers.append({
		"player": player,
		"amount": amount,
		"source": source,
		"excluded_cards": excluded_cards,
		"turn_number": turn_number,
	})

func card_uses_summon_cost_rules(card: Card) -> bool:
	if card == null:
		return false
	if card.card_type == Card.CardType.CREATURE:
		return not card.is_god
	return card.card_type == Card.CardType.STRUCTURE

func get_card_summon_mana_cost(
	player: Player,
	card: Card,
	summon_source: Card = null,
	ignore_base_cost: bool = false
) -> int:
	if card == null:
		return 0
	var total_cost := 0 if ignore_base_cost else card.mana_cost
	return card.get_adjusted_mana_cost(
		total_cost,
		Card.COST_KIND_CREATURE_SUMMON,
		self,
		{"player": player, "summon_source": summon_source}
	)

func get_card_play_mana_cost(
	player: Player,
	card: Card,
	prepared: bool = false
) -> int:
	if card == null:
		return 0
	if card_uses_summon_cost_rules(card):
		return get_card_summon_mana_cost(player, card)
	return card.get_adjusted_mana_cost(
		card.mana_cost,
		Card.COST_KIND_HAND_PLAY,
		self,
		{"player": player, "prepared": prepared}
	)

func get_prepared_card_activation_mana_cost(player: Player, card: Card) -> int:
	if player == null or card == null:
		return 0
	return get_card_play_mana_cost(player, card, true)

func can_pay_prepared_card_activation_cost(card: Card, player: Player = null) -> bool:
	if card == null or card.is_activation_locked(self):
		return false
	if not card.is_prepared:
		return false
	if card.current_zone == null or not card.current_zone.is_board_zone():
		return false
	var paying_player := player if player != null else card.card_owner
	if paying_player == null:
		return false
	var mana_required := get_prepared_card_activation_mana_cost(paying_player, card)
	return card.can_pay_costs_with_mana_cost(paying_player, mana_required)

func activate_prepared_card(card: Card, player: Player = null) -> bool:
	if card == null or card.is_activation_locked(self):
		return false
	if not card.is_prepared:
		return false
	if card.current_zone == null or not card.current_zone.is_board_zone():
		return false
	var paying_player := player if player != null else card.card_owner
	if paying_player == null:
		return false
	var mana_required := get_prepared_card_activation_mana_cost(paying_player, card)
	if not card.pay_costs_with_mana_cost(paying_player, mana_required, self):
		return false
	if not card_uses_summon_cost_rules(card) and mana_required < card.mana_cost:
		claim_cost_adjustments(
			card,
			card.mana_cost,
			Card.COST_KIND_HAND_PLAY,
			{"player": paying_player, "prepared": true}
		)
	prepared_hexes.erase(card)
	prepared_charms.erase(card)
	card.is_prepared = false
	card.reveal(self)
	if card is HexCard:
		notify_hex_played(paying_player, card)
	return true

func get_additional_summon_mana_cost(player: Player, creature: Card, summon_source: Card = null) -> int:
	if player == null or creature == null:
		return 0
	return maxi(0, get_total_cost_adjustment(
		creature,
		creature.mana_cost,
		Card.COST_KIND_CREATURE_SUMMON,
		{"player": player, "summon_source": summon_source}
	))

func get_creature_summon_mana_cost(
	player: Player,
	creature: Card,
	summon_source: Card = null,
	ignore_base_cost: bool = false
) -> int:
	if creature == null:
		return 0
	return get_card_summon_mana_cost(player, creature, summon_source, ignore_base_cost)

func can_pay_creature_summon_cost(
	player: Player,
	creature: Card,
	summon_source: Card = null,
	pay_normal_summon_costs: bool = true
) -> bool:
	if player == null or creature == null:
		return false
	var mana_required := get_creature_summon_mana_cost(
		player,
		creature,
		summon_source,
		not pay_normal_summon_costs
	)
	if pay_normal_summon_costs:
		return creature.can_pay_costs_with_mana_cost(player, mana_required)
	return player.mana >= mana_required

func can_play_card(player: Player, card: Card, target_zone: Zone) -> bool:
	return get_play_card_failure_reason(player, card, target_zone).is_empty()

func get_play_card_failure_reason(player: Player, card: Card, target_zone: Zone) -> String:
	_prune_stale_stack_actions()
	if is_game_over:
		return "The game is already over."
	if player == null:
		return "No acting player was provided."
	if card == null:
		return "The selected card was not found."
	if player == current_player and not has_resolved_turn_upkeep():
		return "Resolve upkeep before taking other actions."
	if card.card_type == Card.CardType.CREATURE and target_zone != null and target_zone.zone_type == Zone.ZoneType.FRONTLINE and creature_summons_require_reserve():
		return "Heavy Snow requires creatures to be summoned on the reserve line."
	if card.card_type == Card.CardType.SPELL and card.current_zone == player.hand_zone and spells_must_be_prepared():
		return "Drought prevents spells from being cast from hand."
	if card.is_magical_card() and card.is_activation_locked(self):
		return card.card_name + " cannot be activated right now."
	var card_failure_reason := ""
	if card.has_method("get_play_failure_reason"):
		card_failure_reason = str(card.call("get_play_failure_reason", self, player))
	if not card_failure_reason.is_empty():
		return card_failure_reason
	if not card.can_be_played(self, player):
		return card.card_name + " cannot be played right now."
	# Check if player can pay costs
	var mana_required := get_card_play_mana_cost(player, card, false)
	if not card.can_pay_costs_with_mana_cost(player, mana_required):
		print("Cannot afford card costs")
		return card.get_cost_payment_failure_reason(player, mana_required)

	# Speed 1 cards can only be played on your turn
	if card.get_effective_speed() == 1 and player != current_player:
		return "Speed 1 cards can only be played on your turn."

	# God and power cards go to special zones
	if card.is_god and target_zone != player.god_zone:
		return "Choose your God zone."
	if card.is_power and not card.is_god and target_zone not in player.power_zones:
		return "Choose one of your power zones."

	# Regular cards go to frontline or reserve
	if not card.is_god and not card.is_power:
		if target_zone != null:
			if target_zone not in player.frontline_zones and target_zone not in player.reserve_zones:
				return "Choose a frontline or reserve zone."

	# One creature summon per turn
	if card.card_type == Card.CardType.CREATURE and player == current_player:
		if player.has_summoned_this_turn and not _can_use_extra_normal_summon(player, card, target_zone):
			return "You have already used your normal summon for this turn."

	# One structure summon per turn
	if card.card_type == Card.CardType.STRUCTURE and player == current_player:
		if player.has_summoned_structure_this_turn:
			return "You have already summoned a structure this turn."

	# Equipment zone rules: unequipped equipment cannot share a zone with anything else.
	if target_zone != null and target_zone.is_board_zone():
		var unequipped_in_zone := target_zone.get_equipment()
		if card.card_type == Card.CardType.EQUIPMENT:
			# Equipment can only be played to an empty zone or a zone with exactly one creature (auto-equip)
			var has_unequipped := unequipped_in_zone.size() > 0
			var creature_in_zone := target_zone.get_creature()
			if has_unequipped:
				print("Cannot play equipment: zone already has unequipped equipment")
				return "Cannot play equipment: zone already has unequipped equipment"
			if target_zone.cards.size() > 0 and creature_in_zone == null:
				print("Cannot play equipment: zone occupied by a non-creature card")
				return "Cannot play equipment: zone occupied by a non-creature card"
			if creature_in_zone != null and not card.can_equip_to(creature_in_zone):
				print("Cannot play equipment: target creature is not a valid bearer")
				return "Cannot play equipment: target creature is not a valid bearer"
		else:
			# Non-equipment cards cannot enter a zone containing unequipped equipment
			if unequipped_in_zone.size() > 0:
				print("Cannot play card: zone contains unequipped equipment")
				return "Cannot play card: zone contains unequipped equipment"

	return ""

func get_prepare_card_failure_reason(player: Player, card: Card, target_zone: Zone, ignore_stack_window: bool = false) -> String:
	_prune_stale_stack_actions()
	if is_game_over:
		return "The game is already over."
	if player == null:
		return "No acting player was provided."
	if card == null:
		return "The selected card was not found."
	if not ignore_stack_window and not action_stack.is_empty():
		return "Cannot prepare cards while another action is resolving."
	if player == current_player and not has_resolved_turn_upkeep():
		return "Resolve upkeep before taking other actions."
	if card.card_type not in [Card.CardType.SPELL, Card.CardType.HEX, Card.CardType.CHARM]:
		return "%s cannot be prepared." % card.card_name
	var card_reason := card.get_prepare_failure_reason(self, player)
	if not card_reason.is_empty():
		return card_reason
	if target_zone == null or not target_zone.is_board_zone():
		return "Choose a friendly board zone."
	if target_zone.zone_owner != player:
		return "You can only prepare cards into your own zones."
	if target_zone not in player.frontline_zones and target_zone not in player.reserve_zones:
		return "Choose a frontline or reserve zone."
	if target_zone.cards.size() > 0:
		return "That zone is occupied."
	if target_zone.get_equipment().size() > 0:
		return "Cannot prepare card: zone contains unequipped equipment"
	return ""

func can_prepare_card(player: Player, card: Card, target_zone: Zone) -> bool:
	var failure_reason := get_prepare_card_failure_reason(player, card, target_zone)
	if not failure_reason.is_empty():
		if failure_reason == "Cannot prepare card: zone contains unequipped equipment":
			print(failure_reason)
		return false
	return true

func play_card(player: Player, card: Card, target_zone: Zone, prepared: bool = false) -> void:
	if is_game_over:
		return
	var can_place := can_prepare_card(player, card, target_zone) if prepared else can_play_card(player, card, target_zone)
	if can_place:
		var from_zone := card.current_zone
		var used_extra_normal_summon := (
			not prepared
			and card.card_type == Card.CardType.CREATURE
			and player == current_player
			and player.has_summoned_this_turn
			and _can_use_extra_normal_summon(player, card, target_zone)
		)
		var entered_field_face_up_from_hand := (
			from_zone == player.hand_zone
			and target_zone != null
			and target_zone.is_board_zone()
			and not prepared
		)

		if not prepared:
			# Prepared cards now pay when they activate, not when they are set.
			var mana_required := get_card_play_mana_cost(player, card, prepared)
			if not card.pay_costs_with_mana_cost(player, mana_required, self):
				print("Failed to pay costs")
				return
			if not card_uses_summon_cost_rules(card) and mana_required < card.mana_cost:
				claim_cost_adjustments(
					card,
					card.mana_cost,
					Card.COST_KIND_HAND_PLAY,
					{"player": player, "prepared": prepared}
				)
		
		card.is_prepared = prepared
		if prepared and card is SpellCard and spells_must_be_prepared():
			card.lock_activation_until_end_of_turn(turn_number, "Drought")
		card.is_face_down = prepared
		player.move_card(card, target_zone)

		# Auto-equip: if equipment is played to a zone with a creature, equip it
		if card.card_type == Card.CardType.EQUIPMENT:
			var creature_there := target_zone.get_creature()
			if creature_there != null:
				card.equip_to(creature_there)
				_maybe_apply_telchine_hand_weapon_imbue(player, from_zone, card, creature_there)
				print(card.card_name + " equipped to " + creature_there.card_name)
				if sfx_enabled:
					EquipmentEquipSoundPlayerScript.play_sound()
				note_ui_sound_cue("equipment_equip")

		# Mark summoned
		if card.card_type == Card.CardType.CREATURE:
			card.reset_creature_action_state()
			card.spend_creature_summon_actions()
			player.has_summoned_this_turn = true
			if used_extra_normal_summon:
				_consume_extra_normal_summon(player, card, target_zone)
			card.summoned_this_turn = true
			card.summoned_after_first_attack_this_turn = has_resolved_attack_this_turn
			# Apply any active god passives to the newly placed creature
			_apply_god_passives_to_card(player, card)
		elif card.card_type == Card.CardType.STRUCTURE and player == current_player and not prepared:
			player.has_summoned_structure_this_turn = true

		if target_zone != null and target_zone.is_board_zone() and card.card_type in [Card.CardType.CREATURE, Card.CardType.STRUCTURE]:
			_trigger_board_summon(card, player, from_zone, target_zone, null, card.is_face_down, card.is_stealth, entered_field_face_up_from_hand)
		
		# Hexes must be prepared
		if card.card_type == Card.CardType.HEX:
			if not prepared:
				print("Hexes must be prepared before use")
				return
			prepared_hexes[card] = turn_number
		elif card is CharmCard and prepared:
			prepared_charms[card] = turn_number
		
		# Handle spells - cast them after they're in the zone
		if card.card_type == Card.CardType.SPELL and not prepared:
			print("	Casting spell from zone...")
			if card is SpellCard:
				_notify_spell_played(player, card)
				card.on_play(self, null)
		
		if card.goes_to_graveyard_after_use() and not prepared:
			# Add to action stack or resolve immediately
			resolve_card_effect(card)

func play_creature_stealth(player: Player, card: Card, target_zone: Zone) -> void:
	if card.card_type == Card.CardType.CREATURE:
		summon_creature_by_effect(
			player,
			card,
			target_zone,
			Card.CreatureMode.DEFENSIVE,
			true,
			true,
			null,
			true,
			true,
			true
		)

func summon_structure_without_cost(
	player: Player,
	card: Card,
	target_zone: Zone
) -> bool:
	return summon_structure_by_effect(
		player,
		card,
		target_zone,
		null,
		false,
		true
	)

func summon_structure_by_effect(
	player: Player,
	card: Card,
	target_zone: Zone,
	summon_source: Card = null,
	pay_normal_summon_costs: bool = false,
	trigger_impact: bool = true
) -> bool:
	if is_game_over or player == null or card == null:
		return false
	if card.card_type != Card.CardType.STRUCTURE:
		return false
	if target_zone == null:
		return false
	if target_zone not in player.frontline_zones and target_zone not in player.reserve_zones:
		return false
	if not target_zone.cards.is_empty():
		return false

	var mana_required := get_card_summon_mana_cost(
		player,
		card,
		summon_source,
		not pay_normal_summon_costs
	)
	if pay_normal_summon_costs:
		if not card.pay_costs_with_mana_cost(player, mana_required, self):
			return false
	elif mana_required > 0 and not player.spend_mana(mana_required):
		return false

	var from_zone := card.current_zone
	player.move_card(card, target_zone)
	card.is_prepared = false
	card.is_face_down = false
	card.is_stealth = false
	_trigger_board_summon(card, player, from_zone, target_zone, summon_source, false, false, trigger_impact)
	return true

func summon_creature_without_cost(
	player: Player,
	card: Card,
	target_zone: Zone,
	mode: Card.CreatureMode = Card.CreatureMode.AGGRESSIVE,
	face_down: bool = false,
	stealth: bool = false
) -> bool:
	return summon_creature_by_effect(
		player,
		card,
		target_zone,
		mode,
		face_down,
		stealth,
		null,
		false,
		false,
		true
	)

func summon_creature_by_effect(
	player: Player,
	card: Card,
	target_zone: Zone,
	mode: Card.CreatureMode = Card.CreatureMode.AGGRESSIVE,
	face_down: bool = false,
	stealth: bool = false,
	summon_source: Card = null,
	pay_normal_summon_costs: bool = false,
	consume_turn_summon: bool = false,
	trigger_impact: bool = true,
	skip_mana_payment: bool = false,
	effect_mana_cost: int = -1
) -> bool:
	if is_game_over or player == null or card == null:
		return false
	if card.card_type != Card.CardType.CREATURE:
		return false
	if target_zone == null:
		return false
	if target_zone not in player.frontline_zones and target_zone not in player.reserve_zones:
		return false
	if target_zone.zone_type == Zone.ZoneType.FRONTLINE and creature_summons_require_reserve():
		return false
	if not target_zone.cards.is_empty():
		return false
	var using_extra_normal_summon := false
	if player == current_player and consume_turn_summon and player.has_summoned_this_turn:
		if _can_use_extra_normal_summon(player, card, target_zone):
			using_extra_normal_summon = true
		else:
			return false
	var mana_required := effect_mana_cost
	if pay_normal_summon_costs or mana_required < 0:
		mana_required = get_creature_summon_mana_cost(player, card, summon_source, not pay_normal_summon_costs)
	if pay_normal_summon_costs:
		if not card.can_pay_costs_with_mana_cost(player, mana_required) \
				or not card.pay_costs_with_mana_cost(player, mana_required, self):
			return false
	else:
		if player.mana < mana_required:
			return false
		if not skip_mana_payment and mana_required > 0 and not player.spend_mana(mana_required):
			return false

	var from_zone := card.current_zone
	player.move_card(card, target_zone)
	card.is_prepared = false
	var forced_aggressive_summon := _any_active_structure_forces_aggressive_summon()
	if forced_aggressive_summon:
		face_down = false
		stealth = false
	card.is_face_down = face_down
	card.is_stealth = stealth
	var resolved_mode: Card.CreatureMode = mode
	if face_down:
		resolved_mode = Card.CreatureMode.DEFENSIVE
	if resolved_mode == Card.CreatureMode.AGGRESSIVE and _any_active_structure_forces_defensive_summon():
		resolved_mode = Card.CreatureMode.DEFENSIVE
	if forced_aggressive_summon:
		resolved_mode = Card.CreatureMode.AGGRESSIVE
	card.creature_mode = resolved_mode
	card.reset_creature_action_state()
	if consume_turn_summon:
		card.spend_creature_summon_actions(stealth)
	card.summoned_this_turn = true
	card.summoned_after_first_attack_this_turn = has_resolved_attack_this_turn
	if consume_turn_summon:
		player.has_summoned_this_turn = true
		if using_extra_normal_summon:
			_consume_extra_normal_summon(player, card, target_zone)

	if not face_down:
		card.wake_up()

	_apply_god_passives_to_card(player, card)

	_trigger_board_summon(card, player, from_zone, target_zone, summon_source, face_down, stealth, trigger_impact)
	return true

func _trigger_board_summon(
	card: Card,
	player: Player,
	from_zone: Zone,
	target_zone: Zone,
	summon_source: Card = null,
	face_down: bool = false,
	stealth: bool = false,
	trigger_impact: bool = true
) -> void:
	if card == null or player == null or target_zone == null:
		return
	if not is_instance_valid(card) or not is_instance_valid(player) or not is_instance_valid(target_zone):
		return
	# Movement callbacks run before some summon paths set the final stance.
	# Refresh continuous Weather Sleep after that setup, before summon abilities.
	if card.card_type == Card.CardType.CREATURE:
		for weather in get_field_cards(null, false):
			if weather is HeavySnow:
				weather.refresh_creature_sleep(card)
	if card.card_type == Card.CardType.STRUCTURE and not face_down and not stealth and not card.is_face_down:
		if sfx_enabled:
			StructureBuildSoundPlayerScript.play_sound()
		note_ui_sound_cue("structure_build")
	if card.has_method("on_summon"):
		card.on_summon(self)
	var should_trigger_impact := not face_down \
		and trigger_impact \
		and _should_trigger_summon_impact(card, from_zone, summon_source) \
		and not card.non_passive_abilities_suppressed()
	if should_trigger_impact and card.has_method("on_impact"):
		card.on_impact(self)
	card_summoned.emit(player, card, from_zone, target_zone, summon_source, face_down, stealth)
	_notify_powers_of_creature_summon(player, card, from_zone, target_zone, summon_source, face_down, stealth)

func _should_trigger_summon_impact(card: Card, from_zone: Zone, summon_source: Card) -> bool:
	if card == null:
		return false
	if card.has_method("should_trigger_impact_from_zone"):
		if card.should_trigger_impact_from_zone(from_zone):
			return true
	elif from_zone != null and from_zone.zone_type == Zone.ZoneType.HAND:
		return true
	return _is_active_god_manifestation_summon(card, summon_source)

func _is_active_god_manifestation_summon(card: Card, summon_source: Card) -> bool:
	var active_god := card as ActiveGodCard
	if active_god == null or summon_source == null:
		return false
	if summon_source.card_name == "Take the Field":
		return true
	var normal_god := summon_source as GodCard
	return normal_god != null and normal_god.is_own_active_god_card(active_god)

func prepare_card(player: Player, card: Card, target_zone: Zone) -> void:
	play_card(player, card, target_zone, true)

func reveal_prepared_card(card: Card) -> void:
	if card.is_prepared:
		card.reveal(self)
		if card.card_type == Card.CardType.HEX and card in prepared_hexes:
			card.is_prepared = false

func resolve_card_effect(card: Card) -> void:
	# Card-specific effects would be implemented here
	if card.goes_to_graveyard_after_use():
		# *** CHANGE: Use hook helper for destruction ***
		_send_to_graveyard_with_hook(card)

func spells_must_be_prepared() -> bool:
	for player in players:
		for zone in player.frontline_zones + player.reserve_zones:
			for card in zone.cards:
				if card == null:
					continue
				if not (card is SpellCard):
					continue
				if card.card_name != "Drought":
					continue
				if card.is_face_down or card.abilities_suppressed():
					continue
				return true
	return false

func creature_summons_require_reserve(removed: Array = []) -> bool:
	for card in get_field_cards(null, false):
		if card not in removed and card is HeavySnow and card.current_zone != null and card.current_zone.is_board_zone() and not card.is_face_down and not card.abilities_suppressed():
			return true
	return false

func is_first_turn_attack_blocked_by_weather(creature: Card, projecting_summon: bool = false, removed: Array = []) -> bool:
	# Heavy Snow no longer imposes a summon-turn attack restriction. For bot
	# forecasts only, predict the normal Sleep that eligible new creatures gain.
	if not projecting_summon or creature == null:
		return false
	for card in get_field_cards():
		if card in removed or not (card is HeavySnow) or card.is_face_down or card.abilities_suppressed():
			continue
		if card.affects_creature(creature):
			return true
	return false

func get_creature_action_mana_cost(creature: Card, _action_name: String = "") -> int:
	if creature == null:
		return 0
	var total_cost := 0
	for player in players:
		if player == null:
			continue
		for zone in player.frontline_zones + player.reserve_zones + player.power_zones:
			if zone == null:
				continue
			for zone_card in zone.cards:
				if not (zone_card is PermanentHexCard):
					continue
				var binding_hex := zone_card as PermanentHexCard
				if binding_hex == null or binding_hex.attached_target != creature:
					continue
				if zone_card.has_method("get_creature_action_tax_amount"):
					total_cost += int(zone_card.get_creature_action_tax_amount(creature, self))
	return maxi(0, total_cost)

func can_pay_creature_action_mana_cost(creature: Card, action_name: String = "") -> bool:
	var cost := get_creature_action_mana_cost(creature, action_name)
	if cost <= 0:
		return true
	var controller := creature.get_controller()
	return controller != null and controller.mana >= cost

func pay_creature_action_mana_cost(creature: Card, action_name: String = "") -> bool:
	var cost := get_creature_action_mana_cost(creature, action_name)
	if cost <= 0:
		return true
	var controller := creature.get_controller()
	if controller == null or not controller.spend_mana(cost):
		return false
	var viewer := get_feedback_viewer()
	var action_label := action_name if action_name != "" else "act"
	note_player_feedback("%s pays %d mana for %s to %s." % [
		controller.player_name,
		cost,
		creature.get_target_log_display_name(viewer),
		action_label
	])
	return true

func creature_move(creature: Card, target_zone: Zone) -> bool:
	if is_game_over:
		return false
	if creature.card_type != Card.CardType.CREATURE:
		return false
	
	if not creature.get_status_effect("cannot_move").is_empty():
		return false
	
	if creature.is_paralyzed():
		return false
	
	if not creature.can_take_minor_creature_action():
		return false

	var current_zone = creature.current_zone
	var controller := creature.get_controller()
	if controller == null:
		return false
	var adjacent_zones = controller.get_adjacent_zones(current_zone)

	if target_zone in adjacent_zones:
		if target_zone.get_equipment().size() > 0:
			print("Cannot move: zone contains unequipped equipment")
			return false
		if not can_pay_creature_action_mana_cost(creature, "move"):
			return false
		if not pay_creature_action_mana_cost(creature, "move"):
			return false
		creature.reveal_from_stealth(self)
		creature.card_owner.move_card(creature, target_zone)
		creature.spend_minor_creature_action(true)
		return true
	
	return false

func creature_change_mode(creature: Card, target_mode = -1) -> bool:
	if is_game_over:
		return false
	if creature.card_type != Card.CardType.CREATURE:
		return false
	
	if creature.is_sleeping or creature.is_paralyzed():
		return false
	
	if not creature.can_take_minor_creature_action():
		return false
	if not can_pay_creature_action_mana_cost(creature, "change stance"):
		return false
	if not pay_creature_action_mana_cost(creature, "change stance"):
		return false
	
	var requested_mode := int(target_mode)
	var old_mode: Card.CreatureMode = creature.creature_mode
	creature.reveal_from_stealth(self)
	if requested_mode == Card.CreatureMode.AGGRESSIVE or requested_mode == Card.CreatureMode.DEFENSIVE:
		creature.creature_mode = int(requested_mode) as Card.CreatureMode
	elif creature.creature_mode == Card.CreatureMode.AGGRESSIVE:
		creature.creature_mode = Card.CreatureMode.DEFENSIVE
	else:
		creature.creature_mode = Card.CreatureMode.AGGRESSIVE

	creature.spend_minor_creature_action()
	notify_creature_stance_changed(creature, old_mode)
	return true

func equip_card(equipment: Card, creature: Card) -> bool:
	if is_game_over:
		return false
	if equipment.card_type != Card.CardType.EQUIPMENT:
		return false
	
	if creature == null or not equipment.can_equip_to(creature):
		return false
	
	if not creature.can_take_major_creature_action():
		return false
	if not can_pay_creature_action_mana_cost(creature, "equip"):
		return false
	
	if equipment.current_zone != creature.current_zone:
		return false
	
	if not pay_creature_action_mana_cost(creature, "equip"):
		return false
	equipment.equip_to(creature)
	creature.spend_major_creature_action()
	if sfx_enabled:
		EquipmentEquipSoundPlayerScript.play_sound()
	note_ui_sound_cue("equipment_equip")
	return true

func _maybe_apply_telchine_hand_weapon_imbue(player: Player, from_zone: Zone, equipment: Card, _creature: Card) -> void:
	if player == null or equipment == null or from_zone != player.hand_zone:
		return
	if equipment.card_type != Card.CardType.EQUIPMENT or not equipment.has_type("Weapon"):
		return
	var source := _get_active_telchine_apprentice(player)
	if source == null:
		return
	if equipment.has_method("apply_telchine_apprentice_imbue"):
		equipment.apply_telchine_apprentice_imbue(source, player)

func _get_active_telchine_apprentice(player: Player) -> Card:
	if player == null:
		return null
	for zone in player.frontline_zones + player.reserve_zones:
		for card in zone.cards:
			if card == null:
				continue
			if card.card_type != Card.CardType.CREATURE:
				continue
			if card.card_name != "Telchine Apprentice":
				continue
			if card.abilities_suppressed() or card.is_face_down or card.is_stealth or card.is_prepared:
				continue
			return card
	return null

# Returns all board zones reachable by a creature:
# - own adjacent/diagonal zones (same player's board)
# - opposing frontline zones at same or ±1 column index (if creature is in frontline)
func get_reachable_board_zones(creature: Card) -> Array[Zone]:
	var creature_zone := creature.current_zone
	if creature_zone == null or not creature_zone.is_board_zone():
		return []
	var controller := creature.get_controller()
	if controller == null:
		return []
	var reachable: Array[Zone] = controller.get_adjacent_zones(creature_zone)
	# Cross-board reach: frontline creature can reach opposing frontline at ±1 column
	if creature_zone.zone_type == Zone.ZoneType.FRONTLINE:
		var opponent := get_opponent(controller)
		if opponent != null:
			var ci := creature_zone.zone_index
			for di in [-1, 0, 1]:
				var ti: int = ci + di
				if ti >= 0 and ti < opponent.frontline_zones.size():
					reachable.append(opponent.frontline_zones[ti])
	return reachable

func get_equipment_pickup_action_cost_kind(creature: Card, equipment: Card, is_enemy: bool) -> String:
	if equipment != null \
			and not equipment.abilities_suppressed() \
			and equipment.has_method("can_pick_up_as_free_action") \
			and equipment.can_pick_up_as_free_action(creature, turn_number):
		return Card.ACTION_COST_NONE
	if not is_enemy:
		return Card.ACTION_COST_MINOR
	return Card.ACTION_COST_MAJOR

# Creature picks up (equips) an unequipped equipment card from an adjacent/diagonal zone.
# Own equipment: no intercept. Enemy equipment: subject to intercept.
# Returns false if the action is blocked or invalid.
func creature_pick_up_equipment(creature: Card, equipment: Card) -> bool:
	if is_game_over:
		return false
	if creature == null or not creature.can_receive_equipment():
		return false
	if equipment.card_type != Card.CardType.EQUIPMENT or equipment.equipped_on != null:
		return false
	if not equipment.can_equip_to(creature):
		return false
	var equip_zone := equipment.current_zone
	if equip_zone == null or not equip_zone.is_board_zone():
		return false
	var reachable := get_reachable_board_zones(creature)
	var controller := creature.get_controller()
	if controller == null:
		return false
	var is_enemy := equip_zone.zone_owner != controller
	var in_range := equip_zone in reachable
	var action_cost_kind := get_equipment_pickup_action_cost_kind(creature, equipment, is_enemy)
	if action_cost_kind == Card.ACTION_COST_MAJOR:
		if not creature.can_take_major_creature_action():
			return false
	elif action_cost_kind == Card.ACTION_COST_MINOR and not creature.can_take_minor_creature_action():
		return false
	if not can_pay_creature_action_mana_cost(creature, "pick up equipment"):
		return false
	# Must be in frontline to act on out-of-range enemy equipment
	if is_enemy and not in_range and creature.current_zone.zone_type != Zone.ZoneType.FRONTLINE:
		return false
	if not pay_creature_action_mana_cost(creature, "pick up equipment"):
		return false
	if action_cost_kind == Card.ACTION_COST_MINOR:
		creature.spend_minor_creature_action()
	elif action_cost_kind == Card.ACTION_COST_MAJOR:
		creature.spend_major_creature_action()
	if is_enemy and equipment.has_method("request_self_steal_replacement_choice") and not equipment.abilities_suppressed():
		if equipment.request_self_steal_replacement_choice(self, creature):
			return true
	var picked_up := _complete_creature_pick_up_equipment(creature, equipment)
	if picked_up and action_cost_kind == Card.ACTION_COST_NONE and equipment.has_method("record_free_pickup"):
		equipment.record_free_pickup(turn_number)
	return picked_up

func creature_use_steed(creature: Card, steed: Card) -> bool:
	if is_game_over:
		return false
	if creature == null or steed == null:
		return false
	if creature.card_type != Card.CardType.CREATURE:
		return false
	if not creature.can_take_minor_creature_action():
		return false
	if not can_pay_creature_action_mana_cost(creature, "mount"):
		return false
	if not steed.has_method("can_be_used_as_steed_by") or not steed.can_be_used_as_steed_by(creature, self):
		return false

	var steed_zone := steed.current_zone
	if steed_zone == null or not steed_zone.is_board_zone():
		return false

	if not pay_creature_action_mana_cost(creature, "mount"):
		return false
	steed_zone.remove_card(steed)
	creature.current_zone.add_card(steed)
	if not steed.has_method("mount_to_creature") or not steed.mount_to_creature(creature):
		creature.current_zone.remove_card(steed)
		steed_zone.add_card(steed)
		return false

	creature.spend_minor_creature_action()
	print(creature.card_name + " mounts " + steed.card_name)
	return true

# Creature destroys an unequipped equipment card.
# Own or in-range enemy equipment: interceptable only if enemy.
# Out-of-range enemy equipment: interceptable.
func creature_destroy_equipment(creature: Card, equipment: Card) -> bool:
	if is_game_over:
		return false
	if creature.card_type != Card.CardType.CREATURE:
		return false
	if not creature.can_take_major_creature_action():
		return false
	if not can_pay_creature_action_mana_cost(creature, "destroy equipment"):
		return false
	if equipment.card_type != Card.CardType.EQUIPMENT or equipment.equipped_on != null:
		return false
	var equip_zone := equipment.current_zone
	if equip_zone == null or not equip_zone.is_board_zone():
		return false
	var reachable := get_reachable_board_zones(creature)
	var controller := creature.get_controller()
	if controller == null:
		return false
	var is_enemy := equip_zone.zone_owner != controller
	var in_range := equip_zone in reachable
	if is_enemy and not in_range and creature.current_zone.zone_type != Zone.ZoneType.FRONTLINE:
		return false
	if not pay_creature_action_mana_cost(creature, "destroy equipment"):
		return false
	creature.spend_major_creature_action()
	print(creature.card_name + " destroys " + equipment.card_name)
	if sfx_enabled:
		EquipmentBreakSoundPlayerScript.play_sound()
	note_ui_sound_cue("equipment_break")
	_send_to_graveyard_with_hook(equipment, false, true)
	return true

func get_equipment_action_failure_text(creature: Card, equipment: Card, action: String) -> String:
	if is_game_over:
		return "The game is already over."
	if creature == null or equipment == null:
		return "That equipment action is no longer valid."
	if creature.card_type != Card.CardType.CREATURE:
		return creature.card_name + " cannot use equipment."
	if equipment.card_type != Card.CardType.EQUIPMENT:
		return equipment.card_name + " is not equipment."

	match action:
		"pick_up", "steal":
			if not creature.can_receive_equipment():
				if creature.is_face_down or creature.is_stealth:
					return creature.card_name + " is hidden and cannot carry equipment."
				return creature.card_name + " cannot carry equipment right now."
			if equipment.equipped_on != null:
				return equipment.card_name + " is already equipped."
			var equip_zone := equipment.current_zone
			if equip_zone == null or not equip_zone.is_board_zone():
				return equipment.card_name + " is no longer on the field."
			if not equipment.can_equip_to(creature):
				if equipment.has_method("get_cannot_equip_reason"):
					var reason = str(equipment.get_cannot_equip_reason(creature)).strip_edges()
					if reason != "":
						return reason
				return equipment.card_name + " can't be equipped to " + creature.card_name + "."
			var reachable := get_reachable_board_zones(creature)
			var controller := creature.get_controller()
			if controller == null:
				return creature.card_name + " has no controller."
			var is_enemy := equip_zone.zone_owner != controller
			var in_range := equip_zone in reachable
			var action_cost_kind := get_equipment_pickup_action_cost_kind(creature, equipment, is_enemy)
			if action_cost_kind == Card.ACTION_COST_MINOR:
				if not creature.can_take_minor_creature_action():
					return creature.card_name + " cannot spend a minor action to pick up equipment."
			elif action_cost_kind == Card.ACTION_COST_MAJOR and not creature.can_take_major_creature_action():
				return creature.card_name + " cannot spend a major action to steal equipment."
			if is_enemy:
				if not in_range and creature.current_zone.zone_type != Zone.ZoneType.FRONTLINE:
					return creature.card_name + " must be on the frontline to steal that equipment from range."
			return creature.card_name + " failed to " + ("steal " if action == "steal" else "pick up ") + equipment.card_name + "."
		"destroy":
			if not creature.can_take_major_creature_action():
				return creature.card_name + " cannot spend a major action to destroy equipment."
			if equipment.equipped_on != null:
				return equipment.card_name + " is already equipped."
			var equip_zone := equipment.current_zone
			if equip_zone == null or not equip_zone.is_board_zone():
				return equipment.card_name + " is no longer on the field."
			var reachable := get_reachable_board_zones(creature)
			var controller := creature.get_controller()
			if controller == null:
				return creature.card_name + " has no controller."
			var is_enemy := equip_zone.zone_owner != controller
			var in_range := equip_zone in reachable
			if is_enemy and not in_range and creature.current_zone.zone_type != Zone.ZoneType.FRONTLINE:
				return creature.card_name + " must be on the frontline to destroy that equipment from range."
			return creature.card_name + " failed to destroy " + equipment.card_name + "."
	return creature.card_name + " failed to act on " + equipment.card_name + "."

func resolve_creature_equipment_action(actor: Card, target: Card, action: String) -> bool:
	if actor == null or target == null:
		return false
	if actor.has_method("resolve_equipment_action"):
		return actor.resolve_equipment_action(self, target, action)
	if target.has_method("can_be_used_as_steed_by"):
		return creature_use_steed(actor, target) if action == "pick_up" else false
	match action:
		"pick_up", "steal":
			return creature_pick_up_equipment(actor, target)
		"destroy":
			return creature_destroy_equipment(actor, target)
	return false

func _complete_creature_pick_up_equipment(creature: Card, equipment: Card) -> bool:
	if creature == null or equipment == null:
		return false
	if not creature.can_receive_equipment():
		return false
	if creature.current_zone == null or not creature.current_zone.is_board_zone():
		return false
	if equipment.card_type != Card.CardType.EQUIPMENT or equipment.equipped_on != null:
		return false
	var equip_zone := equipment.current_zone
	if equip_zone == null or not equip_zone.is_board_zone():
		return false
	if not equipment.can_equip_to(creature):
		return false
	equip_zone.remove_card(equipment)
	creature.current_zone.add_card(equipment)
	equipment.equip_to(creature)
	print(creature.card_name + " picks up " + equipment.card_name)
	if sfx_enabled:
		EquipmentEquipSoundPlayerScript.play_sound()
	note_ui_sound_cue("equipment_equip")
	return true

func creature_attack(attacker: Card, target) -> void:
	if is_game_over:
		return
	# This function is now mostly for AI use or direct attacks
	# Player attacks go through the UI intercept system
	if attacker.card_type != Card.CardType.CREATURE:
		return
	var attacker_controller := attacker.get_controller()
	if attacker_controller == null:
		return
	var ignores_attack_prevention := attacker.cannot_be_prevented_from_attacking()
	if not ignores_attack_prevention and is_first_turn_attack_blocked_by_weather(attacker):
		note_player_feedback(attacker.card_name + " cannot attack this turn because Heavy Snow blocks creatures on the turn they enter play.")
		return
	if attacker.summoned_after_first_attack_this_turn:
		note_player_feedback(attacker.card_name + " cannot attack because it was summoned after your first attack resolved this turn.")
		return
	if not ignores_attack_prevention and attack_restrictions.has(attacker_controller):
		note_player_feedback(attacker_controller.player_name + " cannot attack for " + str(attack_restrictions[attacker_controller].turns) + " more turn(s).")
		return
	var cannot_attack_status := attacker.get_status_effect("cannot_attack")
	if not ignores_attack_prevention and not cannot_attack_status.is_empty():
		var source_name := str(cannot_attack_status.get("source", "an effect"))
		note_player_feedback(attacker.card_name + " cannot attack because of " + source_name + ".")
		return
	
	if attacker.is_paralyzed():
		note_player_feedback(attacker.card_name + " cannot attack because it is paralyzed.")
		return
	
	if not attacker.can_take_major_creature_action():
		note_player_feedback(attacker.card_name + " cannot attack because it has already used its major action this turn.")
		return
	
	if not attacker.can_attack_from_current_position(target):
		note_player_feedback(attacker.card_name + " cannot attack that target from its current row.")
		return

	if not attacker.is_in_attacking_stance():
		note_player_feedback(attacker.card_name + " must be face-up and Aggressive to attack.")
		return
	if not can_pay_creature_action_mana_cost(attacker, "attack"):
		note_player_feedback(attacker.card_name + " cannot attack because its controller cannot pay the action cost.")
		return
	if not pay_creature_action_mana_cost(attacker, "attack"):
		return

	var united_front_partner: Card = null
	if attacker.has_method("get_united_front_partner_for_attack"):
		united_front_partner = attacker.get_united_front_partner_for_attack(self)
	
	attacker.spend_attack_creature_action()
	attacker.mark_attacked_this_turn()
	if united_front_partner != null:
		united_front_partner.reveal_from_combat(self)
		united_front_partner.mark_combat_resilience_inferable()
		united_front_partner.spend_attack_creature_action()
		united_front_partner.mark_attacked_this_turn()
	
	var attack_resolved := false
	if target is Card:
		if united_front_partner != null:
			resolve_united_front_combat(attacker, united_front_partner, target, func():
				if attacker_controller == current_player:
					note_attack_resolved()
			)
			return
		else:
			resolve_combat(attacker, target)
		attack_resolved = true
	elif target is Player:
		resolve_followers_attack(_get_active_united_front_attackers(attacker, united_front_partner, target), target)
		attack_resolved = true
	if attack_resolved and (attacker_controller == current_player):
		note_attack_resolved()

func note_attack_resolved() -> void:
	# Finalized attacks count even when their combat or target fizzles.
	has_resolved_attack_this_turn = true

func resolve_followers_attack(attackers: Array[Card], defending_player: Player) -> int:
	if defending_player == null:
		return 0
	var active_attackers: Array[Card] = []
	for combatant in attackers:
		if _can_continue_declared_attack(combatant, defending_player):
			active_attackers.append(combatant)
	if active_attackers.is_empty():
		return 0
	if is_followers_attack_blocked_by_active_structure(active_attackers[0], defending_player, active_attackers.slice(1)):
		note_player_feedback("The attack on %s's followers was stopped by an active structure." % defending_player.player_name)
		return 0

	for combatant in active_attackers:
		combatant.reveal_from_combat(self)
		combatant.mark_combat_resilience_inferable()
	for combatant in active_attackers:
		_notify_attack_declared(combatant)

	var damage_target_player := defending_player
	if _temporary_combat_follower_damage_reversed:
		var attacker_controller := active_attackers[0].get_controller()
		if attacker_controller != null:
			damage_target_player = attacker_controller
	var combined_strength := 0
	var strength_terms := PackedStringArray()
	var halving_sources := PackedStringArray()
	for combatant in active_attackers:
		var strength := combatant.get_combat_strength()
		combined_strength += strength
		if active_attackers.size() > 1:
			strength_terms.append(_format_follower_damage_stat(strength, "STR", _follower_damage_card_label(combatant, active_attackers)))
		halving_sources.append_array(combatant.get_combat_follower_damage_halving_sources(true))
	var damage_basis := " + ".join(strength_terms) if strength_terms.size() > 1 else ""
	var converting_attacker := _get_combat_follower_conversion_source(active_attackers)
	var follower_damage := _apply_combat_follower_damage(
		converting_attacker, damage_target_player, combined_strength, halving_sources, damage_basis, active_attackers
	)

	if is_game_over:
		return follower_damage
	if active_attackers.size() >= 2:
		_notify_after_united_front_combat(active_attackers[0], active_attackers[1], null)
	else:
		_notify_after_combat(active_attackers[0], null)

	for combatant in active_attackers:
		_notify_opponent_attacks_followers(combatant, defending_player)
	_destroy_tokens_after_combat(active_attackers)

	_temporary_combat_follower_damage_reversed = false
	return follower_damage

func _notify_attack_declared(attacker: Card, target: Card = null) -> void:
	if attacker == null:
		return
	if attacker.has_method("on_attack") and not attacker.abilities_suppressed():
		attacker.on_attack(self, target)
	var strong_attack := attacker.get_effective_strength() > 25
	if sfx_enabled:
		AttackSoundPlayerScript.play_sound(strong_attack)
	note_ui_sound_cue("attack_strong" if strong_attack else "attack_quick")

func _notify_opponent_attacks_followers(attacker: Card, defending_player: Player) -> void:
	if attacker == null or defending_player == null:
		return
	for zone in defending_player.frontline_zones + defending_player.reserve_zones:
		for card in zone.cards:
			if card != null and card.has_method("on_opponent_attacks_followers") \
					and not card.abilities_suppressed():
				card.on_opponent_attacks_followers(self, attacker)

func _can_intercept_followers(defender: Card, attacker: Card) -> bool:
	if defender == null or attacker == null:
		return false
	if defender.card_type != Card.CardType.CREATURE:
		return false
	if defender.is_sleeping:
		return false
	if defender.is_paralyzed():
		return false
	if not defender.get_status_effect("cannot_intercept").is_empty():
		return false
	var row_distance := -1
	if defender.current_zone != null:
		match defender.current_zone.zone_type:
			Zone.ZoneType.FRONTLINE:
				row_distance = 2
			Zone.ZoneType.RESERVE:
				row_distance = 1
	return can_intercept_attack(
		defender, attacker, defender.get_controller(), row_distance,
		defender.creature_mode, attacker.get_effective_speed()
	)

func can_intercept_attack(
	defender: Card,
	attacker: Card,
	protected_target,
	row_distance: int,
	mode: int,
	attack_speed: int,
	speed_delta: int = 0
) -> bool:
	if attacker.prevents_interception() or not can_interceptor_engage_attacker(defender, attacker):
		return false
	# Interception eligibility is shared by the manual/networked prompt path,
	# bot planning, and the automatic follower check, so status locks must be
	# enforced here rather than only in _can_intercept_followers.
	if defender.is_paralyzed() or not defender.get_status_effect("cannot_intercept").is_empty():
		return false
	var minimum_distance := 2 if mode == Card.CreatureMode.AGGRESSIVE else 1
	if row_distance < minimum_distance and not defender.has_reach(protected_target):
		return false
	var intercept_speed := defender.get_effective_speed(speed_delta)
	var intercept_speed_override: Variant = defender.get_intercept_speed_override(protected_target)
	if intercept_speed_override != null:
		intercept_speed = int(intercept_speed_override)
	# Hermes: your creatures cannot be intercepted by slower creatures. "Cannot"
	# wins, so this also shuts out Reach and the ignore-Speed intercepts.
	if intercept_speed < attack_speed and _player_has_active_hermes(attacker.get_controller()):
		return false
	# A face-up Defensive body steps in front of any attack. Stealth is face-down,
	# so a hidden body still has to match the attack's Speed.
	if mode == Card.CreatureMode.DEFENSIVE \
			and not (defender.is_face_down or defender.is_stealth or defender.is_prepared):
		return true
	return intercept_speed >= attack_speed \
		or defender.can_intercept_regardless_of_speed(protected_target) \
		or _giants_disdain_applies_to_interception(defender, attacker)

func _giants_disdain_applies_to_interception(interceptor: Card, attacker: Card) -> bool:
	return interceptor.has_type("Giant") \
		and not attacker.has_type("Giant") \
		and _has_giants_disdain(interceptor.get_controller())

func _player_has_active_hermes(player: Player) -> bool:
	if player == null or player.god_zone == null or player.god_zone.cards.is_empty():
		return false
	var god := player.god_zone.cards[0] as Hermes
	return god != null and not god.abilities_suppressed() and not god.is_face_down and not god.is_sleeping

func check_for_intercept(attacker: Card, defending_player: Player) -> Card:
	print("	Checking for intercepts...")
	for zone in defending_player.frontline_zones + defending_player.reserve_zones:
		for card in zone.cards:
			if _can_intercept_followers(card, attacker):
				print("	-> " + card.card_name + " intercepts!")
				return card
	print("	-> No intercepts, attacking followers directly")
	return null

func _loving_presence_stat_delta(card: Card, opponents: Array[Card]) -> int:
	var delta := 0
	for opponent in opponents:
		if _loving_presence_applies(opponent, card):
			delta -= AphroditeActive.LOVING_PRESENCE_PENALTY
	return delta

func _loving_presence_applies(source: Card, target: Card) -> bool:
	return source is AphroditeActive and is_card_on_field(source) and not source.abilities_suppressed() \
		and source.loving_presence_affects(self, target)

func _get_loving_presence_conversion(source: Card, target: Card, support: Card = null) -> Callable:
	if not _loving_presence_applies(source, target):
		source = support
	if not _loving_presence_applies(source, target):
		return Callable()
	var controller := source.get_controller()
	return func() -> bool:
		if not grant_control_of_creature(target, controller):
			return false
		_temporary_control_effects = _temporary_control_effects.filter(func(entry: Dictionary) -> bool:
			return entry.get("creature") != target
		)
		note_player_feedback("Loving Presence converted %s." % target.get_public_combat_log_display_name())
		return true

func _finish_combat_cleanup(defender: Card, continue_callback: Callable) -> void:
	_clear_combat_engagement_state(defender)
	_temporary_combat_follower_damage_reversed = false
	if continue_callback.is_valid():
		continue_callback.call()

func resolve_combat(attacker: Card, defender: Card, continue_callback: Callable = Callable()) -> bool:
	if attacker == null or defender == null:
		return false
	var ignore_targeting_limits := attacker.can_ignore_attack_targeting_restrictions(defender)
	if is_attack_blocked_by_active_structure(attacker, defender):
		print(attacker.card_name + " cannot engage " + defender.card_name + ".")
		_temporary_combat_follower_damage_reversed = false
		if continue_callback.is_valid():
			continue_callback.call()
		return false
	if not ignore_targeting_limits and attacker.has_method("can_engage") and not attacker.can_engage(defender):
		print(attacker.card_name + " cannot engage " + defender.card_name + ".")
		_temporary_combat_follower_damage_reversed = false
		if continue_callback.is_valid():
			continue_callback.call()
		return false
	if not ignore_targeting_limits and defender.has_method("can_be_engaged_by") and not defender.can_be_engaged_by(attacker):
		print(defender.card_name + " cannot be engaged by " + attacker.card_name + ".")
		if continue_callback.is_valid():
			continue_callback.call()
		return false
	_record_combat_participation(attacker, defender)
	_begin_declared_combat(attacker, defender)
	var attacker_controller := attacker.get_controller()
	var defender_controller := defender.get_controller()
	if attacker_controller == null or defender_controller == null:
		print("Combat aborted: missing controller for " + attacker.card_name + " vs " + defender.card_name + ".")
		_temporary_combat_follower_damage_reversed = false
		if continue_callback.is_valid():
			continue_callback.call()
		return false
	var finish := func() -> void:
		_notify_after_combat(attacker, defender)
		_destroy_tokens_after_combat([attacker, defender])
		_finish_combat_cleanup(defender, continue_callback)
	attacker.reveal_from_combat(self)
	attacker.mark_combat_resilience_inferable()
	defender.reveal_from_combat(self)
	defender.mark_combat_resilience_inferable()
	_notify_attack_declared(attacker, defender)
	if defender.is_god:
		# Gods cannot be targeted in combat — redirect to follower damage
		var god_damage_target := defender_controller
		if _temporary_combat_follower_damage_reversed:
			god_damage_target = attacker_controller
		var god_damage := _apply_combat_follower_damage(attacker, god_damage_target, attacker.get_combat_strength(), combat_follower_damage_halving_sources(attacker, defender))
		print(attacker.card_name + " attacks " + defender_controller.player_name + "'s followers for " + str(god_damage) + " (via god)!")
		finish.call()
		return true
	if defender.has_method("on_defend") and not defender.abilities_suppressed():
		defender.on_defend(self, attacker)
	var attacker_str := maxi(0, attacker.get_combat_strength() + _loving_presence_stat_delta(attacker, [defender]))

	print("=== COMBAT: " + attacker.card_name + " (STR:" + str(attacker_str) + ") vs " + defender.card_name + " ===")
	
	if defender.is_petrified() or defender.card_type == Card.CardType.STRUCTURE:
		var defender_res := defender.get_effective_resilience()
		print("	STR vs Structure RES: " + str(attacker_str) + " vs " + str(defender_res))
		if attacker_str > defender_res:
			print("	Structure destroyed!")
			_combat_kill(attacker, defender)
		finish.call()
		return true

	if defender.card_type == Card.CardType.CREATURE:
		var combatants: Array[Card] = [attacker, defender]
		var attacker_label := _follower_damage_card_label(attacker, combatants)
		var defender_label := _follower_damage_card_label(defender, combatants)
		if defender.creature_mode == Card.CreatureMode.AGGRESSIVE or (defender.creature_mode == Card.CreatureMode.DEFENSIVE and _has_ferocious_defence(defender.get_controller())):
			# Strength vs Strength — real stats determine who wins; disdain halves for damage only
			var defender_str_real: int = maxi(0, defender.get_combat_strength() + _loving_presence_stat_delta(defender, [attacker]))
			var defender_str_for_damage: int = _get_giants_disdain_damage_stat(defender, [attacker], defender_str_real)
			var attacker_str_for_damage: int = _get_giants_disdain_damage_stat(attacker, [defender], attacker_str)
			print("	STR vs STR: " + str(attacker_str) + " vs " + str(defender_str_real) + ((" (disdain→damage as %d)" % defender_str_for_damage) if defender_str_for_damage != defender_str_real else ""))

			if attacker_str > defender_str_real:
				var reversed_damaged_player := defender_controller
				if _temporary_combat_follower_damage_reversed:
					reversed_damaged_player = attacker_controller
				var diff := _apply_combat_follower_damage(
					attacker, reversed_damaged_player, attacker_str - defender_str_for_damage,
					combat_follower_damage_halving_sources(attacker, defender),
					"%s − %s" % [
						_format_follower_damage_stat(attacker_str, "STR", attacker_label),
						_format_strength_for_damage(defender_str_for_damage, defender_str_real, defender_label),
					],
					[],
					defender
				)
				print("	" + defender.card_name + " defeated! " + defender_controller.player_name + " loses " + str(diff) + " followers")
				_combat_kill(attacker, defender)
			elif defender_str_real > attacker_str:
				var reversed_damaged_player2 := attacker_controller
				if _temporary_combat_follower_damage_reversed:
					reversed_damaged_player2 = defender_controller
				var diff := _apply_combat_follower_damage(
					defender, reversed_damaged_player2, defender_str_real - attacker_str_for_damage,
					combat_follower_damage_halving_sources(attacker, defender, null, true),
					"%s − %s" % [
						_format_follower_damage_stat(defender_str_real, "STR", defender_label),
						_format_strength_for_damage(attacker_str_for_damage, attacker_str, attacker_label),
					],
					[],
					attacker
				)
				print("	" + attacker.card_name + " defeated! " + attacker_controller.player_name + " loses " + str(diff) + " followers")
				_combat_kill(defender, attacker)
			else:	# Tie — pre-compute routing before either card moves zones
				print("	Tie! Both creatures defeated")
				var void_attacker := _should_class_rend(defender, attacker)
				var void_defender := _should_class_rend(attacker, defender)
				var simultaneous_casualties := _get_simultaneous_combat_casualties(attacker, defender)
				var convert_defender := _get_loving_presence_conversion(attacker, defender)
				_combat_kill_routed(defender, attacker, void_attacker, _get_loving_presence_conversion(defender, attacker), simultaneous_casualties, defender_controller, attacker_controller)
				_combat_kill_routed(attacker, defender, void_defender, convert_defender, simultaneous_casualties, attacker_controller, defender_controller)
		else:	# Defensive stance - real RES determines kill; Giant's Disdain only reduces the opposing attack stat.
			var vs_defense_bonus := 0
			for equip in attacker.equipment:
				if equip is EquipmentCard:
					vs_defense_bonus += equip.get_bonus_strength_vs_defense(attacker)
			var attacker_str_vs_res: int = attacker_str + vs_defense_bonus
			var attacker_str_for_conversion: int = _get_giants_disdain_damage_stat(attacker, [defender], attacker_str) + vs_defense_bonus
			var defender_res_real: int = maxi(0, defender.get_effective_resilience() + _loving_presence_stat_delta(defender, [attacker]))
			print("\tSTR vs RES: " + str(attacker_str_vs_res) + " vs " + str(defender_res_real))

			if attacker_str_vs_res > defender_res_real:
				print("	" + defender.card_name + " defeated!")
				_combat_kill(attacker, defender)
			elif attacker_str_vs_res < defender_res_real:
				# Followers convert using the defender's full resilience, with Giant's Disdain reducing only the opposing attack stat.
				var from_player := attacker_controller
				var to_player := defender_controller
				if _temporary_combat_follower_damage_reversed:
					from_player = defender_controller
					to_player = attacker_controller
				var diff_damage: int = _convert_combat_follower_damage(
					from_player,
					to_player,
					maxi(0, defender_res_real - attacker_str_for_conversion),
					combat_follower_damage_halving_sources(attacker, defender, null, true),
					"%s − %s" % [
						_format_follower_damage_stat(defender_res_real, "RES", defender_label),
						_format_strength_for_damage(attacker_str_for_conversion, attacker_str_vs_res, attacker_label),
					],
					defender,
					attacker
				)
				var diff_gain: int = defender_res_real - attacker_str_vs_res
				print("	" + str(diff_damage) + " followers convert to " + defender_controller.player_name)
				if diff_gain != diff_damage:
					print("\t(disdain adjusted conversion from %d to %d)" % [diff_gain, diff_damage])
				if _ferocious_defence_triggers(defender, attacker_str_vs_res, defender_res_real):
					print("	Ferocious Defence! " + attacker.card_name + " defeated!")
					_combat_kill(defender, attacker)
			else:
				if _ferocious_defence_triggers(defender, attacker_str_vs_res, defender_res_real):
					print("	Exact match - no follower conversion")
					print("	Ferocious Defence! " + attacker.card_name + " defeated!")
					_combat_kill(defender, attacker)
				else:
					print("	Exact match - no effect")
	elif defender.card_type == Card.CardType.EQUIPMENT and defender.equipped_on == null:
		print("	Equipment destroyed!")
		_combat_kill(attacker, defender)
	finish.call()
	return true

func resolve_united_front_combat(
	attacker: Card,
	partner: Card,
	defender: Card,
	continue_callback: Callable = Callable()
) -> void:
	var active_attackers: Array[Card] = _get_active_united_front_attackers(attacker, partner, defender)
	if active_attackers.is_empty() or defender == null:
		if continue_callback.is_valid():
			continue_callback.call()
		return
	if active_attackers.size() == 1:
		resolve_combat(active_attackers[0], defender, continue_callback)
		return
	var primary: Card = active_attackers[0]
	var support: Card = active_attackers[1]
	var primary_controller := primary.get_controller()
	var support_controller := support.get_controller()
	if is_attack_blocked_by_active_structure(primary, defender, [support]):
		print(primary.card_name + " and " + support.card_name + " cannot engage " + defender.card_name + ".")
		if continue_callback.is_valid():
			continue_callback.call()
		return
	_record_combat_participation(primary, defender, support)
	_begin_declared_combat(primary, defender)
	_begin_declared_combat(support, defender)
	var attacker_controller := primary_controller
	var defender_controller := defender.get_controller()
	var attack_damage_recipient := attacker_controller if _temporary_combat_follower_damage_reversed else defender_controller
	var defense_damage_recipient := defender_controller if _temporary_combat_follower_damage_reversed else attacker_controller
	var finish := func() -> void:
		_notify_after_united_front_combat(attacker, partner, defender)
		_destroy_tokens_after_combat([primary, support, defender])
		_finish_combat_cleanup(defender, continue_callback)
	for combatant in active_attackers:
		combatant.reveal_from_combat(self)
		combatant.mark_combat_resilience_inferable()
	defender.reveal_from_combat(self)
	defender.mark_combat_resilience_inferable()
	for combatant in active_attackers:
		_notify_attack_declared(combatant, defender)
	if defender.has_method("on_defend") and not defender.abilities_suppressed():
		defender.on_defend(self, primary)
	var primary_strength := maxi(0, primary.get_combat_strength() + _loving_presence_stat_delta(primary, [defender]))
	var support_strength := maxi(0, support.get_combat_strength() + _loving_presence_stat_delta(support, [defender]))
	var combined_strength := primary_strength + support_strength
	var combatants: Array[Card] = [primary, support, defender]
	var primary_label := _follower_damage_card_label(primary, combatants)
	var support_label := _follower_damage_card_label(support, combatants)
	var defender_label := _follower_damage_card_label(defender, combatants)
	var combined_strength_text := "%s + %s" % [
		_format_follower_damage_stat(primary_strength, "STR", primary_label),
		_format_follower_damage_stat(support_strength, "STR", support_label),
	]

	if defender.is_god:
		var converting_attacker := _get_combat_follower_conversion_source(active_attackers)
		var god_damage := _apply_combat_follower_damage(
			converting_attacker, attack_damage_recipient, combined_strength,
			combat_follower_damage_halving_sources(primary, defender, support), combined_strength_text, active_attackers
		)
		print("%s and %s deal %d damage to %s's followers!" % [primary.card_name, support.card_name, god_damage, attack_damage_recipient.player_name])
		finish.call()
		return

	print("=== UNITED FRONT COMBAT: %s + %s (STR:%d) vs %s ===" % [primary.card_name, support.card_name, combined_strength, defender.card_name])

	if defender.is_petrified() or defender.card_type == Card.CardType.STRUCTURE:
		var defender_res := defender.get_effective_resilience()
		print("	STR vs Structure RES: %d vs %d" % [combined_strength, defender_res])
		if combined_strength > defender_res:
			print("	Structure destroyed!")
			_combat_kill_deferred(primary, defender, finish)
			return
		finish.call()
		return

	var both_attackers_defeated := false
	if defender.card_type == Card.CardType.CREATURE:
		var primary_str_for_damage := _get_giants_disdain_damage_stat(primary, [defender], primary_strength)
		var support_str_for_damage := _get_giants_disdain_damage_stat(support, [defender], support_strength)
		var combined_strength_for_damage := primary_str_for_damage + support_str_for_damage
		var combined_strength_for_damage_text := "%s + %s" % [
			_format_strength_for_damage(primary_str_for_damage, primary_strength, primary_label),
			_format_strength_for_damage(support_str_for_damage, support_strength, support_label),
		]
		if defender.creature_mode == Card.CreatureMode.AGGRESSIVE or (defender.creature_mode == Card.CreatureMode.DEFENSIVE and _has_ferocious_defence(defender.get_controller())):
			var defender_str_real: int = maxi(0, defender.get_combat_strength() + _loving_presence_stat_delta(defender, active_attackers))
			var defender_str_for_damage: int = _get_giants_disdain_damage_stat(defender, active_attackers, defender_str_real)
			print("	Combined STR vs STR: %d vs %d" % [combined_strength, defender_str_real])
			if combined_strength > defender_str_real:
				var converting_attacker := _get_combat_follower_conversion_source(active_attackers)
				var diff := _apply_combat_follower_damage(
					converting_attacker, attack_damage_recipient, combined_strength - defender_str_for_damage,
					combat_follower_damage_halving_sources(primary, defender, support),
					"(%s) − %s" % [
						combined_strength_text,
						_format_strength_for_damage(defender_str_for_damage, defender_str_real, defender_label),
					],
					active_attackers,
					defender
				)
				print("	%s defeated! %s loses %d followers" % [defender.card_name, attack_damage_recipient.player_name, diff])
				_combat_kill_deferred(primary, defender, finish, support)
				return
			elif defender_str_real > combined_strength:
				var diff := _apply_combat_follower_damage(
					defender, defense_damage_recipient, defender_str_real - combined_strength_for_damage,
					combat_follower_damage_halving_sources(primary, defender, support, true),
					"%s − (%s)" % [
						_format_follower_damage_stat(defender_str_real, "STR", defender_label),
						combined_strength_for_damage_text,
					],
					[],
					primary
				)
				print("	United Front loses! %s loses %d followers" % [defense_damage_recipient.player_name, diff])
				if is_warded_from_combat_destruction(primary, defender) or is_warded_from_combat_destruction(support, defender):
					note_player_feedback("United Front loses the clash.")
				else:
					note_player_feedback("United Front loses! Both attackers are defeated.")
				both_attackers_defeated = true
			else:
				print("	Tie! Both united attackers and the defender are defeated")
				var simultaneous_casualties := _get_simultaneous_combat_casualties(primary, defender, support)
				_combat_kill_sequence_deferred([
					{"killer": defender, "victim": primary, "do_void": _should_class_rend(defender, primary), "suppress_ally_kill_sources": simultaneous_casualties, "killer_controller": defender_controller, "victim_controller": primary_controller},
					{"killer": defender, "victim": support, "do_void": _should_class_rend(defender, support), "suppress_ally_kill_sources": simultaneous_casualties, "killer_controller": defender_controller, "victim_controller": support_controller},
					{"killer": primary, "support": support, "victim": defender, "do_void": _should_class_rend(primary, defender), "suppress_ally_kill_sources": simultaneous_casualties, "killer_controller": primary_controller, "victim_controller": defender_controller},
				], finish)
				return
		else:
			var vs_defense_bonus := 0
			var conversion_strength_text := combined_strength_for_damage_text
			for combatant in active_attackers:
				var equipment_bonus := 0
				for equip in combatant.equipment:
					if equip is EquipmentCard:
						equipment_bonus += equip.get_bonus_strength_vs_defense(combatant)
				vs_defense_bonus += equipment_bonus
				if equipment_bonus != 0:
					var equipment_label := "%s, equipment against Defensive stance" % _follower_damage_card_label(combatant, combatants)
					conversion_strength_text += " + " + _format_follower_damage_stat(equipment_bonus, "STR", equipment_label)
			var attacker_str_vs_res: int = combined_strength + vs_defense_bonus
			var attacker_str_for_conversion: int = combined_strength_for_damage + vs_defense_bonus
			var defender_res_real: int = maxi(0, defender.get_effective_resilience() + _loving_presence_stat_delta(defender, active_attackers))
			print("\tCombined STR vs RES: %d vs %d" % [attacker_str_vs_res, defender_res_real])
			if attacker_str_vs_res > defender_res_real:
				print("	%s defeated!" % defender.card_name)
				_combat_kill_deferred(primary, defender, finish, support)
				return
			elif attacker_str_vs_res < defender_res_real:
				var diff_damage: int = _convert_combat_follower_damage(
					defense_damage_recipient,
					attack_damage_recipient,
					maxi(0, defender_res_real - attacker_str_for_conversion),
					combat_follower_damage_halving_sources(primary, defender, support, true),
					"%s − (%s)" % [_format_follower_damage_stat(defender_res_real, "RES", defender_label), conversion_strength_text],
					defender,
					primary
				)
				print("	%d followers convert to %s" % [diff_damage, attack_damage_recipient.player_name])
				if _ferocious_defence_triggers(defender, attacker_str_vs_res, defender_res_real):
					print("	Ferocious Defence! United Front attackers defeated!")
					both_attackers_defeated = true
			else:
				if _ferocious_defence_triggers(defender, attacker_str_vs_res, defender_res_real):
					print("	Exact match - no follower conversion")
					print("	Ferocious Defence! United Front attackers defeated!")
					both_attackers_defeated = true
				else:
					print("	Exact match - no effect")
	elif defender.card_type == Card.CardType.EQUIPMENT and defender.equipped_on == null:
		print("	Equipment destroyed!")
		_combat_kill_deferred(primary, defender, finish)
		return
	if both_attackers_defeated:
		_combat_kill_sequence_deferred([
			{"killer": defender, "victim": primary, "do_void": _should_class_rend(defender, primary), "killer_controller": defender_controller, "victim_controller": primary_controller},
			{"killer": defender, "victim": support, "do_void": _should_class_rend(defender, support), "killer_controller": defender_controller, "victim_controller": support_controller},
		], finish)
		return
	finish.call()

func resolve_combat_with_continuation(
	attacker: Card,
	defender: Card,
	continue_callback: Callable = Callable(),
	interceptor_initiates: bool = false
) -> bool:
	if attacker == null or defender == null:
		return false
	if has_committed_combat_snapshot(attacker, defender):
		return _resolve_committed_combat_snapshot(attacker, defender, continue_callback)
	if interceptor_initiates:
		if defender.has_method("can_engage") and not defender.can_engage(attacker):
			print(defender.card_name + " cannot intercept " + attacker.card_name + ".")
			if continue_callback.is_valid():
				continue_callback.call()
			return false
		if attacker.has_method("can_be_engaged_by_interceptor") and not attacker.can_be_engaged_by_interceptor(defender):
			print(attacker.card_name + " cannot be intercepted by " + defender.card_name + ".")
			if continue_callback.is_valid():
				continue_callback.call()
			return false
	else:
		var ignore_targeting_limits := attacker.can_ignore_attack_targeting_restrictions(defender)
		if is_attack_blocked_by_active_structure(attacker, defender):
			print(attacker.card_name + " cannot engage " + defender.card_name + ".")
			if continue_callback.is_valid():
				continue_callback.call()
			return false
		if not ignore_targeting_limits and attacker.has_method("can_engage") and not attacker.can_engage(defender):
			print(attacker.card_name + " cannot engage " + defender.card_name + ".")
			if continue_callback.is_valid():
				continue_callback.call()
			return false
		if not ignore_targeting_limits and defender.has_method("can_be_engaged_by") and not defender.can_be_engaged_by(attacker):
			print(defender.card_name + " cannot be engaged by " + attacker.card_name + ".")
			if continue_callback.is_valid():
				continue_callback.call()
			return false
	_record_combat_participation(attacker, defender)
	_begin_declared_combat(attacker, defender)
	var attacker_controller := attacker.get_controller()
	var defender_controller := defender.get_controller()
	if attacker_controller == null or defender_controller == null:
		print("Combat aborted: missing controller for " + attacker.card_name + " vs " + defender.card_name + ".")
		_temporary_combat_follower_damage_reversed = false
		if continue_callback.is_valid():
			continue_callback.call()
		return false
	var finish := func() -> void:
		_notify_after_combat(attacker, defender)
		_destroy_tokens_after_combat([attacker, defender])
		_finish_combat_cleanup(defender, continue_callback)
	attacker.reveal_from_combat(self)
	attacker.mark_combat_resilience_inferable()
	defender.reveal_from_combat(self)
	defender.mark_combat_resilience_inferable()
	_notify_attack_declared(attacker, defender)
	if defender.is_god:
		var god_damage_target := defender_controller
		if _temporary_combat_follower_damage_reversed:
			god_damage_target = attacker_controller
		var god_damage := _apply_combat_follower_damage(attacker, god_damage_target, attacker.get_combat_strength(), combat_follower_damage_halving_sources(attacker, defender))
		print(attacker.card_name + " attacks " + defender_controller.player_name + "'s followers for " + str(god_damage) + " (via god)!")
		_notify_opponent_attacks_followers(attacker, defender_controller)
		finish.call()
		return true
	var continue_resolution := func() -> bool:
		var attack_damage_recipient := attacker_controller if _temporary_combat_follower_damage_reversed else defender_controller
		var defense_damage_recipient := defender_controller if _temporary_combat_follower_damage_reversed else attacker_controller
		if defender.has_method("on_defend") and not defender.abilities_suppressed():
			defender.on_defend(self, attacker)
		var attacker_str := maxi(0, attacker.get_combat_strength() + _loving_presence_stat_delta(attacker, [defender]))
		print("=== COMBAT: " + attacker.card_name + " (STR:" + str(attacker_str) + ") vs " + defender.card_name + " ===")
		if defender.is_petrified() or defender.card_type == Card.CardType.STRUCTURE:
			var defender_res := defender.get_effective_resilience()
			print("	STR vs Structure RES: " + str(attacker_str) + " vs " + str(defender_res))
			if attacker_str > defender_res:
				print("	Structure destroyed!")
				return _combat_kill_deferred(attacker, defender, finish)
			finish.call()
			return true
		if defender.card_type == Card.CardType.CREATURE:
			var combatants: Array[Card] = [attacker, defender]
			var attacker_label := _follower_damage_card_label(attacker, combatants)
			var defender_label := _follower_damage_card_label(defender, combatants)
			if defender.creature_mode == Card.CreatureMode.AGGRESSIVE or (defender.creature_mode == Card.CreatureMode.DEFENSIVE and _has_ferocious_defence(defender.get_controller())):
				var defender_str_real: int = maxi(0, defender.get_combat_strength() + _loving_presence_stat_delta(defender, [attacker]))
				var defender_str_for_damage: int = _get_giants_disdain_damage_stat(defender, [attacker], defender_str_real)
				var attacker_str_for_damage: int = _get_giants_disdain_damage_stat(attacker, [defender], attacker_str)
				print("	STR vs STR: " + str(attacker_str) + " vs " + str(defender_str_real))
				if attacker_str > defender_str_real:
					var diff := _apply_combat_follower_damage(
						attacker, attack_damage_recipient, attacker_str - defender_str_for_damage,
						combat_follower_damage_halving_sources(attacker, defender),
						"%s − %s" % [
							_format_follower_damage_stat(attacker_str, "STR", attacker_label),
							_format_strength_for_damage(defender_str_for_damage, defender_str_real, defender_label),
						],
						[],
						defender
					)
					print("	" + defender.card_name + " defeated! " + attack_damage_recipient.player_name + " loses " + str(diff) + " followers")
					return _combat_kill_deferred(attacker, defender, finish)
				if defender_str_real > attacker_str:
					var diff := _apply_combat_follower_damage(
						defender, defense_damage_recipient, defender_str_real - attacker_str_for_damage,
						combat_follower_damage_halving_sources(attacker, defender, null, true),
						"%s − %s" % [
							_format_follower_damage_stat(defender_str_real, "STR", defender_label),
							_format_strength_for_damage(attacker_str_for_damage, attacker_str, attacker_label),
						],
						[],
						attacker
					)
					print("	" + attacker.card_name + " defeated! " + defense_damage_recipient.player_name + " loses " + str(diff) + " followers")
					return _combat_kill_deferred(defender, attacker, finish)
				print("	Tie! Both creatures defeated")
				var simultaneous_casualties := _get_simultaneous_combat_casualties(attacker, defender)
				return _combat_kill_sequence_deferred([
					{"killer": defender, "victim": attacker, "do_void": _should_class_rend(defender, attacker), "suppress_ally_kill_sources": simultaneous_casualties, "killer_controller": defender_controller, "victim_controller": attacker_controller},
					{"killer": attacker, "victim": defender, "do_void": _should_class_rend(attacker, defender), "suppress_ally_kill_sources": simultaneous_casualties, "killer_controller": attacker_controller, "victim_controller": defender_controller},
				], finish)
			var vs_defense_bonus := 0
			for equip in attacker.equipment:
				if equip is EquipmentCard:
					vs_defense_bonus += equip.get_bonus_strength_vs_defense(attacker)
			var attacker_str_vs_res: int = attacker_str + vs_defense_bonus
			var attacker_str_for_conversion: int = _get_giants_disdain_damage_stat(attacker, [defender], attacker_str) + vs_defense_bonus
			var defender_res_real: int = maxi(0, defender.get_effective_resilience() + _loving_presence_stat_delta(defender, [attacker]))
			print("\tSTR vs RES: " + str(attacker_str_vs_res) + " vs " + str(defender_res_real))
			if attacker_str_vs_res > defender_res_real:
				print("	" + defender.card_name + " defeated!")
				return _combat_kill_deferred(attacker, defender, finish)
			if attacker_str_vs_res < defender_res_real:
				var diff_damage: int = _convert_combat_follower_damage(
					defense_damage_recipient,
					attack_damage_recipient,
					maxi(0, defender_res_real - attacker_str_for_conversion),
					combat_follower_damage_halving_sources(attacker, defender, null, true),
					"%s − %s" % [
						_format_follower_damage_stat(defender_res_real, "RES", defender_label),
						_format_strength_for_damage(attacker_str_for_conversion, attacker_str_vs_res, attacker_label),
					],
					defender,
					attacker
				)
				print("	" + str(diff_damage) + " followers convert to " + attack_damage_recipient.player_name)
				if _ferocious_defence_triggers(defender, attacker_str_vs_res, defender_res_real):
					print("	Ferocious Defence! " + attacker.card_name + " defeated!")
					return _combat_kill_deferred(defender, attacker, finish)
			elif _ferocious_defence_triggers(defender, attacker_str_vs_res, defender_res_real):
				print("	Exact match - no follower conversion")
				print("	Ferocious Defence! " + attacker.card_name + " defeated!")
				return _combat_kill_deferred(defender, attacker, finish)
		elif defender.card_type == Card.CardType.EQUIPMENT and defender.equipped_on == null:
			print("	Equipment destroyed!")
			return _combat_kill_deferred(attacker, defender, finish)
		finish.call()
		return true
	_combat_resolution_deferred = false
	_deferred_combat_resume = Callable()
	return continue_resolution.call()

func capture_committed_combat_snapshot(attacker: Card, defender: Card) -> void:
	if attacker == null or defender == null:
		return
	var snapshot_key := _get_committed_combat_snapshot_key(attacker, defender)
	if _committed_combat_snapshots.has(snapshot_key):
		return
	_record_combat_participation(attacker, defender)
	_begin_declared_combat(attacker, defender)
	_notify_attack_declared(attacker, defender)
	if defender.has_method("on_defend") and not defender.abilities_suppressed():
		defender.on_defend(self, attacker)
	var attacker_str := maxi(0, attacker.get_combat_strength() + _loving_presence_stat_delta(attacker, [defender]))
	var defender_str: int = maxi(0, defender.get_combat_strength() + _loving_presence_stat_delta(defender, [attacker]))
	var defender_res: int = maxi(0, defender.get_effective_resilience() + _loving_presence_stat_delta(defender, [attacker]))
	var vs_defense_bonus := 0
	for equip in attacker.equipment:
		if equip is EquipmentCard:
			vs_defense_bonus += equip.get_bonus_strength_vs_defense(attacker)
	var combatants: Array[Card] = [attacker, defender]
	_committed_combat_snapshots[snapshot_key] = {
		"attacker": attacker,
		"defender": defender,
		"attacker_controller": attacker.get_controller(),
		"defender_controller": defender.get_controller(),
		"attacker_stat_label": _follower_damage_card_label(attacker, combatants),
		"defender_stat_label": _follower_damage_card_label(defender, combatants),
		"attacker_str": attacker_str,
		"attacker_str_for_damage": _get_giants_disdain_damage_stat(attacker, [defender], attacker_str),
		"attacker_str_vs_res": attacker_str + vs_defense_bonus,
		"attacker_str_for_conversion": _get_giants_disdain_damage_stat(attacker, [defender], attacker_str) + vs_defense_bonus,
		"defender_str": defender_str,
		"defender_str_for_damage": _get_giants_disdain_damage_stat(defender, [attacker], defender_str),
		"defender_res": defender_res,
		"defender_mode": defender.creature_mode,
		"defender_type": defender.card_type,
		"defender_is_god": defender.is_god,
		"defender_is_petrified": defender.is_petrified(),
		# A Reveal can remove Asag before the committed combat kill resolves.
		"void_attacker": _should_class_rend(defender, attacker),
		"void_defender": _should_class_rend(attacker, defender),
		"convert_attacker": _get_loving_presence_conversion(defender, attacker),
		"convert_defender": _get_loving_presence_conversion(attacker, defender),
		"attacker_halving_sources": combat_follower_damage_halving_sources(attacker, defender),
		"defender_halving_sources": combat_follower_damage_halving_sources(attacker, defender, null, true),
		"ferocious_defence": _ferocious_defence_triggers(defender, attacker_str + vs_defense_bonus, defender_res),
	}

func has_committed_combat_snapshot(attacker: Card, defender: Card) -> bool:
	if attacker == null or defender == null:
		return false
	return _committed_combat_snapshots.has(_get_committed_combat_snapshot_key(attacker, defender))

func _get_committed_combat_snapshot_key(attacker: Card, defender: Card) -> String:
	return "%d:%d" % [attacker.get_instance_id(), defender.get_instance_id()]

func _resolve_committed_combat_snapshot(
	attacker: Card,
	defender: Card,
	continue_callback: Callable = Callable()
) -> bool:
	var snapshot_key := _get_committed_combat_snapshot_key(attacker, defender)
	var snapshot: Dictionary = _committed_combat_snapshots.get(snapshot_key, {})
	_committed_combat_snapshots.erase(snapshot_key)
	if snapshot.is_empty():
		return false
	var attacker_controller: Player = snapshot.get("attacker_controller", null)
	var defender_controller: Player = snapshot.get("defender_controller", null)
	var attack_damage_recipient := attacker_controller if _temporary_combat_follower_damage_reversed else defender_controller
	var defense_damage_recipient := defender_controller if _temporary_combat_follower_damage_reversed else attacker_controller
	var attacker_label: String = snapshot["attacker_stat_label"]
	var defender_label: String = snapshot["defender_stat_label"]
	var attacker_halving_sources: PackedStringArray = snapshot["attacker_halving_sources"]
	var defender_halving_sources: PackedStringArray = snapshot["defender_halving_sources"]
	var void_attacker: bool = snapshot["void_attacker"]
	var void_defender: bool = snapshot["void_defender"]
	var finish := func() -> void:
		_notify_after_combat(attacker, defender)
		_destroy_tokens_after_combat([attacker, defender])
		_finish_combat_cleanup(defender, continue_callback)
	var kill_if_present := func(killer: Card, victim: Card, next: Callable) -> void:
		if victim == null or victim.current_zone == null or not victim.current_zone.is_board_zone():
			next.call()
			return
		var do_void := void_attacker if victim == attacker else void_defender
		var conversion: Callable = snapshot["convert_attacker" if victim == attacker else "convert_defender"]
		_combat_kill_routed_deferred(killer, victim, do_void, conversion, next)
	var attacker_str := int(snapshot.get("attacker_str", 0))
	if bool(snapshot.get("defender_is_god", false)):
		_apply_combat_follower_damage(attacker, attack_damage_recipient, attacker_str, attacker_halving_sources)
		_notify_opponent_attacks_followers(attacker, defender_controller)
		finish.call()
		return true
	var defender_type := int(snapshot.get("defender_type", Card.CardType.CREATURE))
	if bool(snapshot.get("defender_is_petrified", false)) or defender_type == Card.CardType.STRUCTURE:
		if attacker_str > int(snapshot.get("defender_res", 0)):
			kill_if_present.call(attacker, defender, finish)
		else:
			finish.call()
		return true
	if defender_type == Card.CardType.CREATURE:
		if int(snapshot.get("defender_mode", Card.CreatureMode.AGGRESSIVE)) == Card.CreatureMode.AGGRESSIVE:
			var defender_str := int(snapshot.get("defender_str", 0))
			if attacker_str > defender_str:
				var defender_str_for_damage := int(snapshot.get("defender_str_for_damage", defender_str))
				_apply_combat_follower_damage(
					attacker,
					attack_damage_recipient,
					attacker_str - defender_str_for_damage,
					attacker_halving_sources,
					"%s − %s" % [
						_format_follower_damage_stat(attacker_str, "STR", attacker_label),
						_format_strength_for_damage(defender_str_for_damage, defender_str, defender_label),
					],
					[],
					defender
				)
				kill_if_present.call(attacker, defender, finish)
				return true
			if defender_str > attacker_str:
				var attacker_str_for_damage := int(snapshot.get("attacker_str_for_damage", attacker_str))
				_apply_combat_follower_damage(
					defender,
					defense_damage_recipient,
					defender_str - attacker_str_for_damage,
					defender_halving_sources,
					"%s − %s" % [
						_format_follower_damage_stat(defender_str, "STR", defender_label),
						_format_strength_for_damage(attacker_str_for_damage, attacker_str, attacker_label),
					],
					[],
					attacker
				)
				kill_if_present.call(defender, attacker, finish)
				return true
			var kills: Array[Dictionary] = []
			if attacker.current_zone != null and attacker.current_zone.is_board_zone():
				kills.append({"killer": defender, "victim": attacker, "do_void": void_attacker, "conversion": snapshot["convert_attacker"], "killer_controller": defender_controller, "victim_controller": attacker_controller})
			if defender.current_zone != null and defender.current_zone.is_board_zone():
				kills.append({"killer": attacker, "victim": defender, "do_void": void_defender, "conversion": snapshot["convert_defender"], "killer_controller": attacker_controller, "victim_controller": defender_controller})
			_combat_kill_sequence_deferred(kills, finish)
			return true
		var attacker_str_vs_res := int(snapshot.get("attacker_str_vs_res", attacker_str))
		var defender_res := int(snapshot.get("defender_res", 0))
		if attacker_str_vs_res > defender_res:
			kill_if_present.call(attacker, defender, finish)
			return true
		if attacker_str_vs_res < defender_res:
			var attacker_str_for_conversion := int(snapshot.get("attacker_str_for_conversion", attacker_str_vs_res))
			_convert_combat_follower_damage(
				defense_damage_recipient,
				attack_damage_recipient,
				maxi(0, defender_res - attacker_str_for_conversion),
				defender_halving_sources,
				"%s − %s" % [
					_format_follower_damage_stat(defender_res, "RES", defender_label),
					_format_strength_for_damage(attacker_str_for_conversion, attacker_str_vs_res, attacker_label),
				],
				defender,
				attacker
			)
		if bool(snapshot.get("ferocious_defence", false)):
			kill_if_present.call(defender, attacker, finish)
		else:
			finish.call()
		return true
	if defender_type == Card.CardType.EQUIPMENT and defender.equipped_on == null:
		kill_if_present.call(attacker, defender, finish)
		return true
	finish.call()
	return true

func _combat_kill_deferred(
	killer: Card, victim: Card, continue_callback: Callable = Callable(), support: Card = null
) -> bool:
	var conversion := _get_loving_presence_conversion(killer, victim, support)
	return _combat_kill_routed_deferred(killer, victim, _should_class_rend(killer, victim), conversion, continue_callback)

# Simultaneous kills are resolved one at a time. Pass the controllers captured before
# the trade so a borrowed attacker that dies first still gets credit for its own kill
# instead of falling back to its printed owner.
func _combat_kill_routed_deferred(
	killer: Card,
	victim: Card,
	do_void: bool,
	conversion: Callable,
	continue_callback: Callable = Callable(),
	suppress_ally_kill_sources: Array = [],
	killer_controller_override: Player = null,
	victim_controller_override: Player = null
) -> bool:
	if victim != null and _has_destruction_guard(victim, killer):
		if continue_callback.is_valid():
			continue_callback.call()
		return true
	if _prevent_warded_combat_destruction(killer, victim) or _try_replace_combat_destruction(killer, victim, do_void, conversion):
		if continue_callback.is_valid():
			continue_callback.call()
		return true
	_expect_match_destruction(victim, killer, true)
	var killer_controller: Player = killer_controller_override
	if killer_controller == null and killer != null:
		killer_controller = killer.get_controller()
	var victim_controller: Player = victim_controller_override
	if victim_controller == null and victim != null:
		victim_controller = victim.get_controller()
	var bypass_combat_survival := killer != null and killer.can_destroy_combat_protected_creatures(victim)
	var finish := func() -> void:
		var victim_counts_as_creature_kill := victim != null and victim.card_type == Card.CardType.CREATURE and not victim.is_petrified()
		var victim_counts_as_attack_target_destroy := victim != null \
			and killer_controller != null \
			and victim_controller != null \
			and victim_controller != killer_controller
		# Kill triggers require the victim to actually reach a destroyed
		# destination (Graveyard, Abyss, or a removed token). Destination
		# replacements such as Stone Skin keep the card on the field, so the
		# victim was neither Slain nor destroyed for trigger purposes.
		var victim_reached_destroyed_destination := victim != null and reached_public_destroyed_destination(victim)
		if killer != null and killer.has_method("on_kill") and not killer.abilities_suppressed() and victim_counts_as_creature_kill and victim_reached_destroyed_destination:
			killer.on_kill(self, victim)
		if killer != null and killer.has_method("on_attack_target_destroyed") and not killer.abilities_suppressed() and victim_counts_as_attack_target_destroy and victim_reached_destroyed_destination:
			killer.on_attack_target_destroyed(self, victim)
		if victim_counts_as_attack_target_destroy and victim_reached_destroyed_destination:
			combat_destroy_events_this_turn.append({
				"killer_owner": killer_controller,
				"victim_owner": victim_controller,
				"killer": killer,
				"victim": victim,
				"was_slain": victim.current_zone == victim.card_owner.graveyard_zone if victim.card_owner != null else false,
			})
			_notify_player_god_visual_state_changed(killer_controller)
		if killer != null and killer_controller != null and victim_controller != killer_controller and victim_counts_as_creature_kill and victim_reached_destroyed_destination:
			for zone in killer_controller.frontline_zones + killer_controller.reserve_zones:
				for card in zone.cards:
					if card in suppress_ally_kill_sources:
						continue
					if card.has_method("on_ally_kill") and not card.abilities_suppressed():
						card.on_ally_kill(self, killer, victim)
		if continue_callback.is_valid():
			continue_callback.call()
	if do_void:
		print("Class Rend! " + killer.card_name + " voids " + victim.card_name + "!")
		var was_aerial := victim.has_type("Aerial")
		if victim.current_zone and victim.current_zone.is_board_zone():
			victim.last_board_zone_type  = victim.current_zone.zone_type
			victim.last_board_zone_index = victim.current_zone.zone_index
		victim.process_board_leave_hooks(self)
		died_this_turn.append(victim)
		destroyed_this_turn.append(victim)
		for equip in victim.equipment.duplicate():
			_send_to_abyss_with_hook(equip)
		victim.card_owner.move_card(victim, victim.card_owner.abyss_zone)
		note_creature_death(victim, was_aerial)
		finish.call()
		return true
	return request_send_to_graveyard(victim, finish, true, true, bypass_combat_survival)

func _combat_kill_sequence_deferred(kills: Array[Dictionary], continue_callback: Callable = Callable()) -> bool:
	if kills.is_empty():
		if continue_callback.is_valid():
			continue_callback.call()
		return true
	# Capture both sides' abilities before the first casualty leaves the field.
	for entry in kills:
		if not entry.has("conversion"):
			entry["conversion"] = _get_loving_presence_conversion(entry["killer"], entry["victim"], entry.get("support"))
	var next_kills: Array[Dictionary] = kills.duplicate()
	var kill: Dictionary = next_kills.pop_front()
	var continue_sequence := func() -> void:
		_combat_kill_sequence_deferred(next_kills, continue_callback)
	return _combat_kill_routed_deferred(
		kill.get("killer", null),
		kill.get("victim", null),
		kill.get("do_void", false) == true,
		kill["conversion"],
		continue_sequence,
		kill.get("suppress_ally_kill_sources", []),
		kill.get("killer_controller", null) as Player,
		kill.get("victim_controller", null) as Player
	)

func _notify_after_combat(attacker: Card, defender: Card) -> void:
	if attacker != null and attacker.has_method("on_attack_resolved"):
		attacker.on_attack_resolved(self, defender)
	if attacker != null and attacker.has_method("on_after_combat"):
		attacker.on_after_combat(self, defender)
	if defender != null and defender.has_method("on_after_combat"):
		defender.on_after_combat(self, attacker)
	_notify_friendly_creature_after_combat(attacker, defender)
	_notify_friendly_creature_after_combat(defender, attacker)
	for player in players:
		for zone in player.power_zones:
			for card in zone.cards:
				if card.has_method("on_creature_after_combat"):
					card.on_creature_after_combat(self, attacker, defender)
	_expire_after_combat_effects(attacker)
	_expire_after_combat_effects(defender)

func _record_combat_participation(attacker: Card, defender: Card, partner: Card = null) -> void:
	if not attacker.is_creature_card() or not defender.is_creature_card() or defender.is_god or defender.is_petrified():
		return
	attacker.combats_this_game += 1
	defender.combats_this_game += 1
	if partner != null and partner.is_creature_card():
		partner.combats_this_game += 1

func _begin_declared_combat(attacker: Card, defender: Card) -> void:
	if attacker == null or defender == null:
		return
	if not defender.has_meta("combat_declared_attackers"):
		_mark_combat_engagement_state(defender)
	var declared_attackers: Array = defender.get_meta("combat_declared_attackers", [])
	var attacker_key := _get_combat_declaration_key(attacker)
	if attacker_key in declared_attackers:
		return
	declared_attackers = declared_attackers.duplicate()
	declared_attackers.append(attacker_key)
	defender.set_meta("combat_declared_attackers", declared_attackers)
	_notify_creature_enters_combat(attacker, defender)

func _notify_creature_enters_combat(attacker: Card, defender: Card) -> void:
	for power in _get_active_powers():
		if power != null and power.has_method("on_creature_enters_combat"):
			power.on_creature_enters_combat(self, attacker, defender)
	for player in players:
		if player == null:
			continue
		for zone in player.frontline_zones + player.reserve_zones:
			for card in zone.cards:
				if card != null and card.has_method("on_creature_enters_combat") and not card.abilities_suppressed():
					card.on_creature_enters_combat(self, attacker, defender)

func _notify_after_united_front_combat(attacker: Card, partner: Card, defender: Card) -> void:
	_notify_after_combat(attacker, defender)
	if partner != null and partner != attacker and partner.has_method("on_attack_resolved"):
		partner.on_attack_resolved(self, defender)
	if partner != null and partner != attacker and partner.has_method("on_after_combat"):
		partner.on_after_combat(self, defender)
	_notify_friendly_creature_after_combat(partner, defender)
	_expire_after_combat_effects(partner)

func _notify_friendly_creature_after_combat(friendly_creature: Card, opposing_card: Card) -> void:
	if friendly_creature == null or opposing_card == null:
		return
	if friendly_creature.card_type != Card.CardType.CREATURE:
		return
	var controller := friendly_creature.get_controller()
	if controller == null:
		return
	for zone in controller.frontline_zones + controller.reserve_zones:
		for card in zone.cards:
			if card != null and card.has_method("on_friendly_creature_after_combat") and not card.abilities_suppressed():
				card.on_friendly_creature_after_combat(self, friendly_creature, opposing_card)

func defer_combat_resolution() -> void:
	_combat_resolution_deferred = true

func has_deferred_combat_resolution() -> bool:
	return _deferred_combat_resume.is_valid()

func resume_deferred_combat() -> void:
	if not _deferred_combat_resume.is_valid():
		_combat_resolution_deferred = false
		return
	var resume_callback := _deferred_combat_resume
	_deferred_combat_resume = Callable()
	_combat_resolution_deferred = false
	resume_callback.call()

func _expire_after_combat_effects(card: Card) -> void:
	if card == null:
		return
	card.remove_effects_expiring_after_combat()
	for player in players:
		for grave_card in player.graveyard_zone.cards.duplicate():
			if grave_card is FifaTheMagicalArrow:
				grave_card.on_archer_combat_resolved(self, card)

func _destroy_tokens_after_combat(combatants: Array[Card]) -> void:
	for card in combatants:
		if card == null or not card.is_token or card.current_zone == null or not card.current_zone.is_board_zone():
			continue
		var status := card.get_status_effect(Card.DESTROY_AFTER_COMBAT_STATUS)
		if status.is_empty():
			continue
		var source := status.get("source_card") as Card
		var token_name := card.get_target_log_display_name(get_feedback_viewer())
		# Either off-board destination removes a token, so there is no routing choice to make.
		run_with_effect_source(source, func() -> void:
			if _send_to_graveyard_with_hook(card, false, true, source) and reached_public_destroyed_destination(card):
				note_player_feedback("%s is destroyed after combat." % token_name)
		)

func _get_combat_declaration_key(card: Card) -> String:
	if card == null:
		return ""
	if str(card.uid) != "":
		return str(card.uid)
	return str(card.get_instance_id())

func _mark_combat_engagement_state(defender: Card) -> void:
	if defender == null:
		return
	defender.set_meta("combat_was_stealth_when_engaged", defender.is_stealth)
	defender.set_meta("combat_was_sleeping_when_engaged", defender.is_sleeping)

func _clear_combat_engagement_state(defender: Card) -> void:
	if defender == null:
		return
	defender.remove_meta("combat_was_stealth_when_engaged")
	defender.remove_meta("combat_was_sleeping_when_engaged")
	defender.remove_meta("combat_declared_attackers")

func _get_active_united_front_attackers(attacker: Card, partner: Card, target: Variant = null) -> Array[Card]:
	var active_attackers: Array[Card] = []
	var controller := attacker.get_controller() if attacker != null else null
	for candidate in [attacker, partner]:
		if candidate == null:
			continue
		if not _can_continue_declared_attack(candidate, target):
			continue
		if controller != null and candidate.get_controller() != controller:
			continue
		if candidate.card_type != Card.CardType.CREATURE:
			continue
		active_attackers.append(candidate)
	return active_attackers

func _can_continue_declared_attack(attacker: Card, target: Variant = null) -> bool:
	return attacker != null \
		and attacker.card_type == Card.CardType.CREATURE \
		and attacker.can_attack_from_current_position(target) \
		and attacker.is_in_attacking_stance()
func add_to_stack(action: CardAction) -> void:
	action_stack.append(action)

func resolve_stack() -> void:
	while action_stack.size() > 0:
		var action = action_stack.pop_back()
		action.resolve()
		
func convert_followers(from_player: Player, to_player: Player, amount: int, source_card: Card = null) -> int:
	if from_player == null or to_player == null or amount <= 0:
		return 0
	if not can_player_lose_followers_now(from_player):
		return 0
	var actual: int = mini(amount, from_player.followers)
	if actual <= 0:
		return 0
	followers_converted.emit(from_player, to_player, actual)
	from_player.lose_followers(actual, source_card)
	to_player.gain_followers(actual)
	print("Convert! " + str(actual) + " followers move from " + from_player.player_name + " to " + to_player.player_name)
	return actual

func _convert_combat_follower_damage(
	from_player: Player, to_player: Player, amount: int, halving_sources: PackedStringArray,
	damage_basis: String, source_card: Card, losing_creature: Card = null
) -> int:
	if from_player == null or to_player == null or amount <= 0:
		return 0
	var remaining_amount := _apply_follower_damage_reductions(from_player, amount, halving_sources, "%s → %d" % [damage_basis, amount])
	if remaining_amount <= 0:
		return 0
	if not can_player_lose_followers_now(from_player):
		return 0
	var actual := mini(remaining_amount, from_player.followers)
	if actual <= 0:
		return 0
	followers_converted.emit(from_player, to_player, actual)
	var previous_sources: Array[Card] = match_statistics.damage_sources
	var conversion_sources: Array[Card] = [source_card]
	match_statistics.damage_sources = conversion_sources
	var followers_before := from_player.followers
	from_player.lose_followers(actual)
	var actual_loss := maxi(0, followers_before - from_player.followers)
	match_statistics.damage_sources = previous_sources
	to_player.gain_followers(actual)
	_notify_combat_follower_damage_number(losing_creature, from_player, actual_loss)
	return actual

func _source_converts_combat_follower_damage(source_card: Card) -> bool:
	if source_card == null or not source_card.has_method("converts_follower_damage_to_conversion"):
		return false
	return source_card.converts_follower_damage_to_conversion(self)

func _get_combat_follower_conversion_source(attackers: Array[Card]) -> Card:
	for attacker in attackers:
		if _source_converts_combat_follower_damage(attacker):
			return attacker
	return null

func _get_combat_follower_conversion_amount(source_card: Card, damage: int, remaining_followers: int) -> int:
	var destroyed_followers := mini(damage, remaining_followers)
	if destroyed_followers <= 0:
		return 0
	if source_card != null and source_card.has_method("get_follower_damage_conversion_amount"):
		return clampi(int(source_card.get_follower_damage_conversion_amount(destroyed_followers, self)), 0, destroyed_followers)
	return destroyed_followers

func _apply_combat_follower_damage(
	source_card: Card, damaged_player: Player, amount: int, halving_sources: PackedStringArray,
	damage_basis: String = "", attribution_sources: Array[Card] = [], losing_creature: Card = null
) -> int:
	if damaged_player == null or amount <= 0:
		return 0
	var starting_calculation := "%s → %d" % [damage_basis, amount]
	if damage_basis.is_empty():
		var attacker := attribution_sources[0] if not attribution_sources.is_empty() else source_card
		starting_calculation = _format_follower_damage_stat(amount, "STR", _follower_damage_card_label(attacker, []))
	var adjusted_amount := _apply_follower_damage_reductions(damaged_player, amount, halving_sources, starting_calculation)
	if adjusted_amount <= 0:
		return 0
	var source_controller := source_card.get_controller() if source_card != null else null
	var previous_sources: Array[Card] = match_statistics.damage_sources
	var combat_sources: Array[Card] = [source_card]
	if not attribution_sources.is_empty():
		combat_sources = attribution_sources
	match_statistics.damage_sources = combat_sources
	if _source_converts_combat_follower_damage(source_card) \
			and source_controller != null \
			and source_controller != damaged_player:
		var remaining_followers := damaged_player.followers if damaged_player.followers_enabled and not damaged_player.is_defeated else 0
		var conversion_amount := _get_combat_follower_conversion_amount(source_card, adjusted_amount, remaining_followers)
		if conversion_amount <= 0:
			match_statistics.damage_sources = previous_sources
			return 0
		var converted := convert_followers(damaged_player, source_controller, conversion_amount)
		match_statistics.damage_sources = previous_sources
		_notify_combat_follower_damage_number(losing_creature, damaged_player, converted)
		return converted
	var followers_before := damaged_player.followers
	damaged_player.lose_followers(adjusted_amount)
	var actual_loss := maxi(0, followers_before - damaged_player.followers)
	match_statistics.damage_sources = previous_sources
	_notify_combat_follower_damage_number(losing_creature, damaged_player, actual_loss)
	return adjusted_amount

func _notify_combat_follower_damage_number(losing_creature: Card, damaged_player: Player, amount: int) -> void:
	if losing_creature == null or damaged_player == null or amount <= 0:
		return
	combat_follower_damage_dealt.emit(losing_creature, damaged_player, amount)

func _record_match_summon(player: Player, _card: Card, _from: Zone, _to: Zone, _source: Card, _face_down: bool, _stealth: bool) -> void:
	if not is_game_over:
		match_statistics.record_summon(players.find(player))

func record_match_follower_loss(player: Player, amount: int, source_card: Card = null) -> void:
	if is_game_over:
		return
	var sources: Array[Card] = match_statistics.damage_sources
	if source_card != null:
		sources = [source_card]
	elif sources.is_empty():
		sources = [get_effect_source_card()]
	match_statistics.record_loss(player, amount, sources, players)

func record_match_follower_gain(player: Player, amount: int) -> void:
	if not is_game_over:
		match_statistics.record_gain(players.find(player), amount)

func _finish_match_statistics() -> void:
	match_statistics.finish()
	match_result_stats = match_statistics.summary(players, turn_number, losing_player, game_end_reason)

func apply_attack_restriction(player: Player, turns: int, source: Card = null) -> void:
	attack_restrictions[player] = {turns = turns, source = source}
	if source != null and source.has_method("refresh_attack_restriction_art"):
		source.call("refresh_attack_restriction_art", self)
	print(player.player_name + " cannot attack for " + str(turns) + " turns!")

func remove_attack_restriction(player: Player, source: Card = null) -> void:
	if not attack_restrictions.has(player):
		return
	if source != null:
		var active_source: Card = attack_restrictions[player].get("source", null)
		if active_source != null and active_source != source:
			return
	attack_restrictions.erase(player)
	print(player.player_name + " attack restriction removed!")

func _advance_attack_restriction_turn(player: Player) -> void:
	if player == null or not attack_restrictions.has(player):
		return
	attack_restrictions[player].turns -= 1
	if attack_restrictions[player].turns <= 0:
		var source_card: Card = attack_restrictions[player].source
		attack_restrictions.erase(player)
		print(player.player_name + " can now attack again!")
		if source_card != null:
			source_card.switch_to_exhausted_art()
	else:
		var source_card: Card = attack_restrictions[player].source
		if source_card != null and source_card.has_method("refresh_attack_restriction_art"):
			source_card.call("refresh_attack_restriction_art", self)
		print(player.player_name + " still cannot attack (" + str(attack_restrictions[player].turns) + " turns left)")

# Turn lifecycle order is intentionally explicit:
# 1. Fire controller turn-end hooks for the ending player's permanents.
# 2. Fire global turn-end hooks for all permanents.
# 3. Emit turn_ended and clear end-of-turn expiring statuses.
# 4. Reset creature action points for every board creature.
# 5. Swap active/other players.
# 6. Begin the next turn immediately.
func end_turn() -> void:
	if is_game_over:
		return
	var ending_player := current_player
	_notify_controller_turn_end(ending_player)
	_notify_global_turn_end(ending_player)
	turn_ended.emit(turn_number, ending_player)
	for card in _get_all_turn_event_cards():
		card.remove_expired_buffs(turn_number)
		card.remove_expired_statuses(turn_number)
	# Radiate can trigger Sulak's turn-limited strength bonus outside the field.
	for player in players:
		for zone in [player.hand_zone, player.deck_zone]:
			for card in zone.cards:
				if card is SulakTheUnclean:
					card.remove_expired_buffs(turn_number)
	_clear_expired_turn_destruction_wards(turn_number)
	_clear_expired_turn_follower_loss_preventions(turn_number)
	_clear_expired_turn_opponent_targeting_immunities(turn_number)
	_advance_attack_restriction_turn(ending_player)
	_reset_all_board_creature_action_states()
	
	# Swap players for the next turn
	var temp = current_player
	current_player = other_player
	other_player = temp
	turn_player = current_player
	current_player.is_turn_player = true
	other_player.is_turn_player = false
	start_turn()

func _reset_all_board_creature_action_states() -> void:
	for player in players:
		if player == null:
			continue
		for zone in player.frontline_zones + player.reserve_zones:
			for card in zone.cards:
				if card != null and card.is_creature_card():
					card.reset_creature_action_state()
					card.summoned_after_first_attack_this_turn = false

func _get_player_turn_event_cards(player: Player, include_god: bool = true) -> Array[Card]:
	var cards: Array[Card] = []
	if player == null:
		return cards
	var zones: Array[Zone] = []
	var powers_enabled := can_player_use_powers(player)
	if include_god and powers_enabled:
		zones.append(player.god_zone)
	if powers_enabled:
		zones.append_array(player.power_zones)
	zones.append_array(player.frontline_zones)
	zones.append_array(player.reserve_zones)
	for zone in zones:
		for card in zone.cards.duplicate():
			if card != null:
				cards.append(card)
	return cards

func _get_all_turn_event_cards() -> Array[Card]:
	var cards: Array[Card] = []
	for player in players:
		for card in _get_player_turn_event_cards(player):
			if card not in cards:
				cards.append(card)
	return cards

func _notify_controller_turn_start(player: Player) -> void:
	controller_turn_started.emit(turn_number, player)
	for card in _get_player_turn_event_cards(player):
		if card.has_method("on_turn_start"):
			card.on_turn_start(self)
	for card in _get_all_turn_event_cards():
		if card.has_method("on_any_turn_start"):
			card.on_any_turn_start(self, player)

func _get_sorted_upkeep_cards_for_player(player: Player, method_name: String) -> Array[Card]:
	var cards: Array[Card] = []
	if player == null:
		return cards
	for card in _get_player_turn_event_cards(player):
		if card != null and card.has_method(method_name):
			_ensure_board_entry_order(card)
			cards.append(card)
	cards.sort_custom(_compare_upkeep_cards)
	return cards

func _compare_upkeep_cards(a: Card, b: Card) -> bool:
	var a_speed := a.get_effective_speed()
	var b_speed := b.get_effective_speed()
	if a_speed == b_speed:
		return a.board_entry_order < b.board_entry_order
	return a_speed > b_speed

func _ensure_board_entry_order(card: Card) -> void:
	if card == null or card.current_zone == null or not card.current_zone.is_board_zone():
		return
	if card.board_entry_order >= 0:
		return
	card.board_entry_order = _next_board_entry_order
	_next_board_entry_order += 1

func _notify_global_turn_start(starting_player: Player) -> void:
	global_turn_started.emit(turn_number, starting_player)
	for card in _get_all_turn_event_cards():
		if card.has_method("on_global_turn_start"):
			card.on_global_turn_start(self, starting_player)
	MalinalxochitlAcolyte.process_persistent_poison_turn_start(self, starting_player)

func _notify_controller_turn_end(player: Player) -> void:
	controller_turn_ended.emit(turn_number, player)
	for card in _get_player_turn_event_cards(player):
		if card.has_method("on_turn_end"):
			card.on_turn_end(self)

func _notify_global_turn_end(ending_player: Player) -> void:
	global_turn_ended.emit(turn_number, ending_player)
	for card in _get_all_turn_event_cards():
		if card.has_method("on_global_turn_end"):
			card.on_global_turn_end(self, ending_player)
	_resolve_temporary_control_effects(ending_player)
	_resolve_destroy_at_turn_end_statuses()

func _resolve_temporary_control_effects(ending_player: Player) -> void:
	if _temporary_control_effects.is_empty():
		return
	var remaining_entries: Array[Dictionary] = []
	for entry in _temporary_control_effects:
		if int(entry.get("return_turn_number", -1)) != turn_number:
			remaining_entries.append(entry)
			continue
		if entry.get("ending_player") != ending_player:
			remaining_entries.append(entry)
			continue
		var creature := entry.get("creature") as Card
		var previous_controller := entry.get("previous_controller") as Player
		if creature == null or not is_instance_valid(creature):
			continue
		if previous_controller == null or not is_instance_valid(previous_controller):
			continue
		if creature.current_zone == null or not creature.current_zone.is_board_zone():
			continue
		var return_zone := _find_creature_control_destination(
			previous_controller,
			int(entry.get("previous_zone_type", Zone.ZoneType.FRONTLINE)),
			int(entry.get("previous_zone_index", 0))
		)
		if return_zone == null:
			creature.card_owner.move_card(creature, creature.card_owner.hand_zone)
			continue
		previous_controller.move_card(creature, return_zone)
		creature.reveal_from_stealth(self)
	_temporary_control_effects = remaining_entries

# True while a temporary control effect (e.g. Siren's Song) still has the card
# scheduled to leave its current controller's board at a turn end.
func is_temporarily_controlled(card: Card) -> bool:
	if card == null or card.current_zone == null or not card.current_zone.is_board_zone():
		return false
	for entry in _temporary_control_effects:
		if entry.get("creature") != card:
			continue
		if int(entry.get("return_turn_number", -1)) > turn_number:
			continue
		return true
	return false

func notify_god_power_activated(player: Player, god: Card, target: Card = null) -> void:
	if player == null or god == null:
		return
	for zone in player.frontline_zones + player.reserve_zones:
		for card in zone.cards.duplicate():
			if card != null and card.has_method("on_friendly_god_power_activated"):
				card.on_friendly_god_power_activated(self, god, target)
	god_power_activated.emit(turn_number, player, god, target)

func notify_creature_shapeshifted(creature: Card, source_card: Card = null) -> void:
	if creature == null:
		return
	for card in _get_all_turn_event_cards():
		if card != null and card.has_method("on_creature_shapeshifted"):
			card.on_creature_shapeshifted(self, creature, source_card)


# --- New Helper Function for Card Removal ---
# Returns true if the player has an active Asag that can affect this victim.
func _class_rend_active(player: Player, victim: Card) -> bool:
	for zone in player.frontline_zones + player.reserve_zones:
		for card in zone.cards:
			if card is AsagTheDestroyer and not card.abilities_suppressed():
				if not is_immune_to_source(victim, card):
					return true
	return false

# Returns true if target is shielded by Guardian (Asaruludu's passive).
# Asaruludu protects other allied Ancient creatures from opposing targeting
# effects during its controller's turn or while the target is in combat.
func is_guardian_protected(target: Card, source: Card = null) -> bool:
	if target == null:
		return false
	if source != null and not is_targeting_source(source):
		return false
	if target.has_status_effect("en_hedu_anna_exaltation_guard"):
		return true
	if not target.is_creature_card() or not is_card_on_field(target):
		return false
	var target_controller := target.get_controller()
	if target_controller == null:
		return false
	# Guardian is a protective ward against opposing effects; a player may
	# still target their own Ancient creatures.
	if source != null and source.get_controller() == target_controller:
		return false
	if not (current_phase == GamePhase.COMBAT or current_player == target_controller or _has_attack_on_stack()):
		return false
	if target.culture != "Ancient":
		return false
	for zone in target_controller.frontline_zones + target_controller.reserve_zones:
		for card in zone.cards:
			if card is Asaruludu and card != target and not card.is_face_down and not card.abilities_suppressed():
				return true
	return false

# An attack can open its response window before the combat phase flag is set.
func _has_attack_on_stack() -> bool:
	for action in action_stack:
		if action != null and action.type == CardAction.Type.ATTACK:
			return true
	return false

# Returns whether Class Rend would trigger for this kill (evaluated before any zone changes).
func _should_class_rend(killer: Card, victim: Card) -> bool:
	var killer_controller := killer.get_controller() if killer != null else null
	var victim_controller := victim.get_controller() if victim != null else null
	return killer != null \
		and killer.card_type == Card.CardType.CREATURE \
		and killer.has_type("Demon") \
		and killer_controller != null \
		and victim_controller != null \
		and killer_controller != victim_controller \
		and _class_rend_active(killer_controller, victim)

func _get_effect_class_rend_source(source: Card, victim: Card, combat_death: bool, destruction: bool) -> Card:
	if combat_death or not destruction or source == null or victim == null:
		return null
	if not source.is_creature_card() or not source.has_type("Demon"):
		return null
	if not victim.is_creature_card() or victim.is_petrified() or not is_card_on_field(victim):
		return null
	var controller := source.get_controller()
	return source if controller != null and _class_rend_active(controller, victim) else null

# Executes a combat kill with a pre-determined void flag (avoids mid-sequence zone-state drift).
func _combat_kill_routed(
	killer: Card,
	victim: Card,
	do_void: bool,
	conversion: Callable,
	suppress_ally_kill_sources: Array = [],
	killer_controller_override: Player = null,
	victim_controller_override: Player = null
) -> void:
	if _prevent_warded_combat_destruction(killer, victim) or _try_replace_combat_destruction(killer, victim, do_void, conversion):
		return
	_expect_match_destruction(victim, killer, true)
	var killer_controller: Player = killer_controller_override
	if killer_controller == null and killer != null:
		killer_controller = killer.get_controller()
	var victim_controller: Player = victim_controller_override
	if victim_controller == null and victim != null:
		victim_controller = victim.get_controller()
	var bypass_combat_survival := killer != null and killer.can_destroy_combat_protected_creatures(victim)
	var finish := func() -> void:
		var victim_counts_as_creature_kill := victim != null and victim.card_type == Card.CardType.CREATURE and not victim.is_petrified()
		var victim_counts_as_attack_target_destroy := victim != null \
			and killer_controller != null \
			and victim_controller != null \
			and victim_controller != killer_controller
		# Kill triggers require the victim to actually reach a destroyed
		# destination (Graveyard, Abyss, or a removed token). Destination
		# replacements such as Stone Skin keep the card on the field, so the
		# victim was neither Slain nor destroyed for trigger purposes.
		var victim_reached_destroyed_destination := victim != null and reached_public_destroyed_destination(victim)
		if killer != null and killer.has_method("on_kill") and not killer.abilities_suppressed() and victim_counts_as_creature_kill and victim_reached_destroyed_destination:
			killer.on_kill(self, victim)
		if killer != null and killer.has_method("on_attack_target_destroyed") and not killer.abilities_suppressed() and victim_counts_as_attack_target_destroy and victim_reached_destroyed_destination:
			killer.on_attack_target_destroyed(self, victim)
		if victim_counts_as_attack_target_destroy and victim_reached_destroyed_destination:
			combat_destroy_events_this_turn.append({
				"killer_owner": killer_controller,
				"victim_owner": victim_controller,
				"killer": killer,
				"victim": victim,
				"was_slain": victim.current_zone == victim.card_owner.graveyard_zone if victim.card_owner != null else false,
			})
			_notify_player_god_visual_state_changed(killer_controller)
		if killer != null and killer_controller != null and victim_controller != killer_controller and victim_counts_as_creature_kill and victim_reached_destroyed_destination:
			for zone in killer_controller.frontline_zones + killer_controller.reserve_zones:
				for card in zone.cards:
					if card in suppress_ally_kill_sources:
						continue
					if card.has_method("on_ally_kill") and not card.abilities_suppressed():
						card.on_ally_kill(self, killer, victim)
	if do_void:
		print("Class Rend! " + killer.card_name + " voids " + victim.card_name + "!")
		var was_aerial := victim.has_type("Aerial")
		if victim.current_zone and victim.current_zone.is_board_zone():
			victim.last_board_zone_type  = victim.current_zone.zone_type
			victim.last_board_zone_index = victim.current_zone.zone_index
		victim.process_board_leave_hooks(self)
		died_this_turn.append(victim)
		for equip in victim.equipment.duplicate():
			_send_to_abyss_with_hook(equip)
		victim.card_owner.move_card(victim, victim.card_owner.abyss_zone)
		note_creature_death(victim, was_aerial)
		finish.call()
		return
	request_send_to_graveyard(victim, finish, true, true, bypass_combat_survival)

func player_destroyed_creature_by_combat_this_turn(player: Player) -> bool:
	for event in combat_destroy_events_this_turn:
		var victim := event.get("victim", null) as Card
		if event.get("killer_owner", null) == player \
			and event.get("victim_owner", null) != player \
			and victim != null \
			and victim.card_type == Card.CardType.CREATURE \
			and not victim.is_petrified():
			return true
	return false

func player_slayed_this_turn(player: Player) -> bool:
	for event in combat_destroy_events_this_turn:
		var victim := event.get("victim", null) as Card
		if event.get("killer_owner", null) == player \
				and event.get("victim_owner", null) != player \
				and bool(event.get("was_slain", false)) \
				and victim != null and victim.is_creature_card():
			return true
	return false

func card_destroyed_attack_target_this_turn(card: Card) -> bool:
	if card == null:
		return false
	for event: Dictionary in combat_destroy_events_this_turn:
		if event.get("killer", null) != card:
			continue
		var killer_owner: Player = event.get("killer_owner", null)
		var victim_owner: Player = event.get("victim_owner", null)
		if killer_owner != null and victim_owner != killer_owner:
			return true
	return false

func card_destroyed_attack_target_since(card: Card, from_event_index: int = 0) -> bool:
	if card == null:
		return false
	var start_index := maxi(0, from_event_index)
	for i in range(start_index, combat_destroy_events_this_turn.size()):
		var event: Dictionary = combat_destroy_events_this_turn[i]
		if event.get("killer", null) != card:
			continue
		var killer_owner: Player = event.get("killer_owner", null)
		var victim_owner: Player = event.get("victim_owner", null)
		if killer_owner != null and victim_owner != killer_owner:
			return true
	return false

func _is_protected_from_enslavement(creature: Card) -> bool:
	if creature == null:
		return false
	return creature.negates_external_effects()

func get_enslave_failure_reason(creature: Card, new_controller: Player, check_space: bool = true) -> String:
	if creature == null or new_controller == null:
		return "No creature was selected."
	if creature.card_type != Card.CardType.CREATURE or creature.is_god:
		return creature.card_name + " cannot be enslaved."
	if creature.current_zone == null or not creature.current_zone.is_board_zone():
		return creature.card_name + " is not on the field."
	if _is_protected_from_enslavement(creature):
		return creature.card_name + " is protected from enslavement."
	if check_space and _find_creature_control_destination(new_controller, creature.current_zone.zone_type, creature.current_zone.zone_index) == null:
		return "There is no open zone to place " + creature.card_name + "."
	return ""

func can_enslave_creature(creature: Card, new_controller: Player) -> bool:
	return get_enslave_failure_reason(creature, new_controller) == ""

func enslave_creature(creature: Card, new_controller: Player, source_card: Card = null) -> bool:
	if not can_enslave_creature(creature, new_controller):
		var reason := get_enslave_failure_reason(creature, new_controller)
		if reason != "":
			print(reason)
		return false
	var destination := _find_creature_control_destination(new_controller, creature.current_zone.zone_type, creature.current_zone.zone_index)
	if destination == null:
		return false
	var home_zone_type := creature.current_zone.zone_type
	var home_zone_index := creature.current_zone.zone_index
	new_controller.move_card(creature, destination)
	creature.add_status_effect(
		"enslaved",
		source_card.card_name if source_card != null else "Enslave",
		source_card,
		new_controller,
		{
			"home_zone_type": home_zone_type,
			"home_zone_index": home_zone_index,
		}
	)
	creature.reveal_from_stealth(self)
	return true

# Sends an enslaved creature back to its owner's board after its enslaved
# status was removed or negated (e.g. Exorcism, Anointing Statue). Falls back
# to the owner's hand when no board zone is open, matching the temporary
# control return behavior.
func return_enslaved_creature_home(creature: Card, home_zone_type: int = -1, home_zone_index: int = -1) -> bool:
	if creature == null or creature.card_owner == null:
		return false
	if creature.current_zone == null or not creature.current_zone.is_board_zone():
		return false
	if creature.get_controller() == creature.card_owner:
		return false
	var resolved_home_zone_type := home_zone_type \
		if home_zone_type >= 0 else creature.current_zone.zone_type
	var resolved_home_zone_index := home_zone_index \
		if home_zone_index >= 0 else creature.current_zone.zone_index
	var destination := _find_creature_control_destination(
		creature.card_owner,
		resolved_home_zone_type,
		resolved_home_zone_index
	)
	if destination == null:
		creature.card_owner.move_card(creature, creature.card_owner.hand_zone)
	else:
		creature.card_owner.move_card(creature, destination)
	creature.reveal_from_stealth(self)
	var viewer: Player = get_feedback_viewer()
	var creature_name: String = creature.get_target_log_display_name(viewer)
	note_player_feedback("%s was freed from enslavement and returned to %s." % [
		creature_name,
		creature.card_owner.player_name
	])
	return true

func get_temporary_control_failure_reason(creature: Card, new_controller: Player) -> String:
	if creature == null or new_controller == null:
		return "No creature was selected."
	if creature.card_type != Card.CardType.CREATURE or creature.is_god:
		return creature.card_name + " cannot be taken control of."
	if creature.current_zone == null or not creature.current_zone.is_board_zone():
		return creature.card_name + " is not on the field."
	if creature.get_controller() == new_controller:
		return new_controller.player_name + " already controls " + creature.card_name + "."
	var destination := _find_creature_control_destination(
		new_controller,
		creature.current_zone.zone_type,
		creature.current_zone.zone_index
	)
	if destination == null:
		return "There is no open zone to place " + creature.card_name + "."
	return ""

func can_temporarily_control_creature(creature: Card, new_controller: Player) -> bool:
	return get_temporary_control_failure_reason(creature, new_controller).is_empty()

func grant_temporary_control_of_creature(
	creature: Card,
	new_controller: Player,
	source_card: Card = null,
	return_turn_number: int = -1,
	ending_player: Player = null
) -> bool:
	if creature == null or new_controller == null:
		return false
	var previous_controller := creature.get_controller()
	if previous_controller == null or previous_controller == new_controller:
		return false
	if not can_temporarily_control_creature(creature, new_controller):
		return false
	var destination := _find_creature_control_destination(new_controller, creature.current_zone.zone_type, creature.current_zone.zone_index)
	if destination == null:
		return false
	_temporary_control_effects = _temporary_control_effects.filter(func(entry: Dictionary) -> bool:
		return entry.get("creature") != creature
	)
	_temporary_control_effects.append({
		"creature": creature,
		"previous_controller": previous_controller,
		"previous_zone_type": creature.current_zone.zone_type,
		"previous_zone_index": creature.current_zone.zone_index,
		"return_turn_number": turn_number if return_turn_number < 0 else return_turn_number,
		"ending_player": current_player if ending_player == null else ending_player,
		"source_card": source_card,
	})
	new_controller.move_card(creature, destination)
	creature.reveal_from_stealth(self)
	return true

func grant_control_of_creature(creature: Card, new_controller: Player) -> bool:
	if creature == null or new_controller == null:
		return false
	var previous_controller := creature.get_controller()
	if previous_controller == null or previous_controller == new_controller:
		return false
	if not can_temporarily_control_creature(creature, new_controller):
		return false
	var destination := _find_creature_control_destination(new_controller, creature.current_zone.zone_type, creature.current_zone.zone_index)
	if destination == null:
		return false
	new_controller.move_card(creature, destination)
	creature.reveal_from_stealth(self)
	return true

func offer_ascension(creature: Card, player: Player) -> void:
	if creature == null or player == null:
		return
	# Under God Death, ascending to replace your God is mandatory: do it automatically
	# so the ascension isn't stuck waiting on a choice.
	if is_player_under_god_death(player):
		ascend_creature(creature, player, "replace")
		return
	# Otherwise offer the Ascend / Decline choice so the player decides.
	ascension_offered.emit(creature, player)

func ascend_creature(creature: Card, player: Player, mode: String = "replace") -> void:
	if creature == null or player == null:
		return
	var base_key: String = creature.get_script().resource_path.get_file().get_basename()
	if mode != "active":
		var new_buffs: Array[Dictionary] = []
		for buff in creature.active_buffs:
			if str(buff.get("source", "")) == "Apotheosis" or str(buff.get("effect_type", "")) == "apotheosis":
				continue
			new_buffs.append(buff)
		creature.active_buffs = new_buffs
	if mode == "active":
		if "Active God" not in creature.card_types:
			creature.card_types.append("Active God")
		creature.level = 7
		creature.is_god = false
		match base_key:
			"JormungandrTheWorldSerpent":
				creature.ability_text = "[b]World of Eitr[/b] ([b]Passive[/b]): [b]Poison[/b] all creatures entering the field."
		note_player_feedback("%s ascends as an Active God." % creature.card_name)
		return
	var god_name := creature.card_name
	var god_ability := creature.ability_text
	match base_key:
		"EnkiLordOfEridu":
			god_name = "Enki"
			god_ability = "Your creatures are immune to hexes."
		"Fenrir":
			god_name = "Fenrir"
			god_ability = "Once per turn, pay 5 mana to consume (place a physical card under him)."
		"PaiLongAutumnKing":
			god_name = "Pai Long"
			god_ability = "Discard a weather spell to add any card from your deck to your hand."
		"Nidhoggr":
			god_name = "Níðhöggr"
			god_ability = "Ascension: [b]Mill[/b] 20 cards from both players' decks.\n[b]Corpse Dredge[/b] (once per turn): [b]Void[/b] a creature from either player's grave and summon a [b]Corpse[/b] token."
		"JormungandrTheWorldSerpent":
			god_name = "Jörmungandr"
			god_ability = "[b]World of Eitr[/b] ([b]Passive[/b]): [b]Poison[/b] all creatures entering the field."
	for old_god in player.god_zone.cards.duplicate():
		player.move_card(old_god, player.graveyard_zone)
	if creature.current_zone != null and creature.current_zone.is_board_zone():
		player.move_card(creature, player.god_zone)
	creature.card_name = god_name
	creature.ability_text = god_ability
	creature.card_type = Card.CardType.GOD
	creature.is_god = true
	creature.is_power = true
	creature.level = 7
	creature.is_face_down = false
	creature.is_stealth = false
	creature.is_sleeping = false
	creature.wake_up()
	if creature.has_method("on_ascended"):
		creature.on_ascended(self)
	note_player_feedback("%s ascends to replace your God." % god_name)

func _find_creature_control_destination(player: Player, zone_type: int, zone_index: int, open_zones: Variant = null) -> Zone:
	var preferred_rows: Array[Array] = []
	if zone_type == Zone.ZoneType.FRONTLINE:
		preferred_rows = [player.frontline_zones, player.reserve_zones]
	else:
		preferred_rows = [player.reserve_zones, player.frontline_zones]
	for row in preferred_rows:
		if zone_index >= 0 and zone_index < row.size():
			var preferred_zone := row[zone_index] as Zone
			if preferred_zone.cards.is_empty() if open_zones == null else preferred_zone in open_zones:
				return preferred_zone
		for zone in row:
			if zone.cards.is_empty() if open_zones == null else zone in open_zones:
				return zone
	return null

# Routes a combat kill, auto-detecting Class Rend. Use _combat_kill_routed for ties.
func _combat_kill(killer: Card, victim: Card) -> void:
	_combat_kill_routed(killer, victim, _should_class_rend(killer, victim), _get_loving_presence_conversion(killer, victim))

func _try_replace_combat_destruction(killer: Card, victim: Card, do_void: bool, conversion: Callable) -> bool:
	if not conversion.is_valid():
		return false
	if not do_void:
		if _has_destruction_guard(victim, killer):
			return false
		if victim is BaseCard and not victim.abilities_suppressed_by_effects() \
				and not killer.can_destroy_combat_protected_creatures(victim):
			var replacement: Zone = victim.get_self_graveyard_replacement_zone(self, true, true, false)
			if replacement != null and replacement == victim.current_zone:
				return false
	return conversion.call()

func _prevent_warded_combat_destruction(killer: Card, victim: Card) -> bool:
	if not is_warded_from_combat_destruction(victim, killer):
		return false
	note_player_feedback("%s's ward protects it from being destroyed in combat." % victim.get_public_combat_log_display_name())
	return true

func _get_simultaneous_combat_casualties(attacker: Card, defender: Card, support: Card = null) -> Array[Card]:
	var casualties: Array[Card] = []
	if not is_warded_from_combat_destruction(attacker, defender):
		casualties.append(attacker)
	if support != null and not is_warded_from_combat_destruction(support, defender):
		casualties.append(support)
	if not is_warded_from_combat_destruction(defender, attacker):
		casualties.append(defender)
	return casualties

func _expect_match_destruction(victim: Card, source: Card, replace: bool = false) -> void:
	var revealed_source := false
	for action in resolving_stack_actions:
		if action != null and action.card == source and action.type in [CardAction.Type.SPELL, CardAction.Type.CHARM, CardAction.Type.ABILITY]:
			revealed_source = true
			break
	# Cast spells can still occupy the hand while resolving their public action.
	match_statistics.expect_destruction(victim, source, players, replace, revealed_source)

func _send_to_graveyard_with_hook(card: Card, combat_death: bool = false, destruction: bool = false, source_card: Card = null) -> bool:
	var effect_source := source_card if source_card != null else get_effect_source_card()
	if combat_death or destruction:
		_expect_match_destruction(card, effect_source, source_card != null)
	else:
		match_statistics.cancel_destruction(card)
	var class_rend_source := _get_effect_class_rend_source(effect_source, card, combat_death, destruction)
	return _send_to_graveyard_with_hook_resolved(
		card, false, combat_death, destruction, Callable(), false, class_rend_source
	)

func request_send_to_graveyard(
	card: Card,
	continue_callback: Callable = Callable(),
	combat_death: bool = false,
	destruction: bool = false,
	ignore_self_combat_replacement: bool = false,
	source_card: Card = null
) -> bool:
	if card == null:
		if continue_callback.is_valid():
			continue_callback.call()
		return true
	var effect_source := get_effect_source_card()
	var destruction_source := source_card if source_card != null else effect_source
	var class_rend_source := _get_effect_class_rend_source(destruction_source, card, combat_death, destruction)
	# Class Rend replaces the Graveyard destination before a Doorway can offer to replace it.
	var graveyard_replacements: Array[StructureCard] = []
	if class_rend_source == null:
		graveyard_replacements = _get_graveyard_replacement_sources(card)
	# Separate effects can destroy cards during the same turn-start sequence.
	if not graveyard_replacements.is_empty() and has_pending_doorway_choice():
		var from_zone := card.current_zone
		_queued_doorway_requests.append(func() -> void:
			if card.current_zone != from_zone:
				if continue_callback.is_valid():
					continue_callback.call()
				return
			run_with_effect_source(effect_source, func() -> void:
				request_send_to_graveyard(card, continue_callback, combat_death, destruction, ignore_self_combat_replacement, source_card)
			)
		)
		return false
	if combat_death or destruction:
		_expect_match_destruction(card, destruction_source, source_card != null)
	else:
		match_statistics.cancel_destruction(card)
	if not graveyard_replacements.is_empty():
		_pending_doorway_structures = graveyard_replacements
		_pending_doorway_structure = _pending_doorway_structures.pop_front()
		_pending_doorway_card = card
		_pending_doorway_combat_death = combat_death
		_pending_doorway_destruction = destruction
		_pending_doorway_ignore_self_combat_replacement = ignore_self_combat_replacement
		_pending_doorway_continue = continue_callback
		_pending_doorway_effect_source = effect_source
		doorway_choice_requested.emit(_pending_doorway_structure, card, combat_death, destruction)
		return false
	return _send_to_graveyard_with_hook_resolved(
		card,
		false,
		combat_death,
		destruction,
		continue_callback,
		ignore_self_combat_replacement,
		class_rend_source
	)

func request_send_cards_to_graveyard(
	cards: Array[Card],
	completion_callback: Callable = Callable(),
	combat_death: bool = false,
	destruction: bool = false,
	ignore_self_combat_replacement: bool = false,
	card_index: int = 0,
	destroyed_count: int = 0
) -> void:
	var working_queue: Array[Card] = []
	if card_index == 0 and not cards.is_empty():
		var seen_card_ids: Dictionary = {}
		for queued_card in cards:
			if queued_card == null or not is_instance_valid(queued_card):
				continue
			var queued_card_id := queued_card.get_instance_id()
			if seen_card_ids.has(queued_card_id):
				continue
			seen_card_ids[queued_card_id] = true
			working_queue.append(queued_card)
			if combat_death or destruction:
				# Capture the wipe's source before replacement prompts suspend it.
				_expect_match_destruction(queued_card, get_effect_source_card())
	else:
		working_queue = cards.duplicate()
	if working_queue.is_empty():
		if completion_callback.is_valid():
			completion_callback.call(destroyed_count)
		return
	var card = working_queue.pop_front()
	if card == null or not is_instance_valid(card):
		request_send_cards_to_graveyard(
			working_queue,
			completion_callback,
			combat_death,
			destruction,
			ignore_self_combat_replacement,
			1,
			destroyed_count
		)
		return
	if card.current_zone == null and not is_card_on_field(card):
		request_send_cards_to_graveyard(
			working_queue,
			completion_callback,
			combat_death,
			destruction,
			ignore_self_combat_replacement,
			1,
			destroyed_count
		)
		return
	var effect_source := get_effect_source_card()
	var on_continue := func() -> void:
		var next_destroyed_count := destroyed_count
		if _counts_as_destroyed_destination(card):
			next_destroyed_count += 1
		run_with_effect_source(effect_source, func() -> void:
			request_send_cards_to_graveyard(
				working_queue,
				completion_callback,
				combat_death,
				destruction,
				ignore_self_combat_replacement,
				1,
				next_destroyed_count
			)
		)
	request_send_to_graveyard(
		card,
		on_continue,
		combat_death,
		destruction,
		ignore_self_combat_replacement
	)

func _counts_as_destroyed_destination(card: Card) -> bool:
	if card == null or not is_instance_valid(card) or card.card_owner == null or card.current_zone == null:
		return false
	return card.current_zone == card.card_owner.graveyard_zone \
		or card.current_zone == card.card_owner.abyss_zone

func reached_public_destroyed_destination(card: Card) -> bool:
	if card == null or not is_instance_valid(card):
		return false
	if _counts_as_destroyed_destination(card):
		return true
	return card.is_token and card.current_zone == null

func get_resolved_destruction_log_name(
	card: Card,
	viewer: Player = null,
	unresolved_fallback: String = "a card"
) -> String:
	if card == null or not is_instance_valid(card):
		return unresolved_fallback
	if reached_public_destroyed_destination(card):
		return card.get_display_name()
	return unresolved_fallback if not unresolved_fallback.is_empty() else card.get_target_log_display_name(viewer)

func _has_destruction_guard(card: Card, source: Card = null) -> bool:
	return (card is BaldrActive and card.has_immortality_against(source)) \
		or card.has_status_effect("berserker_rage_guard") \
		or card.has_status_effect("berserker_mead_guard") \
		or card.has_status_effect("en_hedu_anna_exaltation_guard")

func _send_to_graveyard_with_hook_resolved(
	card: Card,
	send_to_abyss: bool,
	combat_death: bool = false,
	destruction: bool = false,
	continue_callback: Callable = Callable(),
	ignore_self_combat_replacement: bool = false,
	class_rend_source: Card = null
) -> bool:
	var ward_source := class_rend_source if class_rend_source != null else get_effect_source_card()
	if destruction and not combat_death and _is_turn_destruction_ward_protected(card, ward_source):
		match_statistics.cancel_destruction(card)
		print(card.card_name + " resists destruction this turn.")
		if continue_callback.is_valid():
			continue_callback.call()
		return false
	if destruction and _has_destruction_guard(card, ward_source):
		match_statistics.cancel_destruction(card)
		print(card.card_name + " resists destruction this turn.")
		if continue_callback.is_valid():
			continue_callback.call()
		return false
	# Record board position before the zone changes so Circle of Rebirth can
	# auto-resurrect to the same spot.
	if card.current_zone and card.current_zone.is_board_zone():
		card.last_board_zone_type  = card.current_zone.zone_type
		card.last_board_zone_index = card.current_zone.zone_index

	# Capture flight before leave hooks and zone movement clear combat effects.
	var was_aerial := card.has_type("Aerial")
	var replacement_zone: Zone = null
	# Watchbeast only protects cards already in the Graveyard; pre-graveyard
	# replacement effects (Stone Skin, Divine Resilience, Trollskap) prevent
	# the card from reaching the Graveyard at all.
	var allow_self_graveyard_hooks := class_rend_source == null \
		and not (ignore_self_combat_replacement and combat_death) and not card.abilities_suppressed_by_effects()
	if allow_self_graveyard_hooks and card.has_method("get_self_graveyard_replacement_zone"):
		replacement_zone = card.get_self_graveyard_replacement_zone(self, combat_death, destruction, send_to_abyss)

	# Stone Skin and Divine Resilience replace the Graveyard with the card's own
	# zone, so it never left the field. Skip the leave/death hooks and the move:
	# a same-zone move_card re-appends the creature behind its equipped
	# equipment, and board zones render cards[0] as the lane's occupant.
	if replacement_zone != null and replacement_zone == card.current_zone:
		match_statistics.cancel_destruction(card)
		if continue_callback.is_valid():
			continue_callback.call()
		return true

	if destruction and allow_self_graveyard_hooks and card.has_method("on_destroyed"):
		card.on_destroyed(self)
	card.process_board_leave_hooks(self)
	# Slain requires combat destruction and actual arrival in the Graveyard.
	# Snapshot suppression before moving, since leaving play clears statuses.
	var trigger_slain := combat_death and card.has_method("on_death") and not card.post_field_abilities_suppressed()
	if card is AgainWalker and card.is_again_suppressed():
		trigger_slain = false

	died_this_turn.append(card)
	if destruction or combat_death:
		destroyed_this_turn.append(card)
	if replacement_zone != null:
		card.card_owner.move_card(card, replacement_zone)
		if trigger_slain and card.current_zone == card.card_owner.graveyard_zone:
			if card is AgainWalker and _request_again_resurrection_choice(card, continue_callback):
				return false
			card.on_death(self)
		if replacement_zone == card.card_owner.hand_zone:
			print("%s returns to %s's hand instead." % [card.card_name, card.card_owner.player_name])
		if continue_callback.is_valid():
			continue_callback.call()
		return true
	if class_rend_source == null and not (ignore_self_combat_replacement and combat_death) \
			and card.has_method("request_self_graveyard_replacement_choice") and not card.abilities_suppressed_by_effects():
		if card.request_self_graveyard_replacement_choice(
			self,
			combat_death,
			destruction,
			send_to_abyss,
			continue_callback
		):
			return false
	if class_rend_source != null:
		print("Class Rend! " + class_rend_source.card_name + " voids " + card.card_name + "!")
		for equip in card.equipment.duplicate():
			_send_to_abyss_with_hook(equip)
		card.card_owner.move_card(card, card.card_owner.abyss_zone)
	elif send_to_abyss:
		card.card_owner.move_card(card, card.card_owner.abyss_zone)
	else:
		card.card_owner.move_card(card, card.card_owner.graveyard_zone)
	if trigger_slain and card.current_zone == card.card_owner.graveyard_zone:
		if card is AgainWalker and _request_again_resurrection_choice(card, continue_callback):
			note_creature_death(card, was_aerial)
			return false
		card.on_death(self)
	if combat_death:
		note_creature_death(card, was_aerial)
	if continue_callback.is_valid():
		continue_callback.call()
	return true

func has_pending_resurrection_choice() -> bool:
	return not _pending_resurrection_choices.is_empty()

func _request_again_resurrection_choice(card: AgainWalker, continue_callback: Callable) -> bool:
	if is_game_over or card.card_owner == null or card.current_zone != card.card_owner.graveyard_zone:
		return false
	var cost := card.get_resurrection_mana_cost(self)
	if card.card_owner.mana < cost:
		return false
	_pending_resurrection_choices.append({
		"card": card,
		"cost": cost,
		"continue": continue_callback,
		"effect_source": get_effect_source_card(),
	})
	decision_requested.emit(card.card_owner, "resurrection", {"card_uid": card.uid, "mana_cost": cost})
	return true

func resolve_pending_resurrection_choice(card: Card, confirm: bool) -> bool:
	if not has_pending_resurrection_choice() or _pending_resurrection_choices[0].get("card") != card:
		return false
	var choice: Dictionary = _pending_resurrection_choices.pop_front()
	var cost := int(choice.get("cost", AgainWalker.RESURRECTION_COST))
	if confirm and card.card_owner != null and card.current_zone == card.card_owner.graveyard_zone:
		if card.card_owner.spend_mana(cost):
			pending_resurrections.append(card)
			note_player_feedback("%s will resurrect at End of Turn." % card.card_name)
		else:
			note_player_feedback("%s cannot pay to resurrect." % card.card_name)
	var continue_callback: Callable = choice.get("continue", Callable())
	if continue_callback.is_valid():
		run_with_effect_source(choice.get("effect_source") as Card, continue_callback)
	return true

func has_pending_return_to_hand_choice() -> bool:
	return _pending_return_to_hand_card != null

func get_pending_return_to_hand_card() -> Card:
	return _pending_return_to_hand_card

func get_pending_doorway_card() -> Card:
	return _pending_doorway_card

func get_pending_doorway_structure() -> StructureCard:
	return _pending_doorway_structure

func begin_pending_return_to_hand_choice(
	card: Card,
	reason: String,
	continue_callback: Callable = Callable(),
	send_to_abyss: bool = false,
	steal_actor: Card = null
) -> bool:
	if card == null or _pending_return_to_hand_card != null:
		return false
	var prompt_player := card.card_owner if card.card_owner != null else current_player
	if prompt_player == null:
		return false
	_pending_return_to_hand_card = card
	_pending_return_to_hand_reason = reason
	_pending_return_to_hand_send_to_abyss = send_to_abyss
	_pending_return_to_hand_continue = continue_callback
	_pending_return_to_hand_steal_actor = steal_actor
	decision_requested.emit(prompt_player, "return_to_hand_choice", {
		"card": card,
		"card_uid": card.uid,
		"reason": reason,
	})
	return true

func resolve_pending_return_to_hand_choice(pay_cost: bool) -> bool:
	if not has_pending_return_to_hand_choice():
		return false
	var card := _pending_return_to_hand_card
	var reason := _pending_return_to_hand_reason
	var send_to_abyss := _pending_return_to_hand_send_to_abyss
	var continue_callback := _pending_return_to_hand_continue
	var steal_actor := _pending_return_to_hand_steal_actor
	_clear_pending_return_to_hand_choice()

	var resolved := false
	var feedback := ""
	if pay_cost and card != null and is_instance_valid(card) \
			and card.has_method("resolve_return_to_hand_replacement_choice"):
		feedback = card.resolve_return_to_hand_replacement_choice(self, true, reason)
		resolved = card.card_owner != null and card.current_zone == card.card_owner.hand_zone

	if not resolved and reason == "stolen":
		resolved = _complete_creature_pick_up_equipment(steal_actor, card)
		if feedback == "":
			if resolved and steal_actor != null and card != null:
				feedback = "%s steals %s." % [steal_actor.card_name, card.card_name]
			elif card != null:
				feedback = "%s could not be stolen." % card.card_name
	elif not resolved and card != null and card.card_owner != null:
		if send_to_abyss:
			card.card_owner.move_card(card, card.card_owner.abyss_zone)
			if feedback == "":
				feedback = "%s is sent to the abyss." % card.card_name
		else:
			card.card_owner.move_card(card, card.card_owner.graveyard_zone)
			if feedback == "":
				feedback = "%s is destroyed." % card.card_name
		resolved = true

	if feedback.strip_edges() != "":
		note_player_feedback(feedback)
	if continue_callback.is_valid():
		continue_callback.call()
	return resolved

func _clear_pending_return_to_hand_choice() -> void:
	_pending_return_to_hand_card = null
	_pending_return_to_hand_reason = ""
	_pending_return_to_hand_send_to_abyss = false
	_pending_return_to_hand_continue = Callable()
	_pending_return_to_hand_steal_actor = null

func _is_full_turn_immortality(player: Player) -> bool:
	if not has_turn_destruction_ward(player):
		return false
	var ward: Dictionary = turn_destruction_wards[player]
	return ward.get("source_card") is NamburbiApotropaeon

func _is_turn_destruction_ward_protected(card: Card, source_card: Card) -> bool:
	if card == null or card.card_type != Card.CardType.CREATURE:
		return false
	var protected_player := card.get_controller()
	if protected_player == null or not has_turn_destruction_ward(protected_player):
		return false
	if _is_full_turn_immortality(protected_player):
		return true
	if source_card == null:
		return false
	var source_controller := source_card.get_controller()
	if source_controller == null:
		source_controller = source_card.card_owner
	return source_controller != null and source_controller != protected_player

func has_pending_doorway_choice() -> bool:
	return _pending_doorway_structure != null and _pending_doorway_card != null

## Returns whether a choice was consumed. Its casualty may still await another Doorway.
func resolve_pending_doorway_choice(send_to_abyss: bool) -> bool:
	if not has_pending_doorway_choice():
		return false
	if not send_to_abyss and _advance_pending_doorway_choice():
		return true
	var card := _pending_doorway_card
	var combat_death := _pending_doorway_combat_death
	var destruction := _pending_doorway_destruction
	var ignore_self_combat_replacement := _pending_doorway_ignore_self_combat_replacement
	var continue_callback := _pending_doorway_continue
	var effect_source := _pending_doorway_effect_source
	_clear_pending_doorway_choice()
	run_with_effect_source(effect_source, func() -> void:
		_send_to_graveyard_with_hook_resolved(
			card, send_to_abyss, combat_death, destruction, continue_callback, ignore_self_combat_replacement
		)
	)
	while not has_pending_doorway_choice() and not _queued_doorway_requests.is_empty():
		var request: Callable = _queued_doorway_requests.pop_front()
		request.call()
	return true

func _advance_pending_doorway_choice() -> bool:
	if _pending_doorway_card == null:
		return false
	while not _pending_doorway_structures.is_empty():
		var next_structure = _pending_doorway_structures.pop_front()
		if next_structure == null:
			continue
		if not is_instance_valid(next_structure):
			continue
		if not next_structure.replaces_graveyard_send(_pending_doorway_card, self):
			continue
		_pending_doorway_structure = next_structure
		doorway_choice_requested.emit(
			next_structure,
			_pending_doorway_card,
			_pending_doorway_combat_death,
			_pending_doorway_destruction
		)
		return true
	return false

func _clear_pending_doorway_choice() -> void:
	_pending_doorway_structure = null
	_pending_doorway_structures.clear()
	_pending_doorway_card = null
	_pending_doorway_combat_death = false
	_pending_doorway_destruction = false
	_pending_doorway_ignore_self_combat_replacement = false
	_pending_doorway_continue = Callable()
	_pending_doorway_effect_source = null
func banish_card_with_hook(card: Card) -> void:
	_send_to_abyss_with_hook(card)

func remove_card_from_game_with_hook(card: Card) -> void:
	if card == null:
		return
	var from_zone := card.current_zone
	if from_zone == null:
		return
	if from_zone.is_board_zone():
		card.last_board_zone_type = from_zone.zone_type
		card.last_board_zone_index = from_zone.zone_index
		for equip in card.equipment.duplicate():
			if equip == null:
				continue
			equip.unequip()
	if card.card_type == Card.CardType.EQUIPMENT and card.equipped_on != null:
		card.unequip()
	if from_zone.is_in_play_zone():
		if card.has_method("reset_activation_counter"):
			card.reset_activation_counter()
		card.remove_effects_expiring_after_combat()
	card.process_board_leave_hooks(self)
	from_zone.remove_card(card)
	card.board_entry_order = -1
	if card.card_owner != null:
		card.card_owner.card_moved.emit(card, from_zone, null)
	if from_zone.is_in_play_zone():
		card.clear_board_leave_state()

func _send_to_abyss_with_hook(card: Card) -> void:
	card.process_board_leave_hooks(self)
	card.card_owner.move_card(card, card.card_owner.abyss_zone)

func send_to_deck_bottom_with_hook(card: Card) -> void:
	if card.current_zone != null and card.current_zone.is_board_zone():
		card.process_board_leave_hooks(self)
	card.card_owner.move_card(card, card.card_owner.deck_zone, Zone.DeckPlacement.SHELVED)

func _on_player_card_moved(card: Card, from_zone: Zone, to_zone: Zone) -> void:
	if card == null:
		return
	if from_zone != null and from_zone.zone_type == Zone.ZoneType.GRAVEYARD and to_zone != from_zone:
		pending_resurrections.erase(card)
	if not is_game_over:
		match_statistics.record_card_move(card, to_zone)
	card.remove_status_effects_with_flag("clear_on_card_move")
	if from_zone != null and from_zone.is_board_zone() and (to_zone == null or not to_zone.is_board_zone()):
		card.board_entry_order = -1
	elif to_zone != null and (from_zone == null or not from_zone.is_board_zone()) and to_zone.is_board_zone():
		_ensure_board_entry_order(card)
	if prepared_hexes.has(card) and (to_zone == null or not to_zone.is_board_zone() or not card.is_prepared):
		prepared_hexes.erase(card)
	if prepared_charms.has(card) and (to_zone == null or not to_zone.is_board_zone() or not card.is_prepared):
		prepared_charms.erase(card)
	if card.card_type == Card.CardType.CREATURE and to_zone != null:
		if from_zone != null and from_zone.zone_type == Zone.ZoneType.ABYSS and to_zone.is_board_zone():
			_notify_creature_returned_from_void(card)
		elif to_zone.zone_type == Zone.ZoneType.ABYSS:
			_notify_creature_sent_to_void(card)
	_notify_board_cards_of_movement(card, from_zone, to_zone)
	if to_zone != null and to_zone.zone_type == Zone.ZoneType.FRONTLINE:
		_push_frontline_entry_event(card)
	if from_zone != null and from_zone.zone_type == Zone.ZoneType.HAND and _is_zone_in_play(to_zone):
		hand_card_entered_play.emit(from_zone.zone_owner, card)

func _push_frontline_entry_event(card: Card) -> void:
	if card == null or card.card_owner == null:
		return
	var action := CardAction.new()
	action.type = CardAction.Type.EVENT
	action.event_name = "frontline_entry"
	action.card = card
	# Temporary control can move a creature to another player's frontline, so
	# the entry event belongs to the card's current controller.
	var controller := card.get_controller()
	action.source_player = controller if controller != null else card.card_owner
	if not _has_priority_responses_for_action(action):
		return
	push_to_stack(action)

func get_field_cards(player: Player = null, include_sheltered: bool = true) -> Array[Card]:
	var field_cards: Array[Card] = []
	var seen_cards: Dictionary = {}
	if player != null:
		_append_player_field_cards(player, field_cards, seen_cards, include_sheltered)
		return field_cards
	for field_player in players:
		_append_player_field_cards(field_player, field_cards, seen_cards, include_sheltered)
	return field_cards

func add_metamorphosis_aura(aura: Metamorphosis) -> void:
	_metamorphosis_auras.erase(aura)
	var previous: Metamorphosis = _metamorphosis_auras.back() if not _metamorphosis_auras.is_empty() else null
	aura.aura_order = previous.aura_order + 1 if previous != null else 0
	_metamorphosis_auras.append(aura)

func remove_metamorphosis_aura(aura: Metamorphosis) -> void:
	_metamorphosis_auras.erase(aura)

func restore_metamorphosis_auras() -> void:
	_metamorphosis_auras.clear()
	for card in get_field_cards(null, false):
		if card is Metamorphosis and (card as Metamorphosis).aura_order >= 0:
			_metamorphosis_auras.append(card as Metamorphosis)
	_metamorphosis_auras.sort_custom(func(a: Metamorphosis, b: Metamorphosis) -> bool: return a.aura_order < b.aura_order)

func get_metamorphosis_aura(creature: Card) -> Metamorphosis:
	if _metamorphosis_auras.is_empty() or creature.is_face_down or creature.is_stealth:
		return null
	var zone := creature.current_zone
	if zone != null and not zone.is_board_zone():
		return null
	if zone == null and not is_card_on_field(creature):
		return null
	# The most recently resolved active Aura takes precedence.
	for index in range(_metamorphosis_auras.size() - 1, -1, -1):
		var aura := _metamorphosis_auras[index]
		if aura.is_aura_live() and not is_immune_to_source(creature, aura):
			return aura
	return null

func is_card_on_field(card: Card, include_sheltered: bool = true) -> bool:
	if card == null:
		return false
	if card.current_zone != null and card.current_zone.is_board_zone():
		return true
	if not include_sheltered or card.card_owner == null:
		return false
	for field_card in get_field_cards(card.card_owner, true):
		if field_card == card:
			return true
	return false

func _append_player_field_cards(player: Player, field_cards: Array[Card], seen_cards: Dictionary, include_sheltered: bool) -> void:
	if player == null:
		return
	for zone in player.frontline_zones + player.reserve_zones:
		if zone == null:
			continue
		for card in zone.cards:
			_append_unique_field_card(field_cards, seen_cards, card)
	if not include_sheltered:
		return
	for zone in player.power_zones:
		if zone == null:
			continue
		for source_card in zone.cards:
			if source_card == null or not source_card.has_method("get_sheltered_cards_for_field_effects"):
				continue
			for sheltered_card in source_card.get_sheltered_cards_for_field_effects():
				_append_unique_field_card(field_cards, seen_cards, sheltered_card)

func _append_unique_field_card(field_cards: Array[Card], seen_cards: Dictionary, card: Card) -> void:
	if card == null:
		return
	var card_id := card.get_instance_id()
	if seen_cards.has(card_id):
		return
	seen_cards[card_id] = true
	field_cards.append(card)

func _has_priority_responses_for_action(action: CardAction) -> bool:
	if action == null:
		return false
	var original_priority_player := priority_player
	var original_consecutive_passes := consecutive_passes
	var temporarily_added := false
	if not action_stack.has(action):
		action_stack.push_back(action)
		temporarily_added = true

	var first_player := action.initial_priority_player
	if first_player == null:
		first_player = get_opponent(action.source_player)
	var second_player := get_opponent(first_player) if first_player != null else null
	var has_responses := false
	if first_player != null:
		priority_player = first_player
		has_responses = not get_priority_responses(first_player).is_empty()
	if not has_responses and second_player != null:
		priority_player = second_player
		has_responses = not get_priority_responses(second_player).is_empty()

	if temporarily_added:
		action_stack.erase(action)
	priority_player = original_priority_player
	consecutive_passes = original_consecutive_passes
	return has_responses

func _notify_board_cards_of_movement(moved_card: Card, from_zone: Zone, to_zone: Zone) -> void:
	for player in players:
		for zone in [player.god_zone] + player.power_zones + player.frontline_zones + player.reserve_zones:
			for board_card in zone.cards.duplicate():
				if board_card != null and board_card.has_method("on_any_card_moved"):
					board_card.on_any_card_moved(self, moved_card, from_zone, to_zone)

func notify_creature_stance_changed(creature: Card, old_mode: Card.CreatureMode) -> void:
	if old_mode == creature.creature_mode:
		return
	if creature.has_method("on_mode_change") and not creature.abilities_suppressed():
		creature.on_mode_change(self, old_mode)
	for player in players:
		for zone in [player.god_zone] + player.power_zones + player.frontline_zones + player.reserve_zones:
			for board_card in zone.cards.duplicate():
				if board_card != null and board_card.has_method("on_any_creature_mode_changed") and not board_card.abilities_suppressed():
					board_card.on_any_creature_mode_changed(self, creature, old_mode)

func _resolve_destroy_at_turn_end_statuses() -> void:
	var due_cards: Array[Card] = []
	for player in players:
		for zone in player.frontline_zones + player.reserve_zones:
			for card in zone.cards.duplicate():
				if card == null or not card.has_status_effect("destroy_at_turn_end"):
					continue
				var status = card.get_status_effect("destroy_at_turn_end")
				if int(status.get("expires_turn", -1)) > turn_number:
					continue
				due_cards.append(card)

	for card in due_cards:
		if card == null or card.current_zone == null or not card.current_zone.is_board_zone():
			continue
		var viewer := get_feedback_viewer()
		var card_name_for_feedback := card.get_target_log_display_name(viewer)
		var destruction_source := card.get_status_effect("destroy_at_turn_end").get("source_card", null) as Card
		card.remove_status_effects_by_name("destroy_at_turn_end")
		var on_destroy_complete := func() -> void:
			if reached_public_destroyed_destination(card):
				var destroyed_name := get_resolved_destruction_log_name(card, viewer, card_name_for_feedback)
				note_player_feedback("%s is destroyed at turn's end." % destroyed_name)
		request_send_to_graveyard(card, on_destroy_complete, false, true, false, destruction_source)

func notify_card_revealed_by_effect(revealed_card: Card, source_card: Card) -> void:
	if revealed_card == null or source_card == null:
		return
	for player in players:
		for zone in [player.god_zone] + player.power_zones + player.frontline_zones + player.reserve_zones:
			for board_card in zone.cards.duplicate():
				if board_card != null and board_card.has_method("on_card_revealed_by_effect"):
					board_card.on_card_revealed_by_effect(self, revealed_card, source_card)

func _is_reveal_effect_source(source_card: Card) -> bool:
	if source_card == null:
		return false
	if source_card.is_god:
		return true
	if source_card.card_type == Card.CardType.POWER:
		return true
	return source_card.is_magical_card()

func _notify_creature_sent_to_void(creature: Card) -> void:
	for power in _get_active_powers():
		if power.has_method("on_creature_sent_to_void"):
			power.on_creature_sent_to_void(creature, self)

func _notify_creature_returned_from_void(creature: Card) -> void:
	for power in _get_active_powers():
		if power.has_method("on_creature_returned_from_void"):
			power.on_creature_returned_from_void(creature, self)

func _notify_powers_of_creature_summon(
	player: Player,
	card: Card,
	from_zone: Zone,
	to_zone: Zone,
	summon_source: Card,
	face_down: bool,
	stealth: bool
) -> void:
	if card == null or card.card_type != Card.CardType.CREATURE:
		return
	for power in _get_active_powers():
		if power != null and power.has_method("on_creature_summoned"):
			power.on_creature_summoned(player, card, from_zone, to_zone, summon_source, face_down, stealth, self)
	for event_card in _get_all_turn_event_cards():
		if event_card == null or event_card is PowerCard:
			continue
		if not event_card.has_method("on_creature_summoned"):
			continue
		if event_card.abilities_suppressed():
			continue
		event_card.on_creature_summoned(player, card, from_zone, to_zone, summon_source, face_down, stealth, self)

func _can_use_extra_normal_summon(player: Player, card: Card, target_zone: Zone) -> bool:
	if player == null or card == null:
		return false
	for power in _get_active_powers():
		if power != null and power.has_method("can_grant_extra_normal_summon"):
			if power.can_grant_extra_normal_summon(player, card, target_zone, self):
				return true
	return false

func _consume_extra_normal_summon(player: Player, card: Card, target_zone: Zone) -> void:
	if player == null or card == null:
		return
	for power in _get_active_powers():
		if power == null or not power.has_method("can_grant_extra_normal_summon"):
			continue
		if not power.can_grant_extra_normal_summon(player, card, target_zone, self):
			continue
		if power.has_method("consume_extra_normal_summon"):
			power.consume_extra_normal_summon(player, card, target_zone, self)
		return

func notify_spell_played(player: Player, spell_card: Card) -> void:
	_notify_spell_played(player, spell_card)

func _notify_spell_played(player: Player, spell_card: Card) -> void:
	for power in _get_active_powers():
		if power.has_method("on_spell_played"):
			power.on_spell_played(player, spell_card, self)

func notify_hex_played(player: Player, hex_card: Card) -> void:
	_notify_hex_played(player, hex_card)

func _notify_hex_played(player: Player, hex_card: Card) -> void:
	for power in _get_active_powers():
		if power.has_method("on_hex_played"):
			power.on_hex_played(player, hex_card, self)

func get_total_cost_adjustment(
	target_card: Card,
	base_cost: int,
	cost_kind: String,
	metadata: Dictionary = {}
) -> int:
	var total_adjustment := 0
	for entry in get_cost_adjustment_entries(target_card, base_cost, cost_kind, metadata):
		total_adjustment += int(entry.get("delta", 0))
	return total_adjustment

func get_cost_adjustment_entries(
	target_card: Card,
	base_cost: int,
	cost_kind: String,
	metadata: Dictionary = {}
) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if target_card == null or base_cost < 0:
		return entries
	entries.append_array(_get_state_cost_adjustment_entries(target_card, base_cost, cost_kind, metadata))
	for source_card in _get_cost_adjustment_source_cards():
		if source_card == null:
			continue
		for raw_entry in source_card.get_cost_adjustment_entries(target_card, base_cost, cost_kind, self, metadata):
			var entry := _normalize_cost_adjustment_entry(raw_entry, source_card)
			if entry.is_empty():
				continue
			entries.append(entry)
	return entries

func claim_cost_adjustments(
	target_card: Card,
	base_cost: int,
	cost_kind: String,
	metadata: Dictionary = {}
) -> bool:
	if target_card == null or base_cost <= 0:
		return false
	var claimed := _claim_state_cost_adjustments(target_card, base_cost, cost_kind, metadata)
	for source_card in _get_cost_adjustment_source_cards():
		if source_card != null and source_card.claim_cost_adjustment(target_card, base_cost, cost_kind, self, metadata):
			claimed = true
	return claimed

func get_power_cost_reduction_amount(target_power: PowerCard, base_cost: int, is_unlock: bool) -> int:
	if target_power == null or base_cost <= 0:
		return 0
	var cost_kind := Card.COST_KIND_POWER_UNLOCK if is_unlock else Card.COST_KIND_POWER_ACTIVATION
	return mini(base_cost, -mini(0, get_total_cost_adjustment(target_power, base_cost, cost_kind)))

func get_power_cost_adjustment_entries(target_power: PowerCard, base_cost: int, is_unlock: bool) -> Array[Dictionary]:
	if target_power == null:
		return []
	var cost_kind := Card.COST_KIND_POWER_UNLOCK if is_unlock else Card.COST_KIND_POWER_ACTIVATION
	return get_cost_adjustment_entries(target_power, base_cost, cost_kind)

func claim_power_cost_reduction(target_power: PowerCard, base_cost: int, is_unlock: bool) -> bool:
	if target_power == null:
		return false
	var cost_kind := Card.COST_KIND_POWER_UNLOCK if is_unlock else Card.COST_KIND_POWER_ACTIVATION
	return claim_cost_adjustments(target_power, base_cost, cost_kind)

func _get_state_cost_adjustment_entries(
	target_card: Card,
	_base_cost: int,
	cost_kind: String,
	metadata: Dictionary = {}
) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if cost_kind == Card.COST_KIND_CREATURE_SUMMON:
		var player: Player = metadata.get("player", null)
		var _summon_source: Card = metadata.get("summon_source", null)
		if player == null:
			player = target_card.card_owner
		for modifier in _temporary_summon_cost_modifiers:
			if modifier.get("player", null) != player:
				continue
			if int(modifier.get("turn_number", -1)) != turn_number:
				continue
			var excluded_cards: Array = modifier.get("excluded_cards", [])
			if target_card in excluded_cards:
				continue
			var amount := int(modifier.get("amount", 0))
			if amount == 0:
				continue
			var source_card = modifier.get("source", null)
			var source_name = source_card.card_name if source_card is Card else "Summon cost modifier"
			entries.append({
				"source": source_name,
				"source_card": source_card,
				"delta": amount,
			})
	if _has_prepared_activation_cost_waiver(target_card, cost_kind, metadata):
		entries.append({
			"source": str(target_card.get_meta("prepared_activation_cost_waiver_source", "Prepared cost waiver")),
			"source_card": target_card.get_meta("prepared_activation_cost_waiver_source_card", null),
			"delta": -_base_cost,
		})
	return entries

func _claim_state_cost_adjustments(
	target_card: Card,
	_base_cost: int,
	cost_kind: String,
	metadata: Dictionary = {}
) -> bool:
	var claimed := false
	if _has_prepared_activation_cost_waiver(target_card, cost_kind, metadata):
		_clear_prepared_activation_cost_waiver(target_card)
		claimed = true
	return claimed

func _has_prepared_activation_cost_waiver(target_card: Card, cost_kind: String, metadata: Dictionary = {}) -> bool:
	if target_card == null:
		return false
	if cost_kind != Card.COST_KIND_HAND_PLAY:
		return false
	if not bool(metadata.get("prepared", false)):
		return false
	if not target_card.is_prepared:
		return false
	return bool(target_card.get_meta("prepared_activation_cost_waived", false))

func _clear_prepared_activation_cost_waiver(target_card: Card) -> void:
	if target_card == null:
		return
	for key in [
		"prepared_activation_cost_waived",
		"prepared_activation_cost_waiver_source",
		"prepared_activation_cost_waiver_source_card"
	]:
		if target_card.has_meta(key):
			target_card.remove_meta(key)

func _get_cost_adjustment_source_cards() -> Array[Card]:
	var sources: Array[Card] = []
	for player in players:
		for card in player.god_zone.cards:
			if _can_source_adjust_costs(card):
				sources.append(card)
		for zone in player.power_zones:
			for card in zone.cards:
				if _can_source_adjust_costs(card):
					sources.append(card)
		for card in get_field_cards(player):
			if _can_source_adjust_costs(card):
				sources.append(card)
	return sources

func _can_source_adjust_costs(card: Card) -> bool:
	if card == null or card.card_owner == null:
		return false
	if card.current_zone == null:
		return is_card_on_field(card) and not card.is_face_down and not card.abilities_suppressed()
	if (card.is_power or card.is_god) and not can_player_use_powers(card.card_owner):
		return false
	if card is PowerCard:
		return (card as PowerCard).is_effectively_active()
	if card.current_zone == card.card_owner.god_zone:
		return not card.is_face_down and not card.abilities_suppressed()
	if not card.current_zone.is_board_zone():
		return false
	return not card.is_face_down and not card.abilities_suppressed()

func _normalize_cost_adjustment_entry(raw_entry, source_card: Card) -> Dictionary:
	if raw_entry == null:
		return {}
	if raw_entry is Dictionary:
		var entry := (raw_entry as Dictionary).duplicate()
		if not entry.has("delta"):
			return {}
		if not entry.has("source"):
			entry["source"] = source_card.card_name if source_card != null else "Cost modifier"
		if not entry.has("source_card"):
			entry["source_card"] = source_card
		return entry
	if raw_entry is int:
		var delta := int(raw_entry)
		if delta == 0:
			return {}
		return {
			"source": source_card.card_name if source_card != null else "Cost modifier",
			"source_card": source_card,
			"delta": delta,
		}
	return {}


func _get_active_powers() -> Array[PowerCard]:
	var active_powers: Array[PowerCard] = []
	for player in players:
		if not can_player_use_powers(player):
			continue
		for zone in player.power_zones:
			if zone.cards.is_empty():
				continue
			var power := zone.cards[0] as PowerCard
			if power != null and power.is_effectively_active():
				active_powers.append(power)
	return active_powers

func is_face_up_god_for_player(card: Card, player: Player) -> bool:
	return card != null \
		and player != null \
		and card.get_controller() == player \
		and (card.is_god or card.has_type("Active God")) \
		and not card.is_face_down \
		and not card.is_stealth

func player_has_normal_god(player: Player) -> bool:
	if player == null or player.god_zone == null:
		return false
	for card in player.god_zone.cards:
		if is_face_up_god_for_player(card, player):
			return true
	return false

func player_has_face_up_active_god(player: Player) -> bool:
	if player == null:
		return false
	for card in get_field_cards(player):
		if is_face_up_god_for_player(card, player):
			return true
	return false

func can_player_use_powers(player: Player) -> bool:
	# God Death affects upkeep only; individual Powers still enforce their own restrictions.
	return player != null

func is_player_under_god_death(player: Player) -> bool:
	if player == null or not player.has_had_god_in_play:
		return false
	return not (player_has_normal_god(player) or player_has_face_up_active_god(player))

func has_active_laws_of_civilization() -> bool:
	for power in _get_active_powers():
		if power is LawsOfCivilization:
			return true
	return false

func is_player_in_upkeep_window(player: Player) -> bool:
	return player != null \
		and player == current_player \
		and _upkeep_started_turn == turn_number \
		and _upkeep_resolved_turn != turn_number

func can_player_gain_mana_now(player: Player) -> bool:
	if player == null:
		return false
	if not has_active_laws_of_civilization():
		return true
	return is_player_in_upkeep_window(player)

func can_player_add_to_hand_now(player: Player) -> bool:
	if player == null:
		return false
	if not has_active_laws_of_civilization():
		return true
	return is_player_in_upkeep_window(player)

func _player_has_active_power_of_type(player: Player, script_type) -> bool:
	if player == null:
		return false
	for power in _get_active_powers():
		if power.card_owner == player and is_instance_of(power, script_type):
			return true
	return false

func _has_ferocious_defence(player: Player) -> bool:
	return _player_has_active_power_of_type(player, FerociousDefence)

func _has_giants_disdain(player: Player) -> bool:
	return _player_has_active_power_of_type(player, GiantsDisdain)

# Returns true when Giant's Disdain should halve `stat_owner`'s stat for
# follower-damage calculation because an opposing Giant with the power is in combat.
func _giants_disdain_applies(stat_owner: Card, opposing_cards: Array[Card]) -> bool:
	if stat_owner == null:
		return false
	if stat_owner.has_type("Giant"):
		return false
	for opposing_card in opposing_cards:
		if opposing_card == null:
			continue
		if not opposing_card.has_type("Giant"):
			continue
		if _has_giants_disdain(opposing_card.get_controller()):
			return true
	return false

func _get_giants_disdain_damage_stat(stat_owner: Card, opposing_cards: Array[Card], base_stat: int) -> int:
	if not _giants_disdain_applies(stat_owner, opposing_cards):
		return base_stat
	return maxi(0, GameManager.round_down_divide(base_stat, 2))

func _follower_damage_card_label(card: Card, combatants: Array[Card]) -> String:
	if card.is_stealth and card.has_veil_of_night():
		return card.get_public_combat_log_display_name()
	var viewer := get_feedback_viewer()
	var label := card.get_target_log_display_name(viewer)
	for combatant in combatants:
		if combatant != card and combatant.get_target_log_display_name(viewer) == label:
			return "%s at %s" % [label, card.get_hidden_log_position_label()]
	return label

func _format_follower_damage_stat(value: int, stat: String, card_label: String) -> String:
	return "%d %s (%s)" % [value, stat, card_label]

func _format_strength_for_damage(strength_for_damage: int, unadjusted_strength: int, card_label: String) -> String:
	if strength_for_damage != unadjusted_strength:
		card_label += ", after Giant's Disdain"
	return _format_follower_damage_stat(strength_for_damage, "STR", card_label)

func _ferocious_defence_triggers(defender: Card, opposing_strength: int, defender_resilience: int) -> bool:
	if defender == null:
		return false
	if defender.card_type != Card.CardType.CREATURE:
		return false
	if defender.creature_mode != Card.CreatureMode.DEFENSIVE:
		return false
	return _has_ferocious_defence(defender.get_controller()) and defender_resilience >= opposing_strength

func _get_active_structures() -> Array[StructureCard]:
	var active_structures: Array[StructureCard] = []
	for player in players:
		for zone in player.frontline_zones + player.reserve_zones:
			for card in zone.cards:
				var structure := card as StructureCard
				if structure != null and not structure.abilities_suppressed():
					active_structures.append(structure)
	return active_structures

func is_attack_blocked_by_active_structure(attacker: Card, defender: Card, allied_attackers: Array = []) -> bool:
	if attacker == null or defender == null:
		return false
	for structure in _get_active_structures():
		if structure.has_method("blocks_attack_on_target") and structure.blocks_attack_on_target(self, attacker, defender, allied_attackers):
			return true
	return false

func is_followers_attack_blocked_by_active_structure(
	attacker: Card,
	defending_player: Player,
	allied_attackers: Array = []
) -> bool:
	if attacker == null or defending_player == null:
		return false
	for structure in _get_active_structures():
		if structure.has_method("blocks_attack_on_followers") \
				and structure.blocks_attack_on_followers(self, attacker, defending_player, allied_attackers):
			return true
	return false

# Glitnir and the Colosseum silence each other while both stand: a defensive
# forcing structure and an aggressive forcing structure cancel out, and neither
# forcing applies again until the other leaves the field.
func _any_raw_structure_forces_defensive_summon(removed: Array = []) -> bool:
	for structure in _get_active_structures():
		if structure not in removed and structure.has_method("forces_defensive_summon") and structure.forces_defensive_summon():
			return true
	return false

func _any_raw_structure_forces_aggressive_summon(removed: Array = []) -> bool:
	for structure in _get_active_structures():
		if structure not in removed and structure.has_method("forces_aggressive_summon") and structure.forces_aggressive_summon():
			return true
	return false

# Effective answers: each forcing only counts while the opposite forcing is not
# also standing. Summon resolution, bots, and projections rely on these.
func _any_active_structure_forces_defensive_summon(removed: Array = []) -> bool:
	if _any_raw_structure_forces_aggressive_summon(removed):
		return false
	return _any_raw_structure_forces_defensive_summon(removed)

func _any_active_structure_forces_aggressive_summon(removed: Array = []) -> bool:
	if _any_raw_structure_forces_defensive_summon(removed):
		return false
	return _any_raw_structure_forces_aggressive_summon(removed)

# The structure whose opposite forcing silences this one, or null while its
# summon forcing is live. Works for a board structure being hovered and for a
# hand card being considered for play, so hover text and bot planning agree.
func get_structure_summon_forcing_silencer(structure: Card) -> StructureCard:
	if structure == null:
		return null
	var wants_defensive: bool = structure.has_method("forces_defensive_summon") and structure.forces_defensive_summon()
	var wants_aggressive: bool = structure.has_method("forces_aggressive_summon") and structure.forces_aggressive_summon()
	if not wants_defensive and not wants_aggressive:
		return null
	for other in _get_active_structures():
		if other == structure:
			continue
		if wants_defensive and other.has_method("forces_aggressive_summon") and other.forces_aggressive_summon():
			return other
		if wants_aggressive and other.has_method("forces_defensive_summon") and other.forces_defensive_summon():
			return other
	return null

func _get_graveyard_replacement_sources(card: Card) -> Array[StructureCard]:
	var structures: Array[StructureCard] = []
	if card == null or card.card_type != Card.CardType.CREATURE:
		return structures
	if card.current_zone == null or not card.current_zone.is_board_zone():
		return structures
	for structure in _get_active_structures():
		if structure.replaces_graveyard_send(card, self):
			structures.append(structure)
	return structures

func _apply_god_passives_to_card(_player: Player, _card: Card) -> void:
	# God aura cards now refresh themselves through their own summon/move/turn hooks.
	# Keep this helper as a no-op for existing call sites and local probes.
	return

func forfeit_game(forfeiting_player: Player) -> void:
	_finish_game(forfeiting_player, GAME_END_REASON_FORFEIT)

func forfeit_match(forfeiting_player: Player) -> void:
	_finish_game(forfeiting_player, GAME_END_REASON_MATCH_FORFEIT)

## Ends the current game with no winner after both players agreed to a draw.
func draw_by_agreement() -> void:
	if is_game_over:
		return
	winning_player = null
	losing_player = null
	game_end_reason = GAME_END_REASON_MUTUAL_DRAW
	is_game_over = true
	_set_phase(GamePhase.END)
	print(get_game_result_message())
	_finish_match_statistics()
	game_ended.emit(null, null)

func _finish_game(losing_player_ref: Player, reason: String = GAME_END_REASON_DEFEAT) -> void:
	if is_game_over or losing_player_ref == null:
		return
	losing_player = losing_player_ref
	winning_player = get_opponent(losing_player_ref)
	game_end_reason = reason
	is_game_over = true
	_set_phase(GamePhase.END)
	print(get_game_result_message(winning_player, losing_player, reason))
	_finish_match_statistics()
	game_ended.emit(winning_player, losing_player)

func _on_player_defeated(defeated_player: Player) -> void:
	if is_game_over or defeated_player == null:
		return
	if not _pending_defeated_players.has(defeated_player):
		_pending_defeated_players.append(defeated_player)
	if _game_end_resolution_pending:
		return
	_game_end_resolution_pending = true
	call_deferred("_resolve_pending_defeats")

func _resolve_pending_defeats() -> void:
	_game_end_resolution_pending = false
	if is_game_over:
		_pending_defeated_players.clear()
		return
	var defeated_players: Array[Player] = []
	for player in players:
		if player != null and player.followers <= 0:
			defeated_players.append(player)
	_pending_defeated_players.clear()
	if defeated_players.size() >= 2:
		winning_player = null
		losing_player = null
		game_end_reason = GAME_END_REASON_DRAW
		is_game_over = true
		_set_phase(GamePhase.END)
		print(get_game_result_message())
		_finish_match_statistics()
		game_ended.emit(null, null)
		return
	if not defeated_players.is_empty():
		_finish_game(defeated_players[0], GAME_END_REASON_DEFEAT)
