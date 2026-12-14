extends RefCounted
class_name HeadlessMatchHost

## Owns the authoritative match transport/broadcast wiring.
## This keeps server responsibilities out of CombatMockGame's UI bootstrap.

const PromptRouterScript = preload("res://scripts/server/PromptRouter.gd")
const JsonStoreScript = preload("res://scripts/server/JsonStore.gd")
const NETWORK_MANAGER_NODE_NAME := "MatchNetworkManager"
const COMMAND_TYPES_ALLOWED_DURING_RECONNECT := {
	"forfeit": true,
	"forfeit_match": true,
}

signal game_event_received(event_type: String, data: Dictionary)
signal peer_disconnected(peer_id: int)
signal match_player_authenticated(player_index: int, session_id: String, was_reconnect: bool)
signal series_command_received(command: Dictionary, sender_info: Dictionary)

var game_manager: GameManager = null
var match_manager: MatchManager = null
var prompt_router = null
var network_manager: Node = null
var game_event_broadcaster: GameEventBroadcaster = null
var match_session = null
var series_between_games: bool = false

var _is_host: bool = false
var _is_client: bool = false
var _main_decks_before_reinforcements: Dictionary = {}
var _last_reinforcement_changes: Array[Dictionary] = []

func attach(p_game_manager: GameManager, p_match_manager: MatchManager, p_prompt_router) -> void:
	game_manager = p_game_manager
	match_manager = p_match_manager
	prompt_router = p_prompt_router

func configure_match_session(p_match_session) -> void:
	match_session = p_match_session
	if match_manager != null:
		match_manager.is_bot_self_play = match_session != null and match_session.is_bot_self_play()
	_refresh_spectator_reveal_flag()

func begin_reinforcement_phase() -> void:
	series_between_games = true
	_main_decks_before_reinforcements.clear()
	for session_id in match_session.player_session_ids:
		var submission: Dictionary = match_session.player_decks_by_session.get(session_id, {})
		var cards: Dictionary = submission.get("cards", {})
		_main_decks_before_reinforcements[session_id] = cards.duplicate()

func broadcast_spectator_reinforcement_phase() -> void:
	for peer_id in network_manager.spectator_peer_ids:
		_send_spectator_reinforcement_phase(int(peer_id))

func _send_spectator_reinforcement_phase(peer_id: int) -> void:
	network_manager.broadcast_event_to_peer(peer_id, "series_game_ended", {
		"winner_index": game_manager.players.find(game_manager.winning_player),
		"series": match_session.get_series_snapshot(),
		"result_message": game_manager.get_game_result_message(),
		"decks": _get_spectator_deck_payload(),
	})

func broadcast_next_series_game() -> void:
	var payload := {"series": match_session.get_series_snapshot()}
	for peer_id in network_manager.player_peer_ids.values():
		if int(peer_id) != 1:
			network_manager.broadcast_event_to_peer(int(peer_id), "series_game_started", payload)
	_last_reinforcement_changes.clear()
	for session_id in match_session.player_session_ids:
		var submission: Dictionary = match_session.player_decks_by_session.get(session_id, {})
		var previous: Dictionary = _main_decks_before_reinforcements[session_id]
		var current: Dictionary = submission.get("cards", {})
		_last_reinforcement_changes.append({
			"out": _get_removed_card_counts(previous, current),
			"in": _get_removed_card_counts(current, previous),
		})
	_main_decks_before_reinforcements.clear()
	for peer_id in network_manager.spectator_peer_ids:
		_send_spectator_series_game_started(int(peer_id))

func _send_spectator_series_game_started(peer_id: int) -> void:
	# Only authenticated spectators receive the confirmed card changes.
	network_manager.broadcast_event_to_peer(peer_id, "series_game_started", {
		"series": match_session.get_series_snapshot(),
		"reinforcement_changes": _last_reinforcement_changes,
		"decks": _get_spectator_deck_payload(),
	})

## Full main deck and Reinforcement lists for the between-games spectator
## screen. Only spectator payloads call this; player payloads stay personalized.
func _get_spectator_deck_payload() -> Array[Dictionary]:
	var decks: Array[Dictionary] = []
	if match_session == null:
		return decks
	var public_names: Array = match_session.get_public_player_names()
	for player_index in range(match_session.player_session_ids.size()):
		var session_id := str(match_session.player_session_ids[player_index]).strip_edges()
		var submission: Dictionary = match_session.player_decks_by_session.get(session_id, {})
		if not (submission is Dictionary):
			submission = {}
		var cards = submission.get("cards", {})
		var reinforcements = submission.get("reinforcements", {})
		decks.append({
			"player_name": str(public_names[player_index]) if player_index < public_names.size() \
				else "Player %d" % (player_index + 1),
			"cards": (cards as Dictionary).duplicate(true) if cards is Dictionary else {},
			"reinforcements": (reinforcements as Dictionary).duplicate(true) if reinforcements is Dictionary else {},
		})
	return decks

static func _get_removed_card_counts(before: Dictionary, after: Dictionary) -> Dictionary:
	var removed := {}
	for card_name in before:
		var count := int(before[card_name]) - int(after.get(card_name, 0))
		if count > 0:
			removed[card_name] = count
	return removed

## Bot self-play matches have no human seats and the host assigns every
## spectator the full visible-player set, so spectator log labels name
## hidden cards instead of masking them.
func _refresh_spectator_reveal_flag() -> void:
	if game_event_broadcaster == null:
		return
	game_event_broadcaster.spectator_reveals_all_hidden_cards = \
		match_session != null and match_session.is_bot_self_play()

func setup_transport(
	parent: Node,
	is_host: bool = false,
	is_client: bool = false,
	server_ip: String = "127.0.0.1",
	server_port: int = 12345,
	assign_local_host_player: bool = true,
	client_match_info: Dictionary = {},
	shared_worker: bool = false
) -> Node:
	_is_host = is_host
	_is_client = is_client

	var nm_script = load("res://scripts/Other/NetworkManager.gd")
	if nm_script == null:
		return null

	if parent == null or parent.get_tree() == null:
		return null
	var transport_root: Node = parent if shared_worker else parent.get_tree().root
	var network_manager_name := NETWORK_MANAGER_NODE_NAME
	if not shared_worker:
		var existing_transport := transport_root.get_node_or_null(NETWORK_MANAGER_NODE_NAME)
		if existing_transport != null:
			if existing_transport.get_parent() != null:
				existing_transport.get_parent().remove_child(existing_transport)
			existing_transport.queue_free()

	network_manager = nm_script.new()
	network_manager.name = network_manager_name
	# Client-hosted bot challenges with spectating bind a real socket and must
	# use the default multiplayer API scope, exactly like player-hosted matches.
	var spectate_listen := is_host and server_port <= 0 and not shared_worker \
		and bool(client_match_info.get("spectate_listen", false))
	# In-process matches must not inherit the authenticated lobby's transport.
	if shared_worker or (not is_client and (not is_host or (server_port <= 0 and not spectate_listen))):
		network_manager.use_current_scene_relative_path = true
	if shared_worker:
		# The multiplayer scope is this match subtree, keeping server-side APIs
		# isolated while preserving MatchNetworkManager as the RPC-relative path.
		network_manager.managed_multiplayer_root_path = parent.get_path()
	transport_root.add_child(network_manager)

	if is_host:
		if spectate_listen:
			# Client-hosted bot challenge with spectating: bind a random
			# ephemeral UDP port instead of staying purely in-process.
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			var bind_error: Error = ERR_CANT_CREATE
			for attempt in range(8):
				bind_error = network_manager.create_server(rng.randi_range(20000, 45000), assign_local_host_player)
				if bind_error == OK:
					break
			if bind_error != OK:
				_configure_in_process_authority(assign_local_host_player)
		elif server_port <= 0:
			_configure_in_process_authority(assign_local_host_player)
		else:
			network_manager.create_server(server_port, assign_local_host_player)
			if network_manager.last_server_error == OK and match_session != null and not match_session.match_websocket_url.is_empty():
				var ws_err: Error = network_manager.start_match_websocket_server(server_port)
				if ws_err != OK:
					network_manager.last_server_error = ws_err
	elif is_client:
		network_manager.create_match_client(
			server_ip, server_port,
			str(client_match_info.get("match_websocket_url", "")),
			bool(client_match_info.get("prefer_websocket", false)),
			int(client_match_info.get("spectator_punch_local_port", 0))
		)
	else:
		network_manager.is_server = true
		network_manager.local_player_index = 0
		network_manager.player_peer_ids.clear()
		network_manager.player_peer_ids[0] = 1

	if match_manager != null:
		match_manager.network_manager = network_manager
		network_manager.command_received.connect(_on_command_received)

	if is_host or is_client:
		network_manager.game_event_received.connect(_on_game_event_received)
		network_manager.peer_disconnected.connect(_on_peer_disconnected)

	return network_manager

func _on_command_received(command: Dictionary, sender_info: Dictionary) -> void:
	if match_manager == null:
		return
	var command_type := str(command.get("type", "")).strip_edges()
	if command_type == MatchCommandRegistry.SPECTATOR_PERSPECTIVE_COMMAND:
		var peer_id := int(sender_info.get("peer_id", -1))
		var player_index = command.get("player_index", -1)
		if match_manager.is_bot_self_play and network_manager != null and network_manager.is_spectator_peer(peer_id) \
				and player_index is int and player_index in [0, 1]:
			network_manager.spectator_perspective_by_peer[peer_id] = player_index
		return
	if command_type == "submit_reinforcements":
		series_command_received.emit(command, _resolve_command_sender_info(sender_info))
		return
	if match_session != null \
			and match_session.is_waiting_for_reconnect() \
			and not _is_command_allowed_during_reconnect(command_type):
		if network_manager != null:
			network_manager.reject_command(
				int(sender_info.get("peer_id", -1)),
				"Match paused while a player reconnects."
			)
		return
	match_manager.process_command(command, _resolve_command_sender_info(sender_info))

func _is_command_allowed_during_reconnect(command_type: String) -> bool:
	return bool(COMMAND_TYPES_ALLOWED_DURING_RECONNECT.get(command_type, false))

func _configure_in_process_authority(assign_local_host_player: bool) -> void:
	if network_manager == null:
		return
	network_manager.is_server = true
	network_manager.last_server_error = OK
	network_manager.local_player_index = 0 if assign_local_host_player else -1
	network_manager.player_peer_ids.clear()
	network_manager.spectator_peer_ids.clear()
	if assign_local_host_player:
		network_manager.player_peer_ids[0] = 1

func enable_authoritative_broadcasts() -> void:
	if network_manager == null or not _is_host or game_manager == null or match_manager == null:
		return
	game_event_broadcaster = GameEventBroadcaster.new(game_manager, match_manager, network_manager, prompt_router)
	_refresh_spectator_reveal_flag()
	if match_session == null:
		if not network_manager.peer_connected.is_connected(_on_peer_connected):
			network_manager.peer_connected.connect(_on_peer_connected)
	else:
		if not network_manager.match_join_requested.is_connected(_on_match_join_requested):
			network_manager.match_join_requested.connect(_on_match_join_requested)

func should_route_prompts_via_network() -> bool:
	return network_manager != null and _is_host

func should_receive_network_events() -> bool:
	return network_manager != null and (_is_host or _is_client)

func is_networked_client() -> bool:
	return _is_client

func _resolve_command_sender_info(sender_info: Dictionary) -> Dictionary:
	if sender_info.is_empty() or network_manager == null:
		return sender_info
	if int(sender_info.get("player_index", -1)) >= 0:
		return sender_info
	if match_session == null or not match_session.has_method("get_player_index_for_peer"):
		return sender_info
	var peer_id := int(sender_info.get("peer_id", -1))
	if peer_id <= 0:
		return sender_info
	var player_index := int(match_session.get_player_index_for_peer(peer_id))
	if player_index < 0:
		return sender_info
	network_manager.player_peer_ids[player_index] = peer_id
	var resolved_info := sender_info.duplicate(true)
	resolved_info["player_index"] = player_index
	return resolved_info

func _on_peer_connected(peer_id: int) -> void:
	network_manager.assign_peer_to_player(peer_id, 1)
	game_event_broadcaster.send_player_state(peer_id, 1, _get_match_join_state_message())

func _on_match_join_requested(join_request: Dictionary, sender_info: Dictionary) -> void:
	if network_manager == null or match_session == null:
		return
	var peer_id := int(sender_info.get("peer_id", -1))
	if peer_id <= 0:
		return
	var match_id := str(join_request.get("match_id", "")).strip_edges()
	var observer_mode := bool(join_request.get("observer_mode", false))
	var session_id := str(join_request.get("session_id", "")).strip_edges()
	var match_token := str(join_request.get("match_token", "")).strip_edges()
	if match_id != str(match_session.match_id):
		network_manager.deny_match_join(peer_id, "That match ID is no longer valid.")
		return
	if observer_mode:
		var observer_session_id := str(join_request.get("observer_session_id", "")).strip_edges()
		var observer_match_token := str(join_request.get("observer_match_token", "")).strip_edges()
		_refresh_spectator_visibility_from_launch_config()
		var spectator_authenticated: bool = match_session.authenticate_spectator(
			observer_session_id,
			observer_match_token,
			peer_id
		)
		# Bot self-play matches are public entries in the live bot-match list and
		# contain no human seats or private hands. Keep watching them read-only,
		# even if a dynamically issued spectator token was not refreshed yet.
		if not spectator_authenticated and match_session.is_bot_self_play() and match_session.tournament_id.is_empty():
			match_session.add_spectator_peer(peer_id)
			spectator_authenticated = true
		if not spectator_authenticated:
			network_manager.deny_match_join(peer_id, "Observer authentication failed.")
			return
		var visible_player_indices: Array[int] = match_session.get_spectator_visible_player_indices(observer_session_id)
		if match_session.is_bot_self_play():
			visible_player_indices = [0, 1]
		var spectator_info: Dictionary = match_session.to_spectator_match_info(observer_session_id)
		spectator_info["spectator_pacing_supported"] = match_session.is_bot_self_play()
		network_manager.approve_match_join(peer_id, -1, spectator_info)
		network_manager.set_spectator_visible_player_indices(peer_id, visible_player_indices)
		if series_between_games:
			_send_spectator_reinforcement_phase(peer_id)
		elif not _last_reinforcement_changes.is_empty() and not game_manager.is_game_over:
			_send_spectator_series_game_started(peer_id)
		game_event_broadcaster.send_player_state(
			peer_id, GameState.SPECTATOR_VIEWER_INDEX,
			game_manager.get_game_result_message() if game_manager.is_game_over else "Observing live match.",
			visible_player_indices
		)
		return
	var was_reconnect: bool = match_session.is_session_waiting_for_reconnect(session_id)
	var player_index := int(match_session.authenticate_join(session_id, match_token, peer_id))
	if player_index == -1:
		network_manager.deny_match_join(peer_id, "Match authentication failed.")
		return
	var join_info: Dictionary = match_session.to_match_info(session_id)
	network_manager.approve_match_join(peer_id, player_index, join_info)
	match_player_authenticated.emit(player_index, session_id, was_reconnect)
	if was_reconnect:
		_broadcast_match_event("peer_rejoined", {
			"player_index": player_index,
			"session_id": session_id,
		})
	if series_between_games:
		game_event_broadcaster.send_action_log_history(peer_id, player_index)
		return
	game_event_broadcaster.send_player_state(peer_id, player_index, _get_match_join_state_message())

func _get_match_join_state_message() -> String:
	if game_manager != null and game_manager.is_game_over:
		return game_manager.get_game_result_message()
	return "Connected! Syncing game state."

func _refresh_spectator_visibility_from_launch_config() -> void:
	if match_session == null:
		return
	var config_path := str(match_session.launch_config_path).strip_edges()
	if config_path.is_empty():
		return
	var config := JsonStoreScript.load_dictionary(config_path, {}, "HeadlessMatchHost")
	var configured_visibility = config.get("spectator_visible_player_indices_by_session", {})
	if configured_visibility is Dictionary:
		match_session.spectator_visible_player_indices_by_session = (configured_visibility as Dictionary).duplicate(true)
	var configured_tokens = config.get("spectator_match_tokens_by_session", {})
	if configured_tokens is Dictionary:
		match_session.spectator_match_tokens_by_session = (configured_tokens as Dictionary).duplicate(true)

func _on_game_event_received(event_type: String, data: Dictionary) -> void:
	game_event_received.emit(event_type, data)

func _on_peer_disconnected(peer_id: int) -> void:
	if match_session != null:
		network_manager.unassign_peer(peer_id)
		var disconnect_info: Dictionary = match_session.note_peer_disconnected(peer_id)
		if not disconnect_info.is_empty():
			_broadcast_match_event("peer_left", disconnect_info)
	peer_disconnected.emit(peer_id)

func _broadcast_match_event(event_type: String, data: Dictionary) -> void:
	if network_manager == null:
		return
	network_manager.game_event_received.emit(event_type, data)
	for player_index in network_manager.player_peer_ids.keys():
		var peer_id := int(network_manager.player_peer_ids[player_index])
		if peer_id == 1:
			continue
		network_manager.broadcast_event_to_peer(peer_id, event_type, data)
	for peer_id in network_manager.spectator_peer_ids:
		network_manager.broadcast_event_to_peer(int(peer_id), event_type, data)
