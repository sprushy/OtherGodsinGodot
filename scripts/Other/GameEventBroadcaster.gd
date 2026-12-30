# GameEventBroadcaster.gd
extends RefCounted
class_name GameEventBroadcaster

## Server-side only. Connects to GameManager and MatchManager signals
## and pushes serialized game state to all connected clients after each action.
##
## Strategy: full-state sync after every move_validated + turn_started + game_ended.
## This is bandwidth-heavy but simple and correct. Event-by-event deltas can
## replace this later without touching the client or GameInput abstraction.

const PromptRouterScript = preload("res://scripts/server/PromptRouter.gd")
const MatchCommandRegistryScript = preload("res://scripts/Other/MatchCommandRegistry.gd")
const BROADCAST_LOG_PREFIX := "[OG broadcast]"
const DEBUG_BROADCAST_LOGS := false
const ACTION_LOG_HISTORY_CHUNK_ENTRIES := 64
const ACTION_LOG_HISTORY_CHUNK_BYTES := 32768

var game_manager: GameManager
var match_manager: MatchManager
var network_manager: Node  # NetworkManager
var prompt_router = null
var _action_log_event_id: int = 0
var _action_log_by_viewer: Dictionary = {}
var _ragnarok_grave_sources: Dictionary = {}
var suppress_next_game_end: bool = false
## Bot self-play matches have no human seats, and the host assigns every
## spectator a full visible-player set. Their log/stack labels then name
## hidden cards instead of masking them.
var spectator_reveals_all_hidden_cards: bool = false

func _init(gm: GameManager, mm: MatchManager, nm: Node, p_prompt_router = null) -> void:
	game_manager = gm
	match_manager = mm
	network_manager = nm
	prompt_router = p_prompt_router if p_prompt_router != null else PromptRouterScript.new(game_manager)
	_connect_signals()

func _connect_signals() -> void:
	match_manager.god_dialogue_sent.connect(_on_god_dialogue_sent)
	match_manager.move_validated.connect(_on_move_validated)
	match_manager.action_resolved.connect(_on_action_resolved)
	match_manager.ui_refresh_requested.connect(_on_ui_refresh_requested)
	game_manager.turn_upkeep_started.connect(_on_turn_upkeep_started)
	game_manager.turn_started.connect(_on_turn_started)
	game_manager.game_ended.connect(_on_game_ended)
	game_manager.board_effect_requested.connect(_on_board_effect_requested)
	game_manager.card_effect_requested.connect(_on_card_effect_requested)
	game_manager.poison_effect_requested.connect(_on_poison_effect_requested)
	game_manager.field_effect_requested.connect(_on_field_effect_requested)
	game_manager.combat_follower_damage_dealt.connect(_on_combat_follower_damage_dealt)
	for player in game_manager.players:
		player.card_moved.connect(_on_ragnarok_card_moved)
	match_manager.request_ui_interaction.connect(_on_ui_interaction_requested)

# ---------------------------------------------------------------------------
# Signal handlers — each triggers a full broadcast
# ---------------------------------------------------------------------------

func _on_god_dialogue_sent(player_index: int, phrase_id: String) -> void:
	# Only public, fixed dialogue IDs travel in this cosmetic event.
	network_manager.broadcast_event_to_all("god_dialogue", {
		"player_index": player_index,
		"phrase_id": phrase_id,
	})

func _on_board_effect_requested(effect_name: String, target_player: Player) -> void:
	if network_manager == null or game_manager == null:
		return
	var target_index := game_manager.players.find(target_player)
	if target_index < 0:
		return
	# Cosmetic event only: no card identities or hidden board information.
	network_manager.broadcast_event_to_all("board_effect", {
		"effect_name": effect_name,
		"target_player_index": target_index,
	})

func _on_card_effect_requested(effect_name: String, target_zone: Zone, source_zone: Zone, source_uid: String) -> void:
	if network_manager == null or game_manager == null:
		return
	var target := CardAction._zone_to_dict(target_zone, game_manager)
	if target.is_empty():
		return
	# Identify the public source and the struck slot without identifying its occupant.
	var data := {
		"effect_name": effect_name,
		"target_zone": target,
	}
	if not source_uid.is_empty():
		data["source_zone"] = CardAction._zone_to_dict(source_zone, game_manager)
		data["source_uid"] = source_uid
	network_manager.broadcast_event_to_all("card_effect", data)

## Only information that the receiving player can already see on the card.
## The snapshot lets the renderer show a newly summoned creature even when
## lethal poison removes it before the next authoritative state update.
static func poison_visual_snapshot(target: Card, known: bool) -> Dictionary:
	if target == null:
		return {}
	var data := {
		"uid": target.uid, "known": known, "face_down": target.is_face_down,
		"stealth": target.is_stealth, "defending": target.creature_mode == Card.CreatureMode.DEFENSIVE,
	}
	if known:
		data.merge({
			"name": target.get_display_name_for_control(), "art": preload("res://scripts/ui/SelectedCardArtwork.gd").display_path(target),
			"level": target.get_effective_level(), "speed": target.get_effective_speed(),
			"strength": target.get_effective_strength(), "resilience": target.get_effective_resilience(),
			"base_strength": target.get_base_strength(), "base_resilience": target.get_base_resilience(),
			"creature": target.card_type == Card.CardType.CREATURE,
		})
	return data


func _on_poison_effect_requested(target: Card, source: Card) -> void:
	if network_manager == null or game_manager == null or target == null or target.current_zone == null:
		return
	var zone := target.current_zone
	var zone_data := CardAction._zone_to_dict(zone, game_manager)
	if zone_data.is_empty():
		return
	var data := {"target_zone": zone_data}
	# A public source can be used as the trajectory origin. Never disclose a
	# private hand/deck identity or the location of an unrevealed hidden source.
	if source != null and source.current_zone != null:
		var origin := source.current_zone
		var public_source := source.is_revealed_to_all() or (not source.is_face_down and not source.is_stealth and not source.is_prepared)
		if origin.zone_type == Zone.ZoneType.HAND:
			public_source = source.is_revealed_in_hand() or source.is_revealed_to_all()
		elif origin.zone_type == Zone.ZoneType.DECK:
			public_source = origin.is_deck_card_publicly_known(source)
		if public_source:
			data["source_zone"] = CardAction._zone_to_dict(origin, game_manager)
			if origin.zone_type == Zone.ZoneType.HAND:
				data["source_uid"] = source.uid
	if zone.zone_type != Zone.ZoneType.HAND:
		var target_public := target.is_revealed_to_all() or (not target.is_face_down and not target.is_stealth and not target.is_prepared)
		data["target_snapshot"] = poison_visual_snapshot(target, target_public)
		data["target_uid"] = target.uid
		network_manager.broadcast_event_to_all("poison_effect", data)
		return
	# The identity and position of a hidden hand card go only to its owner
	# and observers authorized to see that hand.
	var owner_index := game_manager.players.find(zone.zone_owner)
	if owner_index < 0:
		return
	data["target_uid"] = target.uid
	data["target_snapshot"] = poison_visual_snapshot(target, true)
	var peer_id := int(network_manager.player_peer_ids.get(owner_index, 0))
	if peer_id == 1:
		network_manager.game_event_received.emit("poison_effect", data)
	elif peer_id > 0:
		network_manager.broadcast_event_to_peer(peer_id, "poison_effect", data)
	for spectator_id in network_manager.spectator_peer_ids:
		if owner_index in network_manager.get_spectator_visible_player_indices(int(spectator_id)):
			network_manager.broadcast_event_to_peer(int(spectator_id), "poison_effect", data)

func _on_field_effect_requested(effect_name: String, source_card: Card) -> void:
	if network_manager == null or source_card == null:
		return
	# The resolving spell is public. Targets are adopted from each viewer's
	# personalized state transitions, so hidden identities are never broadcast.
	network_manager.broadcast_event_to_all("field_effect", {
		"effect_name": effect_name,
		"source_uid": source_card.uid,
	})

func _on_combat_follower_damage_dealt(losing_creature: Card, damaged_player: Player, amount: int) -> void:
	if network_manager == null or game_manager == null:
		return
	if losing_creature == null or damaged_player == null or amount <= 0:
		return
	var losing_zone := CardAction._zone_to_dict(losing_creature.current_zone, game_manager)
	if losing_zone.is_empty():
		return
	var damaged_player_index := game_manager.players.find(damaged_player)
	if damaged_player_index < 0:
		return
	# Cosmetic only: identify the public losing slot and badge target, never
	# the creature or cards involved.
	network_manager.broadcast_event_to_all("combat_damage_number", {
		"losing_zone": losing_zone,
		"damaged_player_index": damaged_player_index,
		"amount": amount,
	})

func _on_ragnarok_card_moved(card: Card, _from_zone: Zone, to_zone: Zone) -> void:
	if card == null:
		return
	_ragnarok_grave_sources.erase(card.uid)
	var source := game_manager.get_effect_source_card()
	if source is Ragnarok and to_zone != null and to_zone.zone_type == Zone.ZoneType.GRAVEYARD:
		_ragnarok_grave_sources[card.uid] = source.uid

func _on_move_validated(move: Dictionary) -> void:
	if game_manager != null and game_manager.is_game_over:
		return
	if bool(move.get("_suppress_full_state_broadcast", false)):
		if DEBUG_BROADCAST_LOGS:
			_log_broadcast_state("move_validated:suppressed type=%s" % str(move.get("type", "")))
		return
	var move_type := str(move.get("type", ""))
	if DEBUG_BROADCAST_LOGS:
		# The label is built here, before _log_broadcast_state's own flag
		# check, so gate the call site to skip the formatting entirely.
		_log_broadcast_state("move_validated:start type=%s keys=%s" % [
			move_type,
			str(move.keys()),
		])
	if move_type == "end_turn":
		network_manager.broadcast_event_to_all("turn_bell_rung", {
			"player_index": game_manager.players.find(game_manager.current_player),
		})
		# End turn may now wait on priority after move_validated fires. Broadcast
		# after MatchManager has queued or resolved that window so every client
		# immediately receives the authoritative stack/turn state.
		call_deferred(
			"_broadcast_validated_end_turn_state",
			move.duplicate(true),
			game_manager.turn_number,
			game_manager.players.find(game_manager.current_player)
		)
		return
	if move_type in ["intercept_decision", "priority_pass"]:
		return
	_broadcast_full_state_for_move(move)
	if _move_completes_state_refresh_interaction(move):
		# move_validated fires before MatchManager consumes the completed prompt.
		# Wait until then so any other simultaneous prompts are re-sent
		# without also resurrecting the prompt that was just answered.
		call_deferred("_rebroadcast_pending_state_refresh_interactions")
	else:
		_rebroadcast_pending_state_refresh_interactions()

func _broadcast_validated_end_turn_state(
	move: Dictionary,
	validated_turn_number: int,
	validated_player_index: int
) -> void:
	if game_manager == null or game_manager.is_game_over:
		return
	if game_manager.turn_number != validated_turn_number \
			or game_manager.players.find(game_manager.current_player) != validated_player_index:
		return
	_broadcast_full_state_for_move(move)
	_rebroadcast_pending_state_refresh_interactions()

func _on_action_resolved(action: CardAction) -> void:
	if game_manager != null and game_manager.is_game_over:
		return
	if action != null \
			and action.type == CardAction.Type.EVENT \
			and action.event_name == "end_turn":
		if DEBUG_BROADCAST_LOGS:
			_log_broadcast_state("action_resolved:skip_end_turn action=%s" % _action_debug_summary(action))
		return
	if action != null and bool(action.event_data.get("defer_resolved_state_broadcast_until_settled", false)):
		if DEBUG_BROADCAST_LOGS:
			_log_broadcast_state("action_resolved:defer_until_settled action=%s" % _action_debug_summary(action))
		call_deferred("_broadcast_settled_resolved_action_state", action)
		return
	if DEBUG_BROADCAST_LOGS:
		_log_broadcast_state("action_resolved:broadcast_now action=%s" % _action_debug_summary(action))
	_broadcast_full_state_for_action(action)
	# Deferred prompt completion removes the answered prompt after action_resolved
	# fires. Re-send only prompts that remain once command processing has settled.
	call_deferred("_rebroadcast_pending_state_refresh_interactions")

func _broadcast_settled_resolved_action_state(action: CardAction) -> void:
	if DEBUG_BROADCAST_LOGS:
		_log_broadcast_state("action_resolved:settled_broadcast action=%s" % _action_debug_summary(action))
	_broadcast_full_state_for_action(action)
	call_deferred("_rebroadcast_pending_state_refresh_interactions")

func _on_ui_refresh_requested() -> void:
	if network_manager == null or game_manager == null:
		return
	_log_broadcast_state("ui_refresh:start")
	for player_index in network_manager.player_peer_ids:
		var peer_id: int = network_manager.player_peer_ids[player_index]
		var viewer := _viewer_for_player_index(player_index)
		var action_message := ""
		if not game_manager.action_stack.is_empty():
			action_message = _label_for_pending_stack_action(game_manager.action_stack.back(), viewer)
		elif match_manager != null:
			action_message = str(match_manager.last_resolution_text).strip_edges()
		var event_data := _build_full_state_event_data(
			player_index,
			action_message
		)
		if peer_id == 1:
			network_manager.game_event_received.emit("full_state", event_data)
		else:
			network_manager.broadcast_event_to_peer(peer_id, "full_state", event_data)
	_send_full_state_to_spectators("")
	_rebroadcast_pending_state_refresh_interactions()

func _rebroadcast_pending_state_refresh_interactions() -> void:
	if match_manager == null or game_manager == null:
		return
	for entry in match_manager.get_pending_state_refresh_ui_interactions():
		var prompt_player := entry.get("player", null) as Player
		var player_index := game_manager.players.find(prompt_player)
		if player_index < 0:
			continue
		var interaction_type := str(entry.get("type", "")).strip_edges()
		var interaction_data: Dictionary = entry.get("data", {})
		if interaction_type == "":
			continue
		# A full-state refresh replaces client-side card objects and invalidates
		# prompt callbacks captured before the refresh. Re-send the still-pending
		# prompt afterward so targeting binds to the rebuilt live cards.
		_broadcast_ui_interaction(player_index, interaction_type, interaction_data)

func _move_completes_state_refresh_interaction(move: Dictionary) -> bool:
	var command_type := str(move.get("type", "")).strip_edges()
	return not MatchCommandRegistryScript.get_ui_interaction_type(command_type).strip_edges().is_empty()

func _on_turn_upkeep_started(_turn_number: int, player: Player) -> void:
	if network_manager == null:
		return
	var player_idx := game_manager.players.find(player)
	# turn_upkeep_started fires while the new turn is starting, which can happen
	# mid-resolution of the previous turn's end_turn event (the action is still in
	# resolving_stack_actions). Broadcasting synchronously would report a locked
	# authoritative stack window, and since end_turn resolutions are not rebroadcast
	# by _on_action_resolved, clients would keep their input blocker engaged and be
	# unable to click their upkeep buttons. Defer so the end_turn action is fully
	# resolved and the stack window is reported unlocked.
	call_deferred(
		"_broadcast_turn_upkeep_started",
		game_manager.turn_number,
		player_idx
	)

func _broadcast_turn_upkeep_started(turn_number: int, player_idx: int) -> void:
	if game_manager == null or network_manager == null:
		return
	if game_manager.turn_number != turn_number:
		return
	if player_idx < 0 or player_idx >= game_manager.players.size():
		return
	_broadcast_full_state("Turn %d — %s's turn." % [game_manager.turn_number, game_manager.players[player_idx].player_name])
	var peer_id: int = network_manager.player_peer_ids.get(player_idx, -1)
	if peer_id != 1 and peer_id != -1 and game_manager.is_player_in_upkeep_window(game_manager.players[player_idx]):
		network_manager.broadcast_event_to_peer(peer_id, "upkeep_needed", {
			current_player_index = player_idx,
		})

func _on_turn_started(turn_number: int, player: Player) -> void:
	var player_idx := game_manager.players.find(player)
	# Upkeep start already announced this turn. Sync the resolved upkeep state
	# without adding the same turn announcement to the action log again.
	_broadcast_full_state("")
	network_manager.broadcast_event_to_all("turn_started", {
		turn_number = turn_number,
		current_player_index = player_idx,
	})

func _on_game_ended(winner: Player, loser: Player) -> void:
	var result_message := game_manager.get_game_result_message(winner, loser)
	if suppress_next_game_end:
		suppress_next_game_end = false
		# The reinforcement window replaces the terminal state broadcast.
		for player_index in range(game_manager.players.size()):
			_record_action_log_entry(player_index, result_message)
		_record_action_log_entry(GameState.SPECTATOR_VIEWER_INDEX, result_message)
		network_manager.broadcast_event_to_all("action_log_history", {
			"replace": false, "messages": [result_message],
		})
		return
	var winner_idx := game_manager.players.find(winner)
	_broadcast_full_state(result_message)
	network_manager.broadcast_event_to_all("game_ended", {
		winner_index = winner_idx,
		winner_name  = winner.player_name if winner != null else "",
		result_message = result_message,
		match_result_stats = game_manager.match_result_stats.duplicate(true),
	})

func broadcast_current_state(action_message: String = "") -> void:
	_broadcast_full_state(action_message)

func send_player_state(peer_id: int, player_index: int, action_message: String, visible_player_indices: Array = []) -> void:
	send_action_log_history(peer_id, player_index)
	network_manager.broadcast_event_to_peer(
		peer_id, "full_state", _build_full_state_event_data(player_index, action_message, visible_player_indices)
	)

func send_action_log_history(peer_id: int, viewer_index: int) -> void:
	var chunk: Array[String] = []
	var chunk_bytes := 0
	var replace_history := true
	for message: String in _action_log_by_viewer.get(viewer_index, []):
		var message_bytes := JSON.stringify(message).to_utf8_buffer().size() + 1
		var chunk_full := chunk.size() >= ACTION_LOG_HISTORY_CHUNK_ENTRIES or chunk_bytes + message_bytes > ACTION_LOG_HISTORY_CHUNK_BYTES
		if not chunk.is_empty() and chunk_full:
			network_manager.broadcast_event_to_peer(peer_id, "action_log_history", {
				"replace": replace_history, "messages": chunk,
			})
			chunk = []
			chunk_bytes = 0
			replace_history = false
		chunk.append(message)
		chunk_bytes += message_bytes
	network_manager.broadcast_event_to_peer(peer_id, "action_log_history", {
		"replace": replace_history, "messages": chunk,
	})

func shutdown() -> void:
	if match_manager != null:
		if match_manager.god_dialogue_sent.is_connected(_on_god_dialogue_sent):
			match_manager.god_dialogue_sent.disconnect(_on_god_dialogue_sent)
		if match_manager.move_validated.is_connected(_on_move_validated):
			match_manager.move_validated.disconnect(_on_move_validated)
		if match_manager.action_resolved.is_connected(_on_action_resolved):
			match_manager.action_resolved.disconnect(_on_action_resolved)
		if match_manager.ui_refresh_requested.is_connected(_on_ui_refresh_requested):
			match_manager.ui_refresh_requested.disconnect(_on_ui_refresh_requested)
		if match_manager.request_ui_interaction.is_connected(_on_ui_interaction_requested):
			match_manager.request_ui_interaction.disconnect(_on_ui_interaction_requested)
	if game_manager != null:
		for player in game_manager.players:
			if player.card_moved.is_connected(_on_ragnarok_card_moved):
				player.card_moved.disconnect(_on_ragnarok_card_moved)
		if game_manager.turn_upkeep_started.is_connected(_on_turn_upkeep_started):
			game_manager.turn_upkeep_started.disconnect(_on_turn_upkeep_started)
		if game_manager.turn_started.is_connected(_on_turn_started):
			game_manager.turn_started.disconnect(_on_turn_started)
		if game_manager.game_ended.is_connected(_on_game_ended):
			game_manager.game_ended.disconnect(_on_game_ended)
		if game_manager.board_effect_requested.is_connected(_on_board_effect_requested):
			game_manager.board_effect_requested.disconnect(_on_board_effect_requested)
		if game_manager.card_effect_requested.is_connected(_on_card_effect_requested):
			game_manager.card_effect_requested.disconnect(_on_card_effect_requested)
		if game_manager.poison_effect_requested.is_connected(_on_poison_effect_requested):
			game_manager.poison_effect_requested.disconnect(_on_poison_effect_requested)
		if game_manager.field_effect_requested.is_connected(_on_field_effect_requested):
			game_manager.field_effect_requested.disconnect(_on_field_effect_requested)
		if game_manager.combat_follower_damage_dealt.is_connected(_on_combat_follower_damage_dealt):
			game_manager.combat_follower_damage_dealt.disconnect(_on_combat_follower_damage_dealt)
	# Previously queued callbacks belong to the game that just shut down.
	network_manager = null

func _on_ui_interaction_requested(player_index: int, type: String, data: Dictionary) -> void:
	_sync_remote_prompt_player_state(player_index)
	if network_manager != null:
		# Every prompt transfers action time to its recipient. Both players need
		# the public clock owner, including during another player's turn.
		# Keep the prompted player's existing delivery order: a host can auto-
		# pass during a state update before its prompt has been delivered.
		for waiting_player_index in network_manager.player_peer_ids:
			if int(waiting_player_index) == player_index:
				continue
			var peer_id: int = network_manager.player_peer_ids[waiting_player_index]
			var event_data := _build_full_state_event_data(int(waiting_player_index), "")
			if peer_id == 1:
				network_manager.game_event_received.emit("full_state", event_data)
			elif peer_id > 1:
				network_manager.broadcast_event_to_peer(peer_id, "full_state", event_data)
		# A seat with no peer is a bot, which answers within a step. Its prompt
		# only moves the cosmetic clock for spectators, and the state that
		# follows the answer carries that clock, so skip the snapshot between.
		if network_manager.player_peer_ids.get(player_index, -1) > 0:
			_send_full_state_to_spectators("")
	_broadcast_ui_interaction(player_index, type, data)

func _broadcast_ui_interaction(player_index: int, type: String, data: Dictionary) -> void:
	if network_manager == null:
		return
	var peer_id: int = network_manager.player_peer_ids.get(player_index, -1)
	var envelope: Dictionary = prompt_router.build_prompt_envelope(player_index, type, data)
	if peer_id == 1:
		# Server's own "peer" — emit locally so the host UI updates too
		network_manager.game_event_received.emit("ui_interaction", envelope)
	elif peer_id != -1:
		network_manager.broadcast_event_to_peer(peer_id, "ui_interaction", envelope)

func _sync_remote_prompt_player_state(player_index: int) -> void:
	if network_manager == null or game_manager == null:
		return
	var peer_id: int = network_manager.player_peer_ids.get(player_index, -1)
	if peer_id <= 1:
		return
	# Prompts can reference cards moved earlier in the same resolution. Send the
	# personalized state first so the reliable prompt UIDs resolve client-side.
	network_manager.broadcast_event_to_peer(
		peer_id,
		"full_state",
		_build_full_state_event_data(player_index, "")
	)

# ---------------------------------------------------------------------------
# Core broadcast logic
# ---------------------------------------------------------------------------

func _broadcast_full_state(action_message: String) -> void:
	if network_manager == null:
		return
	_broadcast_action_state(func(_viewer: Player) -> String: return action_message, _consume_pending_ui_sound_cues())

func _broadcast_full_state_for_move(move: Dictionary) -> void:
	if network_manager == null:
		return
	_broadcast_action_state(
		func(viewer: Player) -> String: return _label_for_move(move, viewer),
		_consume_pending_ui_sound_cues(_ui_sound_cues_for_move(move)),
		MatchCommandRegistryScript.is_priority_response(str(move.get("type", ""))),
		func(viewer: Player) -> Dictionary: return match_manager.get_move_presentation(move, viewer) if match_manager != null else {}
	)

func _broadcast_full_state_for_action(action: CardAction) -> void:
	if network_manager == null:
		return
	var resolved_attack := _resolved_attack_data(action)
	_broadcast_action_state(
		func(viewer: Player) -> String: return _label_for_resolved_action(action, viewer),
		_consume_pending_ui_sound_cues(),
		false,
		func(viewer: Player) -> Dictionary: return match_manager.get_resolved_action_presentation(action, viewer) if match_manager != null else {},
		resolved_attack
	)

## Uid-only attack summary for remote clients' Forest replay. Card names and
## hidden faces stay masked by the existing serialized state and action message.
func _resolved_attack_data(action: CardAction) -> Dictionary:
	if action == null or action.type != CardAction.Type.ATTACK \
			or bool(action.event_data.get("suppress_public_resolution_log", false)) \
			or not (action.attacker is Card) or game_manager == null:
		return {}
	var data: Dictionary = {
		"attacker_uid": action.attacker.uid,
	}
	if action.united_front_partner is Card:
		data["partner_uid"] = (action.united_front_partner as Card).uid
	if action.interceptor is Card:
		data["interceptor_uid"] = (action.interceptor as Card).uid
	if action.target is Card:
		data["target_uid"] = (action.target as Card).uid
	elif action.target is Player:
		data["target_player_index"] = game_manager.players.find(action.target as Player)
	return data

func _broadcast_action_state(
	label_for_viewer: Callable,
	ui_sound_cues: Array[String],
	priority_response: bool = false,
	presentation_for_viewer: Callable = Callable(),
	resolved_attack: Dictionary = {}
) -> void:
	_action_log_event_id += 1
	# Format at the time of the event, including for viewers who are absent.
	# A later reveal cannot change what an earlier event disclosed.
	for player_index in range(game_manager.players.size()):
		var viewer := _viewer_for_player_index(player_index)
		var message: String = label_for_viewer.call(viewer)
		_record_action_log_entry(player_index, message)
		var peer_id: int = network_manager.player_peer_ids.get(player_index, -1)
		if peer_id <= 0:
			continue
		var event_data := _build_full_state_event_data(player_index, message, [], ui_sound_cues)
		event_data["log_action"] = true
		if presentation_for_viewer.is_valid():
			var presentation: Dictionary = presentation_for_viewer.call(viewer)
			if not presentation.is_empty():
				event_data["opponent_action_presentation"] = presentation
		if priority_response:
			event_data["priority_response"] = true
		if not resolved_attack.is_empty():
			event_data["resolved_attack"] = resolved_attack
		if peer_id == 1:
			network_manager.game_event_received.emit("full_state", event_data)
		else:
			network_manager.broadcast_event_to_peer(peer_id, "full_state", event_data)
	var spectator_message: String = label_for_viewer.call(_viewer_for_player_index(GameState.SPECTATOR_VIEWER_INDEX))
	_record_action_log_entry(GameState.SPECTATOR_VIEWER_INDEX, spectator_message)
	_send_full_state_to_spectators(spectator_message, ui_sound_cues, true, presentation_for_viewer, resolved_attack)

func _record_action_log_entry(viewer_index: int, message: String) -> void:
	var entry := message.strip_edges()
	if entry.is_empty():
		return
	if not _action_log_by_viewer.has(viewer_index):
		_action_log_by_viewer[viewer_index] = []
	_action_log_by_viewer[viewer_index].append(entry)

## Spectators with identical visible-player sets receive identical payloads:
## the spectator viewer masks the same zones, per-player prompt and attack
## preview fields are omitted for non-player viewers, and the action clock
## context is masked the same way for every spectator. Serialize the state
## once per visibility class and reuse it for each spectator peer in that
## class, so spectator count no longer multiplies the host's serialization
## work per broadcast.
func _send_full_state_to_spectators(
	action_message: String,
	ui_sound_cues: Array[String] = [],
	log_action: bool = false,
	presentation_for_viewer: Callable = Callable(),
	resolved_attack: Dictionary = {}
) -> void:
	if network_manager == null or network_manager.spectator_peer_ids.is_empty():
		return
	var event_data_by_visibility: Dictionary = {}
	for peer_id in network_manager.spectator_peer_ids:
		var visible_player_indices: Array[int] = network_manager.get_spectator_visible_player_indices(int(peer_id))
		var visibility_key := str(visible_player_indices)
		if not event_data_by_visibility.has(visibility_key):
			var data := _build_full_state_event_data(
				GameState.SPECTATOR_VIEWER_INDEX,
				action_message,
				visible_player_indices,
				ui_sound_cues
			)
			if log_action:
				data["log_action"] = true
			if presentation_for_viewer.is_valid():
				var presentation: Dictionary = presentation_for_viewer.call(_viewer_for_player_index(GameState.SPECTATOR_VIEWER_INDEX))
				if not presentation.is_empty():
					data["opponent_action_presentation"] = presentation
			if not resolved_attack.is_empty():
				data["resolved_attack"] = resolved_attack
			event_data_by_visibility[visibility_key] = data
		var event_data: Dictionary = event_data_by_visibility[visibility_key]
		network_manager.broadcast_event_to_peer(int(peer_id), "full_state", event_data)

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _player_debug_label(player: Player) -> String:
	if player == null:
		return "none"
	var idx := game_manager.players.find(player) if game_manager != null else -1
	return "%s#%d" % [player.player_name, idx]

func _action_debug_summary(action: CardAction) -> String:
	if action == null:
		return "none"
	var parts: Array[String] = []
	parts.append("type=%d" % int(action.type))
	if action.event_name != "":
		parts.append("event=%s" % action.event_name)
	if action.card != null:
		parts.append("card=%s/%s" % [action.card.card_name, action.card.uid])
	if action.source_player != null:
		parts.append("source=%s" % _player_debug_label(action.source_player))
	if action.initial_priority_player != null:
		parts.append("initial=%s" % _player_debug_label(action.initial_priority_player))
	if action.event_data.has("deferred_authoritative_completion_command"):
		parts.append("deferred=%s" % str(action.event_data.get("deferred_authoritative_completion_command", "")))
	if bool(action.event_data.get("defer_resolved_state_broadcast_until_settled", false)):
		parts.append("defer_broadcast=true")
	return "{%s}" % ", ".join(parts)

func _stack_debug_summary() -> String:
	if game_manager == null:
		return "no_game_manager"
	var parts: Array[String] = []
	for idx in range(game_manager.action_stack.size()):
		parts.append("[%d]%s" % [idx, _action_debug_summary(game_manager.action_stack[idx])])
	return "empty" if parts.is_empty() else " ".join(parts)

func _log_broadcast_state(context: String) -> void:
	if not DEBUG_BROADCAST_LOGS:
		return
	if game_manager == null:
		print("%s %s game_manager=null" % [BROADCAST_LOG_PREFIX, context])
		return
	var locked := match_manager != null and match_manager.has_unresolved_stack_action_window()
	var visual := match_manager != null and match_manager.is_visual_linger_pending()
	print("%s %s turn=%d current=%s priority=%s passes=%d server_stack=%d resolving=%d locked=%s visual=%s stack=%s" % [
		BROADCAST_LOG_PREFIX,
		context,
		game_manager.turn_number,
		_player_debug_label(game_manager.current_player),
		_player_debug_label(game_manager.priority_player),
		game_manager.consecutive_passes,
		game_manager.action_stack.size(),
		game_manager.resolving_stack_actions.size(),
		str(locked),
		str(visual),
		_stack_debug_summary(),
	])

func _build_full_state_event_data(
	player_index: int,
	action_message: String,
	visible_player_indices: Array = [],
	ui_sound_cues: Array[String] = []
) -> Dictionary:
	var serialized_state := GameState.serialize(game_manager, player_index, visible_player_indices)
	# Unlocks and later discard choices have no resolving stack card on clients.
	# Send cosmetic provenance only for cards already visible in the graveyard.
	var ragnarok_sources: Dictionary = {}
	for player_data in serialized_state.get("players", []):
		for card_data in player_data.get("graveyard", []):
			var card_uid := str(card_data.get("uid", ""))
			if _ragnarok_grave_sources.has(card_uid):
				ragnarok_sources[card_uid] = _ragnarok_grave_sources[card_uid]
	var event_data := {
		state = serialized_state,
		ragnarok_grave_sources = ragnarok_sources,
		action_message = action_message,
		action_log_event_id = _action_log_event_id,
		authoritative_stack_window_locked = match_manager != null \
			and match_manager.has_unresolved_stack_action_window(),
		authoritative_visual_linger_pending = match_manager != null \
			and match_manager.is_visual_linger_pending(),
		well_of_fire_choosing_player_index = match_manager.get_pending_well_of_fire_player_index() \
			if match_manager != null else -1,
		action_clock_context = match_manager.get_action_clock_context() \
			if match_manager != null else {},
	}
	var clock_context: Dictionary = event_data["action_clock_context"]
	if not clock_context.is_empty() and int(clock_context.get("player_index", -1)) != player_index \
			and str(clock_context.get("interaction_type", "")) not in ["turn", "priority", "intercept", "nusku_well_of_fire"]:
		# A private decision may name a hidden card. Other viewers only need
		# to know whose clock is running, not the specific decision.
		clock_context["interaction_type"] = "choice"
	if match_manager != null and player_index >= 0 and player_index < game_manager.players.size():
		var pending_priority_prompt := match_manager.get_pending_priority_prompt_data(
			game_manager.players[player_index]
		)
		if not pending_priority_prompt.is_empty():
			event_data["pending_priority_prompt"] = prompt_router.serialize_prompt_data(
				pending_priority_prompt
			)
		event_data["pending_retreat_prompt"] = match_manager.get_pending_retreat_prompt_data(
			game_manager.players[player_index]
		)
		# Always present (empty when none) so a client can drop an intercept prompt
		# the server no longer holds instead of waiting on a dead one.
		event_data["pending_intercept_prompt"] = match_manager.get_pending_intercept_prompt_data(
			game_manager.players[player_index]
		)
	else:
		event_data["pending_intercept_prompt"] = {}
	var attack_preview := _serialize_pending_attack_preview()
	if player_index >= 0 and not attack_preview.is_empty():
		event_data["pending_attack_preview"] = attack_preview
	if not ui_sound_cues.is_empty():
		event_data["ui_sound_cues"] = ui_sound_cues.duplicate()
	if DEBUG_BROADCAST_LOGS:
		var serialized_stack = serialized_state.get("action_stack", [])
		var serialized_stack_size: int = serialized_stack.size() if serialized_stack is Array else -1
		var prompt_present := event_data.has("pending_priority_prompt")
		var sanitized_message := action_message.replace("\n", " ")
		print("%s full_state_payload player=%d msg=%s server_stack=%d serialized_stack=%d resolving=%d locked=%s visual=%s priority_prompt=%s stack=%s" % [
			BROADCAST_LOG_PREFIX,
			player_index,
			sanitized_message,
			game_manager.action_stack.size() if game_manager != null else -1,
			serialized_stack_size,
			game_manager.resolving_stack_actions.size() if game_manager != null else -1,
			str(event_data.get("authoritative_stack_window_locked", false)),
			str(event_data.get("authoritative_visual_linger_pending", false)),
			str(prompt_present),
			_stack_debug_summary(),
		])
	return event_data

func _consume_pending_ui_sound_cues(extra_cues: Array[String] = []) -> Array[String]:
	var cues: Array[String] = []
	if game_manager != null:
		cues.append_array(game_manager.consume_ui_sound_cues())
	for cue in extra_cues:
		var normalized_cue := cue.strip_edges()
		if normalized_cue != "":
			cues.append(normalized_cue)
	return cues

func _ui_sound_cues_for_move(_move: Dictionary) -> Array[String]:
	return []

func _serialize_pending_attack_preview() -> Dictionary:
	if match_manager == null or match_manager.selected_attacker == null or match_manager.pending_attack_target == null:
		return {}
	var preview := {
		"attacker_uid": match_manager.selected_attacker.uid,
	}
	if match_manager.pending_attack_target is Card:
		preview["target_uid"] = (match_manager.pending_attack_target as Card).uid
	elif match_manager.pending_attack_target is Player:
		preview["target_player_index"] = game_manager.players.find(match_manager.pending_attack_target)
	return preview

func _label_for_pending_stack_action(action: CardAction, viewer: Player = null) -> String:
	if action == null:
		return ""
	if match_manager != null:
		var prompt_message := str(match_manager._get_priority_action_message(action, viewer)).strip_edges()
		if not prompt_message.is_empty():
			return prompt_message
	return _label_for_resolved_action(action, viewer)

func _pending_stack_root_is_event(event_name: String) -> bool:
	if game_manager == null or game_manager.action_stack.is_empty():
		return false
	var root_action: CardAction = game_manager.action_stack.back()
	var response_depth := 0
	while root_action != null \
			and root_action.response_to != null \
			and root_action.response_to != root_action \
			and response_depth < 32:
		root_action = root_action.response_to
		response_depth += 1
	return root_action != null \
		and root_action.type == CardAction.Type.EVENT \
		and root_action.event_name == event_name

func _label_for_move(move: Dictionary, viewer: Player = null) -> String:
	var public_log_message := str(move.get("public_log_message", "")).strip_edges()
	if public_log_message != "":
		return public_log_message
	match move.get("type", ""):
		"attack":
			var attacker := move.get("attacker", null) as Card
			var target = move.get("target", null)
			if attacker == null:
				return "An attack was declared."
			if target is Player:
				return "%s attacks %s's followers." % [_card_label_for_viewer(attacker, viewer), (target as Player).player_name]
			if target is Card:
				return "%s attacks %s." % [_card_label_for_viewer(attacker, viewer), _target_label_for_viewer(target, viewer)]
			return _card_label_for_viewer(attacker, viewer) + " attacks."
		"intercept_decision":
			return ""
		"play_card":
			var card := game_manager.get_card_by_uid(move.get("card_uid", ""))
			return ("Played %s." % _card_label_for_viewer(card, viewer)) if card else "Card played."
		"play_creature":
			var creature := game_manager.get_card_by_uid(move.get("card_uid", ""))
			if creature == null:
				return "Creature summoned."
			if creature.is_stealth:
				return "Summoned %s in Stealth." % _card_label_for_viewer(creature, viewer)
			var stance := "aggressive" if creature.creature_mode == Card.CreatureMode.AGGRESSIVE else "defensive"
			return "Summoned %s in %s stance." % [_card_label_for_viewer(creature, viewer), stance]
		"cast_spell":
			return _label_for_stack_move(
				game_manager.get_card_by_uid(move.get("spell_uid", "")),
				game_manager.get_card_by_uid(move.get("target_uid", "")),
				viewer
			)
		"blot_sacrifice_choice":
			var raw_choices = move.get("choices", [])
			var summoned_count: int = raw_choices.size() if raw_choices is Array else 0
			return "Blot Sacrifice summoned %d creature(s)." % summoned_count if summoned_count > 0 else "Blot Sacrifice resolved without summoning."
		"cast_charm":
			return _label_for_stack_move(
				game_manager.get_card_by_uid(move.get("charm_uid", "")),
				game_manager.get_card_by_uid(move.get("target_uid", "")),
				viewer
			)
		"god_ability":
			return _label_for_stack_move(
				game_manager.get_card_by_uid(move.get("god_uid", "")),
				game_manager.get_card_by_uid(move.get("target_uid", "")),
				viewer
			)
		"activate_power":
			return _label_for_stack_move(
				game_manager.get_card_by_uid(move.get("power_uid", "")),
				game_manager.get_card_by_uid(move.get("target_uid", "")),
				viewer
			)
		"activate_divine_caprice":
			return _label_for_stack_move(
				game_manager.get_card_by_uid(move.get("power_uid", "")),
				null,
				viewer
			)
		"activate_card_ability":
			return _label_for_stack_move(
				game_manager.get_card_by_uid(move.get("source_uid", "")),
				game_manager.get_card_by_uid(move.get("target_uid", "")),
				viewer
			)
		"wolf_adolescent_maturation_choice":
			var wolf := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var lupine := game_manager.get_card_by_uid(move.get("target_uid", ""))
			if lupine != null:
				return "%s matures into %s." % [_card_label_for_viewer(wolf, viewer), _card_label_for_viewer(lupine, viewer)]
			return ("%s skips Maturation." % _card_label_for_viewer(wolf, viewer)) if wolf != null else "Maturation was skipped."
		"humbaba_augury_choice":
			var humbaba := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var chosen := game_manager.get_card_by_uid(move.get("target_uid", ""))
			if humbaba != null and chosen != null:
				var choice_label := "a card"
				var deck := chosen.current_zone
				if deck != null and deck.zone_type == Zone.ZoneType.DECK \
						and (deck.is_deck_card_publicly_known(chosen) \
							or (viewer != null and (viewer == deck.zone_owner or viewer.reveals_all_hidden_cards))):
					choice_label = chosen.get_display_name()
				return "%s primes %s with Augury Reading." % [_card_label_for_viewer(humbaba, viewer), choice_label]
			return ("%s resolves Augury Reading." % _card_label_for_viewer(humbaba, viewer)) if humbaba != null else "Humbaba resolves Augury Reading."
		"first_sage_adapa_choice":
			var adapa := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var chosen := game_manager.get_card_by_uid(move.get("target_uid", ""))
			if adapa != null and chosen != null:
				return "%s silences %s." % [_card_label_for_viewer(adapa, viewer), _card_label_for_viewer(chosen, viewer)]
			return ("%s resolves Silence Divine." % _card_label_for_viewer(adapa, viewer)) if adapa != null else "Silence Divine resolves."
		"third_sage_enmedugga_choice":
			var enmedugga := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var chosen := game_manager.get_card_by_uid(move.get("target_uid", ""))
			if enmedugga != null and chosen != null:
				return "%s grants Good Fortune to %s." % [_card_label_for_viewer(enmedugga, viewer), _card_label_for_viewer(chosen, viewer)]
			return ("%s resolves Good Fortune." % _card_label_for_viewer(enmedugga, viewer)) if enmedugga != null else "Good Fortune resolves."
		"fourth_sage_enmegalamma_choice":
			var enmegalamma := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var chosen := game_manager.get_card_by_uid(move.get("target_uid", ""))
			if enmegalamma != null and chosen != null:
				return "%s adds %s from the deck." % [_card_label_for_viewer(enmegalamma, viewer), _card_label_for_viewer(chosen, viewer)]
			return ("%s resolves Search Sage." % _card_label_for_viewer(enmegalamma, viewer)) if enmegalamma != null else "Search Sage resolves."
		"sixth_sage_an_enlilda_choice":
			var enlilda := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var chosen := game_manager.get_card_by_uid(move.get("target_uid", ""))
			if enlilda != null and chosen != null:
				return "%s conjures %s home." % [_card_label_for_viewer(enlilda, viewer), _card_label_for_viewer(chosen, viewer)]
			return ("%s resolves Conjure Home." % _card_label_for_viewer(enlilda, viewer)) if enlilda != null else "Conjure Home resolves."
		"seventh_sage_utuabzu_choice":
			var sage := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var chosen := game_manager.get_card_by_uid(move.get("target_uid", ""))
			if sage != null and chosen != null:
				return "%s channels %s." % [_card_label_for_viewer(sage, viewer), _card_label_for_viewer(chosen, viewer)]
			return ("%s resolves Channel Ally." % _card_label_for_viewer(sage, viewer)) if sage != null else "Channel Ally resolves."
		"reclaimed_by_nature_choice":
			return "Reclaimed by Nature acquired %d card(s)." % move.get("chosen_uids", []).size()
		"tiamat_active_summon_choice":
			var tiamat := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var chosen := game_manager.get_card_by_uid(move.get("target_uid", ""))
			var label := str(move.get("label", "Birth"))
			if tiamat != null and chosen != null:
				return "%s summons %s via %s." % [_card_label_for_viewer(tiamat, viewer), _card_label_for_viewer(chosen, viewer), label]
			return ("%s resolves %s." % [_card_label_for_viewer(tiamat, viewer), label]) if tiamat != null else "Tiamat's summon resolves."
		"lailoken_reveal_choice":
			var lailoken := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var chosen := game_manager.get_card_by_uid(move.get("target_uid", ""))
			if lailoken != null and chosen != null:
				return "%s drains %s." % [_card_label_for_viewer(lailoken, viewer), _card_label_for_viewer(chosen, viewer)]
			return ("%s resolves Magic Drain." % _card_label_for_viewer(lailoken, viewer)) if lailoken != null else "Magic Drain resolves."
		"masmassu_priest_reveal_choice":
			var priest := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var chosen := game_manager.get_card_by_uid(move.get("target_uid", ""))
			if priest != null and chosen != null:
				if priest is Grindylow:
					return "%s drowns %s." % [_card_label_for_viewer(priest, viewer), _card_label_for_viewer(chosen, viewer)]
				return "%s breaks %s." % [_card_label_for_viewer(priest, viewer), _card_label_for_viewer(chosen, viewer)]
			if priest is Grindylow:
				return "%s resolves Drown Below." % _card_label_for_viewer(priest, viewer)
			return ("%s resolves Dalkhu Break." % _card_label_for_viewer(priest, viewer)) if priest != null else "Dalkhu Break resolves."
		"rally_the_troops_choice":
			var rally := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var chosen := game_manager.get_card_by_uid(move.get("target_uid", ""))
			if rally != null and chosen != null:
				return "%s recruits %s." % [_card_label_for_viewer(rally, viewer), _card_label_for_viewer(chosen, viewer)]
			return ("%s resolves Rally." % _card_label_for_viewer(rally, viewer)) if rally != null else "Rally resolves."
		"terror_impact_choice":
			var terror := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var chosen := game_manager.get_card_by_uid(move.get("target_uid", ""))
			if terror != null and chosen != null:
				return "%s returns %s to hand." % [_card_label_for_viewer(terror, viewer), _card_label_for_viewer(chosen, viewer)]
			return ("%s resolves Terror." % _card_label_for_viewer(terror, viewer)) if terror != null else "Terror resolves."
		"huginn_perish_prime_choice":
			var huginn := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var chosen := game_manager.get_card_by_uid(move.get("target_uid", ""))
			if huginn != null and chosen != null:
				return "%s primes %s." % [_card_label_for_viewer(huginn, viewer), _card_label_for_viewer(chosen, viewer)]
			return ("%s resolves Hex Search." % _card_label_for_viewer(huginn, viewer)) if huginn != null else "Hex Search resolves."
		"muninn_perish_prime_choice":
			var muninn := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var chosen := game_manager.get_card_by_uid(move.get("target_uid", ""))
			if muninn != null and chosen != null:
				return "%s primes %s." % [_card_label_for_viewer(muninn, viewer), _card_label_for_viewer(chosen, viewer)]
			return ("%s resolves Charm Search." % _card_label_for_viewer(muninn, viewer)) if muninn != null else "Charm Search resolves."
		"fenrir_devour_choice":
			var fenrir := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var chosen := game_manager.get_card_by_uid(move.get("target_uid", ""))
			if fenrir != null and chosen != null:
				return "%s devours %s." % [_card_label_for_viewer(fenrir, viewer), _card_label_for_viewer(chosen, viewer)]
			return ("%s resolves Devour." % _card_label_for_viewer(fenrir, viewer)) if fenrir != null else "Devour resolves."
		"harii_jarl_impact_choice":
			var jarl := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var chosen_names: Array[String] = []
			for chosen_uid in move.get("chosen_uids", []):
				var chosen := game_manager.get_card_by_uid(str(chosen_uid))
				if chosen != null:
					chosen_names.append(_card_label_for_viewer(chosen, viewer))
			if jarl != null and not chosen_names.is_empty():
				return "%s summons %s." % [_card_label_for_viewer(jarl, viewer), ", ".join(chosen_names)]
			return ("%s resolves Warband." % _card_label_for_viewer(jarl, viewer)) if jarl != null else "Warband resolves."
		"durinn_secondborn_choice":
			var durinn := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var chosen := game_manager.get_card_by_uid(move.get("target_uid", ""))
			if durinn != null and chosen != null:
				return "%s reforges %s." % [_card_label_for_viewer(durinn, viewer), _card_label_for_viewer(chosen, viewer)]
			return ("%s resolves Reforge." % _card_label_for_viewer(durinn, viewer)) if durinn != null else "Reforge resolves."
		"kur_jara_tree_of_life_choice":
			var kur_jara := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var chosen_names: Array[String] = []
			for chosen_uid in move.get("chosen_uids", []):
				var chosen := game_manager.get_card_by_uid(str(chosen_uid))
				if chosen != null:
					chosen_names.append(_card_label_for_viewer(chosen, viewer))
			if kur_jara != null and not chosen_names.is_empty():
				return "%s completes Tree of Life using %s." % [_card_label_for_viewer(kur_jara, viewer), ", ".join(chosen_names)]
			return ("%s resolves Tree of Life." % _card_label_for_viewer(kur_jara, viewer)) if kur_jara != null else "Tree of Life resolves."
		"hunting_tactics_choice":
			var power := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var attacker := game_manager.get_card_by_uid(move.get("attacker_uid", ""))
			var chosen_names: Array[String] = []
			for chosen_uid in move.get("chosen_uids", []):
				var chosen := game_manager.get_card_by_uid(str(chosen_uid))
				if chosen != null:
					chosen_names.append(_card_label_for_viewer(chosen, viewer))
			if power != null and attacker != null and not chosen_names.is_empty():
				return "%s supports %s with %s." % [_card_label_for_viewer(power, viewer), _card_label_for_viewer(attacker, viewer), ", ".join(chosen_names)]
			if power != null and attacker != null:
				return "%s declines to support %s." % [_card_label_for_viewer(power, viewer), _card_label_for_viewer(attacker, viewer)]
			return "Hunting Tactics resolves."
		"gugalanna_celestial_charge_choice":
			var gugalanna := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var chosen := game_manager.get_card_by_uid(move.get("target_uid", ""))
			if gugalanna != null and chosen != null:
				return "%s charges down %s." % [_card_label_for_viewer(gugalanna, viewer), _card_label_for_viewer(chosen, viewer)]
			return ("%s resolves Celestial Charge." % _card_label_for_viewer(gugalanna, viewer)) if gugalanna != null else "Celestial Charge resolves."
		"giant_master_architect_choice":
			var architect := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var chosen := game_manager.get_card_by_uid(move.get("target_uid", ""))
			if architect != null and chosen != null:
				return "%s takes %s from the deck." % [_card_label_for_viewer(architect, viewer), _card_label_for_viewer(chosen, viewer)]
			return ("%s resolves Master Plan." % _card_label_for_viewer(architect, viewer)) if architect != null else "Master Plan resolves."
		"pai_long_autumn_king_choice":
			var pai_long := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var chosen := game_manager.get_card_by_uid(move.get("target_uid", ""))
			if pai_long != null and chosen != null:
				return "%s takes %s from the deck." % [_card_label_for_viewer(pai_long, viewer), _card_label_for_viewer(chosen, viewer)]
			return ("%s resolves Stormcloud." % _card_label_for_viewer(pai_long, viewer)) if pai_long != null else "Stormcloud resolves."
		"nergal_lion_choice":
			var lion := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var chosen := game_manager.get_card_by_uid(move.get("target_uid", ""))
			if lion != null and chosen != null:
				return "%s immolates %s." % [_card_label_for_viewer(lion, viewer), _card_label_for_viewer(chosen, viewer)]
			return ("%s resolves Immolate." % _card_label_for_viewer(lion, viewer)) if lion != null else "Immolate resolves."
		"gala_tura_destroyed_choice":
			var gala_tura := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var chosen_names: Array[String] = []
			for chosen_uid in move.get("chosen_uids", []):
				var chosen := game_manager.get_card_by_uid(str(chosen_uid))
				if chosen != null:
					chosen_names.append(_card_label_for_viewer(chosen, viewer))
			if gala_tura != null and not chosen_names.is_empty():
				return "%s returns %s to the deck." % [_card_label_for_viewer(gala_tura, viewer), ", ".join(chosen_names)]
			return ("%s resolves Water of Life." % _card_label_for_viewer(gala_tura, viewer)) if gala_tura != null else "Water of Life resolves."
		"nidhoggr_ravening_choice":
			var nidhoggr := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var chosen_names: Array[String] = []
			for chosen_uid in move.get("chosen_uids", []):
				var chosen := game_manager.get_card_by_uid(str(chosen_uid))
				if chosen != null:
					chosen_names.append(_card_label_for_viewer(chosen, viewer))
			if nidhoggr != null and not chosen_names.is_empty():
				return "%s's Ravening voids %s." % [_card_label_for_viewer(nidhoggr, viewer), ", ".join(chosen_names)]
			return ("%s resolves Ravening." % _card_label_for_viewer(nidhoggr, viewer)) if nidhoggr != null else "Ravening resolves."
		"gawain_healing_hands_choice":
			var gawain := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var target := game_manager.get_card_by_uid(move.get("target_uid", ""))
			if gawain != null and target != null:
				return "%s heals %s." % [_card_label_for_viewer(gawain, viewer), _card_label_for_viewer(target, viewer)]
			return ("%s resolves Healing Hands." % _card_label_for_viewer(gawain, viewer)) if gawain != null else "Healing Hands resolves."
		"tatzelwurm_dragon_heart_choice":
			var tatzelwurm := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var chosen := game_manager.get_card_by_uid(move.get("target_uid", ""))
			if tatzelwurm != null and chosen != null:
				return "%s takes %s from the deck." % [_card_label_for_viewer(tatzelwurm, viewer), _card_label_for_viewer(chosen, viewer)]
			return ("%s resolves Dragon Heart." % _card_label_for_viewer(tatzelwurm, viewer)) if tatzelwurm != null else "Dragon Heart resolves."
		"byggvir_reveal_choice":
			var byggvir := game_manager.get_card_by_uid(move.get("source_uid", ""))
			return ("%s resolves Brewing." % _card_label_for_viewer(byggvir, viewer)) if byggvir != null else "Brewing resolves."
		"nusku_well_of_fire_choice":
			var nusku := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var chosen := game_manager.get_card_by_uid(move.get("target_uid", ""))
			if nusku != null and chosen != null:
				return "%s chooses %s for Well of Fire." % [_card_label_for_viewer(nusku, viewer), _card_label_for_viewer(chosen, viewer)]
			return ("%s resolves Well of Fire." % _card_label_for_viewer(nusku, viewer)) if nusku != null else "Well of Fire resolves."
		"apollyons_demiurge_choice":
			var spell := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var chosen := game_manager.get_card_by_uid(move.get("target_uid", ""))
			if spell != null and chosen != null:
				return "%s chooses %s." % [_card_label_for_viewer(spell, viewer), _card_label_for_viewer(chosen, viewer)]
			return ("%s resolves." % _card_label_for_viewer(spell, viewer)) if spell != null else "Apollyon's Demiurge resolves."
		"dellingr_radiate_reveal_choice":
			return "Radiate allows %d Reveal ability(s) to resolve." % move.get("target_uids", []).size()
		"celestial_mischief_choice":
			var spell := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var raw_choice = move.get("choice", {})
			var choice: Dictionary = raw_choice if raw_choice is Dictionary else {}
			var chosen_effect := str(choice.get("effect", "")).strip_edges()
			if spell != null and chosen_effect == "followers":
				return "%s gains %d followers." % [_card_label_for_viewer(spell, viewer), CelestialMischief.FOLLOWERS_GAIN]
			if spell != null and chosen_effect == "snowballs":
				return "%s searches for Celestial Snowballs." % _card_label_for_viewer(spell, viewer)
			return ("%s resolves." % _card_label_for_viewer(spell, viewer)) if spell != null else "Celestial Mischief resolves."
		"ragnarok_discard_choice":
			var ragnarok := game_manager.get_card_by_uid(move.get("source_uid", ""))
			return ("%s forces a discard." % _card_label_for_viewer(ragnarok, viewer)) if ragnarok != null else "Ragnarok forces a discard."
		"foolish_optimism_choice":
			var spell := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var attacker := game_manager.get_card_by_uid(move.get("attacker_uid", ""))
			var defender := game_manager.get_card_by_uid(move.get("defender_uid", ""))
			if spell != null and attacker != null and defender != null:
				return "%s compels %s to attack %s." % [_card_label_for_viewer(spell, viewer), _card_label_for_viewer(attacker, viewer), _card_label_for_viewer(defender, viewer)]
			return ("%s fizzles." % _card_label_for_viewer(spell, viewer)) if spell != null else "Foolish Optimism fizzles."
		"compelled_attack_choice":
			var battle_cry := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var compelled_attacker := game_manager.get_card_by_uid(move.get("attacker_uid", ""))
			var compelled_target: Card = game_manager.get_card_by_uid(str(move.get("target_uid", ""))) if not str(move.get("target_uid", "")).is_empty() else null
			var compelled_defender: Player = null
			if compelled_target == null:
				var compelled_player_index := int(move.get("target_player_index", -1))
				if compelled_player_index >= 0 and compelled_player_index < game_manager.players.size():
					compelled_defender = game_manager.players[compelled_player_index]
			if battle_cry != null and compelled_attacker != null and compelled_target != null:
				return "%s compels %s to attack %s." % [_card_label_for_viewer(battle_cry, viewer), _card_label_for_viewer(compelled_attacker, viewer), _card_label_for_viewer(compelled_target, viewer)]
			if battle_cry != null and compelled_attacker != null and compelled_defender != null:
				return "%s compels %s to attack %s's followers." % [_card_label_for_viewer(battle_cry, viewer), _card_label_for_viewer(compelled_attacker, viewer), compelled_defender.player_name]
			return ("%s resolves a compelled attack." % _card_label_for_viewer(battle_cry, viewer)) if battle_cry != null else "Eris' Battle Cry resolves a compelled attack."
		"blessed_knights_choice":
			var knights := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var ward_kind := str(move.get("ward_kind", "")).replace("_", " ")
			return ("%s grants Blessed Ward against %s." % [_card_label_for_viewer(knights, viewer), ward_kind]) if knights != null else "Blessed Ward was chosen."
		"tezcatlipoca_active_titlacauan_choice":
			var tez := game_manager.get_card_by_uid(move.get("source_uid", ""))
			return ("%s resolves Titlacauan." % _card_label_for_viewer(tez, viewer)) if tez != null else "Titlacauan resolves."
		"nusku_active_core_flame_choice":
			var nusku := game_manager.get_card_by_uid(move.get("source_uid", ""))
			if bool(move.get("decline", false)):
				return ("%s declines Core Flame." % _card_label_for_viewer(nusku, viewer)) if nusku != null else "Core Flame was declined."
			return ("%s resolves Core Flame." % _card_label_for_viewer(nusku, viewer)) if nusku != null else "Core Flame resolves."
		"mummu_entropy_choice":
			var mummu := game_manager.get_card_by_uid(move.get("source_uid", ""))
			var chosen := game_manager.get_card_by_uid(move.get("chosen_uid", ""))
			var placement := str(move.get("placement", "prime")).capitalize()
			if mummu != null and chosen != null:
				return "%s chooses %s for %s." % [_card_label_for_viewer(mummu, viewer), placement, _card_label_for_viewer(chosen, viewer)]
			return ("%s resolves Entropy." % _card_label_for_viewer(mummu, viewer)) if mummu != null else "Entropy resolves."
		"prepare_card":
			var prepared_card := game_manager.get_card_by_uid(move.get("card_uid", ""))
			if prepared_card != null and prepared_card.get_controller() != null:
				return "%s prepared a card face-down." % prepared_card.get_controller().player_name
			return "A card was prepared face-down."
		"creature_move":
			var card := game_manager.get_card_by_uid(move.get("card_uid", ""))
			return ("%s moved." % _card_label_for_viewer(card, viewer)) if card else "Creature moved."
		"equip_action":
			var actor := game_manager.get_card_by_uid(move.get("card_uid", ""))
			var equipment := game_manager.get_card_by_uid(move.get("equipment_uid", ""))
			if actor == null or equipment == null or not str(move.get("interceptor_uid", "")).is_empty():
				return ""
			var actor_label := _card_label_for_viewer(actor, viewer)
			var equipment_label := _card_label_for_viewer(equipment, viewer)
			match move.get("action", "pick_up"):
				"pick_up":
					if equipment.has_method("can_be_used_as_steed_by"):
						return "%s mounts %s." % [actor_label, equipment_label]
					return "%s picks up %s." % [actor_label, equipment_label]
				"steal":
					return "%s steals %s." % [actor_label, equipment_label]
				"destroy":
					return "%s destroys %s." % [actor_label, equipment_label]
		"change_mode":
			var card := game_manager.get_card_by_uid(move.get("card_uid", ""))
			return ("%s changed stance." % _card_label_for_viewer(card, viewer)) if card else "Stance changed."
		"tiamat_upkeep_choice":
			var tiamat_card := game_manager.get_card_by_uid(str(move.get("card_uid", "")))
			return ("Mother of Demons returned %s to hand." % _card_label_for_viewer(tiamat_card, viewer)) if tiamat_card else "Mother of Demons returned a slotted creature to hand."
		"return_to_hand_choice":
			var return_card := game_manager.get_card_by_uid(str(move.get("card_uid", "")))
			return ("Resolved %s's escape choice." % _card_label_for_viewer(return_card, viewer)) if return_card else "Resolved a return-to-hand choice."
		"habrok_breakout_choice":
			var habrok := game_manager.get_card_by_uid(str(move.get("source_uid", "")))
			return ("%s resolved Breakout." % _card_label_for_viewer(habrok, viewer)) if habrok else "Breakout resolved."
		"end_turn":
			if _pending_stack_root_is_event("end_turn"):
				return "End-turn priority window."
			return "Turn ended."
	return ""

func _label_for_resolved_action(action: CardAction, viewer: Player = null) -> String:
	if action == null:
		return match_manager.last_resolution_text
	if bool(action.event_data.get("suppress_public_resolution_log", false)):
		return ""
	if not _action_involves_hidden_card(action, viewer):
		return match_manager.last_resolution_text
	match action.type:
		CardAction.Type.ATTACK:
			if action.interceptor != null:
				var attacker_label := _combat_card_label_for_viewer(action.attacker, viewer)
				if action.united_front_partner != null:
					attacker_label += " and " + _combat_card_label_for_viewer(action.united_front_partner, viewer)
				var interceptor_label := _combat_card_label_for_viewer(action.interceptor, viewer)
				return "%s intercepted %s. %s fought %s." % [
					interceptor_label,
					attacker_label,
					attacker_label,
					interceptor_label,
				]
			if action.target is Player:
				return "%s attacks %s's followers." % [_combat_card_label_for_viewer(action.attacker, viewer), (action.target as Player).player_name]
			if action.target is Card:
				return "%s fought %s." % [_combat_card_label_for_viewer(action.attacker, viewer), _combat_target_label_for_viewer(action.target, viewer)]
			return _combat_card_label_for_viewer(action.attacker, viewer) + " attacks."
		CardAction.Type.EVENT:
			return action.event_name.replace("_", " ").capitalize() + "."
		_:
			return _label_for_stack_move(action.card, action.target, viewer)

func _label_for_stack_move(card: Card, target = null, viewer: Player = null) -> String:
	if card == null:
		return ""
	if target != null:
		return "%s is targeting %s." % [_card_label_for_viewer(card, viewer), _target_label_for_viewer(target, viewer)]
	return _card_label_for_viewer(card, viewer) + " goes on the stack."

func _viewer_for_player_index(player_index: int) -> Player:
	if game_manager == null:
		return null
	if player_index == GameState.SPECTATOR_VIEWER_INDEX:
		return Player.create_spectator_viewer(spectator_reveals_all_hidden_cards)
	if player_index < 0 or player_index >= game_manager.players.size():
		return null
	return game_manager.players[player_index]

func _card_label_for_viewer(card: Card, viewer: Player = null) -> String:
	if card == null:
		return "Card"
	return card.get_log_display_name(viewer)

func _combat_card_label_for_viewer(card: Card, viewer: Player = null) -> String:
	if card == null:
		return "Card"
	return card.get_combat_log_display_name(viewer)

func _target_label_for_viewer(target, viewer: Player = null) -> String:
	if target is Card:
		return (target as Card).get_target_log_display_name(viewer)
	if target is Player:
		return (target as Player).player_name + "'s followers"
	return "target"

func _combat_target_label_for_viewer(target, viewer: Player = null) -> String:
	if target is Card:
		return (target as Card).get_combat_log_display_name(viewer)
	if target is Player:
		return (target as Player).player_name + "'s followers"
	return "target"

func _action_involves_hidden_card(action: CardAction, viewer: Player = null) -> bool:
	if viewer == null or action == null:
		return false
	for maybe_card in [action.card, action.attacker, action.united_front_partner, action.interceptor]:
		if maybe_card != null and (maybe_card as Card).is_hidden_from_viewer(viewer):
			return true
	if action.target is Card and (action.target as Card).is_hidden_from_viewer(viewer):
		return true
	return false
