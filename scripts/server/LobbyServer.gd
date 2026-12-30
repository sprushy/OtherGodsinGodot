extends Node
class_name LobbyServer

const LobbyProtocolScript = preload("res://scripts/network/LobbyProtocol.gd")
const AppReleaseInfoScript = preload("res://scripts/client/AppReleaseInfo.gd")
const LobbyRoomScript = preload("res://scripts/server/LobbyRoom.gd")
const MatchSupervisorScript = preload("res://scripts/server/MatchSupervisor.gd")
const MatchSessionScript = preload("res://scripts/server/MatchSession.gd")
const NetworkManagerScript = preload("res://scripts/Other/NetworkManager.gd")
const PunchReflectorScript = preload("res://scripts/network/PunchReflector.gd")
const WebSocketEndpointsScript = preload("res://scripts/network/WebSocketEndpoints.gd")
const ProfileStoreScript = preload("res://scripts/server/ProfileStore.gd")
const AccountStoreScript = preload("res://scripts/server/AccountStore.gd")
const PasswordRecoveryMailerScript = preload("res://scripts/server/PasswordRecoveryMailer.gd")
const DeckStoreScript = preload("res://scripts/server/DeckStore.gd")
const FriendStoreScript = preload("res://scripts/server/FriendStore.gd")
const DeckValidatorScript = preload("res://scripts/server/DeckValidator.gd")
const MatchHistoryStoreScript = preload("res://scripts/server/MatchHistoryStore.gd")
const PracticeAutofillDeckFactoryScript = preload("res://scripts/server/PracticeAutofillDeckFactory.gd")
const RankedBotDeckPoolScript = preload("res://scripts/server/RankedBotDeckPool.gd")
const RankedProgressionScript = preload("res://scripts/server/RankedProgression.gd")
const RankedSeasonRolloverScript = preload("res://scripts/server/RankedSeasonRollover.gd")
const RankBadgeCatalog = preload("res://scripts/core/RankBadgeCatalog.gd")
const TournamentRunnerScript = preload("res://scripts/server/TournamentRunner.gd")
const JsonStoreScript = preload("res://scripts/server/JsonStore.gd")
const ServerPathsScript = preload("res://scripts/server/ServerPaths.gd")
const MaintenanceStateScript = preload("res://scripts/server/MaintenanceState.gd")
const LOBBY_EVENT_TYPE := "__lobby_event__"
const SEEK_TIMEOUT_SECONDS := 30 * 60
const SEEK_TIMEOUT_CHECK_INTERVAL_SECONDS := 5.0
const ROOM_MEMBER_RECONNECT_GRACE_SECONDS := 5 * 60
const DEDICATED_MATCH_ASSIGNMENT_POLL_SECONDS := 0.25
const DEDICATED_MATCH_ASSIGNMENT_TIMEOUT_SECONDS := 90.0
const BOT_SESSION_PREFIX := "BOT_"
const SERVER_BOT_AUTH_MODE := "bot"
const SERVER_BOT_TYPE_FUZZ := "practice_fuzz"
const ADMIN_USERNAMES_ENV := "OTHERGODS_ADMIN_USERNAMES"
const MAX_BOT_SELF_PLAY := 10
const MAX_CLIENT_BOT_WORKERS_PER_ACCOUNT := 6
const LEAGUE_ROUND_ROBIN_DEFAULT_MATCHES_PER_BOT := 50
# Debug-only rubric evaluation: a batch of freshly built bots plays until each
# has this many games, then the lobby builds fresh bots from the same rules.
const NEW_BOT_BATCH_GAME_LIMIT := 20
const NEW_BOT_BATCH_SIZE := 8
const BOT_SELF_PLAY_LIMIT_ENV := "OTHERGODS_BOT_SELF_PLAY_LIMIT"
const BOT_SELF_PLAY_FRAME_LIMIT := 0.055
const BOT_SELF_PLAY_MEMORY_RESERVE := 512 * 1024 * 1024
const BOT_SELF_PLAY_MEMORY_PER_WORKER := 256 * 1024 * 1024
const BOT_SELF_PLAY_RETRY_SECONDS := 30
## Idle-worker ceiling regardless of the configured bot_self_play_limit; each
## worker simulates on the lobby's single main thread, so this stays small.
const BOT_SELF_PLAY_MAX_IDLE_WORKERS := 2
const BOT_SELF_PLAY_BLOCK_LOG_INTERVAL_SECONDS := 60.0
## Server-bot challenge matches run in the challenger's own client (like the
## volunteer bot workers); the lobby only brokers the pairing and records the
## reported result. This bounds how long an unreported match may hold its room.
const LOCAL_BOT_MATCH_RESULT_TIMEOUT_SECONDS := 3 * 60 * 60
const LOCAL_BOT_MATCH_RESULT_RELAY_GRACE_SECONDS := 5.0
# The bot pack a client keeps for rated seeks that outlive its lobby
# connection spans OFFLINE_BOT_PACK_LEAGUE_SPAN leagues (LobbyProtocol) on
# either side of the player's rank and carries this many bots per league for
# each rated format.
const OFFLINE_BOT_PACK_BOTS_PER_LEAGUE := 3
# Server-update maintenance window: the update script flags downtime, the
# lobby notifies every connected player, and live lobby state (sessions and
# rooms) is snapshotted so the replacement lobby can restore it seamlessly.
const MAINTENANCE_POLL_INTERVAL_SECONDS := 1.0
## A maintenance notice that stays active this long while the lobby is
## listening may mean the updater failed to write its ended tombstone;
## the lobby stays paused (no seeks, no self-play) until it clears, so make
## that state loud instead of silent.
const MAINTENANCE_STUCK_WARN_MSEC := 10 * 60 * 1000
const LIVE_STATE_FILE_NAME := "lobby_live_state.json"
const LIVE_STATE_MAX_AGE_SECONDS := 30 * 60
## A tournament bot-vs-bot job is held briefly before it is offered to a local
## bot worker; if the volunteer stalls, the room is requeued for another host.
const TOURNAMENT_BOT_WORK_TTL_SECONDS := 10 * 60
## How long the lobby waits for a client-hosted match's host to acknowledge a
## spectator approval before telling the spectator the match is not watchable.
# A client host can receive the approval before its match session exists and
# queue token registration until launch. Five seconds was too short for that
# handoff and caused spectators to be rejected after the host was ready.
const MATCH_SPECTATOR_ACK_TIMEOUT_SECONDS := 20.0
# Hole punching: a single reflector socket next to the lobby keeps zero-session
# UDP bounce records; the fallback port scan covers crowded deployments.
const PUNCH_REFLECTOR_PORT_ATTEMPTS := 10
const PUNCH_DISCOVERY_BOUNCE_TTL_SECONDS := 30.0
const TOURNAMENT_SPECTATE_READY_TIMEOUT_MSEC := 30000
const PUNCH_CLIENT_BOUNCE_TTL_SECONDS := 20.0
const LOCAL_BOT_MATCH_PUNCH_RELAY_INTERVAL_MSEC := 1000
const ISSUE_REPORT_COOLDOWN_SECONDS := 60
const BOT_PROPOSAL_COOLDOWN_SECONDS := 60
const ALLOW_INSECURE_ACCOUNT_AUTH_ENV := "OTHERGODS_ALLOW_INSECURE_ACCOUNT_AUTH"
const ALLOW_INSECURE_ACCOUNT_AUTH_SETTING := "application/config/allow_insecure_account_auth"

signal local_room_snapshot_updated(snapshot: Dictionary)
signal room_list_updated(rooms: Array)
signal local_match_assigned(match_info: Dictionary)
signal status_changed(message: String)

var advertised_host: String = "127.0.0.1"
var lobby_port: int = LobbyProtocolScript.PORT
var match_port: int = LobbyProtocolScript.MATCH_PORT
var ws_port: int = 0
var is_listening: bool = false
var use_dedicated_match_processes: bool = true
var allow_in_process_match_fallback: bool = true
var server_bots_enabled: bool = true
var server_bot_self_play_limit: int = 0
var trace_network: bool = false
var trace_file_path: String = ""
var multiplayer_mount_path: NodePath = NodePath("")
var use_default_multiplayer: bool = false
var allow_insecure_account_auth: bool = false
var start_ranked_season_two := false
var _ranked_season_cutover_unix := 0.0
var _ranked_season_roster_version := 0

var sessions_by_id: Dictionary = {}
var session_id_by_peer: Dictionary = {}
var rooms_by_id: Dictionary = {}
var room_id_by_session: Dictionary = {}
var local_session_id: String = ""
var match_supervisor = null
var network_manager: Node = null
var ws_transport: Node = null
var punch_reflector: Node = null
var profile_store = null
var account_store = null
var recovery_mailer = null
var _recovery_request_times: Array[int] = []
var deck_store = null
var friend_store = null
var deck_validator = null
var match_history_store = null
var server_bot_deck_factory = null
var tournament_runner = null

var _seek_timeout_check_elapsed: float = 0.0
var _server_bot_seed_counter: int = 0
# Bot ladders replay separate Bo1 and Bo3 result streams so records, stars,
# quarantine, and trials stay per-format, but bot identities (decklists plus
# display names) are reconciled across both pools after every refresh, so one
# bot name always means the same deck on either ladder. `_ranked_bot_deck_pool`
# stays as the Bo1 pool name for existing callers and stored state; Bo3 uses its
# own pool, result replay, and persistence file.
var _ranked_bot_deck_pool := RankedBotDeckPoolScript.new()
var _ranked_bot_deck_pool_bo3 := RankedBotDeckPoolScript.new(3)
var _bot_deck_rng := RandomNumberGenerator.new()
var _lobby_frame_seconds := 0.0
var _next_bot_self_play_msec := 0
var _bot_self_play_block_log_msec: Dictionary = {}
var _punch_reflector_port: int = 0
var _punch_ready_last_msec_by_key: Dictionary = {}
var _client_bot_jobs: Dictionary = {}
# Tournament bot-vs-bot rooms waiting for a volunteer client's local bot worker.
# Kept separate from ordinary bot work so the bracket can reclaim/requeue a
# room when a volunteer disconnects or fails to report.
var _pending_tournament_bot_rooms: Array[String] = []
var _tournament_bot_work_by_room_id: Dictionary = {}
var _pending_league_pairings: Array = []
# Debug-only rubric batches, keyed by match format. Each value holds `serial`,
# `decks` (list id -> deck submission), and `records` (list id -> game counts).
var _new_rubric_bot_batches: Dictionary = {}
var _local_bot_matches_by_id: Dictionary = {}
var _spectator_acks_by_key: Dictionary = {}
var _issue_report_last_submit_by_peer: Dictionary = {}
var _bot_proposal_last_submit_by_account: Dictionary = {}
var _maintenance_active := false
var _maintenance_stuck_warned := false
var _maintenance_active_since_msec: int = 0
var _maintenance_notice_state: Dictionary = {}
var _maintenance_poll_elapsed := 0.0

# Ladder cache — the full sorted ladder is expensive to rebuild on every request.
# It is rebuilt only when _ladder_cache_dirty is true, then reused for subsequent
# requests until something mutates bot standings or match history.
var _ladder_cache: Array[Dictionary] = []
var _ladder_cache_bo3: Array[Dictionary] = []
var _ladder_cache_dirty: bool = true
var _ladder_cache_bo3_dirty: bool = true
var _ladder_cache_last_build_msec: int = 0
var _ladder_cache_bo3_last_build_msec: int = 0
const LADDER_CACHE_MIN_REBUILD_INTERVAL_MSEC: int = 1500
const TOP_BOT_HOSTING_LIMIT := 50
# Recent-result notifications track bots in the top 100 and human players deeper.
const LADDER_NOTIFICATION_DEPTH := 100
const PLAYER_LADDER_NOTIFICATION_DEPTH := 200
const TOP_TEN_NOTIFICATION_DEPTH := 10

# Pool rebuild is expensive (replays all bot match results). Only rebuild when
# something has actually changed since the last refresh.
var _pool_dirty: bool = true
var _pool_state_paths: Dictionary = {}
var _pools_synced_from_results: bool = false
var _startup_pool_refresh_pending := false
var _startup_pool_thread: Thread
var _startup_pool_retry_msec := 0
var _startup_pool_started_msec := 0
var _ranked_season_opening_pending := false
# Per-format result buckets for the two bot pools. Maintained by appending only
# newly recorded results, so the full history is split once instead of on every
# pool refresh.
var _pool_results_by_format := {1: [] as Array[Dictionary], 3: [] as Array[Dictionary]}
var _pool_results_bucketed_count := 0
var _pool_results_boundary_id := ""
var _bot_self_play_format_index: int = 0

# Room-list broadcast throttle — limits broadcasts to at most once per second so
# rapid room churn (e.g. bot self-play cycling) does not flood every connected peer.
var _room_list_broadcast_pending: bool = false
var _room_list_broadcast_last_msec: int = 0
const _ROOM_LIST_BROADCAST_MIN_INTERVAL_MSEC: int = 1000

# Bot-history broadcast throttle. Building the history page is expensive (it can
# refresh the bot pools and rebuild the ladder), so bursts of bot-work events
# coalesce instead of each paying the full chain.
var _bot_history_broadcast_pending: bool = false
var _bot_history_broadcast_last_msec: int = 0
const _BOT_HISTORY_BROADCAST_MIN_INTERVAL_MSEC: int = 1500

# Owner-bot deck fingerprints, cached per list id and cleared whenever the bot
# pools refresh (community syncs and adoptions are the only ways deck content
# changes). Avoids re-hashing every owned bot's full deck on each ladder rebuild.
var _bot_deck_fingerprints_by_list_id: Dictionary = {}

# Slow-path diagnostics: expensive rebuilds log (rate-limited) only when they
# exceed this budget, so healthy servers stay silent in the log.
const _SLOW_PATH_LOG_THRESHOLD_MSEC: int = 25
const _SLOW_PATH_LOG_INTERVAL_MSEC: int = 60000

func _invalidate_ladder_cache() -> void:
	_ladder_cache_dirty = true
	_ladder_cache_bo3_dirty = true
	_pool_dirty = true

func _clear_ladder_caches() -> void:
	_ladder_cache.clear()
	_ladder_cache_bo3.clear()
	_invalidate_ladder_cache()

## Community submissions change rarely; a deletion (or quarantine/submission) only
## changes the submission set, not the result stream, so the pools can re-sync
## from the bot directory alone — no result-stream replay, no dedicated-results
## scan, and no join of the background parse.
func _sync_community_bots_into_pools() -> void:
	if _startup_pool_refresh_pending:
		_pool_dirty = true
		return
	if not _pools_synced_from_results:
		return
	var community_bots := _load_community_bots_by_id()
	for best_of in [1, 3]:
		_bot_pool(best_of).sync_community_bots(community_bots)
	_bot_deck_fingerprints_by_list_id.clear()
	for best_of in [1, 3]:
		var bot_pool := _bot_pool(best_of)
		if _pool_state_paths.has(best_of) and bot_pool.needs_save():
			bot_pool.save_state(_pool_state_paths[best_of], (_pool_results_by_format[best_of] as Array[Dictionary]).size())

func _bot_pool(best_of: int) -> RankedBotDeckPoolScript:
	return _ranked_bot_deck_pool_bo3 if int(best_of) == 3 else _ranked_bot_deck_pool

func _bot_pool_state_path(best_of: int) -> String:
	var pool_state_name := "bot_pool_state_bo3" if best_of == 3 else "bot_pool_state"
	if _ranked_season_cutover_unix <= 0.0:
		return pool_state_name + ".json"
	if _ranked_season_roster_version >= RankedSeasonRolloverScript.ROSTER_VERSION:
		return pool_state_name + "_season_2_roster_v%d.json" % _ranked_season_roster_version
	return pool_state_name + "_season_2_open_roster.json"

func _configure_ranked_season() -> void:
	var path := ServerPathsScript.get_server_data_file_path(RankedSeasonRolloverScript.STORE_FILE)
	var season := JsonStoreScript.load_dictionary(path, {}, "RankedSeasonRollover")
	if season.is_empty() and start_ranked_season_two and not FileAccess.file_exists(path) \
			and not FileAccess.file_exists(path + ".bak"):
		_ranked_season_opening_pending = true
		return
	var rosters := RankedSeasonRolloverScript.load_rosters(path, season)
	var cutover := float(season.get("cutover_unix", 0))
	if cutover <= 0.0 or not rosters.has("1") or not rosters.has("3"):
		if not season.is_empty() or FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak"):
			push_error("LobbyServer: Season 2 rollover file is invalid.")
		return
	var roster_version := int(season.get("roster_version", 1))
	if roster_version < RankedSeasonRolloverScript.ROSTER_VERSION:
		var corrected := _requalify_ranked_season(path, rosters, cutover)
		if not corrected.is_empty():
			rosters = corrected["rosters"]
			roster_version = int(corrected["roster_version"])
	_ranked_season_cutover_unix = cutover
	_ranked_season_roster_version = roster_version
	match_history_store.set_ranked_season_cutover(cutover)
	match_supervisor.ranked_season_cutover_unix = cutover
	for best_of in [1, 3]:
		_bot_pool(best_of).start_ranked_season(rosters[str(best_of)])
		(_pool_results_by_format[best_of] as Array[Dictionary]).clear()
	_pool_results_bucketed_count = 0
	_pool_results_boundary_id = ""
	_pool_state_paths.clear()
	_clear_ladder_caches()
	print("LobbyServer: ranked Season 2 active (UTC %s)." % Time.get_datetime_string_from_unix_time(int(cutover)))

func _requalify_ranked_season(path: String, rosters: Dictionary, cutover: float) -> Dictionary:
	# The original rollover saved the Season 1 pools before switching paths.
	# Their standings retain the per-format top-four and ratio evidence.
	var bo1 := RankedBotDeckPoolScript.new()
	var bo3 := RankedBotDeckPoolScript.new()
	if not bo1.load_state(ServerPathsScript.get_server_data_file_path("bot_pool_state.json")) \
			or not bo3.load_state(ServerPathsScript.get_server_data_file_path("bot_pool_state_bo3.json")):
		push_warning("LobbyServer: Season 2 roster correction requires both saved Season 1 bot pools.")
		return {}
	var corrected := RankedSeasonRolloverScript.requalify(rosters, bo1, bo3, cutover)
	if corrected.is_empty():
		push_warning("LobbyServer: the saved Season 1 bot pools did not cover the full Season 2 opening roster.")
		return {}
	if not RankedSeasonRolloverScript.save(path, corrected):
		push_warning("LobbyServer: could not commit the corrected Season 2 roster.")
		return {}
	# The versioned pool cache will replay Season 2 results from the corrected
	# opening roster, preserving each existing deck's ID and match history.
	return corrected

static func get_dedicated_bot_self_play_limit(launch_args: Dictionary) -> int:
	var default_limit := MAX_BOT_SELF_PLAY
	if OS.has_environment(BOT_SELF_PLAY_LIMIT_ENV):
		default_limit = int(OS.get_environment(BOT_SELF_PLAY_LIMIT_ENV))
	return clampi(int(launch_args.get("bot_self_play_limit", default_limit)), 0, MAX_BOT_SELF_PLAY)

func _ready() -> void:
	_bot_deck_rng.randomize()
	allow_insecure_account_auth = _runtime_allows_insecure_account_auth()
	_ensure_profile_store()
	_ensure_account_store()
	_ensure_deck_store()
	_ensure_friend_store()
	_ensure_deck_validator()
	_ensure_match_history_store()
	_ensure_server_bot_deck_factory()
	_ensure_match_supervisor()
	_ensure_tournament_runner()
	_ensure_network_manager()

func _exit_tree() -> void:
	if _startup_pool_thread != null:
		_startup_pool_thread.wait_to_finish()
		_startup_pool_thread = null
	if match_history_store != null and match_history_store.has_method("wait_for_async_load"):
		match_history_store.wait_for_async_load()
	if match_history_store != null and match_history_store.has_method("wait_for_archive_save"):
		match_history_store.wait_for_archive_save()

func _process(delta: float) -> void:
	if tournament_runner != null:
		tournament_runner.tick(delta)
	if not is_listening:
		_seek_timeout_check_elapsed = 0.0
		return
	_lobby_frame_seconds = lerpf(_lobby_frame_seconds, delta, 0.08)
	if _startup_pool_refresh_pending:
		_poll_startup_bot_pool_refresh()
	if _bot_history_broadcast_pending:
		_broadcast_bot_match_history()
	_maintenance_poll_elapsed += delta
	if _maintenance_poll_elapsed >= MAINTENANCE_POLL_INTERVAL_SECONDS:
		_maintenance_poll_elapsed = 0.0
		_poll_maintenance_state()
	_seek_timeout_check_elapsed += delta
	if _seek_timeout_check_elapsed < SEEK_TIMEOUT_CHECK_INTERVAL_SECONDS:
		return
	_seek_timeout_check_elapsed = 0.0
	if _maintenance_active:
		# Room-member grace, seek timeouts, and player-host expiry all measure
		# wall-clock time; freeze them while the server updates so restored
		# seats are not evicted during the downtime.
		return
	_expire_stale_seeks()
	_expire_client_bot_jobs()
	_expire_disconnected_room_members()
	_expire_abandoned_player_host_matches()
	_expire_stale_local_bot_matches()
	_ensure_server_bot_seeks()
	_maintain_bot_self_play()

func start_server(p_advertised_host: String = "127.0.0.1", port: int = LobbyProtocolScript.PORT, p_match_port: int = LobbyProtocolScript.MATCH_PORT, p_ws_port: int = LobbyProtocolScript.WS_PORT) -> Error:
	if is_listening:
		return OK
	var public_ws_url := WebSocketEndpointsScript.public_base_url()
	if not public_ws_url.is_empty() and (not WebSocketEndpointsScript.is_valid_base_url(public_ws_url) or p_ws_port <= 0):
		status_changed.emit("Public WebSocket URL must be a wss:// origin with an enabled backend listener.")
		return ERR_INVALID_PARAMETER
	allow_insecure_account_auth = _runtime_allows_insecure_account_auth()

	advertised_host = p_advertised_host.strip_edges()
	if advertised_host.is_empty():
		advertised_host = "127.0.0.1"

	lobby_port = port
	match_port = p_match_port
	_ensure_match_supervisor()
	if match_supervisor != null:
		match_supervisor.public_websocket_url = public_ws_url
		match_supervisor.configure(
			advertised_host,
			match_port,
			use_dedicated_match_processes,
			"",
			"",
			allow_in_process_match_fallback
		)

	_ensure_network_manager()
	if network_manager == null:
		status_changed.emit("Failed to initialize lobby network transport.")
		return ERR_UNAVAILABLE

	var err: Error = network_manager.create_server(lobby_port, false)
	if err != OK:
		status_changed.emit("Failed to start lobby server on port %d." % lobby_port)
		return err

	ws_port = max(0, p_ws_port)
	if ws_port > 0:
		var ws_err := _start_websocket_transport(ws_port)
		if ws_err != OK and not public_ws_url.is_empty():
			stop_server()
			return ws_err

	_ensure_match_history_store()
	_startup_pool_refresh_pending = true
	_pools_synced_from_results = false
	if _startup_pool_thread == null:
		_startup_pool_started_msec = 0
	_configure_ranked_season()
	if match_history_store != null:
		match_history_store.begin_load_dedicated_results_async()
	is_listening = true
	_start_punch_reflector()
	_recover_from_maintenance_restart()
	_trace("listening on %s:%d" % [advertised_host, lobby_port])
	status_changed.emit("Lobby server listening on %s:%d" % [advertised_host, lobby_port])
	# Unranked bot seeks appear from the first seek tick; ranked seeks and bot
	# self-play wait for the pools to sync from loaded results (see
	# _ensure_server_bot_seeks and _maintain_bot_self_play).
	return OK

## UDP bounce endpoint for NAT hole punching. Failure never blocks the lobby:
## clients without it simply stay on the UPnP/LAN spectate paths.
func _start_punch_reflector() -> void:
	if punch_reflector != null:
		return
	var candidate := PunchReflectorScript.new()
	candidate.name = "PunchReflector"
	add_child(candidate)
	var base_port := int(LobbyProtocolScript.PUNCH_REFLECTOR_PORT)
	for attempt in PUNCH_REFLECTOR_PORT_ATTEMPTS:
		var port := base_port + attempt
		if candidate.setup(port):
			punch_reflector = candidate
			_punch_reflector_port = port
			_trace("punch reflector listening on port %d" % port)
			return
	candidate.queue_free()
	status_changed.emit("Punch reflector could not bind port %d..%d; spectating falls back to UPnP and LAN only." % [
		base_port, base_port + PUNCH_REFLECTOR_PORT_ATTEMPTS - 1
	])

## Secondary transport for restrictive networks: WebSocket over TCP, so clients
## behind firewalls that drop UDP can still reach the lobby. Runs as a second
## NetworkManager instance whose peer ids are namespaced before they reach the
## shared lobby logic; a ws bind failure never blocks the ENet lobby.
func _start_websocket_transport(p_ws_port: int) -> Error:
	if ws_transport != null:
		return OK
	var ws_network_manager: Node = NetworkManagerScript.new()
	ws_network_manager.name = "LobbyTransportWS"
	ws_network_manager.trace_file_path = trace_file_path
	ws_network_manager.use_current_scene_relative_path = true
	ws_network_manager.validate_match_command_types = false
	ws_network_manager.set("is_websocket_transport", true)
	add_child(ws_network_manager)
	var ws_err: Error = ws_network_manager.create_server_websocket(p_ws_port)
	if ws_err != OK:
		status_changed.emit("Lobby WebSocket fallback unavailable on port %d." % p_ws_port)
		ws_network_manager.queue_free()
		return ws_err
	ws_transport = ws_network_manager
	network_manager.set("websocket_transport", ws_transport)
	if not ws_transport.command_received.is_connected(_on_network_command_received):
		ws_transport.command_received.connect(_on_network_command_received)
	if not ws_transport.peer_disconnected.is_connected(_on_peer_disconnected):
		ws_transport.peer_disconnected.connect(_on_peer_disconnected)
	status_changed.emit("Lobby WebSocket fallback listening on %s:%d" % [advertised_host, p_ws_port])
	return OK

func stop_server() -> void:
	if ws_transport != null:
		ws_transport.disconnect_client()
		ws_transport.queue_free()
		ws_transport = null
	if punch_reflector != null:
		punch_reflector.shutdown()
		punch_reflector.queue_free()
		punch_reflector = null
	_punch_reflector_port = 0
	_punch_ready_last_msec_by_key.clear()
	if network_manager != null:
		network_manager.set("websocket_transport", null)
		network_manager.disconnect_client()
	is_listening = false
	advertised_host = "127.0.0.1"
	lobby_port = LobbyProtocolScript.PORT
	match_port = LobbyProtocolScript.MATCH_PORT
	ws_port = 0
	_seek_timeout_check_elapsed = 0.0
	_lobby_frame_seconds = 0.0
	_bot_history_broadcast_pending = false
	_bot_history_broadcast_last_msec = 0
	_next_bot_self_play_msec = 0
	_maintenance_active = false
	_maintenance_active_since_msec = 0
	_maintenance_stuck_warned = false
	_maintenance_notice_state = {}
	_maintenance_poll_elapsed = 0.0
	_warming_requests_by_peer.clear()
	sessions_by_id.clear()
	session_id_by_peer.clear()
	rooms_by_id.clear()
	room_id_by_session.clear()
	local_session_id = ""
	if match_supervisor != null:
		match_supervisor.clear()

func create_local_guest_session(player_name: String = "Host") -> Dictionary:
	var existing: Dictionary = _get_local_session()
	if not existing.is_empty():
		return existing.duplicate(true)

	_ensure_profile_store()
	var profile := {}
	if profile_store != null:
		profile = profile_store.login_profile("", player_name)
	var session: Dictionary = _create_session(
		player_name,
		1,
		true,
		str(profile.get("profile_id", ""))
	)
	local_session_id = str(session.get("session_id", ""))
	return session.duplicate(true)

func create_room_for_local_session(is_ranked: bool = true, best_of: int = 1) -> Dictionary:
	if local_session_id.is_empty():
		return {}
	var room: LobbyRoom = _create_room_for_session(local_session_id, is_ranked, best_of)
	return room.to_snapshot(sessions_by_id)

func set_local_ready(is_ready: bool) -> void:
	if local_session_id.is_empty():
		return
	_set_ready_for_session(local_session_id, is_ready)

func get_local_room_snapshot() -> Dictionary:
	var room_id: String = str(room_id_by_session.get(local_session_id, ""))
	if room_id.is_empty() or not rooms_by_id.has(room_id):
		return {}
	var room: LobbyRoom = rooms_by_id[room_id]
	return room.to_snapshot(sessions_by_id)

func get_match_session(match_id: String):
	if match_supervisor == null:
		return null
	return match_supervisor.get_match(match_id)


## See MatchSupervisor.is_match_live. A session object can outlive its runtime,
## so bracket recovery must check liveness instead of mere presence.
func is_match_session_live(match_id: String) -> bool:
	if match_supervisor == null:
		return false
	return match_supervisor.is_match_live(match_id)


## Runs the supervisor's normal close path for one match, which emits
## match_closed and lets tournament rooms resolve with a recorded result.
func refresh_match_session(match_id: String) -> void:
	if match_supervisor == null:
		return
	match_supervisor.refresh_match_status(match_id)


func discard_stale_match_session(match_id: String) -> void:
	if match_supervisor == null:
		return
	match_supervisor.discard_stale_match(match_id)

# Cold start: history-dependent requests that arrive while the dedicated
# results load is still running are queued (latest per peer and message type)
# and replayed when the load lands, so the first client after an update can
# never freeze the lobby's main thread on the loader. Clients see the same
# wait they see today for these pages, but the lobby keeps serving everyone.
const _HISTORY_WARMING_REQUEST_TYPES: Dictionary = {
	LobbyProtocolScript.REQUEST_BOT_MATCH_HISTORY: true,
	LobbyProtocolScript.REQUEST_PROFILE_SUMMARY: true,
	LobbyProtocolScript.REQUEST_BOT_LADDER: true,
	LobbyProtocolScript.REQUEST_BOT_DECK: true,
	LobbyProtocolScript.REQUEST_BOT_RECORD: true,
	LobbyProtocolScript.REQUEST_RANKED_GOD_RECORDS: true,
	LobbyProtocolScript.SET_RANK_BADGE: true,
	LobbyProtocolScript.REQUEST_BOT_WORK: true,
	LobbyProtocolScript.SUBMIT_BOT_WORK_RESULT: true,
	LobbyProtocolScript.REQUEST_OFFLINE_BOT_PACK: true,
	LobbyProtocolScript.SUBMIT_OFFLINE_BOT_RESULTS: true,
	LobbyProtocolScript.SEED_BOT_LEAGUE: true,
	LobbyProtocolScript.FINALIZE_BOT_LEAGUE: true,
	LobbyProtocolScript.REQUEST_BOT_LEAGUE_STATUS: true,
	LobbyProtocolScript.RUN_LEAGUE_ROUND_ROBIN: true,
	LobbyProtocolScript.CLEAR_LEAGUE_BOTS: true,
	LobbyProtocolScript.REBUILD_LEAGUE_RECORDS: true,
	LobbyProtocolScript.DUMP_BOT_DECK_RESULTS: true,
	LobbyProtocolScript.REGISTER_TOURNAMENT: true,
	LobbyProtocolScript.ADMIN_SET_TOURNAMENT_STATUS: true,
	LobbyProtocolScript.ADMIN_ADD_TOURNAMENT_BOT: true,
	LobbyProtocolScript.ADMIN_ADD_TOURNAMENT_USER: true,
}
var _warming_requests_by_peer: Dictionary = {}

func _handle_request(peer_id: int, message: Dictionary) -> void:
	var validation_error: String = LobbyProtocolScript.validate_request(message)
	if not validation_error.is_empty():
		_send_error_to_peer(peer_id, validation_error)
		return

	_expire_stale_seeks()

	var message_type: String = LobbyProtocolScript.get_type(message)
	var payload: Dictionary = LobbyProtocolScript.get_payload(message)

	if _HISTORY_WARMING_REQUEST_TYPES.has(message_type) and _is_history_warming():
		_queue_history_warming_request(peer_id, message)
		return

	match message_type:
		LobbyProtocolScript.REQUEST_PASSWORD_RESET:
			_handle_password_recovery(peer_id, payload, false)
		LobbyProtocolScript.RESET_PASSWORD:
			_handle_password_recovery(peer_id, payload, true)
		LobbyProtocolScript.LOGIN_GUEST:
			_send_error_to_peer(peer_id, "Guest sign-in is no longer supported.")
		LobbyProtocolScript.LOGIN_ACCOUNT:
			_handle_login_account(peer_id, payload)
		LobbyProtocolScript.REGISTER_ACCOUNT:
			_handle_register_account(peer_id, payload)
		LobbyProtocolScript.CLAIM_LEGACY_ACCOUNT:
			_handle_claim_legacy_account(peer_id, payload)
		LobbyProtocolScript.UPDATE_ACCOUNT_SETTINGS:
			_handle_update_account_settings(peer_id, payload)
		LobbyProtocolScript.CREATE_ROOM:
			var session: Dictionary = _get_session_for_peer(peer_id)
			if session.is_empty():
				_send_error_to_peer(peer_id, "Join the lobby before creating a room.")
				return
			var room: LobbyRoom = _create_room_for_session(
				str(session.get("session_id", "")),
				_payload_is_ranked(payload),
				_payload_best_of(payload)
			)
			_broadcast_room_snapshot(room)
		LobbyProtocolScript.LIST_ROOMS:
			_send_room_list_to_peer(peer_id)
		LobbyProtocolScript.JOIN_ROOM:
			var join_session: Dictionary = _get_session_for_peer(peer_id)
			if join_session.is_empty():
				_send_error_to_peer(peer_id, "Join the lobby before entering a room.")
				return
			_join_room_for_session(str(join_session.get("session_id", "")), str(payload.get("room_id", "")))
		LobbyProtocolScript.REJOIN_ROOM:
			var rejoin_session: Dictionary = _get_session_for_peer(peer_id)
			if rejoin_session.is_empty():
				_send_error_to_peer(peer_id, "Join the lobby before rejoining a match.")
				return
			_rejoin_room_for_session(str(rejoin_session.get("session_id", "")), str(payload.get("room_id", "")))
		LobbyProtocolScript.OBSERVE_ROOM:
			var observe_session: Dictionary = _get_session_for_peer(peer_id)
			if observe_session.is_empty():
				_send_error_to_peer(peer_id, LobbyProtocolScript.OBSERVE_ROOM_AUTH_ERROR)
				return
			_observe_room_for_session(str(observe_session.get("session_id", "")), str(payload.get("room_id", "")))
		LobbyProtocolScript.OBSERVE_BOT_MATCH:
			var observe_bot_session: Dictionary = _get_session_for_peer(peer_id)
			if observe_bot_session.is_empty():
				_send_error_to_peer(peer_id, LobbyProtocolScript.OBSERVE_ROOM_AUTH_ERROR)
				return
			_observe_local_bot_match(
				str(observe_bot_session.get("session_id", "")),
				str(payload.get("match_id", "")).strip_edges()
			)
		LobbyProtocolScript.REQUEST_NEXT:
			_handle_request_next(peer_id, str(payload["match_id"]).strip_edges())
		LobbyProtocolScript.LEAVE_ROOM:
			var leave_session: Dictionary = _get_session_for_peer(peer_id)
			if leave_session.is_empty():
				return
			_leave_room_for_session(str(leave_session.get("session_id", "")))
		LobbyProtocolScript.SELECT_DECK:
			var deck_session: Dictionary = _get_session_for_peer(peer_id)
			if deck_session.is_empty():
				_send_error_to_peer(peer_id, "Join the lobby before selecting a deck.")
				return
			_submit_deck_for_session(
				str(deck_session.get("session_id", "")),
				str(payload.get("deck_name", "")),
				str(payload.get("deck_id", "")),
				payload.get("cards", {}),
				payload.get("special_setup", {}),
				payload.get("reinforcements", {}),
				bool(payload.get("is_purpose_deck", false))
			)
		LobbyProtocolScript.REQUEST_ACCOUNT_DECKS:
			_handle_request_account_decks(peer_id)
		LobbyProtocolScript.SAVE_ACCOUNT_DECK:
			_handle_save_account_deck(peer_id, payload)
		LobbyProtocolScript.DELETE_ACCOUNT_DECK:
			_handle_delete_account_deck(peer_id, payload)
		LobbyProtocolScript.SET_ACCOUNT_PREFERRED_DECK:
			_handle_set_account_preferred_deck(peer_id, payload)
		LobbyProtocolScript.SET_OBSERVER_FRIEND_CARD_VISIBILITY:
			_handle_set_observer_friend_card_visibility(peer_id, payload)
		LobbyProtocolScript.REQUEST_PROFILE_SUMMARY:
			_handle_request_profile_summary(peer_id)
		LobbyProtocolScript.ACK_RANKED_SEASON:
			_handle_ack_ranked_season(peer_id)
		LobbyProtocolScript.SET_RANK_BADGE:
			_handle_set_rank_badge(peer_id, payload)
		LobbyProtocolScript.REQUEST_BOT_LADDER, LobbyProtocolScript.REQUEST_BOT_DECK, \
				LobbyProtocolScript.REQUEST_BOT_RECORD, LobbyProtocolScript.REQUEST_RANKED_GOD_RECORDS:
			_handle_request_bot_ladder(peer_id, message_type, payload)
		LobbyProtocolScript.REQUEST_BOT_MATCH_HISTORY:
			if not _get_session_for_peer(peer_id).is_empty():
				var cursor: String = payload.get("before_match_id", "")
				var page: Dictionary = match_history_store.get_recent_bot_matches(50, cursor)
				page["before_match_id"] = cursor
				page["live_matches"] = _get_live_bot_work_matches()
				page["activities"] = _get_recent_match_activity_notifications()
				_send_to_peer(peer_id, LobbyProtocolScript.BOT_MATCH_HISTORY, page)
		LobbyProtocolScript.REQUEST_BOT_WORK:
			_handle_request_bot_work(peer_id, payload)
		LobbyProtocolScript.SEED_BOT_LEAGUE:
			_handle_seed_bot_league(peer_id, payload)
		LobbyProtocolScript.FINALIZE_BOT_LEAGUE:
			_handle_finalize_bot_league(peer_id, payload)
		LobbyProtocolScript.REQUEST_BOT_LEAGUE_STATUS:
			_handle_request_bot_league_status(peer_id, payload)
		LobbyProtocolScript.RUN_LEAGUE_ROUND_ROBIN:
			_handle_run_league_round_robin(peer_id, payload)
		LobbyProtocolScript.CLEAR_LEAGUE_BOTS:
			_handle_clear_league_bots(peer_id, payload)
		LobbyProtocolScript.REBUILD_LEAGUE_RECORDS:
			_handle_rebuild_league_records(peer_id, payload)
		LobbyProtocolScript.DUMP_BOT_DECK_RESULTS:
			_handle_dump_bot_deck_results(peer_id, payload)
		LobbyProtocolScript.SUBMIT_ISSUE_REPORT:
			_handle_submit_issue_report(peer_id, payload)
		LobbyProtocolScript.SUBMIT_BOT_PROPOSAL:
			_handle_submit_bot_proposal(peer_id, payload)
		LobbyProtocolScript.SUBMIT_BOT_DECK:
			_handle_submit_bot_deck(peer_id, payload)
		LobbyProtocolScript.REQUEST_MY_BOTS:
			_handle_request_my_bots(peer_id)
		LobbyProtocolScript.DELETE_BOT:
			_handle_delete_bot(peer_id, payload)
		LobbyProtocolScript.QUARANTINE_BOT:
			_handle_quarantine_bot(peer_id, payload)
		LobbyProtocolScript.REPORT_BOT_WORK_STARTED:
			_handle_report_bot_work_started(peer_id, payload)
		LobbyProtocolScript.CANCEL_BOT_WORK:
			_handle_cancel_bot_work(peer_id, payload)
		LobbyProtocolScript.SUBMIT_BOT_WORK_RESULT:
			_handle_submit_bot_work_result(peer_id, payload)
		LobbyProtocolScript.REQUEST_FRIENDS:
			_handle_request_friends(peer_id)
		LobbyProtocolScript.SEND_FRIEND_REQUEST:
			_handle_send_friend_request(peer_id, payload)
		LobbyProtocolScript.RESPOND_FRIEND_REQUEST:
			_handle_respond_friend_request(peer_id, payload)
		LobbyProtocolScript.SEND_DECK_TO_FRIEND:
			_handle_send_deck_to_friend(peer_id, payload)
		LobbyProtocolScript.RESPOND_DECK_SHARE:
			_handle_respond_deck_share(peer_id, payload)
		LobbyProtocolScript.SET_READY:
			var ready_session: Dictionary = _get_session_for_peer(peer_id)
			if ready_session.is_empty():
				_send_error_to_peer(peer_id, "Join a room before changing ready state.")
				return
			_set_ready_for_session(str(ready_session.get("session_id", "")), bool(payload.get("is_ready", false)))
		LobbyProtocolScript.LOCAL_BOT_MATCH_RESULT:
			_handle_local_bot_match_result(peer_id, payload)
		LobbyProtocolScript.REQUEST_OFFLINE_BOT_PACK:
			_handle_request_offline_bot_pack(peer_id)
		LobbyProtocolScript.SUBMIT_OFFLINE_BOT_RESULTS:
			_handle_offline_bot_match_results(peer_id, payload)
		LobbyProtocolScript.LOCAL_BOT_MATCH_SPECTATE_INFO:
			_handle_local_bot_match_spectate_info(peer_id, payload)
		LobbyProtocolScript.MATCH_SPECTATOR_ACK:
			_handle_match_spectator_ack(peer_id, payload)
		LobbyProtocolScript.LOCAL_BOT_MATCH_PUNCH_READY:
			_handle_local_bot_match_punch_ready(peer_id, payload)
		LobbyProtocolScript.REQUEST_RECONNECT_LOBBY:
			_handle_reconnect_request(peer_id, payload)
		LobbyProtocolScript.REPORT_HOST_VIABILITY:
			_handle_report_host_viability(peer_id, payload)
		LobbyProtocolScript.REQUEST_PLAYERS_ONLINE:
			_handle_request_players_online(peer_id)
		LobbyProtocolScript.LIST_TOURNAMENTS, LobbyProtocolScript.REQUEST_TOURNAMENT, \
				LobbyProtocolScript.REGISTER_TOURNAMENT, LobbyProtocolScript.UNREGISTER_TOURNAMENT, \
				LobbyProtocolScript.SUBMIT_TOURNAMENT_DECK, \
				LobbyProtocolScript.ADMIN_CREATE_TOURNAMENT, LobbyProtocolScript.ADMIN_UPDATE_TOURNAMENT, \
				LobbyProtocolScript.ADMIN_SET_TOURNAMENT_STATUS, LobbyProtocolScript.ADMIN_ADD_TOURNAMENT_BOT, \
				LobbyProtocolScript.ADMIN_ADD_TOURNAMENT_USER, \
				LobbyProtocolScript.ADMIN_REMOVE_TOURNAMENT_ENTRANT, \
				LobbyProtocolScript.ADMIN_ADVANCE_TOURNAMENT_ROUND, \
				LobbyProtocolScript.ADMIN_REPORT_TOURNAMENT_RESULT, \
				LobbyProtocolScript.ADMIN_DISQUALIFY_ENTRANT:
			_ensure_tournament_runner()
			var tournament_session: Dictionary = _get_session_for_peer(peer_id)
			var tournament_payload: Dictionary = payload.duplicate(true)
			match message_type:
				LobbyProtocolScript.LIST_TOURNAMENTS:
					tournament_runner.handle_list(peer_id, tournament_session)
				LobbyProtocolScript.REQUEST_TOURNAMENT:
					tournament_runner.handle_snapshot(peer_id, tournament_session, tournament_payload)
				LobbyProtocolScript.REGISTER_TOURNAMENT:
					tournament_runner.handle_register(peer_id, tournament_session, tournament_payload)
				LobbyProtocolScript.UNREGISTER_TOURNAMENT:
					tournament_runner.handle_unregister(peer_id, tournament_session, tournament_payload)
				LobbyProtocolScript.SUBMIT_TOURNAMENT_DECK:
					tournament_runner.handle_submit_deck(peer_id, tournament_session, tournament_payload)
				LobbyProtocolScript.ADMIN_CREATE_TOURNAMENT:
					tournament_runner.handle_create(peer_id, tournament_session, tournament_payload)
				LobbyProtocolScript.ADMIN_UPDATE_TOURNAMENT:
					tournament_runner.handle_update(peer_id, tournament_session, tournament_payload)
				LobbyProtocolScript.ADMIN_SET_TOURNAMENT_STATUS:
					tournament_runner.handle_status(peer_id, tournament_session, tournament_payload)
				LobbyProtocolScript.ADMIN_ADD_TOURNAMENT_BOT:
					tournament_runner.handle_add_bot(peer_id, tournament_session, tournament_payload)
				LobbyProtocolScript.ADMIN_ADD_TOURNAMENT_USER:
					tournament_runner.handle_add_user(peer_id, tournament_session, tournament_payload)
				LobbyProtocolScript.ADMIN_REMOVE_TOURNAMENT_ENTRANT:
					tournament_runner.handle_remove_entrant(peer_id, tournament_session, tournament_payload)
				LobbyProtocolScript.ADMIN_ADVANCE_TOURNAMENT_ROUND:
					tournament_runner.handle_advance_round(peer_id, tournament_session, tournament_payload)
				LobbyProtocolScript.ADMIN_REPORT_TOURNAMENT_RESULT:
					tournament_runner.handle_report_result(peer_id, tournament_session, tournament_payload)
				LobbyProtocolScript.ADMIN_DISQUALIFY_ENTRANT:
					tournament_runner.handle_disqualify(peer_id, tournament_session, tournament_payload)

func _can_accept_password_recovery(peer_id: int) -> bool:
	if peer_id == 1:
		return true
	if ws_transport != null and peer_id >= NetworkManagerScript.WS_PEER_ID_BASE:
		return WebSocketEndpointsScript.public_base_url().begins_with("wss://")
	if network_manager != null and network_manager.peer is ENetMultiplayerPeer:
		var packet_peer: ENetPacketPeer = network_manager.peer.get_peer(peer_id)
		if packet_peer != null:
			var address := packet_peer.get_remote_address()
			return address.begins_with("127.") or address == "::1"
	return false

func _handle_password_recovery(peer_id: int, payload: Dictionary, completing: bool) -> void:
	if not _can_accept_password_recovery(peer_id):
		_send_error_to_peer(peer_id, "Password recovery requires a secure WSS lobby connection.")
		return
	# A bounded server-wide budget also covers unknown emails and fresh peers.
	var now := int(Time.get_unix_time_from_system())
	while not _recovery_request_times.is_empty() and _recovery_request_times[0] <= now - 60:
		_recovery_request_times.pop_front()
	if _recovery_request_times.size() >= 30:
		_send_error_to_peer(peer_id, "Too many recovery attempts. Please try again in a minute.")
		return
	_recovery_request_times.append(now)
	_ensure_account_store()
	if completing:
		var result: Dictionary = account_store.reset_password(
			str(payload.get("email", "")), str(payload.get("token", "")), str(payload.get("new_password", "")))
		if bool(result.get("success", false)):
			_revoke_recovered_account_sessions(str(result.get("account", {}).get("account_id", "")))
		_send_to_peer(peer_id, LobbyProtocolScript.PASSWORD_RESET_RESULT, {
			"completed": true, "success": bool(result.get("success", false)), "message": str(result.get("message", "")),
		})
		return
	if recovery_mailer == null:
		recovery_mailer = PasswordRecoveryMailerScript.new()
		add_child(recovery_mailer)
	if not recovery_mailer.is_configured():
		_send_error_to_peer(peer_id, "Email recovery is not configured on this server. Contact the server administrator.")
		return
	var email := str(payload.get("email", "")).strip_edges().to_lower()
	if email.length() > 254 or account_store._validate_email(email) != "":
		_send_error_to_peer(peer_id, "Enter a valid account email address.")
		return
	var recovery: Dictionary = account_store.create_password_reset(email)
	if not recovery.is_empty():
		var account_id := str(recovery.get("account_id", ""))
		var token := str(recovery.get("token", ""))
		var queued: bool = recovery_mailer.send_recovery_email(str(recovery.get("email", "")), token, func(sent: bool) -> void:
			if not sent:
				account_store.cancel_password_reset(account_id, token)
		)
		if not queued:
			account_store.cancel_password_reset(account_id, token)
			push_warning("Password recovery email could not be queued.")
	# Respond immediately and identically regardless of account existence or delivery.
	_send_to_peer(peer_id, LobbyProtocolScript.PASSWORD_RESET_RESULT, {
		"completed": false, "success": true,
		"message": "If this email belongs to an account, a recovery code will arrive shortly. Check your spam folder. Codes expire after 15 minutes. You can request another email after one minute.",
	})

func _revoke_recovered_account_sessions(account_id: String) -> void:
	for session_id in sessions_by_id.keys():
		var session: Dictionary = sessions_by_id[session_id]
		if str(session.get("account_id", "")) != account_id:
			continue
		# Retain match bookkeeping, but invalidate reconnect and command access.
		session["reconnect_token"] = ""
		var peer_id := int(session.get("peer_id", 0))
		if peer_id > 0:
			_send_error_to_peer(peer_id, "Your password was reset. Sign in again.")
			_on_peer_disconnected(peer_id)
		session["connected"] = false
		session["peer_id"] = 0
		sessions_by_id[session_id] = session

func _handle_login_guest(peer_id: int, payload: Dictionary) -> void:
	var requested_player_name := str(payload.get("player_name", "Guest"))
	var requested_profile_id := str(payload.get("profile_id", "")).strip_edges()
	_ensure_profile_store()
	var profile := {}
	if profile_store != null:
		profile = profile_store.login_profile(requested_profile_id, requested_player_name)
	_complete_login_for_peer(
		peer_id,
		str(profile.get("display_name", requested_player_name)),
		str(profile.get("profile_id", requested_profile_id)),
		"",
		"",
		"",
		LobbyProtocolScript.LOGIN_GUEST
	)

func _handle_register_account(peer_id: int, payload: Dictionary) -> void:
	if not _can_accept_password_account_auth(peer_id):
		_send_error_to_peer(peer_id, _insecure_account_auth_message())
		return
	_ensure_account_store()
	_ensure_profile_store()
	if account_store == null or profile_store == null:
		_send_error_to_peer(peer_id, "Account storage is unavailable.")
		return
	var requested_email := str(payload.get("email", payload.get("username", "")))
	var requested_username := str(payload.get("username", ""))
	var requested_password := str(payload.get("password", ""))
	var accepts_game_updates := bool(payload.get("accepts_game_updates", false))
	var account_result: Dictionary = account_store.register_account(
		requested_email,
		requested_password,
		requested_username,
		accepts_game_updates
	)
	if not bool(account_result.get("success", false)):
		_send_error_to_peer(peer_id, str(account_result.get("message", "Could not create account.")))
		return
	var account: Dictionary = account_result.get("account", {})
	var account_username := str(account.get("username", requested_username)).strip_edges()
	if account_username.is_empty():
		account_username = str(account.get("email", requested_email)).strip_edges()
	var profile: Dictionary = profile_store.login_profile(
		"",
		account_username,
		str(account.get("account_id", "")),
		account_username
	)
	_complete_login_for_peer(
		peer_id,
		str(profile.get("display_name", account_username)),
		str(profile.get("profile_id", "")),
		str(account.get("account_id", "")),
		str(account.get("email", requested_email)),
		account_username,
		LobbyProtocolScript.REGISTER_ACCOUNT,
		bool(account.get("accepts_game_updates", accepts_game_updates))
	)

func _handle_claim_legacy_account(peer_id: int, payload: Dictionary) -> void:
	if not _can_accept_password_account_auth(peer_id):
		_send_error_to_peer(peer_id, _insecure_account_auth_message())
		return
	_ensure_account_store()
	_ensure_profile_store()
	if account_store == null or profile_store == null:
		_send_error_to_peer(peer_id, "Account storage is unavailable.")
		return
	var requested_username := str(payload.get("username", ""))
	var requested_email := str(payload.get("email", ""))
	var requested_password := str(payload.get("password", ""))
	var accepts_game_updates := bool(payload.get("accepts_game_updates", false))
	var account_result: Dictionary = account_store.claim_legacy_account(
		requested_username,
		requested_password,
		requested_email,
		accepts_game_updates
	)
	if not bool(account_result.get("success", false)):
		_send_error_to_peer(peer_id, str(account_result.get("message", "Could not update that account.")))
		return
	var account: Dictionary = account_result.get("account", {})
	var account_id := str(account.get("account_id", "")).strip_edges()
	var merged_account_id := str(account_result.get("merged_account_id", "")).strip_edges()
	if not merged_account_id.is_empty() and not account_id.is_empty() and merged_account_id != account_id:
		_merge_account_server_state(merged_account_id, account_id)
	var account_username := str(account.get("username", requested_username)).strip_edges()
	var profile: Dictionary = profile_store.login_profile(
		"",
		account_username,
		account_id,
		account_username
	)
	_complete_login_for_peer(
		peer_id,
		str(profile.get("display_name", account_username)),
		str(profile.get("profile_id", "")),
		account_id,
		str(account.get("email", requested_email)),
		account_username,
		LobbyProtocolScript.CLAIM_LEGACY_ACCOUNT,
		bool(account.get("accepts_game_updates", accepts_game_updates))
	)

func _handle_login_account(peer_id: int, payload: Dictionary) -> void:
	if not _can_accept_password_account_auth(peer_id):
		_send_error_to_peer(peer_id, _insecure_account_auth_message())
		return
	_ensure_account_store()
	_ensure_profile_store()
	if account_store == null or profile_store == null:
		_send_error_to_peer(peer_id, "Account storage is unavailable.")
		return
	var requested_email := str(payload.get("email", payload.get("username", "")))
	var requested_password := str(payload.get("password", ""))
	var account_result: Dictionary = account_store.login_account(requested_email, requested_password)
	if not bool(account_result.get("success", false)):
		_send_error_to_peer(peer_id, str(account_result.get("message", "Could not log in.")))
		return
	var account: Dictionary = account_result.get("account", {})
	var account_username := str(account.get("username", "")).strip_edges()
	if account_username.is_empty():
		account_username = str(account.get("email", requested_email)).strip_edges()
	# Login-stage breadcrumbs: each step prints once so a fatal abort after the
	# account lookup still names the last completed phase in the lobby log.
	print("[LOGIN] peer=%d stage=account_ok user=%s" % [peer_id, account_username])
	var profile: Dictionary = profile_store.login_profile(
		"",
		account_username,
		str(account.get("account_id", "")),
		account_username
	)
	print("[LOGIN] peer=%d stage=profile_ok profile=%s" % [peer_id, str(profile.get("profile_id", ""))])
	_complete_login_for_peer(
		peer_id,
		str(profile.get("display_name", account_username)),
		str(profile.get("profile_id", "")),
		str(account.get("account_id", "")),
		str(account.get("email", requested_email)),
		account_username,
		LobbyProtocolScript.LOGIN_ACCOUNT,
		bool(account.get("accepts_game_updates", false))
	)
	print("[LOGIN] peer=%d stage=login_complete" % peer_id)

func _handle_update_account_settings(peer_id: int, payload: Dictionary) -> void:
	var session: Dictionary = _get_session_for_peer(peer_id)
	if session.is_empty():
		_send_error_to_peer(peer_id, "Join the lobby before changing account settings.")
		return
	var account_id := str(session.get("account_id", "")).strip_edges()
	if account_id.is_empty():
		_send_error_to_peer(peer_id, "Log into an account before changing account settings.")
		return
	var sends_password_material := not str(payload.get("current_password", "")).is_empty() \
		or not str(payload.get("new_password", "")).is_empty() \
		or not str(payload.get("new_email", "")).strip_edges().is_empty()
	if sends_password_material and not _can_accept_password_account_auth(peer_id):
		_send_error_to_peer(peer_id, _insecure_account_auth_message())
		return
	_ensure_account_store()
	if account_store == null:
		_send_error_to_peer(peer_id, "Account storage is unavailable.")
		return
	var update_result: Dictionary = account_store.update_account_settings(
		account_id,
		str(payload.get("current_password", "")),
		str(payload.get("new_email", "")),
		str(payload.get("new_password", "")),
		bool(payload.get("accepts_game_updates", false)),
		payload.has("accepts_game_updates")
	)
	if not bool(update_result.get("success", false)):
		_send_error_to_peer(peer_id, str(update_result.get("message", "Could not update account settings.")))
		return
	var account: Dictionary = update_result.get("account", {})
	session["email"] = str(account.get("email", session.get("email", "")))
	session["username"] = str(account.get("username", session.get("username", "")))
	session["accepts_game_updates"] = bool(account.get("accepts_game_updates", false))
	sessions_by_id[str(session.get("session_id", ""))] = session
	_send_to_peer(peer_id, LobbyProtocolScript.ACCOUNT_SETTINGS_UPDATED, {
		"account": account,
	})

func _can_accept_password_account_auth(peer_id: int) -> bool:
	if peer_id == 1:
		return true
	# The WebSocket backend is loopback-only and reached through the TLS proxy.
	if ws_transport != null and peer_id >= NetworkManagerScript.WS_PEER_ID_BASE \
			and WebSocketEndpointsScript.public_base_url().begins_with("wss://"):
		return true
	return allow_insecure_account_auth

func _runtime_allows_insecure_account_auth() -> bool:
	if allow_insecure_account_auth:
		return true
	if OS.is_debug_build() or Engine.is_editor_hint():
		return true
	if _truthy_string(OS.get_environment(ALLOW_INSECURE_ACCOUNT_AUTH_ENV)):
		return true
	return bool(ProjectSettings.get_setting(ALLOW_INSECURE_ACCOUNT_AUTH_SETTING, false))

func _truthy_string(value: String) -> bool:
	match value.strip_edges().to_lower():
		"1", "true", "yes", "on":
			return true
	return false

func _insecure_account_auth_message() -> String:
	return (
		"Password account auth is disabled on this lobby because the ENet transport is not encrypted. "
		+ "Enable %s only for trusted/private deployments."
	) % ALLOW_INSECURE_ACCOUNT_AUTH_ENV

func _complete_login_for_peer(
	peer_id: int,
	player_name: String,
	profile_id: String,
	account_id: String = "",
	email: String = "",
	username: String = "",
	auth_mode: String = LobbyProtocolScript.LOGIN_ACCOUNT,
	accepts_game_updates: bool = false
) -> void:
	var existing: Dictionary = _get_session_for_peer(peer_id)
	if not existing.is_empty() and not _session_matches_login_identity(existing, profile_id, account_id):
		var existing_session_id := str(existing.get("session_id", "")).strip_edges()
		if not existing_session_id.is_empty():
			session_id_by_peer.erase(peer_id)
			existing["peer_id"] = 0
			existing["connected"] = false
			sessions_by_id[existing_session_id] = existing
		existing = {}
	if existing.is_empty():
		existing = _find_resumable_session(profile_id, account_id)
		if existing.is_empty():
			existing = _create_session(player_name, peer_id, false, profile_id, account_id, email, username, auth_mode, accepts_game_updates)
		else:
			existing = _reclaim_session_for_peer(existing, peer_id, player_name, profile_id, account_id, email, username, auth_mode, accepts_game_updates)
	else:
		existing["player_name"] = player_name
		existing["profile_id"] = profile_id
		existing["account_id"] = account_id
		existing["email"] = email
		existing["username"] = username
		existing["auth_mode"] = auth_mode
		existing["accepts_game_updates"] = accepts_game_updates
		sessions_by_id[str(existing.get("session_id", ""))] = existing
	existing["is_admin"] = _is_admin_username(username) or _is_admin_username(player_name)
	sessions_by_id[str(existing.get("session_id", ""))] = existing
	var session_id := str(existing.get("session_id", "")).strip_edges()
	print("[LOGIN] peer=%d stage=session_ready session=%s" % [peer_id, session_id])
	var room_snapshot: Dictionary = {}
	var room_id := str(room_id_by_session.get(session_id, "")).strip_edges()
	if not room_id.is_empty() and rooms_by_id.has(room_id):
		room_snapshot = rooms_by_id[room_id].to_snapshot(sessions_by_id)
	var active_match_info := _build_active_match_info_for_session(session_id)
	print("[LOGIN] peer=%d stage=active_match_info matches=%d" % [peer_id, active_match_info.size()])
	_trace("login accepted for peer %d as session %s" % [peer_id, str(existing.get("session_id", ""))])
	print("[LOGIN] peer=%d stage=hello_ok_sending" % peer_id)
	_send_to_peer(peer_id, LobbyProtocolScript.HELLO_OK, {
		"session_id": str(existing.get("session_id", "")),
		"reconnect_token": str(existing.get("reconnect_token", "")),
		"player_name": str(existing.get("player_name", "Guest")),
		"profile_id": str(existing.get("profile_id", "")),
		"account_id": str(existing.get("account_id", "")),
		"email": str(existing.get("email", "")),
		"username": str(existing.get("username", "")),
		"auth_mode": str(existing.get("auth_mode", LobbyProtocolScript.LOGIN_ACCOUNT)),
		"accepts_game_updates": bool(existing.get("accepts_game_updates", false)),
		"allow_friend_observers_to_see_cards": _get_allow_friend_observers_to_see_cards(existing),
		"server_version": _get_server_version(),
		"supports_bot_ladder": true,
		"ranked_season": 2 if _ranked_season_cutover_unix > 0.0 else 1,
		"supports_ladder_pages": true,
		"supports_ladder_filter": true,
		"supports_offline_bot_matches": true,
		"can_see_players_online": OS.is_debug_build() or Engine.is_editor_hint() or bool(existing.get("is_admin", false)),
		"can_host_top_50_bot_matches": _is_admin_account(existing),
		"can_host_below_top_50_bot_matches": _can_host_below_top_50_bot_matches(existing),
		"can_view_quarantined_bots": _is_admin_account(existing),
		"can_run_tournaments": _is_admin_account(existing),
		"supports_tournament_expansion": true,
		"room": room_snapshot,
		"active_match_info": active_match_info,
	})
	_notify_peer_of_active_maintenance(peer_id)
	if not room_id.is_empty() and rooms_by_id.has(room_id):
		var restored_room: LobbyRoom = rooms_by_id[room_id]
		_broadcast_room_snapshot(restored_room)
	print("[LOGIN] peer=%d stage=hello_ok_sent" % peer_id)
	_send_room_list_to_peer(peer_id)
	print("[LOGIN] peer=%d stage=room_list_sent" % peer_id)
	if not room_id.is_empty() and rooms_by_id.has(room_id):
		_try_assign_match(rooms_by_id[room_id])

func _session_matches_login_identity(session: Dictionary, profile_id: String, account_id: String) -> bool:
	if session.is_empty():
		return false
	var resolved_account_id := account_id.strip_edges()
	if not resolved_account_id.is_empty():
		return str(session.get("account_id", "")).strip_edges() == resolved_account_id
	var resolved_profile_id := profile_id.strip_edges()
	if resolved_profile_id.is_empty():
		return false
	return str(session.get("profile_id", "")).strip_edges() == resolved_profile_id

func _handle_reconnect_request(peer_id: int, payload: Dictionary) -> void:
	var session_id: String = str(payload.get("session_id", "")).strip_edges()
	var reconnect_token: String = str(payload.get("reconnect_token", "")).strip_edges()
	var session: Dictionary = sessions_by_id.get(session_id, {})

	if session.is_empty():
		_send_error_to_peer(peer_id, "Lobby session not found.")
		return
	if str(session.get("reconnect_token", "")).is_empty() or str(session.get("reconnect_token", "")) != reconnect_token:
		_send_error_to_peer(peer_id, "Reconnect token did not match.")
		return

	var previous_peer_id: int = int(session.get("peer_id", 0))
	if previous_peer_id > 0:
		session_id_by_peer.erase(previous_peer_id)

	session["peer_id"] = peer_id
	session["connected"] = true
	session["room_disconnected_since_unix"] = 0
	sessions_by_id[session_id] = session
	session_id_by_peer[peer_id] = session_id

	var room_snapshot: Dictionary = {}
	var active_match_info: Dictionary = {}
	var restored_room: LobbyRoom = null
	var room_id: String = str(room_id_by_session.get(session_id, ""))
	if not room_id.is_empty() and rooms_by_id.has(room_id):
		restored_room = rooms_by_id[room_id]
		room_snapshot = restored_room.to_snapshot(sessions_by_id)
		active_match_info = _build_active_match_info_for_session(session_id, restored_room)

	_send_to_peer(peer_id, LobbyProtocolScript.LOBBY_RECONNECT_OK, {
		"session_id": session_id,
		"reconnect_token": reconnect_token,
		"player_name": str(session.get("player_name", "Guest")),
		"profile_id": str(session.get("profile_id", "")),
		"account_id": str(session.get("account_id", "")),
		"email": str(session.get("email", "")),
		"username": str(session.get("username", "")),
		"auth_mode": str(session.get("auth_mode", LobbyProtocolScript.LOGIN_ACCOUNT)),
		"accepts_game_updates": bool(session.get("accepts_game_updates", false)),
		"allow_friend_observers_to_see_cards": _get_allow_friend_observers_to_see_cards(session),
		"server_version": _get_server_version(),
		"supports_bot_ladder": true,
		"ranked_season": 2 if _ranked_season_cutover_unix > 0.0 else 1,
		"supports_ladder_pages": true,
		"supports_ladder_filter": true,
		"supports_offline_bot_matches": true,
		"can_see_players_online": OS.is_debug_build() or Engine.is_editor_hint() or bool(session.get("is_admin", false)),
		"can_host_top_50_bot_matches": _is_admin_account(session),
		"can_host_below_top_50_bot_matches": _can_host_below_top_50_bot_matches(session),
		"can_view_quarantined_bots": _is_admin_account(session),
		"can_run_tournaments": _is_admin_account(session),
		"supports_tournament_expansion": true,
		"room": room_snapshot,
		"active_match_info": active_match_info,
	})
	_notify_peer_of_active_maintenance(peer_id)
	if restored_room != null:
		_broadcast_room_snapshot(restored_room)
	_send_room_list_to_peer(peer_id)
	if restored_room != null and rooms_by_id.has(room_id):
		_try_assign_match(rooms_by_id[room_id])

func _handle_report_host_viability(peer_id: int, payload: Dictionary) -> void:
	var session: Dictionary = _get_session_for_peer(peer_id)
	if session.is_empty():
		_send_error_to_peer(peer_id, "Join the lobby before reporting host viability.")
		return
	var session_id := str(session.get("session_id", "")).strip_edges()
	if session_id.is_empty():
		return
	var viable := bool(payload.get("viable", false))
	var reachable_ip := str(payload.get("reachable_ip", "")).strip_edges()
	var reachable_port := int(payload.get("reachable_port", 0))
	var bind_port := int(payload.get("bind_port", reachable_port))
	if reachable_port <= 0:
		bind_port = 0
		viable = false
	var updated: Dictionary = session.duplicate(true)
	updated["host_viable"] = bool(viable)
	updated["host_reachable_ip"] = reachable_ip if viable else ""
	updated["host_reachable_port"] = reachable_port if viable else 0
	updated["host_bind_port"] = bind_port if viable else 0
	sessions_by_id[session_id] = updated
	_trace("host viability session=%s viable=%s ip=%s port=%d" % [
		session_id, str(viable), reachable_ip, reachable_port
	])


## Debug-only roster of signed-in accounts. Release builds silently ignore the
## request so a public server never tells anyone who is logged in.
func _handle_request_players_online(peer_id: int) -> void:
	var session: Dictionary = _get_session_for_peer(peer_id)
	if session.is_empty():
		return
	var is_admin := bool(session.get("is_admin", false))
	if not (OS.is_debug_build() or Engine.is_editor_hint() or is_admin):
		return
	var players: Array[Dictionary] = []
	for session_id_variant in sessions_by_id.keys():
		var raw_entry: Variant = sessions_by_id.get(session_id_variant, {})
		if not (raw_entry is Dictionary) or raw_entry.is_empty():
			continue
		var entry := raw_entry as Dictionary
		if bool(entry.get("is_bot", false)):
			continue
		var username := str(entry.get("username", "")).strip_edges()
		var player_name := str(entry.get("player_name", "")).strip_edges()
		if username.is_empty() and player_name.is_empty():
			continue
		players.append({
			"session_id": str(entry.get("session_id", "")),
			"username": username,
			"player_name": player_name,
			"is_connected": bool(entry.get("connected", false)),
			"is_local": bool(entry.get("is_local", false)),
		})
	players.sort_custom(_compare_players_online_entries)
	_send_to_peer(peer_id, LobbyProtocolScript.PLAYERS_ONLINE, {
		"players": players,
		"count": players.size(),
	})


static func _compare_players_online_entries(a: Dictionary, b: Dictionary) -> bool:
	var a_name := str(a.get("username", "")).strip_edges()
	if a_name.is_empty():
		a_name = str(a.get("player_name", "")).strip_edges()
	var b_name := str(b.get("username", "")).strip_edges()
	if b_name.is_empty():
		b_name = str(b.get("player_name", "")).strip_edges()
	return a_name.to_lower() < b_name.to_lower()


func _handle_request_account_decks(peer_id: int) -> void:
	var session: Dictionary = _get_session_for_peer(peer_id)
	if session.is_empty():
		_send_error_to_peer(peer_id, "Join the lobby before requesting account decks.")
		return
	var account_id: String = str(session.get("account_id", "")).strip_edges()
	if account_id.is_empty():
		_send_error_to_peer(peer_id, "Log into an account before requesting saved decks.")
		return
	_ensure_deck_store()
	_ensure_profile_store()
	if deck_store == null:
		_send_error_to_peer(peer_id, "Deck storage is unavailable.")
		return
	_send_to_peer(peer_id, LobbyProtocolScript.ACCOUNT_DECK_LIST, {
		"decks": deck_store.list_decks(account_id),
		"preferred_deck_id": str(profile_store.get_preferred_deck_id_for_account(account_id)) if profile_store != null else "",
	})

func _handle_save_account_deck(peer_id: int, payload: Dictionary) -> void:
	var session: Dictionary = _get_session_for_peer(peer_id)
	if session.is_empty():
		_send_error_to_peer(peer_id, "Join the lobby before saving account decks.")
		return
	var account_id: String = str(session.get("account_id", "")).strip_edges()
	if account_id.is_empty():
		_send_error_to_peer(peer_id, "Log into an account before saving decks.")
		return
	_ensure_deck_store()
	if deck_store == null:
		_send_error_to_peer(peer_id, "Deck storage is unavailable.")
		return
	var save_result: Dictionary = deck_store.save_deck(
		account_id,
		str(payload.get("deck_name", "")),
		payload.get("cards", {}),
		str(payload.get("deck_id", "")),
		payload.get("special_setup", {}),
		payload.get("reinforcements", {})
	)
	if not bool(save_result.get("success", false)):
		_send_error_to_peer(peer_id, str(save_result.get("message", "Could not save that deck.")))
		return
	_send_to_peer(peer_id, LobbyProtocolScript.ACCOUNT_DECK_SAVED, {
		"deck": save_result.get("deck", {}),
	})

func _handle_delete_account_deck(peer_id: int, payload: Dictionary) -> void:
	var session: Dictionary = _get_session_for_peer(peer_id)
	if session.is_empty():
		_send_error_to_peer(peer_id, "Join the lobby before deleting account decks.")
		return
	var account_id: String = str(session.get("account_id", "")).strip_edges()
	if account_id.is_empty():
		_send_error_to_peer(peer_id, "Log into an account before deleting decks.")
		return
	_ensure_deck_store()
	_ensure_profile_store()
	if deck_store == null:
		_send_error_to_peer(peer_id, "Deck storage is unavailable.")
		return
	var delete_result: Dictionary = deck_store.delete_deck(account_id, str(payload.get("deck_id", "")))
	if not bool(delete_result.get("success", false)):
		_send_error_to_peer(peer_id, str(delete_result.get("message", "Could not delete that deck.")))
		return
	if profile_store != null:
		var deleted_deck_id := str(delete_result.get("deck_id", ""))
		if profile_store.get_preferred_deck_id_for_account(account_id) == deleted_deck_id:
			profile_store.set_preferred_deck_id_for_account(account_id, "")
	_send_to_peer(peer_id, LobbyProtocolScript.ACCOUNT_DECK_DELETED, {
		"deck_id": str(delete_result.get("deck_id", "")),
	})

func _handle_set_account_preferred_deck(peer_id: int, payload: Dictionary) -> void:
	var session: Dictionary = _get_session_for_peer(peer_id)
	if session.is_empty():
		_send_error_to_peer(peer_id, "Join the lobby before choosing a preferred deck.")
		return
	var account_id: String = str(session.get("account_id", "")).strip_edges()
	var deck_id: String = str(payload.get("deck_id", "")).strip_edges()
	if account_id.is_empty():
		_send_error_to_peer(peer_id, "Log into an account before choosing a preferred deck.")
		return
	if deck_id.is_empty():
		_send_error_to_peer(peer_id, "Choose a saved deck first.")
		return
	_ensure_deck_store()
	_ensure_profile_store()
	if deck_store == null or profile_store == null:
		_send_error_to_peer(peer_id, "Deck storage is unavailable.")
		return
	if deck_store.get_deck(account_id, deck_id).is_empty():
		_send_error_to_peer(peer_id, "That saved deck was not found.")
		return
	profile_store.set_preferred_deck_id_for_account(account_id, deck_id)

func _handle_set_observer_friend_card_visibility(peer_id: int, payload: Dictionary) -> void:
	var session: Dictionary = _get_session_for_peer(peer_id)
	if session.is_empty():
		_send_error_to_peer(peer_id, "Join the lobby before changing observer privacy.")
		return
	var account_id := str(session.get("account_id", "")).strip_edges()
	if account_id.is_empty():
		_send_error_to_peer(peer_id, "Log into an account before changing observer privacy.")
		return
	_ensure_profile_store()
	if profile_store == null:
		_send_error_to_peer(peer_id, "Profile storage is unavailable.")
		return
	profile_store.set_allow_friend_observers_to_see_cards_for_account(
		account_id,
		bool(payload.get("allow_friend_observers_to_see_cards", true))
	)

func _handle_request_profile_summary(peer_id: int) -> void:
	var session: Dictionary = _get_session_for_peer(peer_id)
	if session.is_empty():
		_send_error_to_peer(peer_id, "Join the lobby before requesting your match history.")
		return
	var profile_id: String = str(session.get("profile_id", "")).strip_edges()
	if profile_id.is_empty():
		_send_error_to_peer(peer_id, "No profile is attached to this session.")
		return
	_ensure_match_history_store()
	if match_history_store == null:
		_send_error_to_peer(peer_id, "Match history storage is unavailable.")
		return
	var account_id := str(session.get("account_id", "")).strip_edges()
	var summary: Dictionary = match_history_store.get_profile_summary(profile_id, 5, account_id)
	if not account_id.is_empty() and account_store != null:
		summary["supports_rank_badges"] = true
		summary["show_season_2_welcome"] = _ranked_season_cutover_unix > 0.0 \
			and account_store.has_pending_ranked_season_welcome(account_id, _ranked_season_cutover_unix)
		for key in ["ranked_progress", "ranked_bo3_progress"]:
			var progress: Dictionary = summary.get(key, {})
			if not progress.is_empty():
				var league := RankBadgeCatalog.league_for_rank(progress["rank_name"])
				var portrait: Dictionary = account_store.get_rank_badge(account_id, league)
				if portrait.is_empty() and league == RankedProgressionScript.DIVINE:
					portrait = {"card": _get_most_played_ranked_god(account_id)}
				progress["portrait"] = portrait
		# The replayed ladder state behind those summaries, so the client can
		# preview a local bot match result it has not delivered yet.
		summary["ranked_state"] = match_history_store.get_ranked_progress_state(account_id, 1)
		summary["ranked_bo3_state"] = match_history_store.get_ranked_progress_state(account_id, 3)
	_send_to_peer(peer_id, LobbyProtocolScript.PROFILE_SUMMARY, summary)

func _handle_ack_ranked_season(peer_id: int) -> void:
	var account_id := str(_get_session_for_peer(peer_id).get("account_id", ""))
	if _ranked_season_cutover_unix > 0.0 and not account_id.is_empty() \
			and not account_store.mark_ranked_season_welcome_seen(account_id):
		_send_error_to_peer(peer_id, "Could not save your ranked season acknowledgement.")

func _handle_set_rank_badge(peer_id: int, payload: Dictionary) -> void:
	var account_id := str(_get_session_for_peer(peer_id).get("account_id", ""))
	var message := ""
	if account_id.is_empty() or account_store == null:
		message = "Sign in to save your rank badge."
	else:
		_ensure_match_history_store()
		var progress: Dictionary = match_history_store.get_current_ranked_progress(account_id, int(payload["best_of"]))
		var league := RankBadgeCatalog.league_for_rank(str(progress.get("rank_name", "")))
		var requested: Dictionary = payload["portrait"]
		var portrait := RankBadgeCatalog.validate_portrait(league, requested)
		if league < 0 or league != payload["league"]:
			message = "Your rank changed. Reopen the badge picker to choose again."
		elif not requested.is_empty() and portrait.is_empty():
			message = "This portrait is unavailable at your current rank."
		elif not account_store.set_rank_badge(account_id, league, portrait):
			message = "Could not save your rank badge."
	var success := message.is_empty()
	_send_to_peer(peer_id, LobbyProtocolScript.RANK_BADGE_RESULT, {"success": success, "message": message})
	if success:
		_handle_request_profile_summary(peer_id)

func _is_admin_account(session: Dictionary) -> bool:
	return bool(session.get("is_admin", false)) and not str(session.get("account_id", "")).is_empty()

func _can_host_below_top_50_bot_matches(session: Dictionary) -> bool:
	return OS.is_debug_build() or Engine.is_editor_hint() or _is_admin_account(session)

func _handle_request_bot_work(peer_id: int, payload: Dictionary = {}) -> void:
	var session := _get_session_for_peer(peer_id)
	if session.is_empty() or str(session.get("account_id", "")).is_empty():
		return
	var best_of := _payload_best_of(payload)
	var top_50 := bool(payload.get("top_50", false))
	if top_50 and not _is_admin_account(session):
		_send_to_peer(peer_id, LobbyProtocolScript.BOT_WORK_RESULT, {
			"job_id": "", "success": false, "message": "Only admins can host top 50 bot matches.",
		})
		return
	var below_top_50 := bool(payload.get("below_top_50", false))
	if below_top_50 and not _can_host_below_top_50_bot_matches(session):
		_send_to_peer(peer_id, LobbyProtocolScript.BOT_WORK_RESULT, {
			"job_id": "", "success": false, "message": "Only debug clients can host bot matches below the top 50.",
		})
		return
	var new_bots_only := bool(payload.get("new_bots_only", false))
	if new_bots_only and not _can_host_below_top_50_bot_matches(session):
		_send_to_peer(peer_id, LobbyProtocolScript.BOT_WORK_RESULT, {
			"job_id": "", "success": false, "message": "Only debug clients can host new bot batch matches.",
		})
		return
	var requested_god := str(payload.get("god_name", "")).strip_edges()
	if not requested_god.is_empty() and not _can_host_below_top_50_bot_matches(session):
		_send_to_peer(peer_id, LobbyProtocolScript.BOT_WORK_RESULT, {
			"job_id": "", "success": false, "message": "Only debug clients can host god-specific bot matches.",
		})
		return
	var busy := {}
	var excluded_list_ids: Array = payload.get("excluded_list_ids", [])
	for list_id in excluded_list_ids:
		busy[str(list_id)] = true
	var account_job_count := 0
	for job: Dictionary in _client_bot_jobs.values():
		if int(job.get("expires_unix", 0)) > Time.get_unix_time_from_system():
			if str(job.get("account_id", "")) == str(session["account_id"]):
				account_job_count += 1
			busy[str(job.get("deck_a", {}).get("bot_list_id", ""))] = true
			busy[str(job.get("deck_b", {}).get("bot_list_id", ""))] = true
	if account_job_count >= MAX_CLIENT_BOT_WORKERS_PER_ACCOUNT:
		_send_to_peer(peer_id, LobbyProtocolScript.BOT_WORK_RESULT, {
			"job_id": "",
			"success": false,
			"message": "This account already has the maximum number of volunteer matches running.",
		})
		return
	# Tournament bot-vs-bot pairings take priority over ladder self-play. A
	# client can also ask specifically for tournament work so smoke/administrators
	# do not accidentally receive an ordinary bot job when no bracket is waiting.
	var tournament_only := bool(payload.get("tournament_only", false))
	if _try_assign_pending_tournament_bot_work(peer_id, session):
		return
	if tournament_only:
		_send_to_peer(peer_id, LobbyProtocolScript.BOT_WORK_RESULT, {
			"job_id": "",
			"success": false,
			"message": "No tournament bot match is waiting for a local host.",
		})
		return
	# Serve pending league round-robin pairings first so volunteers play the
	# scheduled tournament matches instead of random self-play pairs.
	var pending_index := -1
	if not top_50 and not below_top_50 and not new_bots_only and requested_god.is_empty():
		for index in range(_pending_league_pairings.size()):
			if int((_pending_league_pairings[index] as Dictionary).get("best_of", 1)) == best_of:
				pending_index = index
				break
	if pending_index >= 0:
		var pairing: Dictionary = _pending_league_pairings[pending_index]
		_pending_league_pairings.remove_at(pending_index)
		var candidate_a := _validate_server_bot_deck(pairing["deck_a"])
		var candidate_b := _validate_server_bot_deck(pairing["deck_b"])
		if not candidate_a.is_empty() and not candidate_b.is_empty() \
				and not busy.has(str(candidate_a.get("list_id", ""))) \
				and not busy.has(str(candidate_b.get("list_id", ""))):
			var league_deck_a := candidate_a
			var league_deck_b := candidate_b
			for deck in [league_deck_a, league_deck_b]:
				deck["bot_god_name"] = deck["god_name"]
				deck["bot_list_id"] = deck["list_id"]
				deck["bot_stars"] = deck["stars"]
				deck["bot_win_streak"] = int(deck.get("win_streak", 0))
			var league_job_id := _generate_id(32)
			var league_host_session_id := str(session.get("session_id", ""))
			var league_job := {
				"account_id": str(session["account_id"]),
				"session_id": league_host_session_id,
				"deck_a": league_deck_a,
				"deck_b": league_deck_b,
				"expires_unix": int(Time.get_unix_time_from_system()) + 600,
				"status": "assigned",
				"league_match": true,
				"best_of": best_of,
			}
			league_job.merge(_build_bot_work_spectate_fields(league_job_id, league_host_session_id, league_deck_a, league_deck_b))
			_client_bot_jobs[league_job_id] = league_job
			_send_to_peer(peer_id, LobbyProtocolScript.BOT_WORK_ASSIGNMENT, {
				"job_id": league_job_id,
				"decks": [league_deck_a, league_deck_b],
			})
			return
	# Pairing failed validation (deck changed or retired); try next pairing on
	# the next work request.
	_refresh_ranked_bot_deck_pool()
	var requested_bot_id := str(payload.get("bot_id", "")).strip_edges()
	var deck_a: Dictionary
	var deck_b: Dictionary
	if new_bots_only:
		var batch_pair := _select_new_rubric_bot_pair(busy, best_of)
		if batch_pair.size() != 2:
			_send_to_peer(peer_id, LobbyProtocolScript.BOT_WORK_RESULT, {
				"job_id": "", "success": false,
				"message": "No new rubric bot batch is available for this computer right now.",
			})
			return
		deck_a = batch_pair[0]
		deck_b = batch_pair[1]
	elif not requested_bot_id.is_empty():
		busy[requested_bot_id] = true
		var owned_bot := _find_community_bot(str(session["account_id"]), requested_bot_id, best_of)
		if owned_bot.is_empty():
			_send_to_peer(peer_id, LobbyProtocolScript.BOT_WORK_RESULT, {
				"job_id": "", "success": false, "message": "That submitted bot is unavailable.",
			})
			return
		if bool(owned_bot.get("quarantined", false)):
			_send_to_peer(peer_id, LobbyProtocolScript.BOT_WORK_RESULT, {
				"job_id": "", "success": false,
				"message": "That bot is quarantined and cannot be paired into a match. Release it from quarantine first.",
			})
			return
		deck_a = owned_bot
		var available := _bot_pool(best_of).select_deck(busy, _bot_deck_rng, int(owned_bot["stars"]))
		if not available.is_empty():
			deck_b = _validate_server_bot_deck(available)
		elif RankedBotDeckPoolScript.can_self_play_pair(owned_bot, {}):
			deck_b = _build_fresh_bot_deck_submission({}, best_of)
	elif below_top_50:
		var below_ids := _get_bots_below_top_50_list_ids(best_of)
		if below_ids.is_empty():
			_send_to_peer(peer_id, LobbyProtocolScript.BOT_WORK_RESULT, {
				"job_id": "", "success": false,
				"message": "No bot match below the top 50 is available right now.",
			})
			return
		var below_pair := _bot_pool(best_of).select_self_play_pair(
			busy, _bot_deck_rng, below_ids, below_ids, true
		)
		if below_pair.size() != 2:
			_send_to_peer(peer_id, LobbyProtocolScript.BOT_WORK_RESULT, {
				"job_id": "", "success": false,
				"message": "No bot match below the top 50 is available right now.",
			})
			return
		deck_a = _validate_server_bot_deck(below_pair[0])
		deck_b = _validate_server_bot_deck(below_pair[1])
	elif not requested_god.is_empty():
		# Debug god-specific hosting: seat a ladder bot of the requested god
		# first, then pair it with any eligible opponent. When the ladder has
		# no usable pair, fall back to freshly built decks of that god so the
		# match still runs.
		var god_list_ids := _get_bot_list_ids_for_god(requested_god, best_of)
		var god_pair: Array[Dictionary] = []
		if not god_list_ids.is_empty():
			god_pair = _bot_pool(best_of).select_self_play_pair(busy, _bot_deck_rng, god_list_ids, {}, true)
		if god_pair.size() == 2:
			deck_a = _validate_server_bot_deck(god_pair[0])
			deck_b = _validate_server_bot_deck(god_pair[1])
		if deck_a.is_empty():
			deck_a = _build_fresh_bot_deck_submission({}, best_of, requested_god)
		if deck_b.is_empty():
			deck_b = _build_fresh_bot_deck_submission({requested_god: 1}, best_of, requested_god)
	else:
		var top_list_ids := _get_top_50_bot_list_ids(best_of) if top_50 else {}
		var pair: Array[Dictionary] = []
		if not top_50 or not top_list_ids.is_empty():
			pair = _bot_pool(best_of).select_self_play_pair(
				busy, _bot_deck_rng, top_list_ids, {}, false, server_bot_deck_factory.get_ranked_god_names()
			)
		if not pair.is_empty():
			deck_a = _validate_server_bot_deck(pair[0])
		elif not top_50:
			deck_a = _build_fresh_bot_deck_submission({}, best_of, "", true)
		if pair.size() == 2:
			deck_b = _validate_server_bot_deck(pair[1])
		elif not top_50 or not deck_a.is_empty():
			deck_b = _build_fresh_bot_deck_submission({str(deck_a.get("god_name", "")): 1}, best_of, "", true)
	if deck_a.is_empty() or deck_b.is_empty():
		var unavailable_message := "No bot match is available for this computer right now."
		if top_50:
			unavailable_message = "No top 50 bot match is available right now."
		elif not requested_god.is_empty():
			unavailable_message = "No %s bot match is available right now." \
				% RankedBotDeckPoolScript.display_god_name(requested_god)
		_send_to_peer(peer_id, LobbyProtocolScript.BOT_WORK_RESULT, {
			"job_id": "",
			"success": false,
			"message": unavailable_message,
		})
		return
	for deck in [deck_a, deck_b]:
		var g_name := str(deck.get("god_name", ""))
		deck["bot_god_name"] = g_name
		var l_id := str(deck.get("bot_list_id", deck.get("list_id", ""))).strip_edges()
		deck["list_id"] = l_id
		deck["bot_list_id"] = l_id
		deck["bot_stars"] = int(deck.get("stars", deck.get("bot_stars", 0)))
		deck["bot_win_streak"] = int(deck.get("win_streak", deck.get("bot_win_streak", 0)))
		if not deck.has("bot_name") or str(deck["bot_name"]).is_empty():
			deck["bot_name"] = str(deck.get("deck_name", ""))
	var job_id := _generate_id(32)
	var host_session_id := str(session.get("session_id", ""))
	var job := {
		"account_id": str(session["account_id"]),
		"session_id": host_session_id,
		"deck_a": deck_a,
		"deck_b": deck_b,
		"best_of": best_of,
		"expires_unix": int(Time.get_unix_time_from_system()) + 600,
		"status": "assigned",
		"new_bot_evaluation": new_bots_only,
	}
	job.merge(_build_bot_work_spectate_fields(job_id, host_session_id, deck_a, deck_b))
	_client_bot_jobs[job_id] = job
	_send_to_peer(peer_id, LobbyProtocolScript.BOT_WORK_ASSIGNMENT, {
		"job_id": job_id,
		"decks": [deck_a, deck_b],
		"best_of": best_of,
	})

func _handle_seed_bot_league(peer_id: int, payload: Dictionary = {}) -> void:
	var session := _get_session_for_peer(peer_id)
	if session.is_empty() or str(session.get("account_id", "")).is_empty():
		_send_error_to_peer(peer_id, "Sign in before seeding the bot league.")
		return
	var count_per_god := clampi(int(payload.get("count_per_god", 10)), 1, 64)
	var best_of := 3 if int(payload.get("best_of", 1)) == 3 else 1
	var result := seed_bot_league(count_per_god, best_of)
	_send_to_peer(peer_id, LobbyProtocolScript.BOT_LEAGUE_RESULT, {
		"request": LobbyProtocolScript.SEED_BOT_LEAGUE,
		"success": bool(result.get("success", false)),
		"message": result.get("message", ""),
		"gods": result.get("gods", {}),
		"count_per_god": count_per_god,
	})

func _handle_finalize_bot_league(peer_id: int, payload: Dictionary = {}) -> void:
	var session := _get_session_for_peer(peer_id)
	if session.is_empty():
		_send_error_to_peer(peer_id, "Join the lobby before finalizing the bot league.")
		return
	var best_of := 3 if int(payload.get("best_of", 1)) == 3 else 1
	var result := finalize_bot_league(best_of)
	_send_to_peer(peer_id, LobbyProtocolScript.BOT_LEAGUE_RESULT, {
		"request": LobbyProtocolScript.FINALIZE_BOT_LEAGUE,
		"success": bool(result.get("success", false)),
		"summary": result.get("summary", {}),
	})

func _handle_request_bot_league_status(peer_id: int, payload: Dictionary = {}) -> void:
	var session := _get_session_for_peer(peer_id)
	if session.is_empty():
		_send_error_to_peer(peer_id, "Join the lobby to view bot league status.")
		return
	var best_of := 3 if int(payload.get("best_of", 1)) == 3 else 1
	var status := get_bot_league_status(best_of)
	_send_to_peer(peer_id, LobbyProtocolScript.BOT_LEAGUE_STATUS, {
		"success": true,
		"league_mode": bool(status.get("league_mode", false)),
		"gods": status.get("gods", []),
		"total_bots": int(status.get("total_bots", 0)),
		"total_matches": int(status.get("total_matches", 0)),
		"target_matches_per_bot": LEAGUE_ROUND_ROBIN_DEFAULT_MATCHES_PER_BOT,
	})

func _handle_run_league_round_robin(peer_id: int, payload: Dictionary = {}) -> void:
	var session := _get_session_for_peer(peer_id)
	if session.is_empty() or str(session.get("account_id", "")).is_empty():
		_send_error_to_peer(peer_id, "Sign in before running the league round robin.")
		return
	var matches_per_bot := clampi(int(payload.get("matches_per_bot", 50)), 1, 500)
	var best_of := 3 if int(payload.get("best_of", 1)) == 3 else 1
	var result := run_league_round_robin(matches_per_bot, best_of)
	_send_to_peer(peer_id, LobbyProtocolScript.LEAGUE_ROUND_ROBIN_RESULT, {
		"success": bool(result.get("success", false)),
		"message": result.get("message", ""),
		"total_matches": int(result.get("total_matches", 0)),
		"matches_per_bot": matches_per_bot,
		"bot_count": int(result.get("bot_count", 0)),
	})

func _handle_clear_league_bots(peer_id: int, payload: Dictionary = {}) -> void:
	var session := _get_session_for_peer(peer_id)
	if session.is_empty() or str(session.get("account_id", "")).is_empty():
		_send_error_to_peer(peer_id, "Sign in before clearing league bots.")
		return
	_refresh_ranked_bot_deck_pool()
	var best_of := 3 if int(payload.get("best_of", 1)) == 3 else 1
	var league_pool := _bot_pool(best_of)
	var result := league_pool.clear_league_bots()
	league_pool.set_league_mode(false)
	_pending_league_pairings = _pending_league_pairings.filter(func(pairing: Dictionary) -> bool:
		return int(pairing.get("best_of", 1)) != best_of
	)
	_invalidate_ladder_cache()
	_send_to_peer(peer_id, LobbyProtocolScript.CLEAR_LEAGUE_BOTS_RESULT, {
		"success": true,
		"removed": int(result.get("removed", 0)),
		"removed_by_god": result.get("removed_by_god", {}),
	})

func _handle_rebuild_league_records(peer_id: int, payload: Dictionary = {}) -> void:
	var session := _get_session_for_peer(peer_id)
	if session.is_empty() or str(session.get("account_id", "")).is_empty():
		_send_error_to_peer(peer_id, "Sign in before rebuilding league records.")
		return
	_ensure_match_history_store()
	_refresh_ranked_bot_deck_pool()
	# Scan dedicated result files directly, bypassing get_bot_deck_results() cache
	# which can return empty on a fresh server instance if results were written
	# to per-match files rather than match_history.json.
	var best_of := 3 if int(payload.get("best_of", 1)) == 3 else 1
	var results: Array[Dictionary] = _collect_bot_deck_results_from_files(best_of)
	var result := _bot_pool(best_of).rebuild_league_records(results)
	_invalidate_ladder_cache()
	_send_to_peer(peer_id, LobbyProtocolScript.REBUILD_LEAGUE_RECORDS_RESULT, {
		"success": true,
		"re_registered": int(result.get("re_registered", 0)),
		"replayed": int(result.get("replayed", 0)),
		"league_result_count": int(result.get("league_result_count", 0)),
	})

# Scans server_data/match_history_results/ directly and collects every
# bot_deck_results entry. Bypasses the MatchHistoryStore cache so results are
# found even on a fresh server instance.
func _count_bot_result_files() -> int:
	var count := 0
	var results_dir := ServerPathsScript.get_server_data_file_path("match_history_results")
	var dir := DirAccess.open(results_dir)
	if dir != null:
		dir.list_dir_begin()
		var file_name := dir.get_next()
		while not file_name.is_empty():
			if not dir.current_is_dir() and file_name.ends_with(".json"):
				count += 1
			file_name = dir.get_next()
		dir.list_dir_end()
	if FileAccess.file_exists(ServerPathsScript.get_server_data_file_path("match_history.json")):
		count += 1
	return count

func _collect_bot_deck_results_from_files(best_of: int = 0) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	# Source 1: dedicated per-match result files (dedicated results mode)
	var results_dir := ServerPathsScript.get_server_data_file_path("match_history_results")
	var dir := DirAccess.open(results_dir)
	if dir != null:
		dir.list_dir_begin()
		var file_name := dir.get_next()
		while not file_name.is_empty():
			if not dir.current_is_dir() and file_name.ends_with(".json"):
				var path := results_dir.path_join(file_name)
				var entry := JsonStoreScript.load_dictionary(path, {}, "MatchHistoryStore")
				var entry_best_of := int(entry.get("best_of", 1))
				if not entry.is_empty() and entry.has("bot_deck_results") and (best_of == 0 or entry_best_of == best_of):
					for row: Dictionary in entry.get("bot_deck_results", []):
						if row is Dictionary:
							var result := row.duplicate(true)
							result["match_id"] = str(entry.get("match_id", ""))
							if entry.get("bot_deck_results", []).size() > 1:
								result["match_id"] = "%s_%d" % [result["match_id"], int(result.get("player_index", 0))]
							result["bot_eliminated"] = false
							if not result.has("played_unix"):
								result["played_unix"] = float(entry.get("played_unix", 0.0))
							if not result.has("best_of"):
								result["best_of"] = entry_best_of
							results.append(result)
			file_name = dir.get_next()
		dir.list_dir_end()
	print("[Bot League Debug] collected %d results from dedicated dir %s" % [results.size(), results_dir])
	# Source 2: legacy match_history.json (non-dedicated results mode)
	var history_path := ServerPathsScript.get_server_data_file_path("match_history.json")
	if FileAccess.file_exists(history_path):
		var history := JsonStoreScript.load_dictionary(history_path, {}, "MatchHistoryStore")
		var stored_matches: Dictionary = history.get("matches_by_id", {})
		if stored_matches is Dictionary:
			for match_id_variant in stored_matches.keys():
				var entry: Dictionary = stored_matches[match_id_variant]
				var entry_best_of := int(entry.get("best_of", 1))
				if entry is Dictionary and entry.has("bot_deck_results") and (best_of == 0 or entry_best_of == best_of):
					for row: Dictionary in entry.get("bot_deck_results", []):
						if row is Dictionary:
							var result := row.duplicate(true)
							result["match_id"] = str(match_id_variant)
							if entry.get("bot_deck_results", []).size() > 1:
								result["match_id"] = "%s_%d" % [result["match_id"], int(result.get("player_index", 0))]
							result["bot_eliminated"] = false
							if not result.has("played_unix"):
								result["played_unix"] = float(entry.get("played_unix", 0.0))
							if not result.has("best_of"):
								result["best_of"] = entry_best_of
							results.append(result)
		print("[Bot League Debug] collected %d results total (including legacy match_history.json)" % results.size())
	else:
		print("[Bot League Debug] no legacy match_history.json at %s" % history_path)
	return results

func _handle_dump_bot_deck_results(peer_id: int, _payload: Dictionary = {}) -> void:
	var session := _get_session_for_peer(peer_id)
	if session.is_empty() or str(session.get("account_id", "")).is_empty():
		_send_error_to_peer(peer_id, "Sign in before dumping bot deck results.")
		return
	_ensure_match_history_store()
	_refresh_ranked_bot_deck_pool()
	var results = _collect_bot_deck_results_from_files()
	var total := 0
	var league_count := 0
	var non_league_count := 0
	var dump_paths: Array[String] = []
	var dump_ok := true
	for best_of in [1, 3]:
		var format_results: Array[Dictionary] = []
		for result: Dictionary in results:
			if int(result.get("best_of", 1)) == int(best_of):
				format_results.append(result)
		var dump_result := _bot_pool(best_of).dump_bot_deck_results(format_results)
		var pool_dump := _bot_pool(best_of).dump_pool_state()
		total += int(dump_result.get("total", 0))
		league_count += int(dump_result.get("league_count", 0))
		non_league_count += int(dump_result.get("non_league_count", 0))
		dump_ok = dump_ok and bool(pool_dump.get("success", false))
		if not str(pool_dump.get("path", "")).is_empty():
			dump_paths.append("Bo%d: %s" % [best_of, str(pool_dump.get("path", ""))])
	_send_to_peer(peer_id, LobbyProtocolScript.DUMP_BOT_DECK_RESULTS_RESULT, {
		"success": true,
		"total": total,
		"league_count": league_count,
		"non_league_count": non_league_count,
		"pool_dump_path": ", ".join(dump_paths),
		"pool_dump_ok": dump_ok,
	})

func _find_community_bot(account_id: String, bot_id: String, best_of: int = 1) -> Dictionary:
	if account_id.is_empty() or bot_id.is_empty() or bot_id.contains("/") or bot_id.contains("\\"):
		return {}
	var bot_path := ServerPathsScript.get_server_data_file_path("community_bot_pool").path_join("%s.json" % bot_id)
	if not FileAccess.file_exists(bot_path):
		return {}
	var bot := JsonStoreScript.load_dictionary(bot_path, {}, "CommunityBotPool")
	if str(bot.get("account_id", "")) != account_id:
		return {}
	var display_name := _community_bot_display_name(bot)
	bot["name"] = display_name
	bot["deck_name"] = display_name
	bot["is_community_bot"] = true
	bot["bot_list_id"] = bot_id
	bot["list_id"] = bot_id
	bot["bot_god_name"] = str(bot.get("god_name", ""))
	bot["owner_name"] = str(bot.get("owner_name", account_id)).strip_edges()
	bot["bot_name"] = str(bot.get("bot_name", "")).strip_edges()
	if bot["bot_name"].is_empty():
		bot["bot_name"] = display_name
	# Attach the ladder record replayed from this bot's stored results so its
	# rank badge, live-match rows, and win-streak scoring keep updating as it
	# plays, instead of restarting at zero stars in every hosted match.
	_refresh_ranked_bot_deck_pool()
	var record := _bot_pool(best_of).get_deck_details(bot_id)
	var stars := int(record.get("stars", 0))
	bot["bot_stars"] = stars
	bot["stars"] = stars
	bot["bot_win_streak"] = int(record.get("win_streak", 0))
	bot["win_streak"] = int(record.get("win_streak", 0))
	return bot

## Community bots use the same "God: Name" ladder format as the rest of the
## ranked bot pool; the creator is surfaced separately as a "Created by" field.
static func _community_bot_display_name(bot: Dictionary) -> String:
	var raw_name := str(bot.get("bot_name", "")).strip_edges()
	if raw_name.is_empty():
		# Bots submitted before bot_name was stored kept the creator inside
		# deck_name as "Owner's Bot": strip that prefix back off.
		var deck_name := str(bot.get("deck_name", "")).strip_edges()
		var owner_name := str(bot.get("owner_name", "")).strip_edges()
		var legacy_prefix := "%s's " % owner_name
		if not owner_name.is_empty() and deck_name.begins_with(legacy_prefix):
			raw_name = deck_name.substr(legacy_prefix.length()).strip_edges()
		else:
			raw_name = deck_name
	if raw_name.is_empty():
		raw_name = "Community Bot"
	var god_name := RankedBotDeckPoolScript.display_god_name(str(bot.get("god_name", ""))).strip_edges()
	if god_name.is_empty():
		return raw_name
	return "%s: %s" % [god_name, raw_name]

func _public_bot_entry(bot: Dictionary) -> Dictionary:
	return {
		"bot_id": str(bot.get("bot_id", "")),
		"deck_name": _community_bot_display_name(bot),
		"god_name": str(bot.get("god_name", "")),
		"submitted_unix": int(bot.get("submitted_unix", 0)),
		"quarantined": bool(bot.get("quarantined", false)),
	}

func _handle_submit_issue_report(peer_id: int, payload: Dictionary) -> void:
	var session := _get_session_for_peer(peer_id)
	if session.is_empty():
		_send_to_peer(peer_id, LobbyProtocolScript.ISSUE_REPORT_RESULT, {
			"success": false,
			"message": "Sign in to the lobby before submitting a report.",
		})
		return
	var account_id := str(session.get("account_id", ""))
	var now_unix := int(Time.get_unix_time_from_system())
	var last_submit := int(_issue_report_last_submit_by_peer.get(account_id, 0))
	if now_unix - last_submit < ISSUE_REPORT_COOLDOWN_SECONDS:
		_send_to_peer(peer_id, LobbyProtocolScript.ISSUE_REPORT_RESULT, {
			"success": false,
			"message": "Please wait a minute before sending another report.",
		})
		return
	var screenshot_bytes := PackedByteArray()
	var screenshot_jpeg := str(payload.get("screenshot_jpeg", ""))
	if not screenshot_jpeg.is_empty():
		screenshot_bytes = Marshalls.base64_to_raw(screenshot_jpeg)
		if screenshot_bytes.size() < 3 or screenshot_bytes[0] != 0xFF or screenshot_bytes[1] != 0xD8 or screenshot_bytes[2] != 0xFF:
			_send_to_peer(peer_id, LobbyProtocolScript.ISSUE_REPORT_RESULT, {
				"success": false,
				"message": "The screenshot could not be read. Please choose a JPEG or submit without it.",
			})
			return
	var report_id := "%d_%d_%d" % [now_unix, peer_id, Time.get_ticks_usec() % 1000000]
	var report_dir := ServerPathsScript.get_server_data_file_path("issue_reports")
	DirAccess.make_dir_recursive_absolute(report_dir)
	var screenshot_file := ""
	if not screenshot_bytes.is_empty():
		screenshot_file = "%s.jpg" % report_id
		var screenshot_path := report_dir.path_join(screenshot_file)
		DirAccess.make_dir_recursive_absolute(report_dir)
		var screenshot_handle := FileAccess.open(screenshot_path, FileAccess.WRITE)
		if screenshot_handle == null:
			_send_to_peer(peer_id, LobbyProtocolScript.ISSUE_REPORT_RESULT, {
				"success": false,
				"message": "The server could not save the screenshot. Please try again without it.",
			})
			return
		screenshot_handle.store_buffer(screenshot_bytes)
		screenshot_handle.flush()
		screenshot_handle.close()
	var report := {
		"report_id": report_id,
		"submitted_unix": now_unix,
		"account_id": str(session.get("account_id", "")),
		"username": str(session.get("username", session.get("player_name", "Player"))),
		"expected": str(payload.get("expected", "")).strip_edges(),
		"actual": str(payload.get("actual", "")).strip_edges(),
		"client_version": str(payload.get("client_version", "")).substr(0, 80),
		"platform": str(payload.get("platform", "")).substr(0, 40),
		"screenshot_file": screenshot_file,
	}
	var report_path := report_dir.path_join("%s.json" % report_id)
	var report_handle := FileAccess.open(report_path, FileAccess.WRITE)
	if report_handle == null:
		if not screenshot_file.is_empty():
			DirAccess.remove_absolute(report_dir.path_join(screenshot_file))
		_send_to_peer(peer_id, LobbyProtocolScript.ISSUE_REPORT_RESULT, {
			"success": false,
			"message": "The server could not save the report. Please try again later.",
		})
		return
	report_handle.store_string(JSON.stringify(report, "\t"))
	report_handle.flush()
	report_handle.close()
	_issue_report_last_submit_by_peer[account_id] = now_unix
	print("LobbyServer: issue report received id=%s account=%s" % [report_id, str(session.get("account_id", ""))])
	_send_to_peer(peer_id, LobbyProtocolScript.ISSUE_REPORT_RESULT, {
		"success": true,
		"message": "Report submitted. Thank you.",
	})

func _handle_submit_bot_proposal(peer_id: int, payload: Dictionary) -> void:
	var session := _get_session_for_peer(peer_id)
	if session.is_empty():
		_send_to_peer(peer_id, LobbyProtocolScript.BOT_PROPOSAL_RESULT, {
			"success": false,
			"message": "Sign in to the lobby before submitting a bot suggestion.",
		})
		return
	var account_id := str(session.get("account_id", ""))
	var now_unix := int(Time.get_unix_time_from_system())
	var last_submit := int(_bot_proposal_last_submit_by_account.get(account_id, 0))
	if now_unix - last_submit < BOT_PROPOSAL_COOLDOWN_SECONDS:
		_send_to_peer(peer_id, LobbyProtocolScript.BOT_PROPOSAL_RESULT, {
			"success": false,
			"message": "Please wait a minute before sending another bot suggestion.",
		})
		return
	var submission_id := "%d_%d_%d" % [now_unix, peer_id, Time.get_ticks_usec() % 1000000]
	var submission := {
		"submission_id": submission_id,
		"submitted_unix": now_unix,
		"account_id": account_id,
		"username": str(session.get("username", session.get("player_name", "Player"))),
		"strategy": str(payload.get("strategy", "")).strip_edges(),
		"deck_text": str(payload.get("deck_text", "")).strip_edges(),
		"deck_code": str(payload.get("deck_code", "")).strip_edges(),
		"client_version": str(payload.get("client_version", "")).substr(0, 80),
		"platform": str(payload.get("platform", "")).substr(0, 40),
	}
	var submission_dir := ServerPathsScript.get_server_data_file_path("bot_submissions")
	DirAccess.make_dir_recursive_absolute(submission_dir)
	var submission_path := submission_dir.path_join("%s.json" % submission_id)
	var file := FileAccess.open(submission_path, FileAccess.WRITE)
	if file == null:
		_send_to_peer(peer_id, LobbyProtocolScript.BOT_PROPOSAL_RESULT, {
			"success": false,
			"message": "The server could not save the suggestion. Please try again later.",
		})
		return
	file.store_string(JSON.stringify(submission, "\t"))
	file.flush()
	file.close()
	_bot_proposal_last_submit_by_account[account_id] = now_unix
	print("LobbyServer: bot suggestion received id=%s account=%s" % [submission_id, account_id])
	_send_to_peer(peer_id, LobbyProtocolScript.BOT_PROPOSAL_RESULT, {
		"success": true,
		"message": "Bot suggestion submitted. Thank you.",
	})

func _handle_submit_bot_deck(peer_id: int, payload: Dictionary) -> void:
	var session := _get_session_for_peer(peer_id)
	var account_id := str(session.get("account_id", ""))
	var deck_variant = payload.get("deck", {})
	if account_id.is_empty() or not (deck_variant is Dictionary):
		_send_to_peer(peer_id, LobbyProtocolScript.BOT_DECK_SUBMISSION_RESULT, {
			"success": false, "message": "Sign in and provide a bot deck before submitting.", "bot": {},
		})
		return
	var deck: Dictionary = deck_variant
	var cards_variant = deck.get("cards", {})
	var special_variant = deck.get("special_setup", {})
	var reinforcements_variant = deck.get("reinforcements", {})
	if not cards_variant is Dictionary or not special_variant is Dictionary or not reinforcements_variant is Dictionary:
		_send_to_peer(peer_id, LobbyProtocolScript.BOT_DECK_SUBMISSION_RESULT, {
			"success": false, "message": "The submitted bot deck has invalid card data.", "bot": {},
		})
		return
	var cards: Dictionary = cards_variant
	var special_setup: Dictionary = special_variant
	var reinforcements: Dictionary = reinforcements_variant
	var validation: Dictionary = DeckValidatorScript.new().validate_deck(cards, special_setup, reinforcements)
	if not bool(validation.get("is_valid", false)):
		_send_to_peer(peer_id, LobbyProtocolScript.BOT_DECK_SUBMISSION_RESULT, {
			"success": false,
			"message": str(validation.get("error", "This deck is not legal for bot matches.")),
			"bot": {},
		})
		return
	var bot_id := "%s_%s" % [account_id.sha256_text().substr(0, 12), _generate_id(12)]
	var bot_name := str(deck.get("name", deck.get("deck_name", ""))).strip_edges().substr(0, 48)
	if bot_name.is_empty():
		bot_name = "Community Bot"
	var owner_name := str(session.get("username", session.get("player_name", "Player"))).strip_edges()
	if owner_name.is_empty():
		owner_name = "Player"
	var god_name := ""
	var catalog_cards := DeckValidatorScript.get_shared_cards_by_name()
	for card_name in validation["cards"]:
		var card: Card = catalog_cards.get(card_name)
		if card != null and card.is_god:
			god_name = card.card_name
			break
	var bot := {
		"bot_id": bot_id,
		"account_id": account_id,
		"owner_name": owner_name,
		"bot_name": bot_name,
		"deck_name": _community_bot_display_name({"bot_name": bot_name, "god_name": god_name}),
		"cards": validation.get("cards", {}),
		"special_setup": validation.get("special_setup", special_setup),
		"reinforcements": validation.get("reinforcements", reinforcements),
		"god_name": god_name,
		"submitted_unix": int(Time.get_unix_time_from_system()),
	}
	var bot_dir := ServerPathsScript.get_server_data_file_path("community_bot_pool")
	DirAccess.make_dir_recursive_absolute(bot_dir)
	var file := FileAccess.open(bot_dir.path_join("%s.json" % bot_id), FileAccess.WRITE)
	if file == null:
		_send_to_peer(peer_id, LobbyProtocolScript.BOT_DECK_SUBMISSION_RESULT, {
			"success": false, "message": "The server could not save this bot.", "bot": {},
		})
		return
	file.store_string(JSON.stringify(bot, "\t"))
	file.flush()
	file.close()
	_sync_community_bots_into_pools()
	_ladder_cache.clear()
	_ladder_cache_bo3.clear()
	_ladder_cache_dirty = true
	_ladder_cache_bo3_dirty = true
	_send_to_peer(peer_id, LobbyProtocolScript.BOT_DECK_SUBMISSION_RESULT, {
		"success": true, "message": "Bot submitted to the community pool.",
		"bot": _public_bot_entry(bot),
	})

func _handle_request_my_bots(peer_id: int) -> void:
	var session := _get_session_for_peer(peer_id)
	var account_id := str(session.get("account_id", ""))
	var bots: Array[Dictionary] = []
	if not account_id.is_empty():
		var bot_dir := ServerPathsScript.get_server_data_file_path("community_bot_pool")
		var directory := DirAccess.open(bot_dir)
		if directory != null:
			directory.list_dir_begin()
			var file_name := directory.get_next()
			while not file_name.is_empty():
				if not directory.current_is_dir() and file_name.ends_with(".json"):
					var bot := JsonStoreScript.load_dictionary(bot_dir.path_join(file_name), {}, "CommunityBotPool")
					if str(bot.get("account_id", "")) == account_id:
						var entry := _public_bot_entry(bot)
						entry.merge({"cards": bot.get("cards", {}), "special_setup": bot.get("special_setup", {}),
							"reinforcements": bot.get("reinforcements", {}), "bot_list_id": str(bot.get("bot_id", "")),
							"bot_god_name": str(bot.get("god_name", "")), "bot_stars": 0}, true)
						bots.append(entry)
				file_name = directory.get_next()
			directory.list_dir_end()
	_send_to_peer(peer_id, LobbyProtocolScript.MY_BOTS, {"bots": bots})

func _handle_delete_bot(peer_id: int, payload: Dictionary) -> void:
	var session := _get_session_for_peer(peer_id)
	var account_id := str(session.get("account_id", ""))
	var bot_id := str(payload.get("bot_id", "")).strip_edges()
	if account_id.is_empty() or bot_id.is_empty() or bot_id.contains("/") or bot_id.contains("\\"):
		_send_to_peer(peer_id, LobbyProtocolScript.BOT_DELETED, {
			"success": false, "message": "Could not delete that bot.", "bot_id": bot_id,
		})
		return
	var bot_dir := ServerPathsScript.get_server_data_file_path("community_bot_pool")
	var bot_path := bot_dir.path_join("%s.json" % bot_id)
	var bot := JsonStoreScript.load_dictionary(bot_path, {}, "CommunityBotPool")
	if bot.is_empty() or str(bot.get("account_id", "")) != account_id:
		_send_to_peer(peer_id, LobbyProtocolScript.BOT_DELETED, {
			"success": false, "message": "That bot does not exist or is not yours.", "bot_id": bot_id,
		})
		return
	var directory := DirAccess.open(bot_dir)
	if directory == null or directory.remove("%s.json" % bot_id) != OK:
		_send_to_peer(peer_id, LobbyProtocolScript.BOT_DELETED, {
			"success": false, "message": "The server could not delete that bot.", "bot_id": bot_id,
		})
		return
	# Expunge the deleted bot from the ranked pools without the full result replay:
	# a deletion changes the community submission set, not the result stream, so
	# the ladder rebuild must not pay the bot-result scan/join.
	_sync_community_bots_into_pools()
	DirAccess.remove_absolute(bot_dir.path_join("%s.json.bak" % bot_id))
	DirAccess.remove_absolute(bot_dir.path_join("%s.json.tmp" % bot_id))
	_ladder_cache.clear()
	_ladder_cache_bo3.clear()
	_ladder_cache_dirty = true
	_ladder_cache_bo3_dirty = true
	_send_to_peer(peer_id, LobbyProtocolScript.BOT_DELETED, {
		"success": true, "message": "Bot deleted from the community pool.", "bot_id": bot_id,
	})

## Quarantine is a reversible flag on the submitter's own bot: the submission
## stays on disk (and in the ladder) but the ranked pool stops pairing it into
## matches. Only the account that submitted the bot may change this flag.
func _handle_quarantine_bot(peer_id: int, payload: Dictionary) -> void:
	var session := _get_session_for_peer(peer_id)
	var account_id := str(session.get("account_id", ""))
	var bot_id := str(payload.get("bot_id", "")).strip_edges()
	var quarantined := bool(payload.get("quarantined", true))
	if account_id.is_empty() or bot_id.is_empty() or bot_id.contains("/") or bot_id.contains("\\"):
		_send_to_peer(peer_id, LobbyProtocolScript.BOT_QUARANTINED, {
			"success": false, "message": "Could not update that bot.", "bot_id": bot_id, "quarantined": quarantined,
		})
		return
	var bot_dir := ServerPathsScript.get_server_data_file_path("community_bot_pool")
	var bot_path := bot_dir.path_join("%s.json" % bot_id)
	var bot := JsonStoreScript.load_dictionary(bot_path, {}, "CommunityBotPool")
	if bot.is_empty() or str(bot.get("account_id", "")) != account_id:
		_send_to_peer(peer_id, LobbyProtocolScript.BOT_QUARANTINED, {
			"success": false, "message": "That bot does not exist or is not yours.", "bot_id": bot_id, "quarantined": quarantined,
		})
		return
	bot["quarantined"] = quarantined
	bot["quarantined_unix"] = int(Time.get_unix_time_from_system()) if quarantined else 0
	if not JsonStoreScript.save_json(bot_path, bot, "CommunityBotPool"):
		_send_to_peer(peer_id, LobbyProtocolScript.BOT_QUARANTINED, {
			"success": false, "message": "The server could not update that bot.", "bot_id": bot_id, "quarantined": quarantined,
		})
		return
	_sync_community_bots_into_pools()
	_ladder_cache.clear()
	_ladder_cache_bo3.clear()
	_ladder_cache_dirty = true
	_ladder_cache_bo3_dirty = true
	_send_to_peer(peer_id, LobbyProtocolScript.BOT_QUARANTINED, {
		"success": true,
		"message": "Bot quarantined. It stays in the pool but will not be paired into matches." if quarantined \
			else "Bot released from quarantine and returned to matchmaking.",
		"bot_id": bot_id,
		"quarantined": quarantined,
	})

func _handle_report_bot_work_started(peer_id: int, payload: Dictionary) -> void:
	var session := _get_session_for_peer(peer_id)
	var job_id := str(payload.get("job_id", "")).strip_edges()
	var job: Dictionary = _client_bot_jobs.get(job_id, {})
	if job.is_empty() or session.is_empty() \
			or str(job.get("account_id", "")) != str(session.get("account_id", "")) \
			or int(job.get("expires_unix", 0)) < Time.get_unix_time_from_system():
		return
	var was_running := str(job.get("status", "")) == "running"
	if not was_running:
		job["started_unix"] = int(Time.get_unix_time_from_system())
	if str(job.get("session_id", "")).is_empty():
		job["session_id"] = str(session.get("session_id", ""))
	if str(job.get("volunteer_session_id", "")).is_empty():
		job["volunteer_session_id"] = str(session.get("session_id", ""))
	job["status"] = "running"
	# Hosts piggyback the match's current turn count on each lease heartbeat so
	# the live list can show how far each game has progressed.
	if payload.has("turn_count"):
		job["turn_count"] = clampi(int(payload.get("turn_count", 0)), 0, 9999)
	# A volunteer worker advertises whether others can watch it live. The
	# spectate flags only need to arrive once; later lease refreshes may omit
	# them without clearing a working advertisement.
	var spectate_variant = payload.get("spectate", {})
	if spectate_variant is Dictionary:
		var spectate_info: Dictionary = spectate_variant
		if spectate_info.has("spectatable"):
			job["spectatable"] = bool(spectate_info.get("spectatable", false))
		if spectate_info.has("via_punch"):
			job["spectate_via_punch"] = bool(spectate_info.get("via_punch", false))
		if spectate_info.has("relay_enabled"):
			job["spectate_relay_enabled"] = bool(spectate_info.get("relay_enabled", false))
	var heartbeat_unix := int(Time.get_unix_time_from_system())
	job["heartbeat_unix"] = heartbeat_unix
	job["expires_unix"] = heartbeat_unix + 90
	_client_bot_jobs[job_id] = job
	if not was_running:
		_broadcast_bot_match_history()

func _expire_client_bot_jobs() -> void:
	var now_unix := int(Time.get_unix_time_from_system())
	var expired: Array[String] = []
	for job_id_variant in _client_bot_jobs.keys():
		var job_id := str(job_id_variant)
		var job: Dictionary = _client_bot_jobs.get(job_id, {})
		var heartbeat_unix := int(job.get("heartbeat_unix", job.get("started_unix", 0)))
		var stalled_running_job := str(job.get("status", "")) == "running" \
			and heartbeat_unix > 0 \
			and now_unix - heartbeat_unix >= 90
		if int(job.get("expires_unix", 0)) <= now_unix or stalled_running_job:
			expired.append(job_id)
	if expired.is_empty():
		return
	for job_id in expired:
		var job: Dictionary = _client_bot_jobs.get(job_id, {})
		if not (job.get("tournament_match", {}) as Dictionary).is_empty():
			_release_tournament_bot_job(job_id, job, "The local host stopped before reporting a result.")
		else:
			_cleanup_local_bot_spectate_state(job_id, job)
			_client_bot_jobs.erase(job_id)
	_broadcast_bot_match_history()

func _cancel_client_bot_jobs_for_session(session_id: String) -> void:
	var resolved_session_id := session_id.strip_edges()
	if resolved_session_id.is_empty():
		return
	var cancelled: Array[String] = []
	for job_id_variant in _client_bot_jobs.keys():
		var job_id := str(job_id_variant)
		var job: Dictionary = _client_bot_jobs.get(job_id, {})
		if str(job.get("session_id", "")) == resolved_session_id:
			cancelled.append(job_id)
	if cancelled.is_empty():
		return
	for job_id in cancelled:
		var job: Dictionary = _client_bot_jobs.get(job_id, {})
		if not (job.get("tournament_match", {}) as Dictionary).is_empty():
			_release_tournament_bot_job(job_id, job, "The local host disconnected.")
		else:
			_cleanup_local_bot_spectate_state(job_id, job)
			_client_bot_jobs.erase(job_id)
	_broadcast_bot_match_history()

func _handle_cancel_bot_work(peer_id: int, payload: Dictionary) -> void:
	var session := _get_session_for_peer(peer_id)
	var job_id := str(payload.get("job_id", "")).strip_edges()
	var job: Dictionary = _client_bot_jobs.get(job_id, {})
	if job.is_empty() or session.is_empty() \
			or str(job.get("account_id", "")) != str(session.get("account_id", "")):
		return
	if not (job.get("tournament_match", {}) as Dictionary).is_empty():
		_release_tournament_bot_job(job_id, job, "The local host canceled the match.")
	else:
		_cleanup_local_bot_spectate_state(job_id, job)
		_client_bot_jobs.erase(job_id)
	_broadcast_bot_match_history()

## Display identity for one bot deck in a client-hosted worker match. The job's
## deck submissions already carry the ladder stars, so spectators get the same
## rank badge they see in the live list.
func _get_bot_work_deck_identity(deck: Dictionary) -> Dictionary:
	var stars := int(deck.get("bot_stars", deck.get("stars", 0)))
	return {
		"is_bot": true,
		"player_name": str(deck.get("deck_name", "Bot")),
		"rank_badge": {"rank_name": str(RankedProgressionScript.summarize_bot_stars(stars)["name"])},
	}

## Player seats and identities a volunteer worker uses for one job. The worker
## builds the same BOT_LOCAL ids in MainMenu, so spectators resolve both slots
## as server bots and see the whole board.
func _build_bot_work_spectate_fields(job_id: String, host_session_id: String, first: Dictionary, second: Dictionary) -> Dictionary:
	var first_id := "BOT_LOCAL_A_%s" % job_id
	var second_id := "BOT_LOCAL_B_%s" % job_id
	return {
		"volunteer_session_id": host_session_id,
		"player_session_ids": [first_id, second_id],
		"decks_by_session": {first_id: first.duplicate(true), second_id: second.duplicate(true)},
		"identity_by_session": {
			first_id: _get_bot_work_deck_identity(first),
			second_id: _get_bot_work_deck_identity(second),
		},
		"is_ranked": true,
	}

func _get_live_bot_work_matches() -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	var now_unix := int(Time.get_unix_time_from_system())
	for job_id in _client_bot_jobs:
		var job: Dictionary = _client_bot_jobs[job_id]
		if not (job.get("tournament_match", {}) as Dictionary).is_empty():
			continue
		if str(job.get("status", "")) != "running" or int(job.get("expires_unix", 0)) < now_unix:
			continue
		var first: Dictionary = job.get("deck_a", {})
		var second: Dictionary = job.get("deck_b", {})
		if first.is_empty() or second.is_empty():
			continue
		var first_stars := int(first.get("stars", 0))
		var second_stars := int(second.get("stars", 0))
		var first_league := int(RankedProgressionScript.summarize_bot_stars(first_stars)["league"])
		var second_league := int(RankedProgressionScript.summarize_bot_stars(second_stars)["league"])
		matches.append({
			"match_id": "volunteer_%s" % str(job_id),
			"best_of": 3 if int(job.get("best_of", 1)) == 3 else 1,
			"played_unix": int(job.get("started_unix", now_unix)),
			"status": "live",
			"turn_count": maxi(0, int(job.get("turn_count", 0))),
			# True when the host advertised a spectator endpoint (direct, punch,
			# or relay) so the seek list can offer a Watch action for this match.
			"spectatable": bool(job.get("spectatable", false)),
			"players": [
				{"name": str(first.get("deck_name", "Bot")), "result": "pending", "stars": first_stars,
					"rank": str(RankedProgressionScript.summarize_bot_stars(first_stars)["name"])},
				{"name": str(second.get("deck_name", "Bot")), "result": "pending", "stars": second_stars,
					"rank": str(RankedProgressionScript.summarize_bot_stars(second_stars)["name"])},
			],
			# Sort keys: higher-ranked matchups list first regardless of when
			# they started. Stripped before the page is sent.
			"_league_high": maxi(first_league, second_league),
			"_league_low": mini(first_league, second_league),
			"_stars_high": maxi(first_stars, second_stars),
			"_stars_low": mini(first_stars, second_stars),
		})
	matches.sort_custom(_compare_live_bot_match_rank)
	for entry in matches:
		entry.erase("_league_high")
		entry.erase("_league_low")
		entry.erase("_stars_high")
		entry.erase("_stars_low")
	return matches

## Live bot match ordering: highest-ranked matchup first, then the weaker half
## of the matchup, then star counts, with start time only breaking ties.
func _compare_live_bot_match_rank(a: Dictionary, b: Dictionary) -> bool:
	for key in ["_league_high", "_league_low", "_stars_high", "_stars_low"]:
		var a_value := int(a.get(key, -1))
		var b_value := int(b.get(key, -1))
		if a_value != b_value:
			return a_value > b_value
	return int(a.get("played_unix", 0)) > int(b.get("played_unix", 0))

func _broadcast_bot_match_history() -> void:
	var now_msec := Time.get_ticks_msec()
	if now_msec - _bot_history_broadcast_last_msec < _BOT_HISTORY_BROADCAST_MIN_INTERVAL_MSEC:
		_bot_history_broadcast_pending = true
		return
	_bot_history_broadcast_pending = false
	_bot_history_broadcast_last_msec = now_msec
	_do_broadcast_bot_match_history()

func _do_broadcast_bot_match_history() -> void:
	# Building the page can refresh the bot pools and rebuild the ladder, so do
	# not pay for any of that when nobody is signed in to receive it. Clients
	# request their first page via REQUEST_BOT_MATCH_HISTORY on join.
	if not _has_signed_in_peer():
		return
	var started_msec := Time.get_ticks_msec()
	if _is_history_warming():
		_bot_history_broadcast_pending = true
		return
	var page: Dictionary = match_history_store.get_recent_bot_matches(50)
	page["before_match_id"] = ""
	page["live_matches"] = _get_live_bot_work_matches()
	page["activities"] = _get_recent_match_activity_notifications()
	for raw_peer_id in session_id_by_peer.keys():
		var peer_id := int(raw_peer_id)
		var session := _get_session_for_peer(peer_id)
		if not str(session.get("account_id", "")).is_empty():
			_send_to_peer(peer_id, LobbyProtocolScript.BOT_MATCH_HISTORY, page)
	_log_slow_path("bot history broadcast", started_msec)

func _has_signed_in_peer() -> bool:
	for raw_peer_id in session_id_by_peer.keys():
		var session := _get_session_for_peer(int(raw_peer_id))
		if not str(session.get("account_id", "")).is_empty():
			return true
	return false

var _slow_path_log_next_msec: Dictionary = {}

func _log_slow_path(label: String, started_msec: int, detail: String = "") -> void:
	var elapsed_msec := Time.get_ticks_msec() - started_msec
	if elapsed_msec < _SLOW_PATH_LOG_THRESHOLD_MSEC:
		return
	var now_msec := Time.get_ticks_msec()
	if now_msec < int(_slow_path_log_next_msec.get(label, 0)):
		return
	_slow_path_log_next_msec[label] = now_msec + _SLOW_PATH_LOG_INTERVAL_MSEC
	var suffix := "" if detail.is_empty() else " (%s)" % detail
	push_warning("Slow server path: %s took %d ms%s." % [label, elapsed_msec, suffix])

func _get_recent_match_activity_notifications() -> Array[Dictionary]:
	_refresh_ranked_bot_deck_pool()
	var eliminated_ids := _ranked_bot_deck_pool.get_eliminated_bot_match_ids()
	for match_id in _ranked_bot_deck_pool_bo3.get_eliminated_bot_match_ids():
		eliminated_ids[match_id] = true
	var activities: Array[Dictionary] = match_history_store.get_recent_match_activities(
		12,
		eliminated_ids
	)
	if activities.is_empty():
		return activities
	var ladder_bo1 := _get_cached_ladder()
	var place_lookup_bo1 := _build_ladder_place_lookup(ladder_bo1)
	var ladder_bo3: Array[Dictionary] = []
	var place_lookup_bo3: Dictionary = {}
	for activity: Dictionary in activities:
		var best_of := int(activity.get("best_of", 1))
		var ladder: Array[Dictionary] = ladder_bo1
		var place_lookup: Dictionary = place_lookup_bo1
		if best_of == 3:
			if ladder_bo3.is_empty():
				ladder_bo3 = _get_cached_ladder(3)
				place_lookup_bo3 = _build_ladder_place_lookup(ladder_bo3)
			ladder = ladder_bo3
			place_lookup = place_lookup_bo3
		var list_id := str(activity.get("winner_bot_list_id", ""))
		var account_id := str(activity.get("winner_account_id", ""))
		var before_points := int(activity.get("winner_before_points", -1))
		var after_points := int(activity.get("winner_after_points", -1))
		if (list_id.is_empty() and account_id.is_empty()) or before_points < 0 or after_points < 0:
			continue
		# O(1) winner lookup instead of scanning the ladder per activity.
		var winner_key := list_id if not list_id.is_empty() else account_id
		var current_place := int(place_lookup.get(winner_key, -1))
		var current_points := -1
		if current_place >= 0:
			current_points = int(ladder[current_place].get("points", -1))
		var is_player := not account_id.is_empty()
		var notification_depth := PLAYER_LADDER_NOTIFICATION_DEPTH if is_player else LADDER_NOTIFICATION_DEPTH
		if current_place < 0 or current_place >= notification_depth or current_points != after_points:
			continue
		var previous_place := 0
		var winner_entry: Dictionary = ladder[current_place]
		var winner_name := str(winner_entry.get("name", ""))
		var winner_games := int(winner_entry.get("wins", 0)) + int(winner_entry.get("losses", 0))
		var winner_score := int(winner_entry.get("wins", 0)) * winner_games
		for index in range(ladder.size()):
			if index == current_place:
				continue
			var other: Dictionary = ladder[index]
			var other_points := int(other.get("points", 0))
			if other_points > before_points:
				previous_place += 1
			elif other_points == before_points:
				var other_games := int(other.get("wins", 0)) + int(other.get("losses", 0))
				var other_score := int(other.get("wins", 0)) * other_games
				if other_score > winner_score:
					previous_place += 1
				elif other_score == winner_score and str(other.get("name", "")).nocasecmp_to(winner_name) < 0:
					previous_place += 1
		var rank_update := _ladder_rank_update(previous_place, current_place, notification_depth)
		if not rank_update.is_empty():
			activity["ladder_update"] = rank_update
	for activity: Dictionary in activities:
		activity.erase("winner_account_id")
		activity.erase("winner_bot_list_id")
		activity.erase("winner_before_points")
		activity.erase("winner_after_points")
	return activities

## Maps each ladder row's bot list id (and human account id) to its ladder
## position, so activity notifications can find winners without scanning the
## full ladder once per activity.
func _build_ladder_place_lookup(ladder: Array[Dictionary]) -> Dictionary:
	var lookup := {}
	for index in range(ladder.size()):
		var row: Dictionary = ladder[index]
		var list_id := str(row.get("list_id", ""))
		if not list_id.is_empty():
			lookup[list_id] = index
		var account_id := str(row.get("account_id", ""))
		if not account_id.is_empty():
			lookup[account_id] = index
	return lookup

## Rank-change phrase for a recent ranked result. Human winners are tracked
## deeper than bots, and every move inside the top ten is reported rather than
## only crossing a ten-place band.
func _ladder_rank_update(previous_place: int, current_place: int, notification_depth: int) -> String:
	var current_number := current_place + 1
	var previous_number := previous_place + 1
	var rank_update := ""
	var band := notification_depth - 10
	while band >= TOP_TEN_NOTIFICATION_DEPTH:
		if previous_place >= band and current_place < band:
			rank_update = "enters the top %d" % band
		band -= 10
	if rank_update.is_empty() and previous_place >= notification_depth and current_place < notification_depth:
		rank_update = "enters the top %d" % notification_depth
	if not rank_update.is_empty():
		return "%s at position #%d" % [rank_update, current_number]
	if current_place < TOP_TEN_NOTIFICATION_DEPTH or previous_place < TOP_TEN_NOTIFICATION_DEPTH:
		if previous_place == current_place:
			return ""
		if current_place < previous_place:
			return "climbs from #%d to #%d" % [previous_number, current_number]
		return "drops from #%d to #%d" % [previous_number, current_number]
	return ""

func _handle_submit_bot_work_result(peer_id: int, payload: Dictionary) -> void:
	var job_id := str(payload.get("job_id", "")).strip_edges()
	var job: Dictionary = _client_bot_jobs.get(job_id, {})
	var session := _get_session_for_peer(peer_id)
	var accepted := false
	var success_message := "Bot match added to the shared ladder."
	var is_evaluation_match := bool(job.get("new_bot_evaluation", false))
	var tournament_match: Dictionary = job.get("tournament_match", {})
	var is_tournament_match := not tournament_match.is_empty()
	if is_tournament_match:
		success_message = "Tournament bot match result recorded."
	if not job.is_empty() and not session.is_empty() \
			and str(job.get("account_id", "")) == str(session.get("account_id", "")) \
			and int(job.get("expires_unix", 0)) >= Time.get_unix_time_from_system():
		var first: Dictionary = job["deck_a"]
		var second: Dictionary = job["deck_b"]
		var winner_index := int(payload.get("winner_index", -1))
		if is_tournament_match:
			accepted = _record_tournament_bot_work_result(
				job_id, job, tournament_match, session, winner_index,
				int(payload.get("turns", 1))
			)
		elif is_evaluation_match:
			accepted = _record_new_rubric_bot_result(
				int(job.get("best_of", 1)), first, second, winner_index
			)
			success_message = "New rubric bot match recorded in the debug batch."
		else:
			var first_id := "%s%s" % [BOT_SESSION_PREFIX, _generate_id(10)]
			var second_id := "%s%s" % [BOT_SESSION_PREFIX, _generate_id(10)]
			var player_ids: Array[String] = [first_id, second_id]
			var decks := {first_id: first, second_id: second}
			var identities := {
				first_id: {"is_bot": true, "player_name": first["deck_name"]},
				second_id: {"is_bot": true, "player_name": second["deck_name"]},
			}
			var match_id := "volunteer_%s" % job_id
			var match_session := MatchSessionScript.new(match_id, match_id, "127.0.0.1", 0, player_ids, decks, identities)
			match_session.is_ranked = true
			match_session.configure_series_format(int(job.get("best_of", 1)))
			var result: Dictionary = match_history_store.record_completed_match(
				match_session,
				winner_index,
				1 - winner_index,
				str(first["god_name"]) if winner_index == 0 else str(second["god_name"]),
				str(second["god_name"]) if winner_index == 0 else str(first["god_name"]),
				{"turns": clampi(int(payload.get("turns", 1)), 1, 1000)}
			)
			accepted = bool(result.get("success", false))
		if accepted:
			_cleanup_local_bot_spectate_state(job_id, _get_client_hosted_spectate_entry(job_id))
			_client_bot_jobs.erase(job_id)
			if not is_evaluation_match:
				_invalidate_ladder_cache()
	_send_to_peer(peer_id, LobbyProtocolScript.BOT_WORK_RESULT, {
		"job_id": job_id,
		"success": accepted,
		"message": success_message if accepted else "Bot match could not be recorded.",
	})
	if accepted and not is_evaluation_match:
		_broadcast_room_lists()
		_broadcast_bot_match_history()


## A volunteer's local bot worker is client-authoritative for gameplay only.
## The lobby writes the result into the dedicated match-history store using the
## tournament room's authoritative match id and the exact server-bot seats, so
## the bracket can resolve it like any supervised match. Tournament games are
## rated, so this also records the bot ladder result.
func _record_tournament_bot_work_result(
	job_id: String,
	job: Dictionary,
	tournament_work: Dictionary,
	session: Dictionary,
	winner_index: int,
	turns: int
) -> bool:
	if winner_index not in [0, 1]:
		return false
	if str(job.get("session_id", "")) != str(session.get("session_id", "")):
		return false
	var room_id := str(tournament_work.get("room_id", "")).strip_edges()
	var room_variant = rooms_by_id.get(room_id, null)
	if room_variant == null or not (room_variant is LobbyRoom):
		return false
	var room: LobbyRoom = room_variant
	var result_match_id := str(room.assigned_match_id).strip_edges()
	if result_match_id.is_empty() or result_match_id != str(tournament_work.get("result_match_id", "")):
		return false
	if str(job_id) != str(tournament_work.get("job_id", "")):
		return false
	if str(room.tournament_id).strip_edges() != str(tournament_work.get("tournament_id", "")).strip_edges() \
			or str(room.tournament_match_key).strip_edges() != str(tournament_work.get("tournament_match_key", "")).strip_edges():
		return false
	if tournament_runner == null:
		return false
	var tournament = tournament_runner.get_tournament(str(room.tournament_id).strip_edges())
	if tournament == null or tournament.status != Tournament.STATUS_LIVE:
		return false
	var bracket_match: Dictionary = tournament.get_match(str(room.tournament_match_key).strip_edges())
	if bracket_match.is_empty() or str(bracket_match.get("state", "")) != Tournament.MATCH_ASSIGNED:
		return false
	var player_ids: Array[String] = []
	var ids_variant = tournament_work.get("player_session_ids", [])
	if ids_variant is Array:
		for id_variant in ids_variant:
			player_ids.append(str(id_variant))
	if player_ids.size() != 2 or room.members.size() != 2:
		return false
	for player_id in player_ids:
		if not room.members.has(player_id) or not _is_server_bot_session(player_id):
			return false
	var decks_variant = tournament_work.get("decks_by_session", {})
	var identities_variant = tournament_work.get("identity_by_session", {})
	if not (decks_variant is Dictionary) or not (identities_variant is Dictionary):
		return false
	var decks: Dictionary = (decks_variant as Dictionary).duplicate(true)
	var identities: Dictionary = (identities_variant as Dictionary).duplicate(true)
	var match_session := MatchSessionScript.new(
		result_match_id, room_id, "127.0.0.1", 0, player_ids, decks, identities
	)
	match_session.is_ranked = true
	match_session.server_mode = MatchSessionScript.SERVER_MODE_LOCAL_BOT_HOST
	match_session.tournament_id = str(room.tournament_id).strip_edges()
	match_session.tournament_match_key = str(room.tournament_match_key).strip_edges()
	match_session.tournament_round_label = str(room.tournament_round_label).strip_edges()
	match_session.configure_series_format(int(tournament_work.get("best_of", 1)))
	match_session.mark_finished()
	for _game_index in range(match_session.games_to_win):
		match_session.record_series_game_win(winner_index)
	var winner_deck: Dictionary = decks.get(player_ids[winner_index], {})
	var loser_deck: Dictionary = decks.get(player_ids[1 - winner_index], {})
	var winner_god := str(winner_deck.get("god_name", winner_deck.get("bot_god_name", "")))
	var loser_god := str(loser_deck.get("god_name", loser_deck.get("bot_god_name", "")))
	_ensure_match_history_store()
	var result: Dictionary = match_history_store.record_completed_match(
		match_session,
		winner_index,
		1 - winner_index,
		winner_god,
		loser_god,
		{"turns": clampi(turns, 1, 1000)}
	)
	if not bool(result.get("success", false)):
		return false
	_trace("recorded tournament bot result %s winner=%s" % [result_match_id, player_ids[winner_index]])
	# on_match_closed settles the bracket and closes this single-use room.
	tournament_runner.on_match_closed(room, MatchSessionScript.STATUS_FINISHED)
	return true

func _handle_request_bot_ladder(peer_id: int, message_type: String, payload: Dictionary) -> void:
	var session := _get_session_for_peer(peer_id)
	if str(session.get("account_id", "")).is_empty():
		_send_error_to_peer(peer_id, "Sign in to view the ladder.")
		return
	var quarantined_only := bool(payload.get("quarantined_only", false))
	if quarantined_only and not _is_admin_account(session):
		_send_error_to_peer(peer_id, "Only admins can view quarantined bots.")
		return
	_ensure_match_history_store()
	if message_type == LobbyProtocolScript.REQUEST_RANKED_GOD_RECORDS:
		var account: Dictionary = account_store.get_account_by_username(payload["username"])
		var account_id := str(account.get("account_id", ""))
		var god_records: Array = match_history_store.get_ranked_god_records(account_id, payload["best_of"]) if not account_id.is_empty() else []
		_send_to_peer(peer_id, LobbyProtocolScript.RANKED_GOD_RECORDS, {
			"request_id": payload["request_id"], "available": not account_id.is_empty(), "god_records": god_records,
		})
		return
	if message_type == LobbyProtocolScript.REQUEST_BOT_RECORD:
		_refresh_ranked_bot_deck_pool()
		var list_id: String = payload["list_id"]
		var best_of := int(payload.get("best_of", 1))
		var cursor: String = payload.get("before_match_id", "")
		var available := not _bot_pool(best_of).get_deck_details(list_id, quarantined_only).is_empty()
		var record: Dictionary = match_history_store.get_ranked_bot_record_page(list_id, best_of, 50, cursor, cursor.is_empty()) if available else {}
		record["available"] = available
		record["request_id"] = payload["request_id"]
		_send_to_peer(peer_id, LobbyProtocolScript.BOT_RECORD, record)
		return
	if message_type == LobbyProtocolScript.REQUEST_BOT_DECK:
		_refresh_ranked_bot_deck_pool()
		var list_id: String = payload["list_id"]
		var best_of := 3 if int(payload.get("best_of", 1)) == 3 else 1
		_ensure_server_bot_deck_factory()
		var deck_details := _bot_pool(best_of).get_deck_details(list_id, quarantined_only)
		var completed_deck: Dictionary = server_bot_deck_factory.complete_ranked_power_slots(deck_details)
		if not completed_deck.is_empty():
			completed_deck.merge({
				"wins": int(deck_details.get("wins", 0)),
				"losses": int(deck_details.get("losses", 0)),
				"draws": int(deck_details.get("draws", 0)),
				"stars": int(deck_details.get("stars", 0)),
				"season_1": deck_details.get("season_1", {}),
			}, false)
			deck_details = completed_deck
		_send_to_peer(peer_id, LobbyProtocolScript.BOT_DECK, {
			"list_id": list_id,
			"deck": deck_details,
		})
		return
	var ladder_username := str(session.get("username", "")).strip_edges()
	_send_to_peer(peer_id, LobbyProtocolScript.BOT_LADDER, _build_ladder_page(payload, ladder_username))

func _get_cached_ladder(best_of: int = 1) -> Array[Dictionary]:
	var is_bo3 := int(best_of) == 3
	var format := 3 if is_bo3 else 1
	var cache: Array[Dictionary] = _ladder_cache_bo3 if is_bo3 else _ladder_cache
	var dirty: bool = _ladder_cache_bo3_dirty if is_bo3 else _ladder_cache_dirty
	var last_build_msec: int = _ladder_cache_bo3_last_build_msec if is_bo3 else _ladder_cache_last_build_msec
	var now_msec := Time.get_ticks_msec()
	if cache.is_empty() or (dirty and now_msec - last_build_msec >= LADDER_CACHE_MIN_REBUILD_INTERVAL_MSEC):
		cache = _build_full_ladder_for_best_of(format)
		if is_bo3:
			_ladder_cache_bo3 = cache
			_ladder_cache_bo3_dirty = false
			_ladder_cache_bo3_last_build_msec = now_msec
		else:
			_ladder_cache = cache
			_ladder_cache_dirty = false
			_ladder_cache_last_build_msec = now_msec
	return cache

func _get_top_50_bot_list_ids(best_of: int = 1) -> Dictionary:
	var list_ids := {}
	for row in _get_cached_ladder(best_of):
		if not bool(row.get("is_bot", false)):
			continue
		var list_id := str(row.get("list_id", ""))
		if list_id.is_empty() or bool(row.get("matchmaking_excluded", false)):
			continue
		list_ids[list_id] = true
		if list_ids.size() == TOP_BOT_HOSTING_LIMIT:
			break
	return list_ids

# Complement of the top-bot pool: every matchmaking-eligible bot ranked below
# the first TOP_BOT_HOSTING_LIMIT bots on the ladder.
func _get_bots_below_top_50_list_ids(best_of: int = 1) -> Dictionary:
	var top_ids := _get_top_50_bot_list_ids(best_of)
	var list_ids := {}
	for row in _get_cached_ladder(best_of):
		if not bool(row.get("is_bot", false)):
			continue
		var list_id := str(row.get("list_id", ""))
		if list_id.is_empty() or bool(row.get("matchmaking_excluded", false)):
			continue
		if not top_ids.has(list_id):
			list_ids[list_id] = true
	return list_ids

# Every matchmaking-eligible ladder bot whose main god matches the requested
# name. Used by debug god-specific bot hosting.
func _get_bot_list_ids_for_god(god_name: String, best_of: int = 1) -> Dictionary:
	var list_ids := {}
	if god_name.is_empty():
		return list_ids
	for row in _get_cached_ladder(best_of):
		if not bool(row.get("is_bot", false)):
			continue
		var list_id := str(row.get("list_id", ""))
		if list_id.is_empty() or bool(row.get("matchmaking_excluded", false)):
			continue
		var main_gods: Array = row.get("main_gods", [])
		if main_gods.has(god_name):
			list_ids[list_id] = true
	return list_ids

func _build_ladder_page(request: Dictionary, current_username: String = "") -> Dictionary:
	var is_paged := request.has("request_id")
	var quarantined_only := bool(request.get("quarantined_only", false))
	var best_of := int(request.get("best_of", 1)) if is_paged else 1
	# Bo1 and Bo3 each have their own cached full ladder. Other best_of values
	# are rare admin queries — always compute those fresh.
	var ladder: Array[Dictionary]
	if quarantined_only:
		ladder = _build_quarantined_bot_ladder(best_of)
	elif best_of == 1 or best_of == 3:
		# Filtering can resize the array. Copy the row data only for the page
		# sent to the client.
		ladder = _get_cached_ladder(best_of).duplicate()
	else:
		ladder = _build_full_ladder_for_best_of(best_of)
	var bot_owner_username := "" if quarantined_only else current_username.strip_edges()
	var player_type := LobbyProtocolScript.LADDER_FILTER_BOTS if quarantined_only \
		else str(request.get("player_type", LobbyProtocolScript.LADDER_FILTER_EVERYONE))
	if player_type == LobbyProtocolScript.LADDER_FILTER_PLAYERS or player_type == LobbyProtocolScript.LADDER_FILTER_BOTS:
		# Filter before paging so one type's standings compact into consecutive
		# pages while rows keep their overall ladder positions.
		var bots_only := player_type == LobbyProtocolScript.LADDER_FILTER_BOTS
		var typed_rows: Array[Dictionary] = []
		for row in ladder:
			if bool(row.get("is_bot", false)) == bots_only:
				typed_rows.append(row)
		ladder = typed_rows
	var search_query := str(request.get("search_query", "")).strip_edges().to_lower()
	if not search_query.is_empty():
		var matching_rows: Array[Dictionary] = []
		for row in ladder:
			if str(row.get("name", "")).to_lower().contains(search_query) \
					or str(row.get("owner_name", "")).to_lower().contains(search_query):
				matching_rows.append(row)
		ladder = matching_rows
	if search_query.is_empty() and player_type == LobbyProtocolScript.LADDER_FILTER_EVERYONE and ladder.size() > 100:
		ladder.resize(100)
	if not is_paged:
		return {"ladder": _public_ladder_rows(ladder, best_of, bot_owner_username), "supports_bot_records": true, "supports_ranked_god_records": true}
	var last_page := maxi(0, ceili(float(ladder.size()) / LobbyProtocolScript.LADDER_PAGE_SIZE) - 1)
	var page := mini(int(request.get("page", 0)), last_page)
	var start := page * LobbyProtocolScript.LADDER_PAGE_SIZE
	return {
		"ladder": _public_ladder_rows(
			ladder.slice(start, start + LobbyProtocolScript.LADDER_PAGE_SIZE), best_of, bot_owner_username
		),
		"supports_bot_records": true,
		"supports_ranked_god_records": true,
		"request_id": request.get("request_id", 0),
		"page": page,
		"last_page": last_page,
	}

func _build_quarantined_bot_ladder(best_of: int = 1) -> Array[Dictionary]:
	_refresh_ranked_bot_deck_pool()
	var ladder: Array[Dictionary] = []
	for bot in _bot_pool(best_of).get_quarantined_ladder_summary():
		var row := _build_bot_ladder_row(bot, str(bot["god_name"]))
		row["quarantine_status"] = bot["quarantine_status"]
		ladder.append(row)
	ladder.sort_custom(_is_higher_ladder_row)
	for index in range(ladder.size()):
		ladder[index]["ladder_position"] = index + 1
	return ladder

# Expensive: builds the full sorted ladder with humans + bots for the requested
# format. Each format draws bots from its own pool.
func _build_full_ladder() -> Array[Dictionary]:
	return _build_full_ladder_for_best_of(1)

func _build_full_ladder_for_best_of(best_of: int) -> Array[Dictionary]:
	var started_msec := Time.get_ticks_msec()
	var format := 3 if int(best_of) == 3 else 1
	var ladder: Array[Dictionary] = match_history_store.get_human_ladder(account_store.get_ladder_usernames(), format)
	_refresh_ranked_bot_deck_pool()
	var bot_pool := _bot_pool(format)
	var seen_bot_ids: Dictionary = {}
	var seen_owner_fps: Dictionary = {}
	for god: Dictionary in bot_pool.get_ladder_summary()["gods"]:
		var lists: Array = god["lists"].duplicate()
		if not god["challenger"].is_empty():
			lists.append(god["challenger"])
		for bot: Dictionary in lists:
			var bot_id_str := str(bot.get("list_id", "")).strip_edges()
			if not bot_id_str.is_empty() and seen_bot_ids.has(bot_id_str):
				continue
			var bot_owner_name := str(bot.get("owner_name", "")).strip_edges()
			if not bool(bot.get("is_community_bot", false)) and not bot_owner_name.is_empty() \
					and _ranked_season_cutover_unix <= 0.0:
				var bot_fp := _owner_bot_fingerprint(bot_pool, bot_id_str)
				var owner_key := "%s:%s" % [bot_owner_name, bot_fp]
				if seen_owner_fps.has(owner_key):
					continue
				seen_owner_fps[owner_key] = true
			if not bot_id_str.is_empty():
				seen_bot_ids[bot_id_str] = true
			ladder.append(_build_bot_ladder_row(bot, str(god.get("god_name", ""))))
	ladder.sort_custom(_is_higher_ladder_row)
	var unique_ladder: Array[Dictionary] = []
	var seen_display_names: Dictionary = {}
	for row in ladder:
		if bool(row.get("is_community_bot", false)) \
				or (_ranked_season_cutover_unix > 0.0 and bool(row.get("is_bot", false))):
			# Bot IDs already removed duplicate rows. Distinct qualifying
			# decks can share a name when the established pool is full.
			unique_ladder.append(row)
			continue
		var display_name := str(row.get("name", "")).strip_edges().to_lower()
		if not display_name.is_empty() and seen_display_names.has(display_name):
			continue
		if not display_name.is_empty():
			seen_display_names[display_name] = true
		unique_ladder.append(row)
	ladder = unique_ladder
	for index in range(ladder.size()):
		ladder[index]["ladder_position"] = index + 1
	# Decorate once per rebuild so every request (and peer) reuses the cached
	# rows' portraits and recent matches instead of recomputing them.
	_decorate_ladder_rows(ladder, format)
	_log_slow_path("ladder rebuild", started_msec, "%d rows" % ladder.size())
	return ladder

## Stable content fingerprint for an owned bot's deck. Hashing the full deck is
## expensive, so results are cached until the next pool refresh (community syncs
## and adoptions are the only ways owned deck content changes).
func _owner_bot_fingerprint(bot_pool: RankedBotDeckPoolScript, list_id: String) -> String:
	var cached := str(_bot_deck_fingerprints_by_list_id.get(list_id, ""))
	if not cached.is_empty():
		return cached
	var bot_deck := bot_pool.get_deck_details(list_id)
	var fingerprint := JSON.stringify([bot_deck.get("cards", {}), bot_deck.get("reinforcements", {}), bot_deck.get("special_setup", {})]).sha256_text()
	_bot_deck_fingerprints_by_list_id[list_id] = fingerprint
	return fingerprint

func _build_bot_ladder_row(bot: Dictionary, god_name: String) -> Dictionary:
	var rank := RankedProgressionScript.summarize_bot_stars(int(bot["stars"]))
	return {
		"name": bot["name"],
		"list_id": str(bot.get("list_id", "")).strip_edges(),
		"points": bot["stars"],
		"rank": rank["name"],
		"league": int(rank["league"]),
		"stars": rank["stars"],
		"is_bot": true,
		"is_community_bot": bool(bot.get("is_community_bot", false)),
		"owner_name": str(bot.get("owner_name", "")).strip_edges(),
		"can_delete": false,
		"can_quarantine": false,
		"matchmaking_excluded": bool(bot.get("matchmaking_excluded", false)),
		"wins": int(bot.get("wins", 0)),
		"losses": int(bot.get("losses", 0)),
		"draws": int(bot.get("draws", 0)),
		"season_1": bot.get("season_1", {}),
		"main_gods": [god_name],
	}

func _is_higher_ladder_row(a: Dictionary, b: Dictionary) -> bool:
	if int(a["points"]) != int(b["points"]):
		return int(a["points"]) > int(b["points"])
	var a_wins := maxi(0, int(a.get("wins", 0)))
	var b_wins := maxi(0, int(b.get("wins", 0)))
	var a_games := maxi(1, a_wins + maxi(0, int(a.get("losses", 0))))
	var b_games := maxi(1, b_wins + maxi(0, int(b.get("losses", 0))))
	var a_record_score := a_wins * b_games
	var b_record_score := b_wins * a_games
	if a_record_score != b_record_score:
		return a_record_score > b_record_score
	return a["name"].nocasecmp_to(b["name"]) < 0

func _decorate_ladder_rows(rows: Array[Dictionary], best_of: int = 1) -> void:
	for row in rows:
		if bool(row.get("is_bot", false)):
			var list_id := str(row.get("list_id", ""))
			if not row.has("portrait"):
				var league := int(row.get("league", 0))
				var bot_deck := _bot_pool(best_of).get_deck_details(list_id, row.has("quarantine_status"))
				row["portrait"] = RankBadgeCatalog.portrait_from_deck(
					league,
					bot_deck.get("cards", {}),
					bot_deck.get("reinforcements", {})
				)
			if not row.has("recent_matches"):
				row["recent_matches"] = match_history_store.get_recent_ranked_bot_matches_for_list(list_id, 10, false, best_of)

func _public_ladder_rows(rows: Array[Dictionary], best_of: int, bot_owner_username: String) -> Array[Dictionary]:
	_decorate_ladder_rows(rows, best_of)
	# Rows are references into the cached ladder array, so strip private fields
	# from per-request copies. Mutating the cached rows themselves would erase
	# account ids that activity notifications still need.
	var public_rows: Array[Dictionary] = []
	for row in rows:
		var public_row: Dictionary = row.duplicate(true)
		public_row.erase("is_community_bot")
		var can_manage_bot := not bot_owner_username.is_empty() and str(row.get("owner_name", "")).strip_edges() == bot_owner_username
		public_row["can_delete"] = can_manage_bot
		public_row["can_quarantine"] = can_manage_bot
		var account_id := str(public_row.get("account_id", ""))
		public_row.erase("account_id")
		if not account_id.is_empty():
			var portrait := _get_public_rank_portrait(account_id, public_row["rank"])
			if not portrait.is_empty():
				public_row["portrait"] = portrait
		public_rows.append(public_row)
	return public_rows

func _handle_request_friends(peer_id: int) -> void:
	var session: Dictionary = _get_session_for_peer(peer_id)
	if session.is_empty():
		_send_error_to_peer(peer_id, "Join the lobby before requesting friends.")
		return
	var account_id := str(session.get("account_id", "")).strip_edges()
	if account_id.is_empty():
		_send_error_to_peer(peer_id, "Log into an account before using friends.")
		return
	_send_friends_state_to_account(account_id)

func _handle_send_friend_request(peer_id: int, payload: Dictionary) -> void:
	var session: Dictionary = _get_session_for_peer(peer_id)
	if session.is_empty():
		_send_error_to_peer(peer_id, "Join the lobby before adding friends.")
		return
	var account_id := str(session.get("account_id", "")).strip_edges()
	if account_id.is_empty():
		_send_error_to_peer(peer_id, "Log into an account before adding friends.")
		return
	_ensure_account_store()
	_ensure_friend_store()
	if account_store == null or friend_store == null:
		_send_error_to_peer(peer_id, "Friend storage is unavailable.")
		return
	var recipient_account: Dictionary = account_store.get_account_by_username(str(payload.get("username", "")))
	var recipient_account_id := str(recipient_account.get("account_id", "")).strip_edges()
	if recipient_account_id.is_empty():
		_send_error_to_peer(peer_id, "That account username was not found. Friends only works with registered accounts.")
		return
	var result: Dictionary = friend_store.send_friend_request(account_id, recipient_account_id)
	if not bool(result.get("success", false)):
		_send_error_to_peer(peer_id, str(result.get("message", "Could not send that friend request.")))
		return
	_send_friends_state_to_account(account_id)
	_send_friends_state_to_account(recipient_account_id)

func _handle_respond_friend_request(peer_id: int, payload: Dictionary) -> void:
	var session: Dictionary = _get_session_for_peer(peer_id)
	if session.is_empty():
		_send_error_to_peer(peer_id, "Join the lobby before responding to friends.")
		return
	var account_id := str(session.get("account_id", "")).strip_edges()
	if account_id.is_empty():
		_send_error_to_peer(peer_id, "Log into an account before responding to friends.")
		return
	_ensure_friend_store()
	if friend_store == null:
		_send_error_to_peer(peer_id, "Friend storage is unavailable.")
		return
	var result: Dictionary = friend_store.respond_to_friend_request(
		account_id,
		str(payload.get("request_id", "")),
		bool(payload.get("accept", false))
	)
	if not bool(result.get("success", false)):
		_send_error_to_peer(peer_id, str(result.get("message", "Could not update that friend request.")))
		return
	var entry: Dictionary = result.get("entry", {})
	_send_friends_state_to_account(str(entry.get("requester_account_id", "")).strip_edges())
	_send_friends_state_to_account(str(entry.get("recipient_account_id", "")).strip_edges())

func _handle_send_deck_to_friend(peer_id: int, payload: Dictionary) -> void:
	var session: Dictionary = _get_session_for_peer(peer_id)
	if session.is_empty():
		_send_error_to_peer(peer_id, "Join the lobby before sending decks.")
		return
	var account_id := str(session.get("account_id", "")).strip_edges()
	if account_id.is_empty():
		_send_error_to_peer(peer_id, "Log into an account before sending decks.")
		return
	_ensure_account_store()
	_ensure_friend_store()
	if account_store == null or friend_store == null:
		_send_error_to_peer(peer_id, "Friend storage is unavailable.")
		return
	var recipient_account: Dictionary = account_store.get_account_by_username(str(payload.get("username", "")))
	var recipient_account_id := str(recipient_account.get("account_id", "")).strip_edges()
	if recipient_account_id.is_empty():
		_send_error_to_peer(peer_id, "That account username was not found. Friends only works with registered accounts.")
		return
	var result: Dictionary = friend_store.send_deck_share(
		account_id,
		recipient_account_id,
		str(payload.get("deck_name", "")),
		payload.get("cards", {}),
		payload.get("special_setup", {}),
		payload.get("reinforcements", {})
	)
	if not bool(result.get("success", false)):
		_send_error_to_peer(peer_id, str(result.get("message", "Could not send that deck.")))
		return
	_send_friends_state_to_account(account_id)
	_send_friends_state_to_account(recipient_account_id)

func _handle_respond_deck_share(peer_id: int, payload: Dictionary) -> void:
	var session: Dictionary = _get_session_for_peer(peer_id)
	if session.is_empty():
		_send_error_to_peer(peer_id, "Join the lobby before responding to deck shares.")
		return
	var account_id := str(session.get("account_id", "")).strip_edges()
	if account_id.is_empty():
		_send_error_to_peer(peer_id, "Log into an account before responding to deck shares.")
		return
	_ensure_friend_store()
	_ensure_deck_store()
	if friend_store == null or deck_store == null:
		_send_error_to_peer(peer_id, "Deck sharing storage is unavailable.")
		return
	var result: Dictionary = friend_store.respond_to_deck_share(
		account_id,
		str(payload.get("share_id", "")),
		bool(payload.get("accept", false)),
		deck_store
	)
	if not bool(result.get("success", false)):
		_send_error_to_peer(peer_id, str(result.get("message", "Could not update that deck share.")))
		return
	var saved_deck: Dictionary = result.get("deck", {})
	if not saved_deck.is_empty():
		_send_to_peer(peer_id, LobbyProtocolScript.ACCOUNT_DECK_SAVED, {"deck": saved_deck})
	var entry: Dictionary = result.get("entry", {})
	_send_friends_state_to_account(str(entry.get("sender_account_id", "")).strip_edges())
	_send_friends_state_to_account(str(entry.get("recipient_account_id", "")).strip_edges())

func _create_session(
	player_name: String,
	peer_id: int,
	is_local: bool,
	profile_id: String = "",
	account_id: String = "",
	email: String = "",
	username: String = "",
	auth_mode: String = LobbyProtocolScript.LOGIN_ACCOUNT,
	accepts_game_updates: bool = false
) -> Dictionary:
	var clean_name: String = player_name.strip_edges()
	if clean_name.is_empty():
		clean_name = "Guest"

	var session_id: String = _generate_id(12)
	while sessions_by_id.has(session_id):
		session_id = _generate_id(12)

	var reconnect_token: String = _generate_id(18)
	var session := {
		"session_id": session_id,
		"profile_id": profile_id.strip_edges(),
		"account_id": account_id.strip_edges(),
		"email": email.strip_edges(),
		"reconnect_token": reconnect_token,
		"player_name": clean_name,
		"username": username.strip_edges(),
		"auth_mode": auth_mode,
		"accepts_game_updates": accepts_game_updates,
		"peer_id": peer_id,
		"connected": true,
		"room_disconnected_since_unix": 0,
		"is_local": is_local,
	}
	sessions_by_id[session_id] = session
	if peer_id > 0 and not is_local:
		session_id_by_peer[peer_id] = session_id
	return session

func _find_resumable_session(profile_id: String, account_id: String) -> Dictionary:
	var resolved_profile_id := profile_id.strip_edges()
	var resolved_account_id := account_id.strip_edges()
	var best_match: Dictionary = {}
	var best_score := -1
	for session_id_variant in sessions_by_id.keys():
		var session_id := str(session_id_variant).strip_edges()
		if session_id.is_empty():
			continue
		var existing = sessions_by_id.get(session_id, {})
		if not (existing is Dictionary):
			continue
		var session := existing as Dictionary
		if bool(session.get("is_local", false)):
			continue
		var score := _get_resumable_session_score(session, resolved_profile_id, resolved_account_id)
		if score < 0:
			continue
		if bool(session.get("connected", false)):
			# Abruptly closed clients can remain marked connected until ENet times out.
			# An authenticated account login must still reclaim its active match.
			if resolved_account_id.is_empty() or _build_active_match_info_for_session(session_id).is_empty():
				continue
			score += 1000
		if score <= best_score:
			continue
		best_score = score
		best_match = session.duplicate(true)
	return best_match

func _get_resumable_session_score(session: Dictionary, profile_id: String, account_id: String) -> int:
	if session.is_empty():
		return -1
	var session_profile_id := str(session.get("profile_id", "")).strip_edges()
	var session_account_id := str(session.get("account_id", "")).strip_edges()
	var session_id := str(session.get("session_id", "")).strip_edges()
	var identity_score := -1
	if not account_id.is_empty():
		if session_account_id != account_id:
			return -1
		identity_score = 100
	elif not profile_id.is_empty():
		if session_profile_id != profile_id:
			return -1
		identity_score = 50
	else:
		return -1
	if not _build_active_match_info_for_session(session_id).is_empty():
		return identity_score + 20
	if not str(room_id_by_session.get(session_id, "")).strip_edges().is_empty():
		return identity_score + 10
	return identity_score

func _get_matching_participant_session_id(session_id: String, participant_session_ids: Array) -> String:
	var session: Dictionary = sessions_by_id.get(session_id, {})
	if session.is_empty():
		return ""
	var account_id := str(session.get("account_id", "")).strip_edges()
	var profile_id := str(session.get("profile_id", "")).strip_edges()
	if account_id.is_empty() and profile_id.is_empty():
		return ""
	for participant_session_id_variant in participant_session_ids:
		var participant_session_id := str(participant_session_id_variant).strip_edges()
		if participant_session_id.is_empty():
			continue
		var participant: Dictionary = sessions_by_id.get(participant_session_id, {})
		if participant.is_empty():
			continue
		if not account_id.is_empty() and str(participant.get("account_id", "")).strip_edges() == account_id:
			return participant_session_id
		if account_id.is_empty() \
			and not profile_id.is_empty() \
			and str(participant.get("profile_id", "")).strip_edges() == profile_id:
			return participant_session_id
	return ""

func _reclaim_session_for_peer(
	session: Dictionary,
	peer_id: int,
	player_name: String,
	profile_id: String,
	account_id: String,
	email: String,
	username: String,
	auth_mode: String,
	accepts_game_updates: bool = false
) -> Dictionary:
	if session.is_empty():
		return {}
	var session_id := str(session.get("session_id", "")).strip_edges()
	if session_id.is_empty():
		return {}
	var previous_peer_id := int(session.get("peer_id", 0))
	if previous_peer_id > 0:
		session_id_by_peer.erase(previous_peer_id)
	session["player_name"] = player_name
	session["profile_id"] = profile_id
	session["account_id"] = account_id
	session["email"] = email
	session["username"] = username
	session["auth_mode"] = auth_mode
	session["accepts_game_updates"] = accepts_game_updates
	session["peer_id"] = peer_id
	session["connected"] = true
	session["room_disconnected_since_unix"] = 0
	sessions_by_id[session_id] = session
	if peer_id > 0:
		session_id_by_peer[peer_id] = session_id
	return session.duplicate(true)

func _create_room_for_session(session_id: String, is_ranked: bool = true, best_of: int = 1) -> LobbyRoom:
	var existing_room_id: String = str(room_id_by_session.get(session_id, ""))
	if not existing_room_id.is_empty() and rooms_by_id.has(existing_room_id):
		var existing_room: LobbyRoom = rooms_by_id[existing_room_id]
		if existing_room.status == LobbyRoomScript.STATUS_IN_MATCH:
			_send_error_to_session(session_id, "Finish or forfeit your active match before creating a new seek.")
		return existing_room
	_prune_excess_open_seeks_for_session(session_id)

	var room_id: String = _generate_room_code()
	while rooms_by_id.has(room_id):
		room_id = _generate_room_code()

	var room: LobbyRoom = LobbyRoomScript.new(room_id, session_id)
	room.is_ranked = is_ranked
	room.best_of = 3 if best_of == 3 else 1
	room.add_member(session_id)
	rooms_by_id[room_id] = room
	room_id_by_session[session_id] = room_id
	_emit_room_updates(room)
	return room

func _ensure_server_bot_seeks() -> void:
	if not is_listening or _maintenance_active or not server_bots_enabled or not use_dedicated_match_processes:
		return
	var open_formats := {}
	for room_variant in rooms_by_id.values():
		var room := room_variant as LobbyRoom
		if _is_available_server_bot_seek(room):
			open_formats["%s|%d" % [room.is_ranked, room.best_of]] = true
	for ranked in [true, false]:
		for best_of in [1, 3]:
			var format_key := "%s|%d" % [ranked, best_of]
			if ranked and not _pools_synced_from_results:
				# Ranked seeks pair players against current pool standings.
				# Until the results load lands, the pools still hold their
				# season-opening state, so hold ranked seeks instead of seating
				# opponents at stale star levels.
				continue
			if not open_formats.has(format_key):
				_create_server_bot_seek(ranked, best_of)

func _create_server_bot_seek(ranked: bool, best_of: int = 1) -> LobbyRoom:
	_ensure_deck_validator()
	_ensure_server_bot_deck_factory()
	if deck_validator == null or server_bot_deck_factory == null:
		return null
	var bot_session_id := _create_server_bot_session()
	if bot_session_id.is_empty():
		return null
	var deck_submission: Dictionary
	if ranked and _ranked_season_cutover_unix > 0.0:
		_refresh_ranked_bot_deck_pool()
		deck_submission = _validate_server_bot_deck(_bot_pool(best_of).select_deck({}, _bot_deck_rng, 0))
	else:
		deck_submission = _build_fresh_bot_deck_submission({}, best_of)
	if deck_submission.is_empty():
		_remove_server_bot_session(bot_session_id)
		return null
	var room := _create_room_for_session(bot_session_id, ranked, best_of)
	if room == null:
		_remove_server_bot_session(bot_session_id)
		return null
	_apply_server_bot_deck(room, deck_submission)
	_emit_room_updates(room)
	return room

func _apply_server_bot_deck(room: LobbyRoom, deck_submission: Dictionary, bot_session_id: String = "") -> void:
	if bot_session_id.is_empty():
		bot_session_id = room.host_session_id
	if not room.submit_deck(
		bot_session_id,
		str(deck_submission.get("deck_name", "Practice Bot")),
		str(deck_submission["list_id"]),
		deck_submission.get("cards", {}),
		deck_submission.get("validation", {}),
		deck_submission.get("special_setup", {}),
		deck_submission.get("reinforcements", {})
	):
		return
	room.deck_submission_by_session_id[bot_session_id]["bot_list_id"] = str(deck_submission.get("bot_list_id", deck_submission["list_id"]))
	room.deck_submission_by_session_id[bot_session_id]["bot_god_name"] = str(deck_submission.get("bot_god_name", deck_submission["god_name"]))
	room.deck_submission_by_session_id[bot_session_id]["bot_stars"] = int(deck_submission.get("stars", 0))
	room.deck_submission_by_session_id[bot_session_id]["bot_win_streak"] = int(deck_submission.get("win_streak", 0))
	room.deck_submission_by_session_id[bot_session_id]["bot_name"] = str(deck_submission.get("bot_name", deck_submission.get("deck_name", "")))
	room.deck_submission_by_session_id[bot_session_id]["owner_name"] = str(deck_submission.get("owner_name", "")).strip_edges()
	room.deck_submission_by_session_id[bot_session_id]["is_community_bot"] = bool(deck_submission.get("is_community_bot", false))
	sessions_by_id[bot_session_id]["player_name"] = deck_submission["deck_name"]
	sessions_by_id[bot_session_id]["username"] = deck_submission["deck_name"]
	room.set_ready(bot_session_id, true)

func _create_server_bot_session() -> String:
	var session_id := "%s%s" % [BOT_SESSION_PREFIX, _generate_id(9)]
	while sessions_by_id.has(session_id):
		session_id = "%s%s" % [BOT_SESSION_PREFIX, _generate_id(9)]
	sessions_by_id[session_id] = {
		"session_id": session_id,
		"profile_id": "",
		"account_id": "",
		"email": "",
		"reconnect_token": "",
		"player_name": "Bot",
		"username": "Bot",
		"auth_mode": SERVER_BOT_AUTH_MODE,
		"peer_id": 0,
		"connected": true,
		"room_disconnected_since_unix": 0,
		"is_local": false,
		"is_bot": true,
		"bot_type": SERVER_BOT_TYPE_FUZZ,
	}
	return session_id

func _match_server_bot_to_player(room: LobbyRoom) -> bool:
	if room.is_ranked and _is_history_warming():
		return false
	var opponent_id := room.members[1]
	var account_id := str(sessions_by_id.get(opponent_id, {}).get("account_id", ""))
	if not account_id.is_empty():
		var matched := _find_rank_matched_bot_deck(room.best_of, account_id, room.is_ranked)
		if not matched.is_empty():
			_apply_server_bot_deck(room, matched)
			return true
	if room.is_ranked and _ranked_season_cutover_unix > 0.0:
		return false
	var existing := room.get_deck_submission(room.host_session_id)
	if str(existing.get("bot_list_id", "")).is_empty():
		return not existing.is_empty()
	var fresh := _build_fresh_bot_deck_submission({}, room.best_of)
	if fresh.is_empty():
		return false
	_apply_server_bot_deck(room, fresh)
	return true

func _find_rank_matched_bot_deck(best_of: int, account_id: String, is_ranked: bool = true) -> Dictionary:
	if _is_history_warming():
		# Progress comes from the loaded result stream; answering from a
		# half-loaded store would pair the player far off their rank, and
		# waiting here would freeze the lobby on the loader thread.
		return {}
	_ensure_match_history_store()
	_refresh_ranked_bot_deck_pool()
	var progress: Dictionary = match_history_store.get_current_ranked_progress(account_id, best_of)
	var target_stars := int(progress.get("points", 0))
	var rank := RankedProgressionScript.summarize_bot_stars(target_stars)
	var league := int(rank["league"])
	var post_loss: bool = is_ranked and league <= 1 and match_history_store.should_serve_quarantined_next(account_id)
	# The entry division prefers trial eliminations. Other Iron and Bronze
	# divisions prefer them once after a qualifying loss.
	var force_quarantined: bool = is_ranked and (target_stars < RankedProgressionScript.STARS_PER_DIVISION or post_loss)
	var unavailable := _busy_bot_list_ids()
	var bot_pool := _bot_pool(best_of)
	var attempt := 0
	var pools := [true, false] if force_quarantined else [false]
	for use_quarantine: bool in pools:
		var deck := bot_pool.select_deck(unavailable, _bot_deck_rng, target_stars, use_quarantine)
		while not deck.is_empty():
			attempt += 1
			var list_id := str(deck.get("list_id", ""))
			var deck_stars := int(deck.get("stars", 0))
			var deck_name := str(deck.get("deck_name", ""))
			var submission := _validate_server_bot_deck(deck)
			if not submission.is_empty():
				if post_loss and use_quarantine:
					match_history_store.set_serve_quarantined_next(account_id, false)
				print("[BotMatchmaker] account=%s best_of=%d target_stars=%d league=%d(%s) force_quarantined=%s -> matched list_id=%s stars=%d name=%s (attempt %d)" % [
					account_id, best_of, target_stars, league, RankedProgressionScript.LEAGUES[league] if league < RankedProgressionScript.LEAGUES.size() else "?", use_quarantine, list_id, deck_stars, deck_name, attempt
				])
				return submission
			print("[BotMatchmaker] account=%s best_of=%d target_stars=%d league=%d(%s) force_quarantined=%s -> rejected list_id=%s stars=%d name=%s (attempt %d), retrying" % [
				account_id, best_of, target_stars, league, RankedProgressionScript.LEAGUES[league] if league < RankedProgressionScript.LEAGUES.size() else "?", use_quarantine, list_id, deck_stars, deck_name, attempt
			])
			unavailable[deck["list_id"]] = true
			deck = bot_pool.select_deck(unavailable, _bot_deck_rng, target_stars, use_quarantine)
	print("[BotMatchmaker] account=%s best_of=%d target_stars=%d league=%d(%s) force_quarantined=%s -> no bot available after %d attempts" % [
		account_id, best_of, target_stars, league, RankedProgressionScript.LEAGUES[league] if league < RankedProgressionScript.LEAGUES.size() else "?", force_quarantined, attempt
	])
	return {}

# Seeds a bot league: builds `count_per_god` ranked-legal bot decks for every
# ranked god and registers them in the ranked bot deck pool as tournament lists.
# The lists are exempt from challenger trials during the round-robin.
# Actual games are then run by the existing bot self-play / volunteer workers,
# which record results into match history; the pool replays them into records.
func seed_bot_league(count_per_god: int = 10, best_of: int = 1) -> Dictionary:
	_ensure_match_history_store()
	_ensure_server_bot_deck_factory()
	_refresh_ranked_bot_deck_pool()
	if server_bot_deck_factory == null:
		return {"success": false, "message": "Bot deck factory is unavailable."}
	var format := 3 if int(best_of) == 3 else 1
	var bot_pool := _bot_pool(format)
	var god_names: Array[String] = server_bot_deck_factory.get_ranked_god_names()
	god_names.sort()
	var seeded: Dictionary = {}
	var base_seed := int(Time.get_unix_time_from_system())
	for god_name in god_names:
		var list_ids: Array = []
		for i in range(count_per_god):
			var deck: Dictionary = {}
			var attempt := 0
			while attempt < 32:
				var seed_value := base_seed + i * 1000 + attempt
				deck = server_bot_deck_factory.build_random_deck(seed_value, str(god_name), true)
				attempt += 1
				if not deck.is_empty() and not deck.get("cards", {}).is_empty():
					break
				deck = {}
			if deck.is_empty():
				continue
			var list_id := bot_pool.register_league_list(str(god_name), deck)
			if not list_id.is_empty():
				list_ids.append(list_id)
		seeded[str(god_name)] = {"list_ids": list_ids.duplicate(), "count": list_ids.size()}
	_invalidate_ladder_cache()
	return {"success": true, "gods": seeded, "count_per_god": count_per_god}

# Returns seeded bots to regular ladder eligibility after the league ends.
func finalize_bot_league(best_of: int = 1) -> Dictionary:
	_ensure_match_history_store()
	_ensure_server_bot_deck_factory()
	_refresh_ranked_bot_deck_pool()
	var bot_pool := _bot_pool(best_of)
	var god_names: Array[String] = server_bot_deck_factory.get_ranked_god_names()
	var summary := bot_pool.finalize_league(god_names)
	bot_pool.set_league_mode(false)
	_invalidate_ladder_cache()
	return {"success": true, "summary": summary}

func get_bot_league_status(best_of: int = 1) -> Dictionary:
	_refresh_ranked_bot_deck_pool()
	return _bot_pool(best_of).get_league_status()

# Schedules a round robin where every league bot plays `matches_per_bot` matches
# against randomly chosen opponents. Pairings are stored and served to volunteer
# bot workers through the existing request_bot_work flow, so matches are played
# and recorded through the normal match-history pipeline.
func run_league_round_robin(matches_per_bot: int = 50, best_of: int = 1) -> Dictionary:
	_ensure_match_history_store()
	_ensure_server_bot_deck_factory()
	_refresh_ranked_bot_deck_pool()
	if server_bot_deck_factory == null:
		return {"success": false, "message": "Bot deck factory is unavailable."}
	var format := 3 if int(best_of) == 3 else 1
	var bot_pool := _bot_pool(format)
	var god_names: Array[String] = server_bot_deck_factory.get_ranked_god_names()
	var all_bots: Array = []
	for god_name in god_names:
		var pool: Dictionary = bot_pool._by_god.get(str(god_name), {})
		if pool.is_empty():
			continue
		for list in pool.get("lists", []):
			if bool(list.get("league_list", false)):
				all_bots.append(list.duplicate(true))
	if all_bots.is_empty():
		return {"success": false, "message": "No league bots found. Seed the bot league first."}
	var pairings: Array = []
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var match_counts: Dictionary = {}
	for bot in all_bots:
		match_counts[str(bot.get("list_id", ""))] = 0
	for bot in all_bots:
		var bot_id := str(bot.get("list_id", ""))
		var attempts := 0
		while int(match_counts.get(bot_id, 0)) < matches_per_bot and attempts < matches_per_bot * 10:
			attempts += 1
			var opponent: Dictionary = all_bots[rng.randi_range(0, all_bots.size() - 1)]
			var opponent_id := str(opponent.get("list_id", ""))
			if opponent_id == bot_id:
				continue
			if int(match_counts.get(opponent_id, 0)) >= matches_per_bot:
				continue
			pairings.append({
				"deck_a": bot.duplicate(true),
				"deck_b": opponent.duplicate(true),
				"best_of": format,
			})
			match_counts[bot_id] = int(match_counts.get(bot_id, 0)) + 1
			match_counts[opponent_id] = int(match_counts.get(opponent_id, 0)) + 1
	# Keep any pending pairings for the other format so a round-robin rebuild
	# for one ladder cannot silently cancel the other ladder's scheduled games.
	var retained_pairings: Array = []
	for existing in _pending_league_pairings:
		if int(existing.get("best_of", 1)) != format:
			retained_pairings.append(existing)
	retained_pairings.append_array(pairings)
	_pending_league_pairings = retained_pairings
	_invalidate_ladder_cache()
	return {"success": true, "total_matches": pairings.size(), "matches_per_bot": matches_per_bot, "bot_count": all_bots.size()}

func _busy_bot_list_ids() -> Dictionary:
	var busy := {}
	for room: LobbyRoom in rooms_by_id.values():
		if room.status != LobbyRoomScript.STATUS_IN_MATCH:
			continue
		for session_id in room.members:
			if not _is_server_bot_session(session_id):
				continue
			var list_id := str(room.get_deck_submission(session_id).get("bot_list_id", ""))
			if not list_id.is_empty():
				busy[list_id] = true
	return busy

# --- Debug rubric bot batches -------------------------------------------------
# These batches are deliberately kept out of the ranked pools: the debug button
# is for evaluating the current deck-building rubrics, not for changing ladder
# records. Each batch lives in memory on the lobby and is replaced once every
# bot in it has reached NEW_BOT_BATCH_GAME_LIMIT games.

func _get_new_rubric_bot_batch(best_of: int) -> Dictionary:
	var format := 3 if int(best_of) == 3 else 1
	if not _new_rubric_bot_batches.has(format):
		_new_rubric_bot_batches[format] = {
			"serial": 0,
			"decks": {},
			"records": {},
		}
	return _new_rubric_bot_batches[format]

func _generate_new_rubric_bot_batch(best_of: int, minimum_new_bots: int = NEW_BOT_BATCH_SIZE) -> void:
	_ensure_deck_validator()
	_ensure_server_bot_deck_factory()
	if server_bot_deck_factory == null:
		return
	var god_names: Array[String] = server_bot_deck_factory.get_ranked_god_names()
	god_names.sort()
	if god_names.is_empty():
		return
	var format := 3 if int(best_of) == 3 else 1
	var batch := _get_new_rubric_bot_batch(format)
	var serial := int(batch.get("serial", 0)) + 1
	# Append instead of replacing: a result from a match still in flight must
	# still find its bot when the new batch has already been generated.
	var decks: Dictionary = batch.get("decks", {})
	var records: Dictionary = batch.get("records", {})
	var base_seed := int(Time.get_unix_time_from_system()) + serial * 100000
	var generated := 0
	var index := 0
	while generated < minimum_new_bots and index < minimum_new_bots * 8:
		var god_name := str(god_names[index % god_names.size()])
		var deck: Dictionary = {}
		for attempt in range(32):
			deck = server_bot_deck_factory.build_random_deck(
				base_seed + index * 1000 + attempt, god_name, true
			)
			if not deck.is_empty() and not (deck.get("cards", {}) as Dictionary).is_empty():
				break
			deck = {}
		index += 1
		if deck.is_empty():
			continue
		var validated := _validate_server_bot_deck(deck)
		if validated.is_empty():
			continue
		var list_id := "newrubric_%d_%d" % [serial, index]
		var bot_name := "%s New Bot %d-%d" % [
			RankedBotDeckPoolScript.display_god_name(god_name), serial, index
		]
		validated["list_id"] = list_id
		validated["bot_list_id"] = list_id
		validated["deck_name"] = bot_name
		validated["bot_name"] = bot_name
		validated["bot_god_name"] = god_name
		validated["bot_stars"] = 0
		validated["bot_win_streak"] = 0
		decks[list_id] = validated
		records[list_id] = {"wins": 0, "losses": 0, "draws": 0, "games": 0}
		generated += 1
	batch["serial"] = serial
	batch["decks"] = decks
	batch["records"] = records
	print("[New Bot Batch] generated %d rubric bots (serial %d, best_of %d)" % [generated, serial, format])

func _ensure_new_rubric_bot_batch(best_of: int) -> void:
	var batch := _get_new_rubric_bot_batch(best_of)
	var decks: Dictionary = batch.get("decks", {})
	if decks.size() < 2:
		_generate_new_rubric_bot_batch(best_of, maxi(2, 2 - decks.size()))

func _select_new_rubric_bot_pair(busy: Dictionary, best_of: int) -> Array[Dictionary]:
	_ensure_new_rubric_bot_batch(best_of)
	var format := 3 if int(best_of) == 3 else 1
	var batch := _get_new_rubric_bot_batch(format)
	var decks: Dictionary = batch.get("decks", {})
	var records: Dictionary = batch.get("records", {})
	var eligible: Array[String] = []
	for raw_id in decks.keys():
		var list_id := str(raw_id)
		if busy.has(list_id):
			continue
		var record: Dictionary = records.get(list_id, {})
		if int(record.get("games", 0)) >= NEW_BOT_BATCH_GAME_LIMIT:
			continue
		eligible.append(list_id)
	if eligible.size() < 2:
		# Everything left in the batch is busy or finished: add fresh rubric
		# bots without dropping records for matches that are still in flight.
		_generate_new_rubric_bot_batch(format, maxi(2, 3 - eligible.size()))
		batch = _get_new_rubric_bot_batch(format)
		decks = batch.get("decks", {})
		records = batch.get("records", {})
		eligible.clear()
		for raw_id in decks.keys():
			var list_id := str(raw_id)
			if busy.has(list_id):
				continue
			var record: Dictionary = records.get(list_id, {})
			if int(record.get("games", 0)) >= NEW_BOT_BATCH_GAME_LIMIT:
				continue
			eligible.append(list_id)
	if eligible.size() < 2:
		return []
	eligible.sort_custom(func(first, second) -> bool:
		var first_record: Dictionary = records[first]
		var second_record: Dictionary = records[second]
		return int(first_record.get("games", 0)) < int(second_record.get("games", 0))
	)
	# Prefer the least-played half of the batch, then pick randomly inside it.
	@warning_ignore("integer_division")
	var candidate_count := maxi(2, mini(eligible.size(), maxi(2, eligible.size() / 2)))
	var first_index := _bot_deck_rng.randi_range(0, candidate_count - 1)
	var first_id := eligible[first_index]
	eligible.remove_at(first_index)
	var second_id := eligible[_bot_deck_rng.randi_range(0, eligible.size() - 1)]
	return [
		(decks[first_id] as Dictionary).duplicate(true),
		(decks[second_id] as Dictionary).duplicate(true),
	]

func _record_new_rubric_bot_result(
	best_of: int, first: Dictionary, second: Dictionary, winner_index: int
) -> bool:
	var format := 3 if int(best_of) == 3 else 1
	var batch := _get_new_rubric_bot_batch(format)
	var records: Dictionary = batch.get("records", {})
	var first_id := str(first.get("bot_list_id", first.get("list_id", "")))
	var second_id := str(second.get("bot_list_id", second.get("list_id", "")))
	if first_id.is_empty() or second_id.is_empty() or first_id == second_id:
		return false
	if not records.has(first_id) or not records.has(second_id):
		return false
	var first_record: Dictionary = records[first_id]
	var second_record: Dictionary = records[second_id]
	if winner_index == 0:
		first_record["wins"] = int(first_record.get("wins", 0)) + 1
		second_record["losses"] = int(second_record.get("losses", 0)) + 1
	elif winner_index == 1:
		second_record["wins"] = int(second_record.get("wins", 0)) + 1
		first_record["losses"] = int(first_record.get("losses", 0)) + 1
	else:
		first_record["draws"] = int(first_record.get("draws", 0)) + 1
		second_record["draws"] = int(second_record.get("draws", 0)) + 1
	for record in [first_record, second_record]:
		record["games"] = int(record.get("wins", 0)) \
			+ int(record.get("losses", 0)) + int(record.get("draws", 0))
	print("[New Bot Batch] recorded match: %s vs %s (serial %d, best_of %d)" % [
		first_id, second_id, int(batch.get("serial", 0)), format
	])
	return true

func _build_fresh_bot_deck_submission(
	extra_reserved: Dictionary = {}, best_of: int = 1, forced_god_name: String = "", include_open_trials: bool = false
) -> Dictionary:
	_ensure_server_bot_deck_factory()
	_refresh_ranked_bot_deck_pool()
	_server_bot_seed_counter += 1
	var deck_seed := int(Time.get_unix_time_from_system()) + _server_bot_seed_counter
	if not forced_god_name.is_empty():
		# Debug god-specific hosting needs a deck of exactly this god, not the
		# underrepresented-god preference used for regular fresh bots.
		var forced_deck: Dictionary = server_bot_deck_factory.build_random_deck(deck_seed, forced_god_name, true)
		return _validate_server_bot_deck(forced_deck)
	var reserved := _get_reserved_fresh_bot_god_counts()
	for god_name in extra_reserved:
		reserved[god_name] = int(reserved.get(god_name, 0)) + int(extra_reserved[god_name])
	var preferred_gods := _bot_pool(best_of).rank_underrepresented_gods(
		server_bot_deck_factory.get_ranked_god_names(), _bot_deck_rng, reserved, include_open_trials
	)
	for god_name in preferred_gods:
		var preferred_deck: Dictionary = server_bot_deck_factory.build_random_deck(deck_seed, god_name, true)
		var preferred_submission := _validate_server_bot_deck(preferred_deck)
		if not preferred_submission.is_empty():
			return preferred_submission
	var fresh_deck: Dictionary = server_bot_deck_factory.build_random_deck(deck_seed, "", true)
	return _validate_server_bot_deck(fresh_deck)

func _get_reserved_fresh_bot_god_counts() -> Dictionary:
	var reserved := {}
	for room: LobbyRoom in rooms_by_id.values():
		for session_id in room.members:
			if not _is_server_bot_session(session_id):
				continue
			var submission := room.get_deck_submission(session_id)
			if not str(submission.get("bot_list_id", "")).is_empty():
				continue
			var god_name := str(submission.get("bot_god_name", ""))
			if not god_name.is_empty():
				reserved[god_name] = int(reserved.get(god_name, 0)) + 1
	var now_unix := int(Time.get_unix_time_from_system())
	for job: Dictionary in _client_bot_jobs.values():
		if int(job.get("expires_unix", 0)) <= now_unix:
			continue
		for deck_key in ["deck_a", "deck_b"]:
			var deck: Dictionary = job.get(deck_key, {})
			if not str(deck.get("list_id", "")).is_empty():
				continue
			var god_name := str(deck.get("god_name", ""))
			if not god_name.is_empty():
				reserved[god_name] = int(reserved.get(god_name, 0)) + 1
	return reserved

func _validate_server_bot_deck(deck: Dictionary) -> Dictionary:
	if deck.is_empty():
		return {}
	deck = deck.duplicate(true)
	_ensure_server_bot_deck_factory()
	var completed_deck: Dictionary = server_bot_deck_factory.complete_ranked_power_slots(deck)
	if completed_deck.is_empty():
		return {}
	if (completed_deck.get("reinforcements", {}) as Dictionary).is_empty():
		# Community submissions and older bot decks may predate sideboards;
		# derive a deterministic Reinforcement pool so every bot can sideboard
		# in best-of-three series.
		completed_deck["reinforcements"] = server_bot_deck_factory.build_reinforcements_for_deck(
			(completed_deck.get("cards", {}) as Dictionary).duplicate(true),
			str(completed_deck.get("god_name", "")),
			completed_deck.get("special_setup", {}),
			absi(hash(str(completed_deck.get("list_id", completed_deck.get("bot_list_id", ""))) + JSON.stringify(completed_deck.get("cards", {}))))
		)
	var validation: Dictionary = deck_validator.validate_deck(
		completed_deck.get("cards", {}),
		completed_deck.get("special_setup", {}),
		completed_deck.get("reinforcements", {})
	)
	if not bool(validation.get("is_valid", false)):
		return {}
	var validation_cards := _duplicate_dictionary(validation.get("cards", {}))
	var validation_reinforcements := _duplicate_dictionary(validation.get("reinforcements", {}))
	var validation_special_setup := _duplicate_dictionary(validation.get("special_setup", {}))
	if validation_cards.is_empty():
		return {}
	var god_name: String = str(completed_deck.get("god_name", ""))
	var list_id := str(completed_deck.get("bot_list_id", completed_deck.get("list_id", "")))
	var deck_name := str(completed_deck.get("deck_name", completed_deck.get("name", "")))
	if deck_name.is_empty() or list_id.is_empty():
		deck_name = "%s: Challenger" % RankedBotDeckPoolScript.display_god_name(god_name)
	return {
		"deck_name": deck_name,
		"list_id": list_id,
		"bot_list_id": list_id,
		"god_name": god_name,
		"bot_god_name": god_name,
		"owner_name": str(completed_deck.get("owner_name", "")).strip_edges(),
		"bot_name": str(completed_deck.get("bot_name", "")).strip_edges(),
		"is_community_bot": bool(completed_deck.get("is_community_bot", false)),
		"stars": int(deck.get("stars", 0)),
		"win_streak": int(deck.get("win_streak", 0)),
		"cards": validation_cards,
		"reinforcements": validation_reinforcements,
		"special_setup": validation_special_setup,
		"validation": validation.duplicate(true),
	}

func _ensure_server_bot_deck_factory() -> void:
	if server_bot_deck_factory == null:
		server_bot_deck_factory = PracticeAutofillDeckFactoryScript.new()
	var auditor := Callable(server_bot_deck_factory, "audit_ranked_bot_deck")
	_ranked_bot_deck_pool.set_deck_auditor(auditor)
	_ranked_bot_deck_pool_bo3.set_deck_auditor(auditor)

func _poll_startup_bot_pool_refresh() -> void:
	if not match_history_store.is_dedicated_results_loaded():
		return
	if _startup_pool_thread == null:
		if Time.get_ticks_msec() >= _startup_pool_retry_msec:
			_start_startup_bot_pool_refresh()
		return
	if _startup_pool_thread.is_alive():
		return
	# Join only after the worker has finished. The lobby owns the returned pools
	# from this point and never serves requests from pools the worker is editing.
	var prepared = _startup_pool_thread.wait_to_finish()
	_startup_pool_thread = null
	if not (prepared is Dictionary) or prepared.is_empty():
		_startup_pool_retry_msec = Time.get_ticks_msec() + 1000
		push_error("LobbyServer: the ranked bot pool worker returned no state; retrying.")
		return
	match_history_store.install_bot_results_cache(prepared["history"])
	_ranked_season_opening_pending = false
	if prepared["opened_season"]:
		_configure_ranked_season()
		_start_startup_bot_pool_refresh()
		return
	if _pool_dirty:
		# A result or community submission arrived while the snapshot was being
		# prepared. Catch up on the worker before allowing ranked requests through.
		_start_startup_bot_pool_refresh(prepared["pools"])
		return
	_ranked_bot_deck_pool = prepared["pools"][1]
	_ranked_bot_deck_pool_bo3 = prepared["pools"][3]
	_ensure_server_bot_deck_factory()
	_pool_state_paths = prepared["paths"]
	_pool_results_by_format = prepared["results_by_format"]
	var results: Array[Dictionary] = prepared["history"]["results"]
	_pool_results_bucketed_count = results.size()
	_pool_results_boundary_id = str(results.back().get("match_id", "")) if not results.is_empty() else ""
	_bot_deck_fingerprints_by_list_id.clear()
	_ladder_cache_dirty = true
	_ladder_cache_bo3_dirty = true
	_startup_pool_refresh_pending = false
	_pools_synced_from_results = true
	call_deferred("_on_history_load_complete", Time.get_ticks_msec() - _startup_pool_started_msec)

func _start_startup_bot_pool_refresh(previous_pools: Dictionary = {}) -> void:
	if _startup_pool_started_msec == 0:
		_startup_pool_started_msec = Time.get_ticks_msec()
		_trace("dedicated results loaded; refreshing ranked bot pools in the background")
	# Build the factory and resolve the shared card catalog on the lobby thread.
	# The worker has its own factory and validator; card templates are read-only.
	DeckValidatorScript.get_shared_cards_by_name()
	var factory := PracticeAutofillDeckFactoryScript.new()
	var paths := {}
	var rosters := {}
	for best_of in [1, 3]:
		if match_history_store.get_storage_file_name() == MatchHistoryStoreScript.DEFAULT_STORAGE_FILE_NAME:
			paths[best_of] = ServerPathsScript.get_server_data_file_path(_bot_pool_state_path(best_of))
		if _ranked_season_cutover_unix > 0.0:
			rosters[best_of] = _bot_pool(best_of)._season_start.duplicate(true)
	var rollover_path := ServerPathsScript.get_server_data_file_path(RankedSeasonRolloverScript.STORE_FILE) \
		if _ranked_season_opening_pending else ""
	var rollover_time := Time.get_unix_time_from_system() if _ranked_season_opening_pending else 0.0
	var community_dir := ServerPathsScript.get_server_data_file_path("community_bot_pool")
	_startup_pool_thread = Thread.new()
	var err := _startup_pool_thread.start(_build_startup_bot_pools.bind(
		match_history_store.snapshot_bot_results(), paths, rosters, _ranked_season_cutover_unix,
		rollover_path, rollover_time, community_dir, factory, previous_pools
	), Thread.PRIORITY_LOW)
	if err != OK:
		_startup_pool_thread = null
		_startup_pool_retry_msec = Time.get_ticks_msec() + 1000
		push_warning("LobbyServer: could not start the ranked bot pool worker (%s); retrying." % error_string(err))
		return
	_pool_dirty = false

static func _build_startup_bot_pools(
	history_snapshot: Dictionary,
	paths: Dictionary,
	rosters: Dictionary,
	cutover: float,
	rollover_path: String,
	rollover_time: float,
	community_dir: String,
	factory: PracticeAutofillDeckFactory,
	pools: Dictionary
) -> Dictionary:
	var history := MatchHistoryStoreScript.build_bot_results_cache(history_snapshot)
	var results_by_format := {1: [] as Array[Dictionary], 3: [] as Array[Dictionary]}
	_append_pool_results_by_format(results_by_format, history["results"], cutover, 0)
	var community_bots := _read_community_bots(community_dir, {})
	var load_paths := {}
	if pools.is_empty():
		for best_of in [1, 3]:
			var pool := RankedBotDeckPoolScript.new(best_of)
			if rosters.has(best_of):
				pool.start_ranked_season(rosters[best_of])
			pools[best_of] = pool
		load_paths = paths
	for pool: RankedBotDeckPoolScript in pools.values():
		pool.set_deck_auditor(factory.audit_ranked_bot_deck)
	_refresh_and_save_bot_pools(pools, results_by_format, community_bots, paths, load_paths, cutover)
	for pool: RankedBotDeckPoolScript in pools.values():
		pool.set_deck_auditor(Callable())
	var opened_season := false
	if not rollover_path.is_empty():
		var season := RankedSeasonRolloverScript.build(pools[1], pools[3], rollover_time)
		opened_season = not season.is_empty() and RankedSeasonRolloverScript.save(rollover_path, season)
		if not opened_season:
			push_error("LobbyServer: Season 2 could not be committed. Season 1 standings remain active.")
	return {"history": history, "pools": pools, "paths": paths, "results_by_format": results_by_format, "opened_season": opened_season}

func _refresh_ranked_bot_deck_pool() -> void:
	if not _pool_dirty or _startup_pool_refresh_pending:
		return
	# Never block startup on the history scan: wait while the async load of
	# match results is running. Keep the pool dirty so it rebuilds once loaded.
	if match_history_store == null or match_history_store.is_dedicated_results_loading():
		return
	var started_msec := Time.get_ticks_msec()
	_pool_dirty = false
	_ensure_match_history_store()
	_ensure_server_bot_deck_factory()
	var is_default_store: bool = not match_history_store.has_method("get_storage_file_name") \
		or match_history_store.get_storage_file_name() == MatchHistoryStoreScript.DEFAULT_STORAGE_FILE_NAME
	var community_bots := _load_community_bots_by_id()
	_update_pool_results_by_format(match_history_store.get_bot_deck_results())
	# Deck content only changes through the pools (community syncs, adoptions),
	# so cached owner fingerprints are valid until the next dirty refresh.
	_bot_deck_fingerprints_by_list_id.clear()
	var load_paths := {}
	for best_of in [1, 3]:
		if is_default_store and not _pool_state_paths.has(best_of):
			var state_path := ServerPathsScript.get_server_data_file_path(_bot_pool_state_path(best_of))
			_pool_state_paths[best_of] = state_path
			load_paths[best_of] = state_path
	var paths := _pool_state_paths if is_default_store else {}
	_refresh_and_save_bot_pools({1: _bot_pool(1), 3: _bot_pool(3)}, _pool_results_by_format,
		community_bots, paths, load_paths, _ranked_season_cutover_unix)
	_pools_synced_from_results = true
	_log_slow_path("bot pool refresh", started_msec)

static func _refresh_and_save_bot_pools(
	pools: Dictionary,
	results_by_format: Dictionary,
	community_bots: Dictionary,
	paths: Dictionary,
	load_paths: Dictionary,
	cutover: float
) -> void:
	for best_of in [1, 3]:
		var bot_pool: RankedBotDeckPoolScript = pools[best_of]
		if load_paths.has(best_of):
			bot_pool.load_state(load_paths[best_of])
		bot_pool.sync_community_bots(community_bots)
		bot_pool.refresh(results_by_format[best_of])
	# Reconcile bot identities across the two format pools so one bot name
	# means the same decklist on both ladders. Bo3 naming collisions yield to
	# Bo1 names, missing identities are mirrored with zeroed records, and the
	# assigned-name maps are unified; records and quarantine stay per-format.
	if cutover <= 0.0:
		pools[1].sync_shared_identities(pools[3], true)
	# Persist only when the replay, community sync, or identity reconciliation
	# actually changed pool state; a refresh triggered by a human result or
	# profile change must not rewrite both format's state files.
	for best_of in [1, 3]:
		var bot_pool: RankedBotDeckPoolScript = pools[best_of]
		if paths.has(best_of) and bot_pool.needs_save():
			bot_pool.save_state(paths[best_of], (results_by_format[best_of] as Array[Dictionary]).size())

# Splits the bot result stream into per-format buckets incrementally: the full
# history is split exactly once, and only newly recorded results are appended
# afterwards. If the store reordered its history (late-arriving worker
# results), the boundary id no longer matches and the buckets re-split once so
# both ladders stay consistent with finish order — mirroring the same cursor
# validation RankedBotDeckPool.refresh applies to its replay.
func _update_pool_results_by_format(results: Array[Dictionary]) -> void:
	if _pool_results_bucketed_count > results.size() \
			or (_pool_results_bucketed_count > 0 \
			and str(results[_pool_results_bucketed_count - 1].get("match_id", "")) != _pool_results_boundary_id):
		(_pool_results_by_format[1] as Array[Dictionary]).clear()
		(_pool_results_by_format[3] as Array[Dictionary]).clear()
		_pool_results_bucketed_count = 0
	_append_pool_results_by_format(_pool_results_by_format, results, _ranked_season_cutover_unix, _pool_results_bucketed_count)
	_pool_results_bucketed_count = results.size()
	_pool_results_boundary_id = str(results.back().get("match_id", "")) if not results.is_empty() else ""

static func _append_pool_results_by_format(buckets: Dictionary, results: Array[Dictionary], cutover: float, start: int) -> void:
	for index in range(start, results.size()):
		var result: Dictionary = results[index]
		if cutover > 0.0 and float(result.get("played_unix", 0)) < cutover:
			continue
		var format := 3 if int(result.get("best_of", 1)) == 3 else 1
		(buckets[format] as Array[Dictionary]).append(result)

# Community bot submissions change rarely; parsed files are cached keyed on
# name + modification time + size so refreshes skip re-parsing unchanged JSON.
var _community_bot_cache_by_key: Dictionary = {}

func _load_community_bots_by_id() -> Dictionary:
	return _read_community_bots(ServerPathsScript.get_server_data_file_path("community_bot_pool"), _community_bot_cache_by_key)

static func _read_community_bots(bot_dir: String, cache: Dictionary) -> Dictionary:
	var bots := {}
	var directory := DirAccess.open(bot_dir)
	if directory == null:
		return bots
	directory.list_dir_begin()
	var file_name := directory.get_next()
	while not file_name.is_empty():
		if not directory.current_is_dir() and file_name.ends_with(".json"):
			var file_path := bot_dir.path_join(file_name)
			var cache_key := ""
			var file := FileAccess.open(file_path, FileAccess.READ)
			if file != null:
				cache_key = "%s|%d|%d" % [file_name, FileAccess.get_modified_time(file_path), file.get_length()]
				file.close()
			var cached: Dictionary = cache.get(cache_key, {}) if not cache_key.is_empty() else {}
			var bot: Dictionary
			if not cached.is_empty():
				bot = cached.duplicate(true)
			else:
				bot = JsonStoreScript.load_dictionary(file_path, {}, "CommunityBotPool")
				if not bot.is_empty() and not cache_key.is_empty():
					if cache.size() > 4096:
						cache.clear()
					cache[cache_key] = bot.duplicate(true)
			if not bot.is_empty():
				bot["deck_name"] = _community_bot_display_name(bot)
				bots[file_name.get_basename()] = bot
		file_name = directory.get_next()
	directory.list_dir_end()
	return bots

func _duplicate_dictionary(value) -> Dictionary:
	if value is Dictionary:
		return (value as Dictionary).duplicate(true)
	return {}

func _is_available_server_bot_seek(room: LobbyRoom) -> bool:
	if room == null or room.status == LobbyRoomScript.STATUS_IN_MATCH:
		return false
	# Tournament pairings are not public seeks, even when they contain a bot.
	if not str(room.tournament_id).strip_edges().is_empty():
		return false
	if room.members.size() != 1:
		return false
	var only_session_id := str(room.members[0]).strip_edges()
	return _is_server_bot_session(only_session_id) \
		and room.host_session_id == only_session_id \
		and room.has_valid_deck(only_session_id) \
		and room.get_ready(only_session_id)

## Rate-limited visibility for why no background bot match is running while the
## lobby is otherwise idle. The dedicated lobby prints these to its log file,
## so an idle-zero state is never silent.
##
## This runs from _process, and several reasons interpolate a live measurement
## (memory headroom, frame time) that changes on almost every call. Throttle per
## `key` rather than by message text, otherwise the changing number defeats the
## rate limit and the dedicated log fills with near-identical warnings.
func _log_bot_self_play_block(reason: String, key: String = "") -> void:
	var throttle_key := reason if key.is_empty() else key
	var now_msec := Time.get_ticks_msec()
	if now_msec < int(_bot_self_play_block_log_msec.get(throttle_key, 0)):
		return
	_bot_self_play_block_log_msec[throttle_key] = now_msec + int(BOT_SELF_PLAY_BLOCK_LOG_INTERVAL_SECONDS * 1000)
	push_warning("Bot self-play not running: %s" % reason)

func _maintain_bot_self_play() -> void:
	if not server_bots_enabled or not use_dedicated_match_processes or match_supervisor == null:
		return
	if server_bot_self_play_limit <= 0:
		_log_bot_self_play_block("server_bot_self_play_limit is 0 (set OTHERGODS_BOT_SELF_PLAY_LIMIT or bot_self_play_limit= to enable).")
		return
	var background: Array = []
	var foreground := 0
	for match_session in match_supervisor.active_matches.values():
		# Tournament bot seats are bracket work, not opportunistic ladder
		# self-play. Never shed them when a human match needs capacity.
		if match_session.is_bot_self_play() and str(match_session.tournament_id).strip_edges().is_empty():
			background.append(match_session)
		else:
			foreground += 1
	var cpu_budget := maxi(0, OS.get_processor_count() - 1 - foreground)
	var target := mini(server_bot_self_play_limit, BOT_SELF_PLAY_MAX_IDLE_WORKERS) if foreground == 0 else 0
	target = mini(target, cpu_budget)
	var memory := OS.get_memory_info()
	var free_bytes := int(memory.get("free", -1))
	var available_bytes := int(memory.get("available", -1))
	var headroom := free_bytes if free_bytes >= 0 else available_bytes
	if available_bytes >= 0 and headroom >= 0:
		headroom = mini(available_bytes, headroom)
	var overloaded := _lobby_frame_seconds > BOT_SELF_PLAY_FRAME_LIMIT or (headroom >= 0 and headroom < BOT_SELF_PLAY_MEMORY_RESERVE)
	if foreground > 0 and not background.is_empty():
		for worker in background:
			match_supervisor.close_match(worker.match_id, MatchSessionScript.STATUS_ABANDONED, true, "Yielded capacity to a human match.")
		_next_bot_self_play_msec = Time.get_ticks_msec() + BOT_SELF_PLAY_RETRY_SECONDS * 1000
		return
	if not background.is_empty() and (overloaded or background.size() > target):
		var keep_count := 0 if overloaded else target
		for index in range(keep_count, background.size()):
			var worker = background[index]
			match_supervisor.close_match(
				worker.match_id,
				MatchSessionScript.STATUS_ABANDONED,
				true,
				"Yielded excess bot match capacity."
			)
		_next_bot_self_play_msec = Time.get_ticks_msec() + BOT_SELF_PLAY_RETRY_SECONDS * 1000
		return
	if overloaded or background.size() >= target or Time.get_ticks_msec() < _next_bot_self_play_msec:
		if background.is_empty() and foreground == 0 and overloaded:
			if headroom >= 0 and headroom < BOT_SELF_PLAY_MEMORY_RESERVE:
				@warning_ignore("integer_division")
				_log_bot_self_play_block("Memory headroom %d MB is below the 512 MB reserve." % int(headroom / (1024 * 1024)), "memory_reserve")
			else:
				_log_bot_self_play_block("Lobby frame time %d ms exceeds the %d ms shed threshold." % [
					int(_lobby_frame_seconds * 1000),
					int(BOT_SELF_PLAY_FRAME_LIMIT * 1000),
				], "frame_time")
		return
	# The lobby is idle, below target, and should be launching a worker here;
	# surface whatever is blocking it so an idle-zero state is never silent.
	if cpu_budget <= 0:
		_log_bot_self_play_block("cpu_budget is 0 with %d logical cores reserved for the lobby." % OS.get_processor_count())
		return
	if headroom >= 0 and headroom < BOT_SELF_PLAY_MEMORY_RESERVE + BOT_SELF_PLAY_MEMORY_PER_WORKER:
		@warning_ignore("integer_division")
		_log_bot_self_play_block("Memory headroom %d MB is below the %d MB needed to launch a worker." % [
			int(headroom / (1024 * 1024)),
			int((BOT_SELF_PLAY_MEMORY_RESERVE + BOT_SELF_PLAY_MEMORY_PER_WORKER) / (1024 * 1024)),
		], "memory_worker")
		return
	var capacity_blocker: String = match_supervisor.get_background_worker_capacity_blocker()
	if not capacity_blocker.is_empty():
		_log_bot_self_play_block(capacity_blocker)
		return
	if not _pools_synced_from_results:
		# Self-play pairs come from the pools; until they sync from loaded
		# results they hold season-opening standings, and the loader thread
		# needs the idle CPU more than unrepresentative warm-up matches do.
		return
	# Alternate background self-play between the two bot ladders so both stay populated.
	var next_best_of := 3 if _bot_self_play_format_index % 2 == 1 else 1
	_bot_self_play_format_index += 1
	_launch_bot_self_play(next_best_of)


func _launch_bot_self_play(best_of: int = 1) -> void:
	_refresh_ranked_bot_deck_pool()
	var format := 3 if int(best_of) == 3 else 1
	var pair := _bot_pool(format).select_self_play_pair(
		_busy_bot_list_ids(), _bot_deck_rng, {}, {}, false, server_bot_deck_factory.get_ranked_god_names()
	)
	var first := _build_fresh_bot_deck_submission({}, format, "", true) if pair.is_empty() else _validate_server_bot_deck(pair[0])
	var second := _build_fresh_bot_deck_submission({str(first.get("god_name", "")): 1}, format, "", true) \
		if pair.is_empty() else _validate_server_bot_deck(pair[1])
	if first.is_empty() or second.is_empty() or not RankedBotDeckPoolScript.can_self_play_pair(first, second):
		_log_bot_self_play_block("The ranked bot deck pool produced no valid self-play pair.")
		return
	if first["cards"] == second["cards"] and first["special_setup"] == second["special_setup"]:
		_log_bot_self_play_block("The selected self-play pair decks are identical.")
		return
	# Fresh (not-yet-listed) decks keep the "<God>: Challenger" name from
	# _validate_server_bot_deck. RankedBotDeckPool treats that as a placeholder
	# and gives the bot a unique permanent name once its first rated result is
	# replayed, so do not replace it with a random suffix here.
	var room_id := _generate_room_code()
	while rooms_by_id.has(room_id):
		room_id = _generate_room_code()
	var first_id := _create_server_bot_session()
	var second_id := _create_server_bot_session()
	var room := LobbyRoomScript.new(room_id, first_id)
	room.best_of = format
	room.is_bot_self_play = true
	for bot_id in [first_id, second_id]:
		room.add_member(bot_id)
		room_id_by_session[bot_id] = room_id
	rooms_by_id[room_id] = room
	_apply_server_bot_deck(room, first, first_id)
	_apply_server_bot_deck(room, second, second_id)
	_assign_match(room)
	if room.assigned_match_id.is_empty():
		push_warning("Bot self-play could not start: %s" % match_supervisor.last_create_match_error)
		JsonStoreScript.save_json(ServerPathsScript.get_bot_review_path("launch_" + room_id), {
			"room_id": room_id,
			"closed_unix": Time.get_unix_time_from_system(),
			"status": "launch_failed",
			"names": [first["deck_name"], second["deck_name"]],
			"close_reason": match_supervisor.last_create_match_error,
		}, "BotSelfPlay")
		_close_room(room_id)
		_next_bot_self_play_msec = Time.get_ticks_msec() + BOT_SELF_PLAY_RETRY_SECONDS * 1000

func _room_has_server_bot(room: LobbyRoom) -> bool:
	if room == null:
		return false
	for session_id in room.members:
		if _is_server_bot_session(str(session_id)):
			return true
	return false

func _is_server_bot_session(session_id: String) -> bool:
	var resolved_session_id := session_id.strip_edges()
	if resolved_session_id.is_empty():
		return false
	var session: Dictionary = sessions_by_id.get(resolved_session_id, {})
	return bool(session.get("is_bot", false)) or resolved_session_id.to_upper().begins_with(BOT_SESSION_PREFIX)

func _remove_server_bot_session(session_id: String) -> void:
	var resolved_session_id := session_id.strip_edges()
	if resolved_session_id.is_empty() or not _is_server_bot_session(resolved_session_id):
		return
	room_id_by_session.erase(resolved_session_id)
	sessions_by_id.erase(resolved_session_id)

func _payload_bool(payload: Dictionary, key: String, default_value: bool = false) -> bool:
	if not payload.has(key):
		return default_value
	var value = payload.get(key)
	if value is bool:
		return bool(value)
	if value is int or value is float:
		return int(value) != 0
	var text := str(value).strip_edges().to_lower()
	if text in ["true", "1", "yes", "y", "on", "rated"]:
		return true
	if text in ["false", "0", "no", "n", "off", "unrated"]:
		return false
	return default_value

func _payload_is_ranked(payload: Dictionary) -> bool:
	var format := str(payload.get("match_format", "")).strip_edges().to_lower()
	if not format.is_empty():
		if format.find("unrated") != -1:
			return false
		if format.find("rated") != -1:
			return true
	return _payload_bool(payload, "is_ranked", true)

func _payload_best_of(payload: Dictionary) -> int:
	var format := str(payload.get("match_format", "")).strip_edges().to_lower()
	if format.find("bo3") != -1 or format.find("best_of_3") != -1 or format.find("best-of-3") != -1:
		return 3
	var value = payload.get("best_of", 1)
	if value is int or value is float:
		return 3 if int(value) == 3 else 1
	var text := str(value).strip_edges().to_lower()
	if text in ["3", "bo3", "best_of_3", "best-of-3"]:
		return 3
	return 1

func _join_room_for_session(session_id: String, room_id: String) -> void:
	var normalized_room_id: String = room_id.strip_edges().to_upper()
	if normalized_room_id.is_empty():
		_send_error_to_session(session_id, "Enter a room code first.")
		return
	if not rooms_by_id.has(normalized_room_id):
		_send_error_to_session(session_id, "Room %s was not found." % normalized_room_id)
		return
	var previous_room_id := ""
	if room_id_by_session.has(session_id):
		var current_room_id: String = str(room_id_by_session.get(session_id, ""))
		if current_room_id == normalized_room_id:
			_broadcast_room_snapshot(rooms_by_id[normalized_room_id])
			return
		if rooms_by_id.has(current_room_id):
			var current_room: LobbyRoom = rooms_by_id[current_room_id]
			if current_room.status == LobbyRoomScript.STATUS_IN_MATCH:
				_send_error_to_session(session_id, "Finish or forfeit your active match before joining another seek.")
				return
			previous_room_id = current_room_id
		else:
			room_id_by_session.erase(session_id)

	var room: LobbyRoom = rooms_by_id[normalized_room_id]
	if not str(room.tournament_id).strip_edges().is_empty():
		_send_error_to_session(session_id, "This room is reserved for a tournament match.")
		return
	if room.status == LobbyRoomScript.STATUS_IN_MATCH:
		_send_error_to_session(session_id, "Room %s is already in a match." % normalized_room_id)
		return
	if room.is_ranked and _room_has_server_bot(room) and str(sessions_by_id.get(session_id, {}).get("account_id", "")).is_empty():
		_send_error_to_session(session_id, "Sign in to play a rated bot match.")
		return
	if room.is_waiting_for_opponent() and not _room_has_connected_member(room):
		_send_error_to_session(session_id, "Room %s is unavailable until its host reconnects." % normalized_room_id)
		return
	if room.is_full():
		_send_error_to_session(session_id, "Room %s is already full." % normalized_room_id)
		return

	if not room.add_member(session_id):
		_send_error_to_session(session_id, "Unable to join room %s." % normalized_room_id)
		return

	if not previous_room_id.is_empty():
		_leave_non_match_room_for_seek_switch(session_id, previous_room_id)
	room_id_by_session[session_id] = normalized_room_id
	_emit_room_updates(room)
	if _room_has_server_bot(room):
		call_deferred("_ensure_server_bot_seeks")

func _leave_non_match_room_for_seek_switch(session_id: String, room_id: String) -> void:
	if room_id.is_empty():
		return
	if not rooms_by_id.has(room_id):
		if str(room_id_by_session.get(session_id, "")) == room_id:
			room_id_by_session.erase(session_id)
		return
	var room: LobbyRoom = rooms_by_id[room_id]
	if room.status == LobbyRoomScript.STATUS_IN_MATCH:
		return
	room.remove_member(session_id)
	if str(room_id_by_session.get(session_id, "")) == room_id:
		room_id_by_session.erase(session_id)
	if room.is_empty():
		rooms_by_id.erase(room_id)
		_broadcast_room_lists()
		return
	if _is_available_server_bot_seek(room):
		_remove_duplicate_bot_seek(room)
		return
	_emit_room_updates(room)

func _observe_room_for_session(session_id: String, room_id: String) -> void:
	var normalized_room_id: String = room_id.strip_edges().to_upper()
	if normalized_room_id.is_empty():
		_send_error_to_session(session_id, "Enter a room code first.")
		return
	if room_id_by_session.has(session_id):
		var current_room_id := str(room_id_by_session.get(session_id, "")).strip_edges().to_upper()
		if current_room_id != normalized_room_id \
			or not rooms_by_id.has(current_room_id) \
			or rooms_by_id[current_room_id].status != LobbyRoomScript.STATUS_IN_MATCH:
			_send_error_to_session(session_id, "Leave your current seek before observing another match.")
			return
	if not rooms_by_id.has(normalized_room_id):
		_send_error_to_session(session_id, "Room %s was not found." % normalized_room_id)
		return
	var room: LobbyRoom = rooms_by_id[normalized_room_id]
	if room.status != LobbyRoomScript.STATUS_IN_MATCH:
		_send_error_to_session(session_id, "Room %s is not currently in a live match." % normalized_room_id)
		return
	if match_supervisor == null:
		_send_error_to_session(session_id, "Match supervisor is unavailable.")
		return
	var match_id := str(room.assigned_match_id).strip_edges()
	if match_id.is_empty():
		_send_error_to_session(session_id, "That room does not have an active match yet.")
		return
	if _local_bot_matches_by_id.has(match_id):
		_observe_local_bot_match(session_id, match_id)
		return
	var tournament_work: Dictionary = _tournament_bot_work_by_room_id.get(normalized_room_id, {})
	var volunteer_job_id := str(tournament_work.get("job_id", ""))
	if not volunteer_job_id.is_empty() and str(tournament_work.get("result_match_id", "")) == match_id:
		_observe_local_bot_match(session_id, volunteer_job_id)
		return
	var match_session = match_supervisor.get_match(match_id)
	if match_session == null:
		_send_error_to_session(session_id, "That live match is no longer available to observe.")
		return
	if match_session.is_dedicated_headless() and not match_supervisor.is_match_ready_for_clients(match_id):
		_send_error_to_session(session_id, "That live match is still starting. Try again in a moment.")
		return
	var participant_session_id := _get_matching_participant_session_id(session_id, match_session.player_session_ids)
	if not participant_session_id.is_empty():
		_send_to_session(session_id, LobbyProtocolScript.MATCH_ASSIGNED, match_session.to_match_info(participant_session_id))
		return
	var visible_player_indices: Array[int] = []
	if room.is_bot_self_play:
		visible_player_indices.assign([0, 1])
	else:
		visible_player_indices = _get_friend_visible_player_indices(session_id, match_session.player_session_ids)
	match_supervisor.set_spectator_visible_player_indices(match_id, session_id, visible_player_indices)
	# For player-hosted matches the authority lives in the host's client, so the
	# host must know the spectator's token before the spectator connects (a
	# join with an unknown token is denied outright).
	if match_session.is_player_host():
		var approved := await _push_spectator_approval_to_host(
			match_id,
			str(match_session.host_session_id),
			session_id,
			match_session.get_spectator_match_token(session_id),
			visible_player_indices
		)
		if not approved:
			_send_error_to_session(session_id, "That live match is not accepting spectators right now.")
			return
	_send_to_session(session_id, LobbyProtocolScript.MATCH_ASSIGNED, match_session.to_spectator_match_info(session_id))

func _get_client_hosted_spectate_entry(match_id: String) -> Dictionary:
	var job: Dictionary = _client_bot_jobs.get(match_id, {})
	if not job.is_empty():
		var tournament_match: Dictionary = job.get("tournament_match", {})
		if not tournament_match.is_empty():
			var work: Dictionary = _tournament_bot_work_by_room_id.get(str(tournament_match.get("room_id", "")), {})
			if str(work.get("job_id", "")) == match_id:
				return work
		else:
			# Ordinary volunteer bot self-play: the job itself carries the
			# spectate advertisement and approval state.
			return job
	return _local_bot_matches_by_id.get(match_id, {})

func _get_spectate_host_session(entry: Dictionary) -> String:
	return str(entry.get("volunteer_session_id", entry.get("human_session_id", "")))

func _get_client_hosted_spectate_endpoint(match_id: String, entry: Dictionary) -> Dictionary:
	if bool(entry.get("spectate_via_punch", false)):
		var bounce := _get_punch_bounce("host:%s" % match_id, PUNCH_DISCOVERY_BOUNCE_TTL_SECONDS)
		if not bounce.is_empty():
			return {"ip": PunchReflectorScript.normalize_ip(str(bounce.get("ip", ""))), "port": int(bounce.get("port", 0))}
	return {"ip": str(entry.get("spectate_ip", "")).strip_edges(), "port": int(entry.get("spectate_port", 0))}

## Broker spectator credentials and reachability for a client-hosted bot match.
func _observe_local_bot_match(session_id: String, match_id: String) -> void:
	var entry := _get_client_hosted_spectate_entry(match_id)
	if entry.is_empty():
		_send_error_to_session(session_id, "That match is no longer available.")
		return
	var host_session_id := _get_spectate_host_session(entry)
	var is_tournament_worker := entry.has("volunteer_session_id")
	_spectate_breadcrumb("observe_requested", {
		"observer": session_id, "match": match_id,
		"host": host_session_id,
	})
	var endpoint := _get_client_hosted_spectate_endpoint(match_id, entry)
	if is_tournament_worker:
		# The bracket can offer Watch as soon as a volunteer claims the match.
		var deadline := Time.get_ticks_msec() + TOURNAMENT_SPECTATE_READY_TIMEOUT_MSEC
		while (str(endpoint["ip"]).is_empty() or int(endpoint["port"]) <= 0) and Time.get_ticks_msec() < deadline:
			if not is_inside_tree() or not bool(sessions_by_id.get(session_id, {}).get("connected", false)):
				return
			await get_tree().create_timer(0.25).timeout
			entry = _get_client_hosted_spectate_entry(match_id)
			if entry.is_empty():
				_send_error_to_session(session_id, "That match is no longer available.")
				return
			endpoint = _get_client_hosted_spectate_endpoint(match_id, entry)
	var spectate_ip := str(endpoint["ip"])
	var spectate_port := int(endpoint["port"])
	if spectate_ip.is_empty() or spectate_port <= 0:
		var error := "The volunteer's spectator connection is not available yet." if is_tournament_worker \
			else "That bot challenge can't be watched live from the host's network."
		_send_error_to_session(session_id, error)
		return
	var via_punch := bool(entry.get("spectate_via_punch", false))
	var relay_enabled := bool(entry.get("spectate_relay_enabled", false))
	var lan_ip := PunchReflectorScript.normalize_ip(str(entry.get("spectate_lan_ip", "")))
	var lan_port := int(entry.get("spectate_lan_port", 0))
	var human_session_id := str(entry.get("human_session_id", ""))
	var bot_session_id := str(entry.get("bot_session_id", ""))
	if session_id == human_session_id:
		_send_error_to_session(session_id, "You are playing in this match.")
		return
	var player_session_ids: Array[String] = [human_session_id, bot_session_id]
	if is_tournament_worker:
		player_session_ids.assign(entry.get("player_session_ids", []))
	var visible_player_indices := _get_friend_visible_player_indices(session_id, player_session_ids)
	for player_index in range(player_session_ids.size()):
		if _is_server_bot_session(player_session_ids[player_index]) and player_index not in visible_player_indices:
			visible_player_indices.append(player_index)
	visible_player_indices.sort()
	var observer_match_token := _generate_spectator_token()
	var spectator_tokens: Dictionary = entry.get("spectator_match_tokens_by_session", {})
	if not (spectator_tokens is Dictionary):
		spectator_tokens = {}
	spectator_tokens[session_id] = observer_match_token
	entry["spectator_match_tokens_by_session"] = spectator_tokens
	_punch_ready_last_msec_by_key.erase("%s|%s" % [match_id, session_id])
	_spectate_breadcrumb("host_approval_requested", {
		"observer": session_id, "match": match_id, "host": host_session_id,
	})

	var approved := await _push_spectator_approval_to_host(
		match_id, host_session_id, session_id, observer_match_token, visible_player_indices)
	_spectate_breadcrumb("host_approval_result", {
		"observer": session_id, "match": match_id, "approved": str(approved),
	})
	if not approved or _get_client_hosted_spectate_entry(match_id).is_empty():
		_send_error_to_session(session_id, "That bot match is not accepting spectators right now.")
		return
	# Arm the public UDP relay for cross-NAT spectators. The reflector only
	# forwards packets for sessions the lobby approved, and only between the
	# exact endpoints that already bounced from each side's match socket.
	var via_relay := (via_punch or relay_enabled) and punch_reflector != null and _punch_reflector_port > 0
	if via_relay and punch_reflector.has_method("enable_relay_session"):
		punch_reflector.enable_relay_session(match_id, session_id)
	_spectate_breadcrumb("relay_session_armed", {
		"observer": session_id, "match": match_id,
		"via_punch": str(via_punch), "relay_enabled": str(relay_enabled),
		"via_relay": str(via_relay),
		"public": "%s:%d" % [spectate_ip, spectate_port],
		"lan": "%s:%d" % [lan_ip, lan_port],
	})

	var identities: Dictionary = entry.get("identity_by_session", {})
	if not (identities is Dictionary):
		identities = {}
	var player_names: Array = []
	var rank_badges: Array = []
	for player_session_id in player_session_ids:
		var identity: Dictionary = (identities as Dictionary).get(player_session_id, {})
		player_names.append(str(identity.get("player_name", identity.get("username", "Player"))))
		rank_badges.append(identity.get("rank_badge", {}))
	# Build bot_player_stars as an array (human=-1, bot=stars) to match the
	# shape CombatMockGame expects, instead of a single int.
	var spectator_bot_stars: Array = []
	for psid in player_session_ids:
		if _is_server_bot_session(str(psid)):
			var bot_submission: Dictionary = (entry.get("decks_by_session", {}) as Dictionary).get(psid, {})
			spectator_bot_stars.append(int(bot_submission.get("bot_stars", 0)))
		else:
			spectator_bot_stars.append(-1)
	# The host client owns the live series state; the lobby only knows the
	# format. Publish it so spectators can tell Bo1 from Bo3 immediately, and
	# let the host's series events correct the win counts as games end.
	var spectator_best_of := 3 if int(entry.get("best_of", 1)) == 3 else 1
	_send_to_session(session_id, LobbyProtocolScript.MATCH_ASSIGNED, {
		"match_id": match_id,
		"room_id": str(entry.get("room_id", "")),
		"server_ip": spectate_ip,
		"spectate_lan_ip": lan_ip,
		"spectate_lan_port": lan_port,
		"match_port": spectate_port,
		"match_websocket_url": "",
		"player_index": -1,
		"observer_mode": true,
		"observer_session_id": session_id,
		"observer_match_token": observer_match_token,
		"player_names": player_names,
		"rank_badges": rank_badges,
		"bot_player_stars": spectator_bot_stars,
		"has_bot": true,
		"is_bot_self_play": is_tournament_worker,
		"tournament_id": str(entry.get("tournament_id", "")),
		"tournament_match_key": str(entry.get("tournament_match_key", "")),
		"tournament_round_label": str(entry.get("tournament_round_label", "")),
		"status": "active",
		"server_mode": "in_process_host",
		"is_ranked": bool(entry.get("is_ranked", false)),
		# The host's direct public endpoint as bounced to the reflector. A punch
		# spectator's client alternates retries between the reflector relay and
		# this endpoint when the relay never comes up.
		"spectate_direct_host_ip": spectate_ip,
		"spectate_direct_host_port": spectate_port,
		"series": {
			"best_of": spectator_best_of,
			"games_to_win": 2 if spectator_best_of == 3 else 1,
			"game_number": 1,
			"wins": [0, 0],
			"is_complete": false,
		},
		"reconnect_window_seconds": 0,
		"waiting_for_reconnect": false,
		"spectate_via_punch": via_punch,
		"spectate_relay_enabled": relay_enabled,
		"punch_reflector_port": _punch_reflector_port,
		"spectate_relay_port": _punch_reflector_port if via_relay else 0,
		"spectate_via_relay": via_relay,
	})
	_spectate_breadcrumb("assignment_sent", {
		"observer": session_id, "match": match_id,
		"public": "%s:%d" % [spectate_ip, spectate_port],
		"lan": "%s:%d" % [lan_ip, lan_port],
		"via_punch": str(via_punch), "relay_enabled": str(relay_enabled),
		"via_relay": str(via_relay),
	})
	_trace("observer %s joined local bot match %s via_punch=%s via_relay=%s" % [
		session_id, match_id, str(via_punch), str(via_relay),
	])

## Push a spectator's credentials to a client-hosted match's host and wait for
## its acknowledgement so the spectator never dials an unprepared host.
func _push_spectator_approval_to_host(
	match_id: String,
	host_session_id: String,
	observer_session_id: String,
	observer_match_token: String,
	visible_player_indices: Array[int]
) -> bool:
	if host_session_id.is_empty() or observer_match_token.is_empty():
		return false
	var ack_key := "%s|%s" % [match_id, observer_session_id]
	_spectator_acks_by_key.erase(ack_key)
	_send_to_session(host_session_id, LobbyProtocolScript.MATCH_SPECTATOR_APPROVED, {
		"match_id": match_id,
		"observer_session_id": observer_session_id,
		"observer_match_token": observer_match_token,
		"visible_player_indices": visible_player_indices,
		"punch_reflector_port": _punch_reflector_port,
	})
	var waited_seconds := 0.0
	while waited_seconds < MATCH_SPECTATOR_ACK_TIMEOUT_SECONDS:
		if _spectator_acks_by_key.has(ack_key):
			_spectator_acks_by_key.erase(ack_key)
			return true
		if not is_inside_tree() or get_tree() == null:
			return false
		await get_tree().create_timer(0.2).timeout
		waited_seconds += 0.2
	_spectator_acks_by_key.erase(ack_key)
	return false

func _handle_match_spectator_ack(peer_id: int, payload: Dictionary) -> void:
	var session: Dictionary = _get_session_for_peer(peer_id)
	if session.is_empty():
		return
	var session_id := str(session.get("session_id", ""))
	var match_id := str(payload.get("match_id", "")).strip_edges()
	var observer_session_id := str(payload.get("observer_session_id", "")).strip_edges()
	if match_id.is_empty() or observer_session_id.is_empty():
		return
	var entry := _get_client_hosted_spectate_entry(match_id)
	if entry.is_empty() or _get_spectate_host_session(entry) != session_id:
		return
	var spectator_tokens = entry.get("spectator_match_tokens_by_session", {})
	if not (spectator_tokens is Dictionary) or not (spectator_tokens as Dictionary).has(observer_session_id):
		return
	_spectator_acks_by_key["%s|%s" % [match_id, observer_session_id]] = true

func _handle_local_bot_match_spectate_info(peer_id: int, payload: Dictionary) -> void:
	var session: Dictionary = _get_session_for_peer(peer_id)
	if session.is_empty():
		return
	var session_id := str(session.get("session_id", ""))
	var match_id := str(payload.get("match_id", "")).strip_edges()
	var entry := _get_client_hosted_spectate_entry(match_id)
	if entry.is_empty() or _get_spectate_host_session(entry) != session_id:
		return
	var viable := bool(payload.get("viable", false))
	var spectate_ip := str(payload.get("spectate_ip", "")).strip_edges()
	var spectate_port := int(payload.get("spectate_port", 0))
	var punched := false
	var lan_ip := PunchReflectorScript.normalize_ip(str(payload.get("lan_ip", "")))
	var lan_port := int(payload.get("lan_port", 0))
	var relay_enabled := bool(payload.get("relay_enabled", false))
	if not lan_ip.is_empty() \
			and not PunchReflectorScript.is_private_ipv4(lan_ip) \
			and not PunchReflectorScript.is_loopback_ipv4(lan_ip):
		lan_ip = ""
	if lan_port <= 0 or lan_port > 65535:
		lan_port = 0
	if bool(payload.get("via_punch", false)):
		# Hole-punch fallback: the host bounced our reflector through the exact
		# socket its ENet spectate server listens on, so the recorded bounce is
		# the observable public endpoint. A missing bounce keeps whatever
		# endpoint (if any) this match already advertised.
		var bounce := _get_punch_bounce("host:%s" % match_id, PUNCH_DISCOVERY_BOUNCE_TTL_SECONDS)
		if not bounce.is_empty():
			spectate_ip = PunchReflectorScript.normalize_ip(str(bounce.get("ip", "")))
			spectate_port = int(bounce.get("port", 0))
			viable = spectate_port > 0 and not spectate_ip.is_empty()
			punched = viable
		else:
			return
	elif viable:
		entry.erase("spectate_via_punch")
	if not viable or spectate_ip.is_empty() or spectate_port <= 0:
		viable = false
	if punched:
		entry["spectate_via_punch"] = true
	entry["spectate_ip"] = spectate_ip if viable else ""
	entry["spectate_port"] = spectate_port if viable else 0
	entry["spectate_lan_ip"] = lan_ip if viable else ""
	entry["spectate_lan_port"] = lan_port if viable and not lan_ip.is_empty() else 0
	entry["spectate_relay_enabled"] = relay_enabled if viable else false
	_spectate_breadcrumb("host_endpoint_recorded", {
		"match": match_id, "host": session_id,
		"public": "%s:%d" % [spectate_ip, spectate_port],
		"lan": "%s:%d" % [entry["spectate_lan_ip"], int(entry["spectate_lan_port"])],
		"via_punch": str(punched), "relay_enabled": str(relay_enabled),
	})
	var room_id := str(entry.get("room_id", ""))
	if viable and not room_id.is_empty() and rooms_by_id.has(room_id):
		_emit_room_updates(rooms_by_id[room_id])
	_trace("local bot match %s spectate endpoint viable=%s via_punch=%s" % [match_id, str(viable), str(punched)])

## Relay an approved spectator's punch endpoint to a client-hosted match's
## host so it can open its NAT toward that spectator before the ENet dial.
func _handle_local_bot_match_punch_ready(peer_id: int, payload: Dictionary) -> void:
	var session: Dictionary = _get_session_for_peer(peer_id)
	if session.is_empty() or punch_reflector == null:
		return
	var session_id := str(session.get("session_id", ""))
	var match_id := str(payload.get("match_id", "")).strip_edges()
	var entry := _get_client_hosted_spectate_entry(match_id)
	if entry.is_empty():
		return
	var spectator_tokens = entry.get("spectator_match_tokens_by_session", {})
	if not (spectator_tokens is Dictionary) or not (spectator_tokens as Dictionary).has(session_id):
		return
	_spectate_breadcrumb("punch_ready_received", {"observer": session_id, "match": match_id})
	var bounce := _get_punch_bounce("client:%s:%s" % [match_id, session_id], PUNCH_CLIENT_BOUNCE_TTL_SECONDS)
	if bounce.is_empty():
		_spectate_breadcrumb("punch_ready_missing_bounce", {"observer": session_id, "match": match_id})
		return
	var punch_ip := PunchReflectorScript.normalize_ip(str(bounce.get("ip", "")))
	var punch_port := int(bounce.get("port", 0))
	if punch_ip.is_empty() or punch_port <= 0:
		return
	# Refresh the relay with the spectator's current endpoint on every report,
	# including throttled ones, so retries do not forward to a stale NAT port.
	if punch_reflector.has_method("enable_relay_session"):
		punch_reflector.enable_relay_session(match_id, session_id)
	_spectate_breadcrumb("spectator_endpoint_resolved", {
		"observer": session_id, "match": match_id,
		"endpoint": "%s:%d" % [punch_ip, punch_port],
	})
	var rate_key := "%s|%s" % [match_id, session_id]
	var now_msec := Time.get_ticks_msec()
	if _punch_ready_last_msec_by_key.size() > 256:
		var stale_cutoff := now_msec - LOCAL_BOT_MATCH_PUNCH_RELAY_INTERVAL_MSEC * 60
		for stale_key in _punch_ready_last_msec_by_key.keys():
			if int(_punch_ready_last_msec_by_key[stale_key]) < stale_cutoff:
				_punch_ready_last_msec_by_key.erase(stale_key)
	# The reflector only stores the latest endpoint, so throttle relays; a
	# reconnecting spectator's fresher bounce arrives right after the interval.
	if now_msec - int(_punch_ready_last_msec_by_key.get(rate_key, -LOCAL_BOT_MATCH_PUNCH_RELAY_INTERVAL_MSEC)) \
			< LOCAL_BOT_MATCH_PUNCH_RELAY_INTERVAL_MSEC:
		return
	var first_relay := not _punch_ready_last_msec_by_key.has(rate_key)
	_punch_ready_last_msec_by_key[rate_key] = now_msec
	# Volunteer workers keep their own connection to the reflector. Other
	# client-hosted matches can also try punching the observer directly.
	if not entry.has("volunteer_session_id"):
		_send_to_session(_get_spectate_host_session(entry), LobbyProtocolScript.MATCH_SPECTATOR_PUNCH, {
			"match_id": match_id,
			"observer_session_id": session_id,
			"punch_ip": punch_ip,
			"punch_port": punch_port,
		})
	_spectate_breadcrumb("host_punch_relayed", {
		"observer": session_id, "match": match_id,
		"host": _get_spectate_host_session(entry),
		"endpoint": "%s:%d" % [punch_ip, punch_port], "first": str(first_relay),
	})
	if first_relay:
		_send_to_session(session_id, LobbyProtocolScript.MATCH_SPECTATOR_PUNCH_RELAYED, {"match_id": match_id})
	_trace("relay spectator punch target for match %s observer %s via_relay=%s" % [
		match_id, session_id,
		str(punch_reflector != null and punch_reflector.has_method("enable_relay_session")),
	])

func _get_punch_bounce(key: String, max_age_seconds: float) -> Dictionary:
	if punch_reflector == null:
		return {}
	var bounce: Dictionary = punch_reflector.get_bounce(key, max_age_seconds)
	return bounce if bounce is Dictionary else {}

## Clear punch throttles immediately. Completed matches can keep forwarding
## briefly so ENet can deliver the final board and result to spectators.
func _cleanup_local_bot_spectate_state(match_id: String, entry: Dictionary, relay_grace_seconds: float = 0.0) -> void:
	if match_id.is_empty():
		return
	if punch_reflector != null and punch_reflector.has_method("disable_relay_session"):
		var spectator_tokens = entry.get("spectator_match_tokens_by_session", {})
		if spectator_tokens is Dictionary:
			for observer_variant in (spectator_tokens as Dictionary).keys():
				punch_reflector.disable_relay_session(match_id, str(observer_variant), relay_grace_seconds)
	var stale_keys: Array[String] = []
	for key_variant in _punch_ready_last_msec_by_key.keys():
		var key := str(key_variant)
		if key.begins_with(match_id + "|"):
			stale_keys.append(key)
	for key in stale_keys:
		_punch_ready_last_msec_by_key.erase(key)
	_spectate_breadcrumb("relay_cleanup", {"match": match_id, "grace_seconds": relay_grace_seconds})

func _generate_spectator_token() -> String:
	var crypto := Crypto.new()
	var random_bytes := crypto.generate_random_bytes(20)
	var output := ""
	for random_byte in random_bytes:
		output += "%02x" % int(random_byte)
	return output

func _get_local_bot_match_player_names(entry: Dictionary) -> Array:
	var identities: Dictionary = entry.get("identity_by_session", {})
	if not (identities is Dictionary):
		return []
	var names: Array = []
	for session_id in [str(entry.get("human_session_id", "")), str(entry.get("bot_session_id", ""))]:
		var identity: Dictionary = (identities as Dictionary).get(session_id, {})
		names.append(str(identity.get("player_name", identity.get("username", "Player"))))
	return names

func _get_local_bot_match_player_rank_names(entry: Dictionary) -> Array:
	var identities: Dictionary = entry.get("identity_by_session", {})
	if not (identities is Dictionary):
		return []
	var rank_names: Array = []
	for session_id in [str(entry.get("human_session_id", "")), str(entry.get("bot_session_id", ""))]:
		var identity: Dictionary = (identities as Dictionary).get(session_id, {})
		var badge: Variant = identity.get("rank_badge", {})
		rank_names.append(str(badge.get("rank_name", "")) if badge is Dictionary else "")
	return rank_names

func _get_match_player_rank_names(badges: Array) -> Array:
	var rank_names: Array = []
	for badge in badges:
		rank_names.append(str(badge.get("rank_name", "")) if badge is Dictionary else "")
	return rank_names

func _rejoin_room_for_session(session_id: String, room_id: String) -> void:
	var normalized_room_id := room_id.strip_edges().to_upper()
	if normalized_room_id.is_empty() or not rooms_by_id.has(normalized_room_id):
		_send_error_to_session(session_id, "That live match was not found.")
		return
	var room: LobbyRoom = rooms_by_id[normalized_room_id]
	var match_id := str(room.assigned_match_id).strip_edges()
	if match_supervisor != null \
			and not match_id.is_empty() \
			and match_supervisor.get_match(match_id) != null \
			and not match_supervisor.is_match_ready_for_clients(match_id):
		_send_error_to_session(session_id, "That live match is still starting. Try again in a moment.")
		return
	var match_info := _build_active_match_info_for_session(session_id, room)
	if match_info.is_empty():
		_send_error_to_session(session_id, "This account is not a player in that live match.")
		return
	_send_to_session(session_id, LobbyProtocolScript.MATCH_ASSIGNED, match_info)

func _get_request_next_target(match_session: MatchSession, requester: Dictionary) -> String:
	if match_session == null or match_session.status != MatchSessionScript.STATUS_ACTIVE \
			or match_session.player_session_ids.size() != 2 or match_session.get_human_player_count() != 1:
		return ""
	var account_id := str(requester.get("account_id", ""))
	if account_id.is_empty():
		return ""
	for session_id in match_session.player_session_ids:
		if match_session.is_bot_session(session_id):
			continue
		var player: Dictionary = sessions_by_id.get(session_id, {})
		if str(player.get("account_id", "")) != account_id \
				and bool(player.get("connected", false)) and int(player.get("peer_id", 0)) > 0 \
				and not bool(player.get("is_local", false)):
			return session_id
	return ""

func _handle_request_next(peer_id: int, match_id: String) -> void:
	var requester := _get_session_for_peer(peer_id)
	var match_session: MatchSession = get_match_session(match_id)
	var target_id := _get_request_next_target(match_session, requester)
	var message := "That player is no longer available for a Request Next notification."
	if str(requester.get("account_id", "")).is_empty():
		message = "Sign in to request the next match."
	elif not target_id.is_empty():
		var room: LobbyRoom = rooms_by_id.get(match_session.room_id)
		if room != null and room.status == LobbyRoomScript.STATUS_IN_MATCH and room.assigned_match_id == match_id \
				and match_supervisor.is_match_ready_for_clients(match_id, false):
			var account_id: String = requester["account_id"]
			var player_name := str(sessions_by_id[target_id].get("player_name", "Player"))
			if match_session.next_requests_by_account.has(account_id):
				message = "%s already received your request." % player_name
			else:
				match_session.next_requests_by_account[account_id] = true
				_send_to_session(target_id, LobbyProtocolScript.REQUEST_NEXT_RECEIVED, {
					"requester_name": str(requester.get("player_name", "Player")),
				})
				message = "Request sent to %s." % player_name
	_send_to_peer(peer_id, LobbyProtocolScript.REQUEST_NEXT_RESULT, {"message": message})

func _leave_room_for_session(session_id: String) -> void:
	var room_id: String = str(room_id_by_session.get(session_id, ""))
	if room_id.is_empty() or not rooms_by_id.has(room_id):
		return

	var room: LobbyRoom = rooms_by_id[room_id]
	if room.status == LobbyRoomScript.STATUS_IN_MATCH:
		var match_id := str(room.assigned_match_id).strip_edges()
		if not match_id.is_empty() and match_supervisor != null:
			# The game can report its result before the lobby's next status poll.
			# Refresh now so leaving the result screen cannot erase the rematch seek.
			match_supervisor.refresh_match_status(match_id)
		room_id = str(room_id_by_session.get(session_id, ""))
		if room_id.is_empty() or not rooms_by_id.has(room_id):
			return
		room = rooms_by_id[room_id]
		if room.status == LobbyRoomScript.STATUS_IN_MATCH:
			_abandon_match_room(room)
			_broadcast_room_lists()
			return
	room.remove_member(session_id)
	room_id_by_session.erase(session_id)
	_notify_session_room_cleared(session_id)

	if room.is_empty():
		rooms_by_id.erase(room_id)
		_broadcast_room_lists()
		return

	if _is_available_server_bot_seek(room):
		_remove_duplicate_bot_seek(room)
		return
	_emit_room_updates(room)

func _remove_duplicate_bot_seek(room: LobbyRoom) -> void:
	for other: LobbyRoom in rooms_by_id.values():
		if other != room and other.is_ranked == room.is_ranked \
				and other.best_of == room.best_of and _is_available_server_bot_seek(other):
			_close_room(room.room_id)
			_broadcast_room_lists()
			return
	_emit_room_updates(room)

func _set_ready_for_session(session_id: String, is_ready: bool) -> void:
	var room_id: String = str(room_id_by_session.get(session_id, ""))
	if room_id.is_empty() or not rooms_by_id.has(room_id):
		_send_error_to_session(session_id, "Join a room before readying up.")
		return

	var room: LobbyRoom = rooms_by_id[room_id]
	if is_ready and not room.has_valid_deck(session_id):
		var deck_submission := room.get_deck_submission(session_id)
		var validation: Dictionary = deck_submission.get("validation", {})
		var error_message := str(validation.get("error", "")).strip_edges()
		if error_message.is_empty():
			error_message = "Select a valid deck before readying up."
		_send_error_to_session(session_id, error_message)
		return
	if not room.set_ready(session_id, is_ready):
		_send_error_to_session(session_id, "Unable to update ready state.")
		return

	_emit_room_updates(room)
	_try_assign_match(room)

func _assign_match(room: LobbyRoom) -> void:
	if room.is_ranked and _ranked_season_opening_pending:
		for session_id in room.members:
			_send_error_to_session(session_id, "The ranked season is opening. Try readying up again in a moment.")
		return
	_ensure_match_supervisor()
	if match_supervisor == null:
		_send_error_to_session(room.host_session_id, "Match supervisor is unavailable.")
		return
	if not room.is_bot_self_play and _is_server_bot_session(room.host_session_id):
		if not _match_server_bot_to_player(room):
			var close_reason := "Could not prepare a bot deck. Join a new bot challenge."
			if room.is_ranked and _is_history_warming():
				close_reason = "Ranked bot matchmaking is warming up after a server update. Try again in a moment."
			_close_room(room.room_id, close_reason)
			_broadcast_room_lists()
			return

	var player_decks_by_session: Dictionary = {}
	for session_id in room.members:
		var submission := room.get_deck_submission(session_id)
		if submission.is_empty():
			_send_error_to_session(session_id, "Select a valid deck before starting the match.")
			return
		player_decks_by_session[session_id] = submission.duplicate(true)

	var player_identity_by_session: Dictionary = {}
	for session_id in room.members:
		var session: Dictionary = sessions_by_id.get(session_id, {})
		var account_id := str(session.get("account_id", ""))
		var is_bot := bool(session.get("is_bot", false))
		var submission: Dictionary = player_decks_by_session[session_id]
		var bot_stars := int(submission.get("bot_stars", 0)) if is_bot else -1
		player_identity_by_session[session_id] = {
			"profile_id": str(session.get("profile_id", "")),
			"account_id": account_id,
			"username": str(session.get("username", "")),
			"player_name": str(session.get("player_name", "Guest")),
			"is_bot": is_bot,
			"bot_type": str(session.get("bot_type", "")),
			"rank_badge": _get_match_rank_badge(account_id, room.best_of, bot_stars),
		}

	# Bot-vs-bot tournament rooms may be played by a volunteer's local bot
	# worker. The lobby still writes the authoritative result from the worker's
	# report, so the bracket keeps exact server-bot session ids; tournament
	# games are rated, so the bot ladder is updated too. Human-vs-bot tournament
	# rooms never take this path; they stay on the supervised dedicated match
	# server below.
	if not room.tournament_id.is_empty() and room.is_bot_self_play:
		_queue_tournament_bot_match(room, player_decks_by_session, player_identity_by_session)
		return

	# Server-bot challenge matches run entirely inside the challenger's own
	# client (in-process authority, like practice matches), keeping dedicated
	# server subprocesses free for human-vs-human matches. The lobby still
	# brokers the pairing and records the reported result.
	# Tournament bots are server-owned seats in a supervised match. Never route
	# them through the client-authoritative local bot challenge path: the result
	# must come from the match server for the bracket to trust it.
	if room.tournament_id.is_empty() and _is_server_bot_challenge_room(room):
		_assign_local_bot_match(room, player_decks_by_session, player_identity_by_session)
		return

	var spectator_visibility := {} if room.is_bot_self_play else _build_spectator_visibility_by_session(room.members)
	var tournament_context := {
		"tournament_id": room.tournament_id,
		"tournament_match_key": room.tournament_match_key,
		"tournament_round_label": room.tournament_round_label,
	}
	# Unranked matches prefer a player-hosted (listen-server) topology when the
	# seek creator can host: one player runs the authoritative match and the
	# opponent connects directly, sparing a dedicated subprocess. Ranked matches
	# always use the dedicated/in-process path for integrity. The player-host
	# assignment is async (host must bind, lobby verifies reachability, then the
	# opponent is assigned or we fall back to dedicated).
	if _should_try_player_host(room):
		_begin_player_host_assignment(room, player_decks_by_session, player_identity_by_session, spectator_visibility)
		return
	var match_session = match_supervisor.create_match(
		room.room_id,
		room.members,
		player_decks_by_session,
		player_identity_by_session,
		spectator_visibility,
		room.is_ranked,
		room.best_of,
		"",
		"",
		0,
		0,
		tournament_context
	)
	_finalize_match_assignment(room, match_session)

## A server-bot challenge room pairs exactly one human with one bot session;
## bot self-play rooms are supervised instead, and human rooms never qualify.
func _is_server_bot_challenge_room(room: LobbyRoom) -> bool:
	if room == null or room.is_bot_self_play or room.members.size() != 2:
		return false
	var has_bot := false
	var has_human := false
	for session_id in room.members:
		if _is_server_bot_session(str(session_id)):
			has_bot = true
		else:
			has_human = true
	return has_bot and has_human

## Tournament bot-vs-bot matches wait for a signed-in client that asked for bot
## work. The volunteer runs the game locally; the lobby writes the result from
## its report so the bracket still sees the original server-bot session ids.
func _queue_tournament_bot_match(
	room: LobbyRoom,
	player_decks_by_session: Dictionary,
	player_identity_by_session: Dictionary
) -> void:
	var room_id := str(room.room_id).strip_edges()
	if room_id.is_empty() \
			or _pending_tournament_bot_rooms.has(room_id) \
			or _tournament_bot_work_by_room_id.has(room_id):
		return
	if room.members.size() != 2:
		var reason := "Tournament bot pairing did not have two seats."
		if tournament_runner != null:
			tournament_runner.on_match_launch_failed(room, reason)
		_close_room(room_id)
		return
	var player_ids: Array[String] = []
	for session_id in room.members:
		var resolved_id := str(session_id).strip_edges()
		if resolved_id.is_empty() or not _is_server_bot_session(resolved_id):
			var reason := "Tournament bot pairing had a non-bot seat."
			if tournament_runner != null:
				tournament_runner.on_match_launch_failed(room, reason)
			_close_room(room_id)
			return
		player_ids.append(resolved_id)
	if player_ids[0] == player_ids[1]:
		if tournament_runner != null:
			tournament_runner.on_match_launch_failed(room, "Tournament bot pairing reused one session.")
		_close_room(room_id)
		return
	_pending_tournament_bot_rooms.append(room_id)
	_tournament_bot_work_by_room_id[room_id] = {
		"room_id": room_id,
		"tournament_id": str(room.tournament_id).strip_edges(),
		"tournament_match_key": str(room.tournament_match_key).strip_edges(),
		"tournament_round_label": str(room.tournament_round_label).strip_edges(),
		"best_of": 3 if room.best_of == 3 else 1,
		"player_session_ids": player_ids.duplicate(),
		"decks_by_session": player_decks_by_session.duplicate(true),
		"identity_by_session": player_identity_by_session.duplicate(true),
		"status": "pending",
		"job_id": "",
		"queued_unix": int(Time.get_unix_time_from_system()),
	}
	_trace("queued tournament bot match for room %s key=%s" % [room_id, room.tournament_match_key])


func _try_assign_pending_tournament_bot_work(peer_id: int, session: Dictionary) -> bool:
	for room_id_variant in _pending_tournament_bot_rooms.duplicate():
		var room_id := str(room_id_variant)
		var work_variant = _tournament_bot_work_by_room_id.get(room_id, null)
		if work_variant == null or not (work_variant is Dictionary):
			_pending_tournament_bot_rooms.erase(room_id)
			continue
		var work: Dictionary = work_variant
		var room = rooms_by_id.get(room_id, null)
		if room == null:
			_pending_tournament_bot_rooms.erase(room_id)
			_tournament_bot_work_by_room_id.erase(room_id)
			continue
		if tournament_runner == null:
			continue
		var tournament = tournament_runner.get_tournament(str(work.get("tournament_id", "")))
		if tournament == null or tournament.status != Tournament.STATUS_LIVE:
			_pending_tournament_bot_rooms.erase(room_id)
			_tournament_bot_work_by_room_id.erase(room_id)
			continue
		var bracket_match: Dictionary = tournament.get_match(str(work.get("tournament_match_key", "")))
		if bracket_match.is_empty() or str(bracket_match.get("state", "")) != Tournament.MATCH_ROOM_OPEN:
			_pending_tournament_bot_rooms.erase(room_id)
			_tournament_bot_work_by_room_id.erase(room_id)
			continue
		var player_ids: Array[String] = []
		var ids_variant = work.get("player_session_ids", [])
		if ids_variant is Array:
			for id_variant in ids_variant:
				player_ids.append(str(id_variant))
		if player_ids.size() != 2:
			continue
		var decks_by_session: Dictionary = work.get("decks_by_session", {})
		var decks: Array = []
		for player_id in player_ids:
			var deck_variant = decks_by_session.get(player_id, {})
			if not (deck_variant is Dictionary):
				continue
			var deck: Dictionary = deck_variant
			if deck.is_empty():
				continue
			decks.append(deck.duplicate(true))
		if decks.size() != 2:
			continue
		var job_id := "tourney_%s" % _generate_id(8)
		# Keep the lobby's authoritative result id separate from the volunteer's
		# local worker id. Both may run under the same Godot user data directory
		# on a developer machine, and MatchHistoryStore refuses to replace an
		# existing result file.
		var result_match_id := "match_%s" % _generate_id(8)
		var expires_unix := int(Time.get_unix_time_from_system()) + TOURNAMENT_BOT_WORK_TTL_SECONDS
		work["job_id"] = job_id
		work["result_match_id"] = result_match_id
		work["status"] = "assigned"
		work["volunteer_session_id"] = str(session.get("session_id", ""))
		work["spectate_via_punch"] = _punch_reflector_port > 0
		_client_bot_jobs[job_id] = {
			"account_id": str(session.get("account_id", "")),
			"session_id": str(session.get("session_id", "")),
			"deck_a": decks[0],
			"deck_b": decks[1],
			"best_of": int(work.get("best_of", 1)),
			"expires_unix": expires_unix,
			"status": "assigned",
			"tournament_match": work.duplicate(true),
		}
		_tournament_bot_work_by_room_id[room_id] = work
		_pending_tournament_bot_rooms.erase(room_id)
		room.status = LobbyRoomScript.STATUS_IN_MATCH
		room.assigned_match_id = result_match_id
		_emit_room_updates(room)
		tournament_runner.on_match_assigned(room)
		_send_to_peer(peer_id, LobbyProtocolScript.BOT_WORK_ASSIGNMENT, {
			"job_id": job_id,
			"decks": decks,
			"best_of": int(work.get("best_of", 1)),
			"tournament_id": str(work.get("tournament_id", "")),
			"tournament_match_key": str(work.get("tournament_match_key", "")),
			"tournament_round_label": str(work.get("tournament_round_label", "")),
			"room_id": room_id,
			"player_session_ids": player_ids.duplicate(),
		})
		call_deferred("_ensure_server_bot_seeks")
		_broadcast_room_lists()
		_trace("assigned tournament bot match %s to local host %s" % [job_id, str(session.get("username", ""))])
		return true
	return false


func is_tournament_bot_work_pending(room_id: String) -> bool:
	var resolved_id := room_id.strip_edges()
	return _pending_tournament_bot_rooms.has(resolved_id) or _tournament_bot_work_by_room_id.has(resolved_id)


func is_tournament_bot_work_match(match_id: String) -> bool:
	var resolved_id := match_id.strip_edges()
	if resolved_id.is_empty():
		return false
	for room_id_variant in _tournament_bot_work_by_room_id.keys():
		var work: Dictionary = _tournament_bot_work_by_room_id[room_id_variant]
		if str(work.get("result_match_id", "")).strip_edges() == resolved_id:
			return true
	return false


## Used by tournament cancellation and stale-job cleanup. A failed/stopped
## local host requeues its room so another volunteer can take the pairing.
func release_tournament_bot_work(match_id: String, reason: String = "") -> void:
	var resolved_id := match_id.strip_edges()
	if resolved_id.is_empty():
		return
	for job_id_variant in _client_bot_jobs.keys():
		var job_id := str(job_id_variant)
		var job: Dictionary = _client_bot_jobs[job_id]
		var tournament_match: Dictionary = job.get("tournament_match", {})
		if str(tournament_match.get("result_match_id", "")).strip_edges() != resolved_id \
				and job_id != resolved_id:
			continue
		_release_tournament_bot_job(job_id, job, reason)
		return


func _release_tournament_bot_job(job_id: String, job: Dictionary, reason: String) -> void:
	var tournament_match: Dictionary = job.get("tournament_match", {})
	if tournament_match.is_empty():
		return
	var room_id := str(tournament_match.get("room_id", "")).strip_edges()
	var work_variant = _tournament_bot_work_by_room_id.get(room_id, null)
	if work_variant == null or not (work_variant is Dictionary):
		return
	var work: Dictionary = work_variant
	if str(work.get("job_id", "")).strip_edges() != job_id:
		return
	_cleanup_local_bot_spectate_state(job_id, work)
	_client_bot_jobs.erase(job_id)
	_tournament_bot_work_by_room_id.erase(room_id)
	var room = rooms_by_id.get(room_id, null)
	if room == null:
		return
	room.assigned_match_id = ""
	room.status = LobbyRoomScript.STATUS_READY
	room.refresh_status()
	_emit_room_updates(room)
	if tournament_runner != null:
		tournament_runner.on_match_assignment_released(room, reason)
	_broadcast_room_lists()


## Assign a server-bot challenge match to the challenger's own client. The
## human keeps player index 0 and the bot runs as player 1 with in-process
## authority; the lobby records the reported result through the normal
## MatchHistoryStore pipeline.
func _assign_local_bot_match(
	room: LobbyRoom,
	player_decks_by_session: Dictionary,
	player_identity_by_session: Dictionary
) -> void:
	var human_session_id := ""
	var bot_session_id := ""
	for session_id in room.members:
		if _is_server_bot_session(str(session_id)):
			bot_session_id = str(session_id)
		else:
			human_session_id = str(session_id)
	if human_session_id.is_empty() or bot_session_id.is_empty():
		_send_error_to_session(room.host_session_id, "Could not prepare the bot challenge.")
		_close_room(room.room_id)
		return

	var match_id := "match_%s" % _generate_id(8)
	# Mirror MatchSession.get_public_rank_badges() / get_public_bot_player_stars()
	# so the challenger's client can render the deck rank badges and names.
	var rank_badges: Array = []
	for player_session_id in [human_session_id, bot_session_id]:
		var identity: Dictionary = player_identity_by_session.get(player_session_id, {})
		rank_badges.append((identity.get("rank_badge", {}) as Dictionary).duplicate(true))
	var bot_player_stars: Array = []
	var bot_deck: Dictionary = player_decks_by_session.get(bot_session_id, {}) as Dictionary
	bot_player_stars.append(-1)
	bot_player_stars.append(int(bot_deck.get("bot_stars", 0)))
	var match_info: Dictionary = {
		"match_id": match_id,
		"room_id": room.room_id,
		"is_ranked": room.is_ranked,
		"best_of": 3 if room.best_of == 3 else 1,
		"player_session_ids": [human_session_id, bot_session_id],
		"human_session_id": human_session_id,
		"bot_session_id": bot_session_id,
		"decks_by_session": player_decks_by_session.duplicate(true),
		"identity_by_session": player_identity_by_session.duplicate(true),
		"rank_badges": rank_badges,
		"bot_player_stars": bot_player_stars,
		"has_bot": true,
	}
	_local_bot_matches_by_id[match_id] = {
		"match_id": match_id,
		"room_id": room.room_id,
		"human_session_id": human_session_id,
		"bot_session_id": bot_session_id,
		"is_ranked": room.is_ranked,
		"best_of": 3 if room.best_of == 3 else 1,
		"decks_by_session": player_decks_by_session.duplicate(true),
		"identity_by_session": player_identity_by_session.duplicate(true),
		"assigned_unix": int(Time.get_unix_time_from_system()),
		"reported": false,
		"spectate_ip": "",
		"spectate_port": 0,
		"spectate_lan_ip": "",
		"spectate_lan_port": 0,
		"spectate_relay_enabled": false,
	}
	room.status = LobbyRoomScript.STATUS_IN_MATCH
	room.assigned_match_id = match_id
	_emit_room_updates(room)
	if _room_has_server_bot(room):
		call_deferred("_ensure_server_bot_seeks")
	_send_to_session(human_session_id, LobbyProtocolScript.LOCAL_BOT_MATCH_ASSIGNED, match_info)
	_trace("assigned local bot match %s for room %s (ranked=%s)" % [match_id, room.room_id, str(room.is_ranked)])

func _handle_local_bot_match_result(peer_id: int, payload: Dictionary) -> void:
	var session: Dictionary = _get_session_for_peer(peer_id)
	if session.is_empty():
		_send_error_to_peer(peer_id, "Sign in before reporting match results.")
		return
	var human_session_id := str(session.get("session_id", ""))
	var match_id := str(payload.get("match_id", "")).strip_edges()
	var entry_variant = _local_bot_matches_by_id.get(match_id, null)
	if entry_variant == null or not (entry_variant is Dictionary):
		_send_error_to_peer(peer_id, "That match result was already settled or is unknown.")
		return
	var entry: Dictionary = entry_variant
	if str(entry.get("human_session_id", "")) != human_session_id:
		_send_error_to_peer(peer_id, "Only the challenger may report this match result.")
		return
	if bool(entry.get("reported", false)):
		_send_error_to_peer(peer_id, "This match result was already reported.")
		return

	var winner_index := _local_bot_match_winner_index(payload, [human_session_id, str(entry.get("bot_session_id", ""))])
	if winner_index == -2:
		_send_error_to_peer(peer_id, "Invalid match winner session.")
		return
	entry["reported"] = true
	var outcome := _commit_local_bot_match_result(
		session,
		match_id,
		entry,
		_build_local_bot_match_session(entry),
		winner_index,
		_local_bot_match_loser_index(winner_index),
		str(payload.get("winner_god_name", "")).strip_edges(),
		str(payload.get("loser_god_name", "")).strip_edges()
	)
	if not bool(outcome.get("success", false)):
		entry["reported"] = false
		_send_error_to_peer(peer_id, str(outcome.get("message", "Could not record the match result.")))
		return
	_send_to_session(human_session_id, LobbyProtocolScript.LOCAL_BOT_MATCH_CONFIRMED, {
		"match_id": match_id,
		"success": true,
		"ranked_result": outcome.get("ranked_result", {}),
	})
	_trace("recorded local bot match result for %s (winner_index=%d)" % [match_id, winner_index])

## Winner seat of a local bot match report: -1 for a draw and -2 when the
## reported winner is not one of the match's two seats.
func _local_bot_match_winner_index(payload: Dictionary, session_ids: Array) -> int:
	var winner_session_id := str(payload.get("winner_session_id", "")).strip_edges()
	if winner_session_id.is_empty():
		return -1
	var found_winner := session_ids.find(winner_session_id)
	return found_winner if found_winner >= 0 else -2


func _local_bot_match_loser_index(winner_index: int) -> int:
	return 1 - winner_index if winner_index >= 0 else -1

## The finished MatchSession for a local bot match, built from what the lobby
## knows about it: the assignment it made, or what it rebuilt for a result
## that arrived after the assignment was gone.
func _build_local_bot_match_session(entry: Dictionary) -> MatchSession:
	var match_session = MatchSessionScript.new(
		str(entry.get("match_id", "")),
		str(entry.get("room_id", "")),
		"127.0.0.1",
		0,
		[str(entry.get("human_session_id", "")), str(entry.get("bot_session_id", ""))] as Array[String],
		_duplicate_dictionary(entry.get("decks_by_session", {})),
		_duplicate_dictionary(entry.get("identity_by_session", {}))
	)
	match_session.is_ranked = bool(entry.get("is_ranked", false))
	match_session.configure_series_format(int(entry.get("best_of", 1)))
	match_session.mark_finished()
	return match_session

## Shared tail of every local bot match result, whether it arrived on time or
## through SUBMIT_OFFLINE_BOT_RESULTS: record it through the normal history
## pipeline, release the lobby's assignment, and compute the challenger's
## ranked result for the confirmation. `entry` is empty when the lobby no
## longer holds the assignment (it restarted, or the assignment expired).
func _commit_local_bot_match_result(
	session: Dictionary,
	match_id: String,
	entry: Dictionary,
	match_session,
	winner_index: int,
	loser_index: int,
	winner_god_name: String,
	loser_god_name: String,
	check_post_loss: bool = true
) -> Dictionary:
	_ensure_match_history_store()
	var record_result: Dictionary = match_history_store.record_completed_match(
		match_session,
		winner_index,
		loser_index,
		winner_god_name,
		loser_god_name
	)
	if not bool(record_result.get("success", false)):
		var record_message := str(record_result.get("message", "")).strip_edges()
		if record_message.is_empty():
			record_message = "Could not record the match result."
		return {"success": false, "message": record_message, "ranked_result": {}}
	_invalidate_ladder_cache()
	if check_post_loss and match_session.is_ranked and winner_index == 1:
		_serve_quarantined_after_ranked_loss(session, int(match_session.series_best_of))
	if not entry.is_empty():
		# The host reports through the lobby independently of its ENet result broadcast.
		_cleanup_local_bot_spectate_state(match_id, entry, LOCAL_BOT_MATCH_RESULT_RELAY_GRACE_SECONDS)
		_local_bot_matches_by_id.erase(match_id)
		var room_id := str(entry.get("room_id", ""))
		if not room_id.is_empty() and rooms_by_id.has(room_id):
			_close_room(room_id)
		call_deferred("_ensure_server_bot_seeks")
		_broadcast_room_lists()
	# The result screen wants a single player's ranked result dict. While the
	# history warms, omit it instead of blocking the lobby on the loader.
	var ranked_result := {}
	var recorded_entry: Dictionary = record_result.get("entry", {}) if record_result.get("entry", {}) is Dictionary else {}
	if not _is_dedicated_history_loading() and not recorded_entry.is_empty():
		ranked_result = _get_ranked_result_for_account(recorded_entry, str(session.get("account_id", "")).strip_edges())
	return {"success": true, "message": "", "ranked_result": ranked_result, "entry": recorded_entry}

## If a human Iron/Bronze challenger lost a rated match, serve them a
## quarantined bad bot on their next rated match, exactly once per loss. Skip
## while the history is still loading: the decision is persisted, so it must
## not come from a half-loaded store, and waiting here would freeze the lobby
## on the loader.
func _serve_quarantined_after_ranked_loss(session: Dictionary, best_of: int) -> void:
	if _is_dedicated_history_loading():
		return
	var loser_account_id := str(session.get("account_id", "")).strip_edges()
	if loser_account_id.is_empty():
		return
	var loser_progress: Dictionary = match_history_store.get_current_ranked_progress(loser_account_id, best_of)
	var loser_rank_name := str(loser_progress.get("rank_name", ""))
	if loser_rank_name.begins_with("Iron") or loser_rank_name.begins_with("Bronze"):
		match_history_store.set_serve_quarantined_next(loser_account_id, true)

## The one player's ranked result the result screen expects. Resolved by
## account rather than by seat, because a result recorded without the lobby's
## assignment has no session ids to match; falls back to seat 0, which local
## bot matches reserve for the challenger.
func _get_ranked_result_for_account(entry: Dictionary, account_id: String) -> Dictionary:
	var by_index: Dictionary = match_history_store.get_ranked_match_results(entry)
	if by_index.is_empty():
		return {}
	var player_index := 0
	if not account_id.is_empty():
		for raw_player_entry in entry.get("players", []):
			if raw_player_entry is Dictionary and str((raw_player_entry as Dictionary).get("account_id", "")) == account_id:
				player_index = int((raw_player_entry as Dictionary).get("player_index", 0))
				break
	var result = by_index.get(player_index, {})
	return (result as Dictionary).duplicate(true) if result is Dictionary else {}

## A snapshot of the ranked bot ladder around one player's rank, in the deck
## shape LOCAL_BOT_MATCH_ASSIGNED delivers, so a client whose lobby connection
## drops keeps offering rated bot seeks. Reads the pool as it stands and the
## player's cached progress; it never triggers a history replay.
func _handle_request_offline_bot_pack(peer_id: int) -> void:
	var session: Dictionary = _get_session_for_peer(peer_id)
	if session.is_empty():
		_send_error_to_peer(peer_id, "Join the lobby before requesting a bot pack.")
		return
	var account_id := str(session.get("account_id", "")).strip_edges()
	if account_id.is_empty():
		_send_error_to_peer(peer_id, "Sign in to an account to keep rated bots available.")
		return
	_send_to_peer(peer_id, LobbyProtocolScript.OFFLINE_BOT_PACK, _build_offline_bot_pack(session))


func _build_offline_bot_pack(session: Dictionary) -> Dictionary:
	_ensure_match_history_store()
	_ensure_server_bot_deck_factory()
	_ensure_deck_validator()
	var account_id := str(session.get("account_id", "")).strip_edges()
	var ranked_state: Dictionary = match_history_store.get_ranked_progress_state(account_id, 1)
	var ranked_bo3_state: Dictionary = match_history_store.get_ranked_progress_state(account_id, 3)
	if ranked_state.is_empty() or ranked_bo3_state.is_empty():
		# An account with no rated history yet still needs a starting state for
		# the client's previews.
		var season := RankedProgressionScript.season_for_time(Time.get_unix_time_from_system())
		if ranked_state.is_empty():
			RankedProgressionScript.advance_to_season(ranked_state, season)
		if ranked_bo3_state.is_empty():
			RankedProgressionScript.advance_to_season(ranked_bo3_state, season)
	var target_league := int(RankedProgressionScript.summarize_bot_stars(int(ranked_state.get("points", 0)))["league"])
	var first_league := maxi(0, target_league - LobbyProtocolScript.OFFLINE_BOT_PACK_LEAGUE_SPAN)
	var last_league := mini(RankedProgressionScript.DIVINE, target_league + LobbyProtocolScript.OFFLINE_BOT_PACK_LEAGUE_SPAN)
	var bots: Array = []
	for best_of in [1, 3]:
		var bot_pool := _bot_pool(best_of)
		var by_league: Dictionary = {}
		for candidate in bot_pool.get_matchmaking_candidates():
			var league := int(RankedProgressionScript.summarize_bot_stars(int(candidate.get("stars", 0)))["league"])
			if league < first_league or league > last_league:
				continue
			var bucket: Array = by_league.get_or_add(league, [])
			bucket.append(candidate)
		for league in range(first_league, last_league + 1):
			var bucket: Array = by_league.get(league, [])
			var picks := mini(OFFLINE_BOT_PACK_BOTS_PER_LEAGUE, bucket.size())
			for _pick in range(picks):
				var candidate: Dictionary = bucket[_bot_deck_rng.randi_range(0, bucket.size() - 1)]
				bucket.erase(candidate)
				var bot := _build_offline_pack_bot(bot_pool.get_deck_details(str(candidate.get("list_id", ""))), best_of)
				if not bot.is_empty():
					bots.append(bot)
	return {
		"issued_unix": int(Time.get_unix_time_from_system()),
		"account_id": account_id,
		"username": str(session.get("username", "")),
		"profile_id": str(session.get("profile_id", "")),
		"player_name": str(session.get("player_name", "Guest")),
		"rank_badge": _get_match_rank_badge(account_id, 1, -1),
		"target_league": target_league,
		"ranked_state": ranked_state,
		"ranked_bo3_state": ranked_bo3_state,
		"bots": bots,
	}

## One pack bot in the exact deck-submission shape a lobby-assigned local bot
## match receives, so the client launches both kinds of match the same way.
## Returns {} when the list no longer yields a legal deck.
func _build_offline_pack_bot(deck_details: Dictionary, best_of: int) -> Dictionary:
	var submission := _validate_server_bot_deck(deck_details)
	if submission.is_empty():
		return {}
	var list_id := str(submission.get("bot_list_id", submission.get("list_id", "")))
	var deck_name := str(submission.get("deck_name", ""))
	var bot_name := str(submission.get("bot_name", "")).strip_edges()
	if bot_name.is_empty():
		bot_name = deck_name
	var cards: Dictionary = _duplicate_dictionary(submission.get("cards", {}))
	var special_setup: Dictionary = _duplicate_dictionary(submission.get("special_setup", {}))
	var reinforcements: Dictionary = _duplicate_dictionary(submission.get("reinforcements", {}))
	return {
		"deck_name": deck_name,
		"deck_id": list_id,
		"cards": cards,
		"reinforcements": reinforcements,
		"special_setup": special_setup,
		"deck_hash": LobbyRoomScript.compute_deck_hash(deck_name, cards, special_setup, reinforcements),
		"validation": _duplicate_dictionary(submission.get("validation", {})),
		"is_purpose_deck": false,
		"bot_list_id": list_id,
		"bot_god_name": str(submission.get("bot_god_name", "")),
		"bot_stars": int(submission.get("stars", 0)),
		"bot_win_streak": int(submission.get("win_streak", 0)),
		"bot_name": bot_name,
		"owner_name": str(submission.get("owner_name", "")).strip_edges(),
		"is_community_bot": bool(submission.get("is_community_bot", false)),
		"god_name": str(submission.get("god_name", "")),
		"stars": int(submission.get("stars", 0)),
		"best_of": 3 if int(best_of) == 3 else 1,
	}

# Deferred results the lobby has never seen are limited per account per day.
# In-memory on purpose: a lobby restart forgiving a few results is fine, and
# this path must not add another history-backed store.
var _offline_bot_result_counts_by_account: Dictionary = {}

func _handle_offline_bot_match_results(peer_id: int, payload: Dictionary) -> void:
	var session: Dictionary = _get_session_for_peer(peer_id)
	if session.is_empty():
		_send_error_to_peer(peer_id, "Sign in before reporting match results.")
		return
	var account_id := str(session.get("account_id", "")).strip_edges()
	if account_id.is_empty():
		_send_error_to_peer(peer_id, "Rated results can only be submitted from an account.")
		return
	_ensure_match_history_store()
	# Record the whole batch before reading anything back, and make the one
	# history read that notices a loss once for the batch: every read after a
	# write rescans the results directory, which must not happen per result
	# just as the lobby becomes ready after a restart.
	var outcomes: Array = []
	for raw_result in payload.get("results", []):
		outcomes.append(_record_deferred_bot_match_result(session, raw_result))
	var recorded := 0
	var post_loss_best_of := 0
	var confirmed: Array = []
	for outcome_variant in outcomes:
		var outcome: Dictionary = outcome_variant
		if bool(outcome.get("success", false)):
			recorded += 1
			if bool(outcome.get("ranked_loss", false)):
				post_loss_best_of = int(outcome.get("best_of", 1))
			outcome["ranked_result"] = _get_ranked_result_for_account(_duplicate_dictionary(outcome.get("entry", {})), account_id)
		outcome.erase("entry")
		outcome.erase("ranked_loss")
		outcome.erase("best_of")
		confirmed.append(outcome)
	if post_loss_best_of > 0:
		_serve_quarantined_after_ranked_loss(session, post_loss_best_of)
	_send_to_peer(peer_id, LobbyProtocolScript.OFFLINE_BOT_RESULTS_CONFIRMED, {"results": confirmed})
	_trace("deferred local bot match results: %d recorded, %d rejected" % [recorded, confirmed.size() - recorded])

## Resolve one deferred result, in order of decreasing trust. An assignment
## this lobby still holds is a normal report that arrived late. A match
## already in history means the report landed and only the confirmation was
## lost, so it is answered rather than recorded twice. Anything else is
## recorded from what the client kept, within the offline limits.
func _record_deferred_bot_match_result(session: Dictionary, raw_result: Variant) -> Dictionary:
	var outcome := {"match_id": "", "success": false, "message": "", "retry": false, "entry": {}}
	if not raw_result is Dictionary:
		outcome["message"] = "Invalid match result."
		return outcome
	var result: Dictionary = raw_result
	var match_id := str(result.get("match_id", "")).strip_edges()
	var account_id := str(session.get("account_id", "")).strip_edges()
	var winner_god_name := str(result.get("winner_god_name", "")).strip_edges()
	var loser_god_name := str(result.get("loser_god_name", "")).strip_edges()
	outcome["match_id"] = match_id
	if match_id.is_empty():
		outcome["message"] = "Invalid match id."
		return outcome
	var entry_variant = _local_bot_matches_by_id.get(match_id, null)
	if entry_variant is Dictionary:
		var entry: Dictionary = entry_variant
		if not _session_owns_local_bot_match(session, entry):
			outcome["message"] = "Only the challenger may report this match result."
			return outcome
		if bool(entry.get("reported", false)):
			outcome["message"] = "This match result was already reported."
			return outcome
		var winner_index := _local_bot_match_winner_index(result, [str(entry.get("human_session_id", "")), str(entry.get("bot_session_id", ""))])
		if winner_index == -2:
			outcome["message"] = "Invalid match winner session."
			return outcome
		entry["reported"] = true
		var committed := _commit_local_bot_match_result(
			session,
			match_id,
			entry,
			_build_local_bot_match_session(entry),
			winner_index,
			_local_bot_match_loser_index(winner_index),
			winner_god_name,
			loser_god_name,
			false
		)
		if not bool(committed.get("success", false)):
			entry["reported"] = false
		outcome["success"] = bool(committed.get("success", false))
		outcome["message"] = str(committed.get("message", ""))
		outcome["entry"] = _duplicate_dictionary(committed.get("entry", {}))
		outcome["ranked_loss"] = bool(entry.get("is_ranked", false)) and winner_index == 1
		outcome["best_of"] = int(entry.get("best_of", 1))
		return outcome
	# Settled by the one file named after this match id, never by a scan.
	var existing: Dictionary = match_history_store.get_recorded_match_entry(match_id)
	if not existing.is_empty():
		if not _match_entry_belongs_to_account(existing, account_id):
			outcome["message"] = "That match belongs to a different account."
			return outcome
		outcome["success"] = true
		outcome["entry"] = existing
		return outcome
	return _record_unassigned_bot_match_result(session, result, winner_god_name, loser_god_name)

## The report may come back on a fresh session after a reconnect, so the
## challenger is matched by account as well as by the original session.
func _session_owns_local_bot_match(session: Dictionary, entry: Dictionary) -> bool:
	var entry_human_session_id := str(entry.get("human_session_id", ""))
	if entry_human_session_id == str(session.get("session_id", "")):
		return true
	var account_id := str(session.get("account_id", "")).strip_edges()
	if account_id.is_empty():
		return false
	var identities: Dictionary = entry.get("identity_by_session", {}) if entry.get("identity_by_session", {}) is Dictionary else {}
	var human_identity: Dictionary = identities.get(entry_human_session_id, {}) if identities.get(entry_human_session_id, {}) is Dictionary else {}
	return str(human_identity.get("account_id", "")) == account_id


func _match_entry_belongs_to_account(entry: Dictionary, account_id: String) -> bool:
	if account_id.is_empty():
		return false
	for raw_player_entry in entry.get("players", []):
		if raw_player_entry is Dictionary and str((raw_player_entry as Dictionary).get("account_id", "")) == account_id:
			return true
	return false

## Record a result the lobby has no assignment for: it restarted (every
## managed update drops the in-memory assignments), the assignment expired,
## or the match came from the client's bot pack. Everything recorded is
## rebuilt here from the signed-in session and the lobby's own stores; the
## client supplies only the outcome, its deck, and which bot it faced.
func _record_unassigned_bot_match_result(
	session: Dictionary,
	result: Dictionary,
	winner_god_name: String,
	loser_god_name: String
) -> Dictionary:
	var match_id := str(result.get("match_id", "")).strip_edges()
	var account_id := str(session.get("account_id", "")).strip_edges()
	var outcome := {"match_id": match_id, "success": false, "message": "", "retry": false, "entry": {}}
	var now_unix := int(Time.get_unix_time_from_system())
	var played_unix := int(result.get("played_unix", 0))
	if played_unix <= now_unix - LobbyProtocolScript.OFFLINE_BOT_RESULT_MAX_AGE_SECONDS \
			or played_unix > now_unix + LobbyProtocolScript.OFFLINE_BOT_RESULT_MAX_CLOCK_SKEW_SECONDS:
		outcome["message"] = "That match is too old to record."
		return outcome
	var human_result := str(result.get("human_result", "")).strip_edges().to_lower()
	if not human_result in LobbyProtocolScript.OFFLINE_BOT_HUMAN_RESULTS:
		outcome["message"] = "Invalid match outcome."
		return outcome
	var best_of := 3 if int(result.get("best_of", 1)) == 3 else 1
	var human_deck := _build_deferred_human_deck(account_id, result.get("human_deck", {}))
	if human_deck.is_empty():
		outcome["message"] = "The deck from that match is not a legal deck."
		return outcome
	if not _try_consume_offline_bot_result_budget(account_id, now_unix):
		outcome["message"] = "The rest of your saved matches will be submitted tomorrow."
		outcome["retry"] = true
		# The lobby's clock decides when its day rolls over, not the client's.
		outcome["retry_after_unix"] = _offline_bot_budget_resets_unix(now_unix)
		return outcome
	var bot_list_id := str(result.get("bot_list_id", "")).strip_edges()
	var bot_name := str(result.get("bot_name", "")).strip_edges()
	var bot_stars := int(result.get("bot_stars", 0))
	var human_session_id := "%shuman_%s" % [LobbyProtocolScript.OFFLINE_BOT_MATCH_ID_PREFIX, account_id]
	var bot_session_id := "%s%sbot_%s" % [
		BOT_SESSION_PREFIX, LobbyProtocolScript.OFFLINE_BOT_MATCH_ID_PREFIX,
		bot_list_id if not bot_list_id.is_empty() else "unknown",
	]
	# Only a bot still on the ladder gets its record updated. A result against
	# a list the pool has retired since must not bring it back.
	var bot_deck := {"deck_name": bot_name, "deck_id": bot_list_id, "cards": {}, "bot_stars": bot_stars}
	if not bot_list_id.is_empty():
		var bot := _build_offline_pack_bot(_bot_pool(best_of).get_deck_details(bot_list_id), best_of)
		if not bot.is_empty():
			bot_deck = bot
			bot_name = str(bot.get("bot_name", bot_name))
	if bot_name.is_empty():
		bot_name = "Bot"
	var winner_index := -1
	var loser_index := -1
	if human_result == "win":
		winner_index = 0
		loser_index = 1
	elif human_result == "loss":
		winner_index = 1
		loser_index = 0
	var entry := {
		"match_id": match_id,
		"room_id": "",
		"human_session_id": human_session_id,
		"bot_session_id": bot_session_id,
		"decks_by_session": {human_session_id: human_deck, bot_session_id: bot_deck},
		"identity_by_session": {
			human_session_id: {
				"profile_id": str(session.get("profile_id", "")),
				"account_id": account_id,
				"username": str(session.get("username", "")),
				"player_name": str(session.get("player_name", "Guest")),
				"is_bot": false,
				"bot_type": "",
				"rank_badge": _get_match_rank_badge(account_id, best_of, -1),
			},
			bot_session_id: {
				"profile_id": "",
				"account_id": "",
				"username": bot_name,
				"player_name": bot_name,
				"is_bot": true,
				"bot_type": SERVER_BOT_TYPE_FUZZ,
				"rank_badge": {"rank_name": str(RankedProgressionScript.summarize_bot_stars(bot_stars)["name"])},
			},
		},
		"is_ranked": bool(result.get("is_ranked", true)),
		"best_of": best_of,
	}
	var committed := _commit_local_bot_match_result(
		session,
		match_id,
		{},
		_build_local_bot_match_session(entry),
		winner_index,
		loser_index,
		winner_god_name,
		loser_god_name,
		false
	)
	if not bool(committed.get("success", false)):
		_restore_offline_bot_result_budget(account_id)
	outcome["success"] = bool(committed.get("success", false))
	outcome["message"] = str(committed.get("message", ""))
	outcome["entry"] = _duplicate_dictionary(committed.get("entry", {}))
	outcome["ranked_loss"] = bool(entry.get("is_ranked", false)) and winner_index == 1
	outcome["best_of"] = best_of
	return outcome

## The challenger's deck for a result the lobby has no assignment for, in the
## shape a room submission stores. A deck saved on the account is taken from
## the server's copy, exactly as a live seek would; anything else is the
## deck the client kept, validated here. Returns {} for an illegal deck, whose
## results are never recorded.
func _build_deferred_human_deck(account_id: String, raw_deck: Variant) -> Dictionary:
	if not raw_deck is Dictionary:
		return {}
	var deck: Dictionary = raw_deck
	var deck_id := str(deck.get("deck_id", "")).strip_edges()
	if not account_id.is_empty() and not deck_id.is_empty():
		var resolved := _resolve_account_deck_submission(account_id, deck_id, false)
		if bool(resolved.get("found", false)):
			if not bool(resolved.get("valid", false)):
				return {}
			var saved_deck: Dictionary = resolved.get("deck", {}) if resolved.get("deck", {}) is Dictionary else {}
			return saved_deck.duplicate(true) if not saved_deck.is_empty() else {}
	var cards = deck.get("cards", {})
	if not cards is Dictionary or (cards as Dictionary).is_empty():
		return {}
	_ensure_deck_validator()
	if deck_validator == null:
		return {}
	var special_setup: Dictionary = _duplicate_dictionary(deck.get("special_setup", {}))
	var reinforcements: Dictionary = _duplicate_dictionary(deck.get("reinforcements", {}))
	var validation: Dictionary = deck_validator.validate_deck((cards as Dictionary).duplicate(true), special_setup, reinforcements)
	if not bool(validation.get("is_valid", false)):
		return {}
	var validation_cards := _duplicate_dictionary(validation.get("cards", {}))
	if validation_cards.is_empty():
		return {}
	var deck_name := str(deck.get("deck_name", "")).strip_edges()
	return {
		"deck_name": deck_name,
		"deck_id": deck_id,
		"cards": validation_cards,
		"special_setup": _duplicate_dictionary(validation.get("special_setup", special_setup)),
		"reinforcements": _duplicate_dictionary(validation.get("reinforcements", reinforcements)),
		"validation": validation.duplicate(true),
		"is_purpose_deck": false,
		"deck_hash": LobbyRoomScript.compute_deck_hash(deck_name, validation_cards, special_setup, reinforcements),
	}

func _try_consume_offline_bot_result_budget(account_id: String, now_unix: int) -> bool:
	var day := _offline_bot_budget_day(now_unix)
	var counts_variant = _offline_bot_result_counts_by_account.get(account_id, {})
	var counts: Dictionary = counts_variant if counts_variant is Dictionary else {"day": day, "count": 0}
	if int(counts.get("day", -1)) != day:
		counts = {"day": day, "count": 0}
	_offline_bot_result_counts_by_account[account_id] = counts
	if int(counts.get("count", 0)) >= LobbyProtocolScript.OFFLINE_BOT_RESULTS_PER_DAY:
		return false
	counts["count"] = int(counts.get("count", 0)) + 1
	return true


static func _offline_bot_budget_day(now_unix: int) -> int:
	@warning_ignore("integer_division")
	return now_unix / 86400


## When the daily budget resets, on the lobby's clock. The budget counts UTC
## days; the margin covers the reply's trip back to the client.
static func _offline_bot_budget_resets_unix(now_unix: int) -> int:
	return (_offline_bot_budget_day(now_unix) + 1) * 86400 + 60


func _restore_offline_bot_result_budget(account_id: String) -> void:
	var counts_variant = _offline_bot_result_counts_by_account.get(account_id, {})
	if counts_variant is Dictionary:
		(counts_variant as Dictionary)["count"] = maxi(0, int((counts_variant as Dictionary).get("count", 0)) - 1)

## A room waiting on its challenger's client must not hold the bot list and
## seek slots forever if the client quit or crashed without reporting.
func _expire_stale_local_bot_matches() -> void:
	if _local_bot_matches_by_id.is_empty():
		return
	var now_unix := int(Time.get_unix_time_from_system())
	var expired_ids: Array[String] = []
	for match_id_variant in _local_bot_matches_by_id.keys():
		var match_id := str(match_id_variant)
		var entry: Dictionary = _local_bot_matches_by_id[match_id]
		if now_unix - int(entry.get("assigned_unix", 0)) >= LOCAL_BOT_MATCH_RESULT_TIMEOUT_SECONDS:
			expired_ids.append(match_id)
	for match_id in expired_ids:
		var entry: Dictionary = _local_bot_matches_by_id[match_id]
		_cleanup_local_bot_spectate_state(match_id, entry)
		_local_bot_matches_by_id.erase(match_id)
		var room_id := str(entry.get("room_id", ""))
		if not room_id.is_empty() and rooms_by_id.has(room_id):
			_close_room(room_id)
	if not expired_ids.is_empty():
		call_deferred("_ensure_server_bot_seeks")
		_broadcast_room_lists()

func _get_tournament_rank_badges(tournament: Tournament) -> Dictionary:
	_ensure_account_store()
	_ensure_match_history_store()
	var badges: Dictionary = {}
	for entrant in tournament.entrants:
		var deck: Dictionary = entrant.get("deck", {})
		var bot_stars := int(deck.get("bot_stars", 0)) if entrant.get("kind") == "bot" else -1
		var badge := _get_match_rank_badge(str(entrant.get("account_id", "")), tournament.best_of, bot_stars)
		if not badge.is_empty():
			badges[str(entrant.get("entrant_id", ""))] = badge
	return badges


func _get_match_rank_badge(account_id: String, best_of: int, bot_stars: int) -> Dictionary:
	if bot_stars >= 0:
		var rank := RankedProgressionScript.summarize_bot_stars(bot_stars)
		return {"rank_name": rank["name"]}
	if account_id.is_empty() or match_history_store == null:
		return {}
	if _is_history_warming():
		return {}
	var progress: Dictionary = match_history_store.get_current_ranked_progress(account_id, best_of)
	var rank_name := str(progress.get("rank_name", ""))
	return {"rank_name": rank_name, "portrait": _get_public_rank_portrait(account_id, rank_name)}

func _get_public_rank_portrait(account_id: String, rank_name: String) -> Dictionary:
	if account_store == null:
		return {}
	var league := RankBadgeCatalog.league_for_rank(rank_name)
	var saved := RankBadgeCatalog.validate_portrait(league, account_store.get_rank_badge(account_id, league))
	if not saved.is_empty():
		return saved
	if league == RankedProgressionScript.DIVINE:
		var default_god := _get_most_played_ranked_god(account_id)
		var default_portrait := RankBadgeCatalog.validate_portrait(league, {"card": default_god})
		if not default_portrait.is_empty():
			return default_portrait
	return {}

func _get_most_played_ranked_god(account_id: String) -> String:
	if account_id.is_empty() or match_history_store == null:
		return "Freyja"
	var totals := {}
	for best_of in [1, 3]:
		var records: Array = match_history_store.get_ranked_god_records(account_id, best_of)
		for record in records:
			if not (record is Dictionary):
				continue
			var god_name := str((record as Dictionary).get("god_name", "")).strip_edges()
			if god_name.is_empty():
				continue
			totals[god_name] = int(totals.get(god_name, 0)) + int((record as Dictionary).get("games", 0))
	if totals.is_empty():
		return "Freyja"
	var best_god := ""
	var best_games := -1
	for god_name in totals.keys():
		var games := int(totals[god_name])
		if games > best_games or (games == best_games and (best_god.is_empty() or str(god_name) < best_god)):
			best_games = games
			best_god = str(god_name)
	return best_god if not best_god.is_empty() else "Freyja"

## Finalize a (non-player-host) match: emit room updates, then either poll the
## dedicated subprocess for readiness or send both assignments immediately.
func _finalize_match_assignment(room: LobbyRoom, match_session) -> void:
	if match_session == null:
		var error_message := str(match_supervisor.last_create_match_error).strip_edges()
		if error_message.is_empty():
			error_message = "Failed to launch the match server."
		for session_id in room.members:
			_send_error_to_session(session_id, error_message)
		return
	room.status = LobbyRoomScript.STATUS_IN_MATCH
	room.assigned_match_id = match_session.match_id
	if room.is_bot_self_play:
		call_deferred("_poll_dedicated_match_assignment_ready", room.room_id, match_session.match_id, 0.0)
		return
	_emit_room_updates(room)
	if match_session.is_dedicated_headless():
		_trace("waiting for dedicated match %s to become ready for room %s" % [match_session.match_id, room.room_id])
		if _room_has_server_bot(room):
			call_deferred("_ensure_server_bot_seeks")
		call_deferred("_poll_dedicated_match_assignment_ready", room.room_id, match_session.match_id, 0.0)
		return
	_send_match_assignments_to_room(room, match_session)
	if _room_has_server_bot(room):
		call_deferred("_ensure_server_bot_seeks")

# --- Player-hosted (listen-server) match assignment ---------------------------

const PLAYER_HOST_READY_POLL_SECONDS := 0.4
const PLAYER_HOST_READY_TIMEOUT_SECONDS := 12.0
const PLAYER_HOST_PROBE_TIMEOUT_SECONDS := 4.0
const PLAYER_HOST_FALLBACK_MESSAGE := "Hosted match unavailable — using dedicated server."

## Player-host is attempted only for unranked rooms whose creator is a human,
## connected, and has reported a viable UPnP endpoint. Bots never host.
func _should_try_player_host(room: LobbyRoom) -> bool:
	if room == null:
		return false
	# Tournament results must come from dedicated authority, even for an
	# unranked human-vs-bot pairing. Player hosts would strip the launch
	# config and leave the bracket without an authoritative result file.
	if not str(room.tournament_id).strip_edges().is_empty():
		return false
	# Public TLS routing targets dedicated matches, not a player's UDP listener.
	if match_supervisor != null and not match_supervisor.public_websocket_url.is_empty():
		return false
	if room.is_ranked:
		return false
	var host_session_id := str(room.host_session_id).strip_edges()
	if host_session_id.is_empty() or not room.members.has(host_session_id):
		return false
	var host_session: Dictionary = sessions_by_id.get(host_session_id, {})
	if host_session.is_empty():
		return false
	if bool(host_session.get("is_bot", false)):
		return false
	if not bool(host_session.get("connected", false)):
		return false
	if not bool(host_session.get("host_viable", false)):
		return false
	if int(host_session.get("host_reachable_port", 0)) <= 0:
		return false
	return true

## Create a player-host MatchSession, assign the host (so it binds), then poll
## reachability before assigning the opponent. On any failure, abandon the
## player-host session and fall back to the dedicated/in-process path.
func _begin_player_host_assignment(
	room: LobbyRoom,
	player_decks_by_session: Dictionary,
	player_identity_by_session: Dictionary,
	spectator_visibility: Dictionary
) -> void:
	_ensure_match_supervisor()
	if match_supervisor == null:
		_send_error_to_session(room.host_session_id, "Match supervisor is unavailable.")
		return
	var host_session_id := str(room.host_session_id).strip_edges()
	var host_session: Dictionary = sessions_by_id.get(host_session_id, {})
	var reachable_ip := str(host_session.get("host_reachable_ip", "")).strip_edges()
	var reachable_port := int(host_session.get("host_reachable_port", 0))
	var bind_port := int(host_session.get("host_bind_port", reachable_port))
	var tournament_context := {
		"tournament_id": str(room.tournament_id).strip_edges(),
		"tournament_match_key": str(room.tournament_match_key).strip_edges(),
		"tournament_round_label": str(room.tournament_round_label).strip_edges(),
	}
	var match_session = match_supervisor.create_match(
		room.room_id,
		room.members,
		player_decks_by_session,
		player_identity_by_session,
		spectator_visibility,
		room.is_ranked,
		room.best_of,
		host_session_id,
		reachable_ip,
		reachable_port,
		bind_port,
		tournament_context
	)
	if match_session == null or not match_session.is_player_host():
		# Supervisor declined the player-host path; fall back immediately.
		_finalize_match_assignment(room, match_session)
		return
	room.status = LobbyRoomScript.STATUS_IN_MATCH
	room.assigned_match_id = match_session.match_id
	_emit_room_updates(room)
	_trace("player-host match %s created for room %s host=%s endpoint=%s:%d" % [
		match_session.match_id, room.room_id, host_session_id, reachable_ip, reachable_port
	])
	# Send the host its assignment first so it binds the local port and starts
	# accepting the opponent's connection. The opponent is assigned only after
	# the lobby confirms the host endpoint is reachable.
	_send_match_assignment_to_session(room, match_session, host_session_id)
	if _room_has_server_bot(room):
		call_deferred("_ensure_server_bot_seeks")
	call_deferred(
		"_poll_player_host_assignment_ready",
		str(room.room_id),
		str(match_session.match_id),
		0.0
	)

## Wait briefly for the host to bind, verify the host endpoint is reachable via
## a short ENet probe, then assign the opponent. On timeout/failure, abandon and
## fall back to the dedicated/in-process path for both players.
func _poll_player_host_assignment_ready(room_id: String, match_id: String, elapsed_seconds: float) -> void:
	var resolved_room_id := room_id.strip_edges().to_upper()
	var resolved_match_id := match_id.strip_edges()
	if resolved_room_id.is_empty() or not rooms_by_id.has(resolved_room_id):
		return
	var room: LobbyRoom = rooms_by_id[resolved_room_id]
	if room == null or str(room.assigned_match_id).strip_edges() != resolved_match_id:
		return
	if match_supervisor == null:
		_fallback_player_host_to_dedicated(room, "Match supervisor is unavailable.")
		return
	var match_session = match_supervisor.get_match(resolved_match_id)
	if match_session == null or not match_session.is_player_host():
		return
	var reachable := await _probe_player_host_reachable(
		str(match_session.host_reachable_ip),
		int(match_session.host_reachable_port)
	)
	if reachable:
		_send_match_assignment_to_session(room, match_session, _opponent_session_id(room, match_session))
		return
	if elapsed_seconds >= PLAYER_HOST_READY_TIMEOUT_SECONDS:
		_fallback_player_host_to_dedicated(room, "The host endpoint was not reachable.")
		return
	var tree := get_tree()
	if tree == null:
		_fallback_player_host_to_dedicated(room, "Match readiness could not be checked.")
		return
	var timer := tree.create_timer(PLAYER_HOST_READY_POLL_SECONDS)
	await timer.timeout
	_poll_player_host_assignment_ready(resolved_room_id, resolved_match_id, elapsed_seconds + PLAYER_HOST_READY_POLL_SECONDS)

## Open a throwaway ENet client to the host's advertised endpoint and report
## whether it completes the ENet handshake within a short window. This is a true
## reachability proof for the UDP transport the match actually uses. The probe
## never sends a match_join_requested, so the host treats it as a transient peer
## and does not assign it a player slot; closing it cleans up cleanly.
func _probe_player_host_reachable(host_ip: String, host_port: int) -> bool:
	var resolved_ip := host_ip.strip_edges()
	if resolved_ip.is_empty() or host_port <= 0:
		return false
	var probe_peer := ENetMultiplayerPeer.new()
	if probe_peer.create_client(resolved_ip, host_port) != OK:
		return false
	var connected := false
	var tree := get_tree()
	if tree == null:
		probe_peer.close()
		return false
	var deadline_msec := Time.get_ticks_msec() + int(PLAYER_HOST_PROBE_TIMEOUT_SECONDS * 1000.0)
	while Time.get_ticks_msec() < deadline_msec:
		await tree.process_frame
		probe_peer.poll()
		var status := probe_peer.get_connection_status()
		if status == MultiplayerPeer.CONNECTION_CONNECTED:
			connected = true
			break
		if status == MultiplayerPeer.CONNECTION_DISCONNECTED:
			break
	probe_peer.close()
	return connected

func _opponent_session_id(room: LobbyRoom, match_session) -> String:
	for session_id in room.members:
		var resolved := str(session_id).strip_edges()
		if resolved != str(match_session.host_session_id).strip_edges():
			return resolved
	return ""

func _send_match_assignment_to_session(room: LobbyRoom, match_session, session_id: String) -> void:
	if room == null or match_session == null:
		return
	var resolved_session_id := str(session_id).strip_edges()
	if resolved_session_id.is_empty():
		return
	var match_info: Dictionary = match_session.to_match_info(resolved_session_id)
	_send_to_session(resolved_session_id, LobbyProtocolScript.MATCH_ASSIGNED, match_info)
	if resolved_session_id == local_session_id:
		call_deferred("_emit_local_match_assigned", match_info.duplicate(true))

## Abandon a player-host attempt and reassign the room on the dedicated/in-process
## path so both players still get a match. The host client tears down its bind
## when it receives the replacement assignment (its match_info no longer carries
## is_match_host).
func _fallback_player_host_to_dedicated(room: LobbyRoom, reason: String) -> void:
	if room == null:
		return
	var match_id := str(room.assigned_match_id).strip_edges()
	_trace("player-host fallback for room %s match %s: %s" % [room.room_id, match_id, reason])
	if not match_id.is_empty() and match_supervisor != null and match_supervisor.get_match(match_id) != null:
		match_supervisor.close_match(match_id, MatchSessionScript.STATUS_ABANDONED, false)
	room.assigned_match_id = ""
	room.status = LobbyRoomScript.STATUS_READY if room.can_start() else LobbyRoomScript.STATUS_WAITING
	_emit_room_updates(room)
	for session_id in room.members:
		_send_error_to_session(session_id, PLAYER_HOST_FALLBACK_MESSAGE)
	# Brief pause so clients can tear down the host bind before reconnecting.
	var tree := get_tree()
	if tree != null:
		await tree.create_timer(1.0).timeout
	if not is_inside_tree() or not rooms_by_id.has(str(room.room_id)):
		return
	if room.status == LobbyRoomScript.STATUS_IN_MATCH:
		return  # Another assignment path already took over.
	_assign_match(room)


func _send_match_assignments_to_room(room: LobbyRoom, match_session) -> void:
	if room == null or match_session == null:
		return
	_trace("sending match assignments for %s room %s" % [str(match_session.match_id), str(room.room_id)])
	var local_match_info: Dictionary = {}
	for session_id in room.members:
		var match_info: Dictionary = match_session.to_match_info(session_id)
		_send_to_session(session_id, LobbyProtocolScript.MATCH_ASSIGNED, match_info)
		if session_id == local_session_id:
			local_match_info = match_info.duplicate(true)
	if not local_match_info.is_empty():
		call_deferred("_emit_local_match_assigned", local_match_info)

func _poll_dedicated_match_assignment_ready(room_id: String, match_id: String, elapsed_seconds: float) -> void:
	var resolved_room_id := room_id.strip_edges().to_upper()
	var resolved_match_id := match_id.strip_edges()
	if resolved_room_id.is_empty() or resolved_match_id.is_empty():
		return
	if not rooms_by_id.has(resolved_room_id):
		return
	var room: LobbyRoom = rooms_by_id[resolved_room_id]
	if room == null \
			or room.status != LobbyRoomScript.STATUS_IN_MATCH \
			or str(room.assigned_match_id).strip_edges() != resolved_match_id:
		return
	if match_supervisor == null:
		_fail_dedicated_match_assignment(room, "Match supervisor is unavailable.")
		return

	var match_session = match_supervisor.get_match(resolved_match_id)
	if match_session == null:
		_fail_dedicated_match_assignment(room, "Match server is no longer available.")
		return
	if match_supervisor.is_match_ready_for_clients(resolved_match_id):
		if room.is_bot_self_play:
			_broadcast_room_lists()
		else:
			_send_match_assignments_to_room(room, match_session)
		return

	var failure_reason := str(match_supervisor.get_match_startup_failure_reason(resolved_match_id)).strip_edges()
	if not failure_reason.is_empty():
		_fail_dedicated_match_assignment(room, failure_reason)
		return
	if elapsed_seconds >= DEDICATED_MATCH_ASSIGNMENT_TIMEOUT_SECONDS:
		_fail_dedicated_match_assignment(room, "Match server did not become available in time.")
		return

	var tree := get_tree()
	if tree == null:
		_fail_dedicated_match_assignment(room, "Match server readiness could not be checked.")
		return
	var timer := tree.create_timer(DEDICATED_MATCH_ASSIGNMENT_POLL_SECONDS)
	timer.timeout.connect(
		Callable(self, "_poll_dedicated_match_assignment_ready").bind(
			resolved_room_id,
			resolved_match_id,
			elapsed_seconds + DEDICATED_MATCH_ASSIGNMENT_POLL_SECONDS
		)
	)

func _fail_dedicated_match_assignment(room: LobbyRoom, message: String) -> void:
	if room == null:
		return
	var room_id := str(room.room_id).strip_edges()
	var match_id := str(room.assigned_match_id).strip_edges()
	_trace("dedicated match assignment failed for %s room %s: %s" % [match_id, room_id, message])
	if not str(room.tournament_id).strip_edges().is_empty() and tournament_runner != null:
		tournament_runner.on_match_launch_failed(room, message)
	if room.is_bot_self_play and match_supervisor != null:
		match_supervisor.close_match(match_id, MatchSessionScript.STATUS_ABANDONED, true, message)
		return
	if not room_id.is_empty() and rooms_by_id.has(room_id):
		_close_room(room_id, message)
		_broadcast_room_lists()
	if not match_id.is_empty() and match_supervisor != null and match_supervisor.get_match(match_id) != null:
		match_supervisor.close_match(match_id, MatchSessionScript.STATUS_ABANDONED, true)

func _try_assign_match(room: LobbyRoom) -> void:
	if room == null or room.status == LobbyRoomScript.STATUS_IN_MATCH or not room.can_start():
		return
	# Tournament pairings are launched only by TournamentRunner's assignment
	# queue. Generic ready/deck/reconnect handlers must not start the match,
	# otherwise the bracket misses the authoritative server_match_id.
	if not str(room.tournament_id).strip_edges().is_empty():
		return
	if not _room_has_all_members_connected(room):
		return
	_assign_match(room)

func _room_has_connected_member(room: LobbyRoom) -> bool:
	if room == null:
		return false
	for session_id in room.members:
		var session: Dictionary = sessions_by_id.get(session_id, {})
		if bool(session.get("connected", false)):
			return true
	return false

func _room_has_all_members_connected(room: LobbyRoom) -> bool:
	if room == null or room.members.is_empty():
		return false
	for session_id in room.members:
		var session: Dictionary = sessions_by_id.get(session_id, {})
		if session.is_empty() or not bool(session.get("connected", false)):
			return false
	return true

func _build_spectator_visibility_by_session(player_session_ids: Array) -> Dictionary:
	var visibility_by_session: Dictionary = {}
	for session_id_variant in sessions_by_id.keys():
		var observer_session_id := str(session_id_variant).strip_edges()
		if observer_session_id.is_empty():
			continue
		visibility_by_session[observer_session_id] = _get_friend_visible_player_indices(
			observer_session_id,
			player_session_ids
		)
	return visibility_by_session

func _get_friend_visible_player_indices(observer_session_id: String, player_session_ids: Array) -> Array[int]:
	var visible_player_indices: Array[int] = []
	var observer_session: Dictionary = sessions_by_id.get(observer_session_id, {})
	var observer_account_id := str(observer_session.get("account_id", "")).strip_edges()
	if observer_account_id.is_empty():
		return visible_player_indices
	_ensure_friend_store()
	_ensure_profile_store()
	if friend_store == null or profile_store == null:
		return visible_player_indices
	for player_index in range(player_session_ids.size()):
		var player_session_id := str(player_session_ids[player_index]).strip_edges()
		var player_session: Dictionary = sessions_by_id.get(player_session_id, {})
		var player_account_id := str(player_session.get("account_id", "")).strip_edges()
		if player_account_id.is_empty():
			continue
		if not friend_store.are_friends(observer_account_id, player_account_id):
			continue
		if not profile_store.get_allow_friend_observers_to_see_cards_for_account(player_account_id):
			continue
		visible_player_indices.append(player_index)
	return visible_player_indices

func _get_allow_friend_observers_to_see_cards(session: Dictionary) -> bool:
	var account_id := str(session.get("account_id", "")).strip_edges()
	if account_id.is_empty():
		return true
	_ensure_profile_store()
	if profile_store == null:
		return true
	return profile_store.get_allow_friend_observers_to_see_cards_for_account(account_id)

func _emit_room_updates(room: LobbyRoom) -> void:
	_broadcast_room_snapshot(room)
	_broadcast_room_lists()

## Resolve one saved account deck into the same submission shape used by room
## selection and tournament registration. `found` is false only when the deck
## could not be loaded; an illegal deck is still `found` with `valid=false` so
## the normal room UI can display the validator error.
func _resolve_account_deck_submission(account_id: String, deck_id: String, mark_preferred: bool = true) -> Dictionary:
	var resolved_account_id := account_id.strip_edges()
	var resolved_deck_id := deck_id.strip_edges()
	if resolved_account_id.is_empty():
		return {"found": false, "valid": false, "message": "Sign in to choose a saved deck.", "deck": {}}
	_ensure_deck_store()
	_ensure_profile_store()
	_ensure_deck_validator()
	if deck_store == null or deck_validator == null:
		return {"found": false, "valid": false, "message": "Deck storage is unavailable.", "deck": {}}
	if resolved_deck_id.is_empty():
		return {"found": false, "valid": false, "message": "Choose one of your saved decks.", "deck": {}}
	var saved_deck: Dictionary = deck_store.get_deck(resolved_account_id, resolved_deck_id)
	if saved_deck.is_empty():
		return {"found": false, "valid": false, "message": "That saved deck was not found on the server.", "deck": {}}
	var saved_cards = saved_deck.get("cards", {})
	if not (saved_cards is Dictionary):
		return {"found": false, "valid": false, "message": "That saved deck is missing its cards.", "deck": {}}
	var deck_name := str(saved_deck.get("name", "")).strip_edges()
	var cards := (saved_cards as Dictionary).duplicate(true)
	var reinforcements: Dictionary = {}
	var special_setup: Dictionary = {}
	var saved_reinforcements = saved_deck.get("reinforcements", {})
	if saved_reinforcements is Dictionary:
		reinforcements = (saved_reinforcements as Dictionary).duplicate(true)
	var saved_special_setup = saved_deck.get("special_setup", {})
	if saved_special_setup is Dictionary:
		special_setup = (saved_special_setup as Dictionary).duplicate(true)
	var validation: Dictionary = deck_validator.validate_deck(cards, special_setup, reinforcements)
	if mark_preferred and profile_store != null:
		profile_store.set_preferred_deck_id_for_account(resolved_account_id, resolved_deck_id)
	var submission := {
		"deck_name": deck_name,
		"deck_id": resolved_deck_id,
		"cards": cards,
		"special_setup": special_setup,
		"reinforcements": reinforcements,
		"validation": validation,
		"is_purpose_deck": false,
		"deck_hash": LobbyRoomScript.compute_deck_hash(deck_name, cards, special_setup, reinforcements),
	}
	return {
		"found": true,
		"valid": bool(validation.get("is_valid", false)),
		"message": str(validation.get("error", "")).strip_edges(),
		"deck": submission,
	}


func _store_deck_submission_in_room(
	room: LobbyRoom,
	session_id: String,
	submission: Dictionary
) -> bool:
	if submission.is_empty():
		return false
	var validation: Dictionary = submission.get("validation", {})
	if not room.submit_deck(
		session_id,
		str(submission.get("deck_name", "")),
		str(submission.get("deck_id", "")),
		_duplicate_dictionary(validation.get("cards", submission.get("cards", {}))),
		validation,
		_duplicate_dictionary(validation.get("special_setup", submission.get("special_setup", {}))),
		_duplicate_dictionary(validation.get("reinforcements", submission.get("reinforcements", {}))),
		bool(submission.get("is_purpose_deck", false))
	):
		return false
	# submit_deck() only stores generic deck fields. Tournament bots need their
	# ladder identity so a rated result can be credited to the bot's deck row.
	var stored: Dictionary = room.deck_submission_by_session_id.get(session_id, {})
	if stored.is_empty():
		return true
	var bot_list_id := str(submission.get("bot_list_id", submission.get("list_id", ""))).strip_edges()
	if not bot_list_id.is_empty():
		stored["bot_list_id"] = bot_list_id
	var bot_god_name := str(submission.get("bot_god_name", submission.get("god_name", ""))).strip_edges()
	if not bot_god_name.is_empty():
		stored["bot_god_name"] = bot_god_name
	if submission.has("bot_stars"):
		stored["bot_stars"] = int(submission.get("bot_stars", 0))
	elif submission.has("stars"):
		stored["bot_stars"] = int(submission.get("stars", 0))
	if submission.has("bot_win_streak"):
		stored["bot_win_streak"] = int(submission.get("bot_win_streak", 0))
	var bot_name := str(submission.get("bot_name", "")).strip_edges()
	if not bot_name.is_empty():
		stored["bot_name"] = bot_name
	var owner_name := str(submission.get("owner_name", "")).strip_edges()
	if not owner_name.is_empty():
		stored["owner_name"] = owner_name
	if submission.has("is_community_bot"):
		stored["is_community_bot"] = bool(submission.get("is_community_bot", false))
	room.deck_submission_by_session_id[session_id] = stored
	return true


func _submit_deck_for_session(
	session_id: String,
	deck_name: String,
	deck_id: String,
	cards,
	special_setup = {},
	reinforcements = {},
	payload_is_purpose_deck: bool = false
) -> void:
	var room_id: String = str(room_id_by_session.get(session_id, ""))
	if room_id.is_empty() or not rooms_by_id.has(room_id):
		_send_error_to_session(session_id, "Join a room before selecting a deck.")
		return
	var session: Dictionary = sessions_by_id.get(session_id, {})
	var account_id: String = str(session.get("account_id", "")).strip_edges()
	var submission: Dictionary = {}
	if not account_id.is_empty():
		var resolved := _resolve_account_deck_submission(account_id, deck_id)
		if not bool(resolved.get("found", false)):
			_send_error_to_session(session_id, str(resolved.get("message", "Unable to load that deck.")))
			return
		submission = resolved.get("deck", {}) as Dictionary
	else:
		if not (cards is Dictionary):
			_send_error_to_session(session_id, "Deck submission was missing cards.")
			return
		_ensure_deck_validator()
		if deck_validator == null:
			_send_error_to_session(session_id, "Deck validator is unavailable.")
			return
		var resolved_cards := (cards as Dictionary).duplicate(true)
		var resolved_reinforcements: Dictionary = {}
		var resolved_special_setup: Dictionary = {}
		if reinforcements is Dictionary:
			resolved_reinforcements = (reinforcements as Dictionary).duplicate(true)
		if special_setup is Dictionary:
			resolved_special_setup = (special_setup as Dictionary).duplicate(true)
		# Purpose decks (campaign scenarios, scripted smoke runs) are allowed to
		# violate normal construction rules and bypass validation entirely. They
		# must never come from normal matchmaking - only from trusted callers that
		# set is_purpose_deck=true in the submit_deck payload.
		var is_purpose_deck := bool(resolved_special_setup.get("is_purpose_deck", false)) \
			or bool(payload_is_purpose_deck)
		var validation: Dictionary = {}
		if is_purpose_deck:
			validation = {
				"is_valid": true,
				"cards": resolved_cards,
				"special_setup": resolved_special_setup,
				"reinforcements": resolved_reinforcements,
				"is_purpose_deck": true,
			}
		else:
			validation = deck_validator.validate_deck(
				resolved_cards,
				resolved_special_setup,
				resolved_reinforcements
			)
		submission = {
			"deck_name": deck_name.strip_edges(),
			"deck_id": "",
			"cards": resolved_cards,
			"special_setup": resolved_special_setup,
			"reinforcements": resolved_reinforcements,
			"validation": validation,
			"is_purpose_deck": is_purpose_deck,
			"deck_hash": LobbyRoomScript.compute_deck_hash(
				deck_name.strip_edges(), resolved_cards, resolved_special_setup, resolved_reinforcements),
		}
	var room: LobbyRoom = rooms_by_id[room_id]
	if not _store_deck_submission_in_room(room, session_id, submission):
		_send_error_to_session(session_id, "Unable to store selected deck.")
		return
	var deck_is_valid := bool((submission.get("validation", {}) as Dictionary).get("is_valid", false))
	room.set_ready(session_id, deck_is_valid)
	_emit_room_updates(room)
	if deck_is_valid:
		_try_assign_match(room)

func _broadcast_room_snapshot(room: LobbyRoom) -> void:
	var snapshot: Dictionary = room.to_snapshot(sessions_by_id)
	snapshot["server_version"] = _get_server_version()
	for session_id in room.members:
		_send_to_session(session_id, LobbyProtocolScript.ROOM_SNAPSHOT, snapshot)
		if session_id == local_session_id:
			local_room_snapshot_updated.emit(snapshot)

func _broadcast_room_lists() -> void:
	var now_msec := Time.get_ticks_msec()
	if now_msec - _room_list_broadcast_last_msec >= _ROOM_LIST_BROADCAST_MIN_INTERVAL_MSEC:
		_do_broadcast_room_lists()
		_room_list_broadcast_last_msec = now_msec
		_room_list_broadcast_pending = false
	elif not _room_list_broadcast_pending:
		_room_list_broadcast_pending = true
		call_deferred("_flush_room_list_broadcast")

func _flush_room_list_broadcast() -> void:
	if not _room_list_broadcast_pending:
		return
	_room_list_broadcast_pending = false
	_room_list_broadcast_last_msec = Time.get_ticks_msec()
	_do_broadcast_room_lists()

func _do_broadcast_room_lists() -> void:
	for peer_id in session_id_by_peer.keys():
		_send_room_list_to_peer(int(peer_id))
	room_list_updated.emit(_build_room_list(local_session_id))

func _send_room_list_to_peer(peer_id: int) -> void:
	var session_id := str(session_id_by_peer.get(peer_id, "")).strip_edges()
	_send_to_peer(peer_id, LobbyProtocolScript.ROOM_LIST, {
		"rooms": _build_room_list(session_id),
		"has_active_tournament": tournament_runner != null and tournament_runner.has_active_tournament,
		"server_version": _get_server_version(),
		"ranked_season": 2 if _ranked_season_cutover_unix > 0.0 else 1,
		"punch_reflector_port": _punch_reflector_port,
	})

func _send_friends_state_to_account(account_id: String) -> void:
	var resolved_account_id := account_id.strip_edges()
	if resolved_account_id.is_empty():
		return
	_ensure_friend_store()
	_ensure_account_store()
	if friend_store == null:
		return
	var state: Dictionary = friend_store.get_state(resolved_account_id)
	var account_ids := _collect_account_ids_from_friends_state(state)
	if account_store != null:
		state = friend_store.get_state(resolved_account_id, account_store.get_username_map(account_ids))
	for session_id_variant in sessions_by_id.keys():
		var session_id := str(session_id_variant).strip_edges()
		if session_id.is_empty():
			continue
		var session: Dictionary = sessions_by_id.get(session_id, {})
		if str(session.get("account_id", "")).strip_edges() != resolved_account_id:
			continue
		_send_to_session(session_id, LobbyProtocolScript.FRIENDS_STATE, state)

func _collect_account_ids_from_friends_state(state: Dictionary) -> Array:
	var account_ids: Array = []
	for list_key in ["friends", "incoming_requests", "outgoing_requests", "incoming_deck_shares", "outgoing_deck_shares"]:
		var entries = state.get(list_key, [])
		if not (entries is Array):
			continue
		for entry in entries:
			if not (entry is Dictionary):
				continue
			for id_key in ["account_id", "requester_account_id", "recipient_account_id", "sender_account_id"]:
				var account_id := str((entry as Dictionary).get(id_key, "")).strip_edges()
				if account_id.is_empty() or account_id in account_ids:
					continue
				account_ids.append(account_id)
	return account_ids

func _build_room_list(viewer_session_id: String = "") -> Array:
	var rooms: Array = []
	var viewer: Dictionary = sessions_by_id.get(viewer_session_id, {})
	for room_id in rooms_by_id.keys():
		var room: LobbyRoom = rooms_by_id[room_id]
		if room.status != LobbyRoomScript.STATUS_IN_MATCH and not _room_has_connected_member(room):
			continue
		if room.is_waiting_for_opponent() and _is_server_bot_session(room.host_session_id) and not _is_available_server_bot_seek(room):
			continue
		var entry := room.to_room_list_entry(sessions_by_id)
		entry["viewer_can_rejoin"] = false
		if room.status == LobbyRoomScript.STATUS_IN_MATCH:
			var match_id := str(room.assigned_match_id).strip_edges()
			var match_session: MatchSession = get_match_session(match_id)
			if room.is_bot_self_play and (match_session == null or not match_supervisor.is_match_ready_for_clients(match_id)):
				continue
			var local_bot_entry_variant = _local_bot_matches_by_id.get(match_id, null)
			if local_bot_entry_variant is Dictionary:
				# Client-hosted bot challenges have no supervised session; expose
				# the challenger's spectate endpoint so others can watch live.
				var local_bot_entry: Dictionary = local_bot_entry_variant
				entry["local_bot_match"] = true
				if int(local_bot_entry.get("spectate_port", 0)) > 0 \
						and not str(local_bot_entry.get("spectate_ip", "")).is_empty():
					entry["spectatable"] = true
					entry["match_player_names"] = _get_local_bot_match_player_names(local_bot_entry)
					entry["match_rank_names"] = _get_local_bot_match_player_rank_names(local_bot_entry)
			else:
				entry["viewer_can_rejoin"] = (
					not _get_matching_participant_session_id(viewer_session_id, room.members).is_empty()
					and (match_session == null or match_supervisor.is_match_ready_for_clients(match_id))
				)
				if match_session != null and match_session.player_session_ids.size() == 2:
					if match_session.get_human_player_count() == 1:
						entry["match_player_names"] = match_session.get_public_player_names()
					entry["match_rank_names"] = _get_match_player_rank_names(match_session.get_public_rank_badges())
					if not _get_request_next_target(match_session, viewer).is_empty() \
							and not match_session.next_requests_by_account.has(viewer.get("account_id", "")) \
							and match_supervisor.is_match_ready_for_clients(match_id, false):
						entry["request_next_match_id"] = match_id
		rooms.append(entry)
	return rooms

func _expire_stale_seeks() -> void:
	var expired_room_ids: Array[String] = []
	for room_id_variant in rooms_by_id.keys():
		var room_id := str(room_id_variant)
		var room_variant = rooms_by_id.get(room_id, null)
		if room_variant == null or not (room_variant is LobbyRoom):
			continue
		var room: LobbyRoom = room_variant
		# TournamentRunner owns tournament deadlines and brief room-open windows.
		if not str(room.tournament_id).strip_edges().is_empty():
			continue
		if not _is_available_server_bot_seek(room) and room.has_waited_for_opponent_too_long(SEEK_TIMEOUT_SECONDS):
			expired_room_ids.append(room_id)
	if expired_room_ids.is_empty():
		return
	for room_id in expired_room_ids:
		_close_room(
			room_id,
			"Seek %s expired after 30 minutes of waiting for an opponent." % room_id
		)
	_ensure_server_bot_seeks()
	_broadcast_room_lists()

func _expire_disconnected_room_members() -> void:
	var now_unix := int(Time.get_unix_time_from_system())
	var expired_by_room: Dictionary = {}
	for room_id_variant in rooms_by_id.keys():
		var room_id := str(room_id_variant)
		var room: LobbyRoom = rooms_by_id.get(room_id, null)
		if room == null or room.status == LobbyRoomScript.STATUS_IN_MATCH:
			continue
		# A missing tournament entrant is resolved by the bracket deadline, not
		# by the generic seek-expiry path.
		if not str(room.tournament_id).strip_edges().is_empty():
			continue
		var expired_sessions: Array[String] = []
		for session_id in room.members:
			var session: Dictionary = sessions_by_id.get(session_id, {})
			if session.is_empty() or bool(session.get("connected", false)):
				continue
			var disconnected_since := int(session.get("room_disconnected_since_unix", 0))
			if disconnected_since <= 0:
				continue
			if now_unix - disconnected_since >= ROOM_MEMBER_RECONNECT_GRACE_SECONDS:
				expired_sessions.append(session_id)
		if not expired_sessions.is_empty():
			expired_by_room[room_id] = expired_sessions
	for room_id_variant in expired_by_room.keys():
		var room_id := str(room_id_variant)
		if not rooms_by_id.has(room_id):
			continue
		var room: LobbyRoom = rooms_by_id[room_id]
		for session_id in expired_by_room[room_id]:
			room.remove_member(session_id)
			if str(room_id_by_session.get(session_id, "")) == room_id:
				room_id_by_session.erase(session_id)
			var session: Dictionary = sessions_by_id.get(session_id, {})
			if not session.is_empty():
				session["room_disconnected_since_unix"] = 0
				sessions_by_id[session_id] = session
		if room.is_empty():
			rooms_by_id.erase(room_id)
			continue
		_broadcast_room_snapshot(room)
	if not expired_by_room.is_empty():
		_broadcast_room_lists()

## Player-hosted matches have no dedicated subprocess heartbeat, so the lobby
## must detect a dropped host itself. If the host's lobby session has been
## disconnected beyond the reconnect grace while the room is in a player-host
## match, abandon the room so the opponent is freed (no host migration).
func _expire_abandoned_player_host_matches() -> void:
	if match_supervisor == null:
		return
	var now_unix := int(Time.get_unix_time_from_system())
	var rooms_to_abandon: Array[LobbyRoom] = []
	for room_id_variant in rooms_by_id.keys():
		var room_id := str(room_id_variant)
		var room: LobbyRoom = rooms_by_id.get(room_id, null)
		if room == null or room.status != LobbyRoomScript.STATUS_IN_MATCH:
			continue
		var match_id := str(room.assigned_match_id).strip_edges()
		if match_id.is_empty():
			continue
		var match_session = match_supervisor.get_match(match_id)
		if match_session == null or not match_session.is_player_host():
			continue
		var host_session_id := str(match_session.host_session_id).strip_edges()
		var host_session: Dictionary = sessions_by_id.get(host_session_id, {})
		if host_session.is_empty() or bool(host_session.get("connected", false)):
			continue
		var disconnected_since := int(host_session.get("room_disconnected_since_unix", 0))
		if disconnected_since <= 0:
			continue
		if now_unix - disconnected_since >= ROOM_MEMBER_RECONNECT_GRACE_SECONDS:
			rooms_to_abandon.append(room)
	for room in rooms_to_abandon:
		_abandon_match_room(room)
	if not rooms_to_abandon.is_empty():
		_broadcast_room_lists()

func _prune_excess_open_seeks_for_session(session_id: String) -> void:
	var seek_owner_key := _get_seek_owner_key_for_session(session_id)
	if seek_owner_key.is_empty():
		return
	var open_seek_room_ids := _get_open_seek_room_ids_for_owner(seek_owner_key)
	if open_seek_room_ids.size() < 2:
		return
	open_seek_room_ids.sort_custom(func(a: String, b: String) -> bool:
		return _get_room_waiting_since_msec(a) < _get_room_waiting_since_msec(b)
	)
	while open_seek_room_ids.size() >= 2:
		var oldest_room_id := open_seek_room_ids[0]
		_close_room(
			oldest_room_id,
			"Seek %s was canceled because you can only keep 2 seeks open at once." % oldest_room_id
		)
		open_seek_room_ids.remove_at(0)
	_broadcast_room_lists()

func _close_room(room_id: String, message: String = "") -> void:
	if room_id.is_empty() or not rooms_by_id.has(room_id):
		return
	var room: LobbyRoom = rooms_by_id[room_id]
	var affected_sessions: Array[String] = []
	var preserve_bot_sessions: Dictionary = {}
	# Tournament bots stay registered across rounds; a finished match room is
	# single-use, but its server-owned seats are still bracket entrants.
	if not str(room.tournament_id).strip_edges().is_empty() and tournament_runner != null:
		for session_id in room.members:
			if _is_server_bot_session(str(session_id)) and tournament_runner.is_bot_session_in_use(str(session_id)):
				preserve_bot_sessions[str(session_id)] = true
	for session_id in room.members:
		affected_sessions.append(session_id)
	var room_match_id := str(room.assigned_match_id).strip_edges()
	if not room_match_id.is_empty():
		var local_bot_entry = _local_bot_matches_by_id.get(room_match_id, null)
		if local_bot_entry is Dictionary:
			_cleanup_local_bot_spectate_state(room_match_id, local_bot_entry)
		_local_bot_matches_by_id.erase(room_match_id)
	_pending_tournament_bot_rooms.erase(room_id)
	var tournament_work: Dictionary = _tournament_bot_work_by_room_id.get(room_id, {})
	if not tournament_work.is_empty():
		var tournament_job_id := str(tournament_work.get("job_id", "")).strip_edges()
		if not tournament_job_id.is_empty():
			_cleanup_local_bot_spectate_state(tournament_job_id, tournament_work)
			_client_bot_jobs.erase(tournament_job_id)
		_tournament_bot_work_by_room_id.erase(room_id)
	rooms_by_id.erase(room_id)
	for session_id in affected_sessions:
		if str(room_id_by_session.get(session_id, "")) == room_id:
			room_id_by_session.erase(session_id)
		_notify_session_room_cleared(session_id)
		if not message.strip_edges().is_empty():
			_send_error_to_session(session_id, message)
		if _is_server_bot_session(session_id) and not preserve_bot_sessions.has(session_id):
			sessions_by_id.erase(session_id)

func _notify_session_room_cleared(session_id: String) -> void:
	if session_id == local_session_id:
		local_room_snapshot_updated.emit({})
		return
	_send_to_session(session_id, LobbyProtocolScript.ROOM_SNAPSHOT, {})

func _abandon_match_room(room: LobbyRoom) -> void:
	if room == null:
		return
	var room_id := str(room.room_id).strip_edges()
	var match_id := str(room.assigned_match_id).strip_edges()
	if not match_id.is_empty() and match_supervisor != null and match_supervisor.get_match(match_id) != null:
		match_supervisor.close_match(match_id, MatchSessionScript.STATUS_ABANDONED, true)
	if not room_id.is_empty() and rooms_by_id.has(room_id):
		_close_room(room_id)

func _get_seek_owner_key_for_session(session_id: String) -> String:
	var session: Dictionary = sessions_by_id.get(session_id, {})
	return _get_seek_owner_key_for_session_data(session)

func _get_seek_owner_key_for_room(room: LobbyRoom) -> String:
	if room == null:
		return ""
	var host_session: Dictionary = sessions_by_id.get(room.host_session_id, {})
	return _get_seek_owner_key_for_session_data(host_session)

func _get_seek_owner_key_for_session_data(session: Dictionary) -> String:
	if session.is_empty():
		return ""
	var account_id := str(session.get("account_id", "")).strip_edges()
	if not account_id.is_empty():
		return "account:%s" % account_id
	var profile_id := str(session.get("profile_id", "")).strip_edges()
	if not profile_id.is_empty():
		return "profile:%s" % profile_id
	return "session:%s" % str(session.get("session_id", "")).strip_edges()

func _get_open_seek_room_ids_for_owner(seek_owner_key: String) -> Array[String]:
	var room_ids: Array[String] = []
	if seek_owner_key.is_empty():
		return room_ids
	for room_id_variant in rooms_by_id.keys():
		var room_id := str(room_id_variant)
		var room_variant = rooms_by_id.get(room_id, null)
		if room_variant == null or not (room_variant is LobbyRoom):
			continue
		var room: LobbyRoom = room_variant
		if not room.is_waiting_for_opponent():
			continue
		if not str(room.tournament_id).strip_edges().is_empty():
			continue
		if _get_seek_owner_key_for_room(room) != seek_owner_key:
			continue
		room_ids.append(room_id)
	return room_ids

func _get_room_waiting_since_msec(room_id: String) -> int:
	var room_variant = rooms_by_id.get(room_id, null)
	if room_variant == null or not (room_variant is LobbyRoom):
		return 0
	var room: LobbyRoom = room_variant
	return room.waiting_for_opponent_since_msec

func _send_to_session(session_id: String, message_type: String, payload: Dictionary) -> void:
	var session: Dictionary = sessions_by_id.get(session_id, {})
	if session.is_empty():
		return
	if bool(session.get("is_local", false)):
		return
	var target_peer_id: int = int(session.get("peer_id", 0))
	if target_peer_id <= 0 or not bool(session.get("connected", false)):
		return
	_send_to_peer(target_peer_id, message_type, payload)

func _send_to_peer(peer_id: int, message_type: String, payload: Dictionary) -> void:
	if peer_id <= 0 or network_manager == null or not network_manager.is_server:
		return
	_trace("sending %s to peer %d" % [message_type, peer_id])
	network_manager.broadcast_event_to_peer(peer_id, LOBBY_EVENT_TYPE, LobbyProtocolScript.make_message(message_type, payload))

func _send_error_to_session(session_id: String, message: String) -> void:
	var session: Dictionary = sessions_by_id.get(session_id, {})
	if session.is_empty():
		return
	if bool(session.get("is_local", false)) and session_id == local_session_id:
		status_changed.emit(message)
	if not bool(session.get("is_local", false)) and int(session.get("peer_id", 0)) > 0:
		_send_to_peer(int(session.get("peer_id", 0)), LobbyProtocolScript.ROOM_ERROR, {"message": message})

func _send_error_to_peer(peer_id: int, message: String) -> void:
	_send_to_peer(peer_id, LobbyProtocolScript.ROOM_ERROR, {"message": message})

func _is_history_warming() -> bool:
	return _startup_pool_refresh_pending or _is_dedicated_history_loading()

func _is_dedicated_history_loading() -> bool:
	return match_history_store != null and match_history_store.has_method("is_dedicated_results_loading") \
		and match_history_store.is_dedicated_results_loading()

func _queue_history_warming_request(peer_id: int, message: Dictionary) -> void:
	var message_type := LobbyProtocolScript.get_type(message)
	var peer_requests: Dictionary = _warming_requests_by_peer.get_or_add(peer_id, {})
	peer_requests[message_type] = message
	_trace("deferring %s from peer %d until the match history load completes" % [message_type, peer_id])

func _replay_warming_requests() -> void:
	if _warming_requests_by_peer.is_empty():
		return
	var queued := _warming_requests_by_peer
	_warming_requests_by_peer = {}
	for raw_peer_id in queued.keys():
		var peer_id := int(raw_peer_id)
		if not session_id_by_peer.has(peer_id):
			continue
		for message in (queued[raw_peer_id] as Dictionary).values():
			_handle_request(peer_id, message)

func _append_warmup_log_line(line: String) -> void:
	var log_path := ServerPathsScript.get_server_data_file_path("lobby_warmup.log")
	var open_mode := FileAccess.READ_WRITE if FileAccess.file_exists(log_path) else FileAccess.WRITE
	var file := FileAccess.open(log_path, open_mode)
	if file == null:
		push_warning("LobbyServer: could not append to %s." % log_path)
		return
	file.seek_end()
	file.store_line("%s %s %s" % [
		Time.get_datetime_string_from_system(true),
		str(ProjectSettings.get_setting("config/version", "")),
		line,
	])
	file.close()

## The pools are ready. Ladder pages use the normal lazy cache, so startup
## never builds both ladders on the lobby thread without an interested client.
func _on_history_load_complete(pool_msec: int) -> void:
	if not is_listening or _startup_pool_refresh_pending:
		return
	var load_stats: Dictionary = {}
	if match_history_store != null and match_history_store.has_method("get_last_load_stats"):
		load_stats = match_history_store.get_last_load_stats()
	_trace("ranked bot pools refreshed; replaying queued requests")
	var warmup_line := "history warm files=%d cached=%d parsed=%d shards=%d cache_ms=%d list_ms=%d parse_ms=%d apply_ms=%d total_ms=%d pool_ms=%d" % [
		int(load_stats.get("files", 0)),
		int(load_stats.get("cached", 0)),
		int(load_stats.get("parsed", 0)),
		int(load_stats.get("shards", 0)),
		int(load_stats.get("cache_msec", 0)),
		int(load_stats.get("list_msec", 0)),
		int(load_stats.get("parse_msec", 0)),
		int(load_stats.get("apply_msec", 0)),
		int(load_stats.get("total_msec", 0)),
		pool_msec,
	]
	print("LobbyServer: %s" % warmup_line)
	_append_warmup_log_line(warmup_line)
	_replay_warming_requests()

func _get_session_for_peer(peer_id: int) -> Dictionary:
	var session_id: String = str(session_id_by_peer.get(peer_id, ""))
	if session_id.is_empty():
		return {}
	return sessions_by_id.get(session_id, {})

func _get_local_session() -> Dictionary:
	if local_session_id.is_empty():
		return {}
	return sessions_by_id.get(local_session_id, {})

func _on_peer_disconnected(peer_id: int) -> void:
	_warming_requests_by_peer.erase(peer_id)
	var session_id: String = str(session_id_by_peer.get(peer_id, ""))
	if session_id.is_empty():
		return

	session_id_by_peer.erase(peer_id)
	if not sessions_by_id.has(session_id):
		return

	var session: Dictionary = sessions_by_id[session_id]
	session["peer_id"] = 0
	session["connected"] = false
	sessions_by_id[session_id] = session
	_cancel_client_bot_jobs_for_session(session_id)

	var room_id: String = str(room_id_by_session.get(session_id, ""))
	if not room_id.is_empty() and rooms_by_id.has(room_id):
		var room: LobbyRoom = rooms_by_id[room_id]
		if room.status == LobbyRoomScript.STATUS_IN_MATCH:
			# Dedicated matches manage their own reconnect window via the
			# supervisor's status-file polling. Player-host matches have no such
			# heartbeat, so record when the host dropped so the periodic expiry
			# can free the opponent once grace elapses.
			if _is_player_host_session(room, session_id):
				session["room_disconnected_since_unix"] = int(Time.get_unix_time_from_system())
			else:
				session["room_disconnected_since_unix"] = 0
			sessions_by_id[session_id] = session
			return
		session["room_disconnected_since_unix"] = int(Time.get_unix_time_from_system())
		sessions_by_id[session_id] = session
		_broadcast_room_snapshot(room)
	_broadcast_room_lists()

func _is_player_host_session(room: LobbyRoom, session_id: String) -> bool:
	if room == null or match_supervisor == null:
		return false
	var match_id := str(room.assigned_match_id).strip_edges()
	if match_id.is_empty():
		return false
	var match_session = match_supervisor.get_match(match_id)
	if match_session == null or not match_session.is_player_host():
		return false
	return str(match_session.host_session_id).strip_edges() == str(session_id).strip_edges()

func _generate_room_code() -> String:
	return _generate_id(6)

func _generate_id(length: int) -> String:
	const CHARS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var crypto := Crypto.new()
	var random_bytes := crypto.generate_random_bytes(length)
	if random_bytes.size() != length:
		return ""
	var output: String = ""
	for random_byte in random_bytes:
		output += CHARS[int(random_byte) % CHARS.length()]
	return output

func _emit_local_match_assigned(match_info: Dictionary) -> void:
	local_match_assigned.emit(match_info)

func _build_active_match_info_for_session(session_id: String, room: LobbyRoom = null) -> Dictionary:
	if session_id.is_empty():
		return {}
	var candidate_rooms: Array[LobbyRoom] = []
	if room != null:
		candidate_rooms.append(room)
	else:
		var room_id: String = str(room_id_by_session.get(session_id, ""))
		if not room_id.is_empty() and rooms_by_id.has(room_id):
			candidate_rooms.append(rooms_by_id[room_id])
		for room_variant in rooms_by_id.values():
			var candidate := room_variant as LobbyRoom
			if candidate != null and candidate not in candidate_rooms:
				candidate_rooms.append(candidate)
	if match_supervisor == null:
		return {}
	for resolved_room in candidate_rooms:
		if resolved_room == null or resolved_room.status != LobbyRoomScript.STATUS_IN_MATCH:
			continue
		var match_id: String = str(resolved_room.assigned_match_id).strip_edges()
		if match_id.is_empty():
			continue
		var match_session = match_supervisor.get_match(match_id)
		if match_session == null:
			continue
		if match_session.is_dedicated_headless() and not match_supervisor.is_match_ready_for_clients(match_id):
			continue
		var participant_session_id := session_id
		if match_session.get_player_index(participant_session_id) < 0:
			participant_session_id = _get_matching_participant_session_id(
				session_id,
				match_session.player_session_ids
			)
		if participant_session_id.is_empty():
			continue
		return match_session.to_match_info(participant_session_id)
	return {}

# --- Server-update maintenance ------------------------------------------------

## Poll the shared maintenance file. The update script writes it before
## stopping this process; the replacement lobby reads it at boot. Players are
## notified on both transitions, and live state is snapshotted on begin.
func _poll_maintenance_state() -> void:
	var state := MaintenanceStateScript.load_state()
	var now_active := MaintenanceStateScript.is_active(state)
	if now_active == _maintenance_active:
		if not now_active:
			MaintenanceStateScript.cleanup_stale_state()
		elif is_listening and not _maintenance_stuck_warned \
				and Time.get_ticks_msec() - _maintenance_active_since_msec >= MAINTENANCE_STUCK_WARN_MSEC:
			_maintenance_stuck_warned = true
			@warning_ignore("integer_division")
			push_warning("LobbyServer: maintenance has stayed active for %d minutes while listening; the update may not have cleared its maintenance notice. Seeks and bot self-play stay paused until it clears." % int(MAINTENANCE_STUCK_WARN_MSEC / 60000))
		return
	_maintenance_active = now_active
	if now_active:
		_maintenance_active_since_msec = Time.get_ticks_msec()
		_maintenance_notice_state = state.duplicate(true)
		var message := MaintenanceStateScript.format_player_message(state)
		print("LobbyServer: maintenance began — %s" % message)
		status_changed.emit("Server maintenance: %s" % message)
		if match_supervisor != null:
			match_supervisor.persist_sessions_for_restart()
		_persist_live_state_for_restart()
		_broadcast_maintenance_notice(true, state)
	else:
		_maintenance_notice_state = {}
		_maintenance_active_since_msec = 0
		_maintenance_stuck_warned = false
		print("LobbyServer: maintenance ended.")
		status_changed.emit(MaintenanceStateScript.format_ended_message())
		_broadcast_maintenance_notice(false, state)
		MaintenanceStateScript.cleanup_stale_state()

func _broadcast_maintenance_notice(active: bool, state: Dictionary) -> void:
	var payload := MaintenanceStateScript.to_notice_payload(state, active)
	var notified_peers := {}
	for session_id_variant in sessions_by_id.keys():
		var raw_session = sessions_by_id.get(session_id_variant, {})
		if not (raw_session is Dictionary):
			continue
		var session := raw_session as Dictionary
		if bool(session.get("is_local", false)) or not bool(session.get("connected", false)):
			continue
		var peer_id := int(session.get("peer_id", 0))
		if peer_id <= 0 or notified_peers.has(peer_id):
			continue
		notified_peers[peer_id] = true
		_send_to_peer(peer_id, LobbyProtocolScript.SERVER_MAINTENANCE, payload)

## Tell a freshly authenticated peer about an in-progress maintenance window;
## they connected while the server was coming back up.
func _notify_peer_of_active_maintenance(peer_id: int) -> void:
	if not _maintenance_active or peer_id <= 0 or _maintenance_notice_state.is_empty():
		return
	_send_to_peer(
		peer_id,
		LobbyProtocolScript.SERVER_MAINTENANCE,
		MaintenanceStateScript.to_notice_payload(_maintenance_notice_state, true)
	)

## Snapshot sessions and rooms so the replacement lobby (new process, new
## memory) can restore every player's seat after the update.
func _persist_live_state_for_restart() -> void:
	if not is_listening:
		return
	var now_unix := int(Time.get_unix_time_from_system())
	var sessions: Array = []
	for session_id_variant in sessions_by_id.keys():
		var raw_session = sessions_by_id.get(session_id_variant, {})
		if not (raw_session is Dictionary):
			continue
		var session := raw_session as Dictionary
		if bool(session.get("is_local", false)):
			continue
		var clean_session := session.duplicate(true)
		clean_session["peer_id"] = 0
		clean_session["connected"] = false
		sessions.append(clean_session)
	var rooms: Array = []
	for room_id_variant in rooms_by_id.keys():
		var room_variant = rooms_by_id.get(room_id_variant, null)
		if room_variant is LobbyRoom:
			rooms.append((room_variant as LobbyRoom).to_persist_state())
	var state := {
		"saved_unix": now_unix,
		"maintenance": true,
		"sessions": sessions,
		"rooms": rooms,
	}
	if not JsonStoreScript.save_json(ServerPathsScript.get_server_data_file_path(LIVE_STATE_FILE_NAME), state, "LobbyServer", true):
		push_warning("LobbyServer: could not persist live state for the server restart.")
		return
	print("LobbyServer: persisted live state for the server restart (%d sessions, %d rooms)." % [sessions.size(), rooms.size()])

## After any lobby restart: restore sessions and rooms when an update window
## announced itself, adopt match runtimes that outlived this lobby, and drop
## rooms whose matches died.
##
## Adoption must not depend on the maintenance file. A lobby that crashed (or was
## restarted by the watchdog) leaves its match runtimes running; if the new
## lobby ignores them, the bracket sees no live match and voids the pairing while
## the match is still being played. `adopt_orphaned_matches()` is safe to run on
## a clean boot: it only claims sessions whose runtime process is still alive and
## sweeps the files of runtimes that are not.
func _recover_from_maintenance_restart() -> void:
	var boot_state := MaintenanceStateScript.load_state()
	_maintenance_active = MaintenanceStateScript.is_active(boot_state)
	if _maintenance_active:
		_maintenance_active_since_msec = Time.get_ticks_msec()
		_maintenance_notice_state = boot_state.duplicate(true)
		print("LobbyServer: booting during an active server-update maintenance window.")
	var restored := false
	if MaintenanceStateScript.was_recently_active():
		restored = _restore_live_state_after_restart()
	var adopted := 0
	if match_supervisor != null:
		adopted = match_supervisor.adopt_orphaned_matches()
	if restored or adopted > 0:
		_reconcile_restored_match_rooms()
		_broadcast_room_lists()

func _restore_live_state_after_restart() -> bool:
	var state_path := ServerPathsScript.get_server_data_file_path(LIVE_STATE_FILE_NAME)
	var state := JsonStoreScript.load_dictionary(state_path, {}, "LobbyServer", false)
	if state.is_empty() or not bool(state.get("maintenance", false)):
		return false
	var saved_unix := int(state.get("saved_unix", 0))
	if saved_unix <= 0 or int(Time.get_unix_time_from_system()) - saved_unix > LIVE_STATE_MAX_AGE_SECONDS:
		return false
	var restored_sessions := 0
	var raw_sessions = state.get("sessions", [])
	if raw_sessions is Array:
		for raw_session in (raw_sessions as Array):
			if not (raw_session is Dictionary):
				continue
			var session := (raw_session as Dictionary).duplicate(true)
			var session_id := str(session.get("session_id", "")).strip_edges()
			if session_id.is_empty() or sessions_by_id.has(session_id):
				continue
			session["peer_id"] = 0
			session["connected"] = false
			sessions_by_id[session_id] = session
			restored_sessions += 1
	var restored_rooms := 0
	var raw_rooms = state.get("rooms", [])
	if raw_rooms is Array:
		for raw_room in (raw_rooms as Array):
			var room := LobbyRoomScript.from_persist_state(raw_room)
			if room == null or rooms_by_id.has(room.room_id):
				continue
			rooms_by_id[room.room_id] = room
			for member_id in room.members:
				room_id_by_session[str(member_id)] = room.room_id
			restored_rooms += 1
	# In-match seats survive via the match server's own reconnect window;
	# waiting-room seats get the standard member grace measured from the save.
	for session_id_variant in sessions_by_id.keys():
		var session_id := str(session_id_variant)
		var raw_session = sessions_by_id.get(session_id_variant, {})
		if not (raw_session is Dictionary):
			continue
		var session := raw_session as Dictionary
		var room: LobbyRoom = rooms_by_id.get(str(room_id_by_session.get(session_id, "")), null)
		session["room_disconnected_since_unix"] = 0 if room != null and room.status == LobbyRoomScript.STATUS_IN_MATCH else saved_unix
		sessions_by_id[session_id] = session
	print("LobbyServer: restored live state after the server restart (%d sessions, %d rooms)." % [restored_sessions, restored_rooms])
	# The snapshot served its purpose; remove it so a much later restart cannot
	# resurrect long-dead sessions.
	for suffix: String in ["", ".tmp", ".bak"]:
		var target := state_path + suffix
		if FileAccess.file_exists(target):
			DirAccess.remove_absolute(target)
	return restored_sessions > 0 or restored_rooms > 0

## Close restored rooms whose matches did not survive the restart so their
## players are freed back into matchmaking instead of sitting in a dead room.
func _reconcile_restored_match_rooms() -> void:
	for room_id_variant in rooms_by_id.keys().duplicate():
		var room_id := str(room_id_variant)
		var room: LobbyRoom = rooms_by_id.get(room_id, null)
		if room == null or room.status != LobbyRoomScript.STATUS_IN_MATCH:
			continue
		var match_id := str(room.assigned_match_id).strip_edges()
		if not match_id.is_empty() and match_supervisor != null and match_supervisor.get_match(match_id) != null:
			continue
		if _room_has_server_bot(room):
			_close_room(room_id)
			continue
		_close_room(room_id, "The match ended during the server update.")
	_broadcast_room_lists()

func _ensure_match_supervisor() -> void:
	if match_supervisor != null:
		return
	match_supervisor = MatchSupervisorScript.new()
	match_supervisor.name = "MatchSupervisor"
	add_child(match_supervisor)
	match_supervisor.configure(
		advertised_host,
		match_port,
		use_dedicated_match_processes,
		"",
		"",
		allow_in_process_match_fallback
	)
	if not match_supervisor.match_closed.is_connected(_on_match_closed):
		match_supervisor.match_closed.connect(_on_match_closed)

func _merge_account_server_state(source_account_id: String, target_account_id: String) -> void:
	var source_id := source_account_id.strip_edges()
	var target_id := target_account_id.strip_edges()
	if source_id.is_empty() or target_id.is_empty() or source_id == target_id:
		return
	_ensure_deck_store()
	_ensure_friend_store()
	if deck_store != null and deck_store.has_method("merge_account_decks"):
		var deck_result: Dictionary = deck_store.merge_account_decks(source_id, target_id)
		if not bool(deck_result.get("success", false)):
			print("LobbyServer: account deck merge failed: %s" % str(deck_result.get("message", "")))
	if friend_store != null and friend_store.has_method("merge_account_references"):
		var friend_result: Dictionary = friend_store.merge_account_references(source_id, target_id)
		if not bool(friend_result.get("success", false)):
			print("LobbyServer: account friend merge failed: %s" % str(friend_result.get("message", "")))

func _ensure_profile_store() -> void:
	if profile_store != null:
		return
	profile_store = ProfileStoreScript.new()

func _ensure_account_store() -> void:
	if account_store != null:
		return
	account_store = AccountStoreScript.new()
	print(
		"LobbyServer: account store ready path=%s accounts=%d" % [
			account_store.get_storage_path_for_debug(),
			account_store.get_account_count(),
		]
	)

func _ensure_deck_store() -> void:
	if deck_store != null:
		return
	deck_store = DeckStoreScript.new()

func _ensure_friend_store() -> void:
	if friend_store != null:
		return
	friend_store = FriendStoreScript.new()

func _ensure_deck_validator() -> void:
	if deck_validator != null:
		return
	deck_validator = DeckValidatorScript.new()

func _ensure_match_history_store() -> void:
	if match_history_store != null:
		return
	match_history_store = MatchHistoryStoreScript.new(MatchHistoryStoreScript.DEFAULT_STORAGE_FILE_NAME, true, true)

func _ensure_tournament_runner() -> void:
	if tournament_runner != null:
		return
	tournament_runner = TournamentRunnerScript.new(self)

func _ensure_multiplayer_api() -> MultiplayerAPI:
	if use_default_multiplayer:
		if get_tree() == null:
			return null
		return get_tree().get_multiplayer()
	if multiplayer != null:
		return multiplayer
	if get_tree() == null:
		return null
	var fallback_api := MultiplayerAPI.create_default_interface()
	var target_path: NodePath = get_path()
	if multiplayer_mount_path != NodePath(""):
		target_path = multiplayer_mount_path
	get_tree().set_multiplayer(fallback_api, target_path)
	return multiplayer

func _ensure_network_manager() -> void:
	if network_manager != null:
		return
	network_manager = NetworkManagerScript.new()
	network_manager.name = "LobbyTransport"
	network_manager.trace_file_path = trace_file_path
	network_manager.use_current_scene_relative_path = true
	network_manager.validate_match_command_types = false
	add_child(network_manager)
	if not network_manager.command_received.is_connected(_on_network_command_received):
		network_manager.command_received.connect(_on_network_command_received)
	if not network_manager.peer_disconnected.is_connected(_on_peer_disconnected):
		network_manager.peer_disconnected.connect(_on_peer_disconnected)

func _on_network_command_received(command: Dictionary, sender_info: Dictionary) -> void:
	var peer_id := int(sender_info.get("peer_id", 0))
	if peer_id <= 0:
		return
	_trace("received request %s from peer %d" % [LobbyProtocolScript.get_type(command), peer_id])
	_handle_request(peer_id, command)

func _on_match_closed(match_id: String, room_id: String, final_status: String, match_result: Dictionary = {}) -> void:
	if final_status == MatchSessionScript.STATUS_FINISHED and match_history_store != null:
		# The match worker committed its file before reporting completion. Capture
		# it for the archive even when nobody is reading the ladder or match history.
		match_history_store.get_recorded_match_entry(match_id)
	if room_id.is_empty() or not rooms_by_id.has(room_id):
		return
	var room: LobbyRoom = rooms_by_id[room_id]
	if room.assigned_match_id != match_id:
		return
	# Tournament rooms are single-use. Resolve the bracket before the normal
	# bot-room short-circuit so human-vs-bot results still advance the bracket.
	if not str(room.tournament_id).strip_edges().is_empty():
		if tournament_runner != null:
			tournament_runner.on_match_closed(room, final_status, match_result)
		if rooms_by_id.has(room_id):
			_close_room(room_id)
		# Tournament games are rated, so the ladder and bot records are stale
		# as soon as the authoritative result lands.
		if final_status == MatchSessionScript.STATUS_FINISHED:
			_invalidate_ladder_cache()
			_broadcast_bot_match_history()
		_ensure_server_bot_seeks()
		_broadcast_room_lists()
		return
	if _room_has_server_bot(room):
		_close_room(room_id)
		if room.is_bot_self_play and final_status == MatchSessionScript.STATUS_ABANDONED:
			_next_bot_self_play_msec = Time.get_ticks_msec() + BOT_SELF_PLAY_RETRY_SECONDS * 1000
		_ensure_server_bot_seeks()
		_broadcast_room_lists()
		return
	if final_status == MatchSessionScript.STATUS_FINISHED:
		room.reset_after_match()
		var now_unix := int(Time.get_unix_time_from_system())
		for session_id in room.members:
			var session: Dictionary = sessions_by_id.get(session_id, {})
			if session.is_empty() or bool(session.get("connected", false)):
				continue
			session["room_disconnected_since_unix"] = now_unix
			sessions_by_id[session_id] = session
		_emit_room_updates(room)
		return
	_close_room(room_id)
	_broadcast_room_lists()

func _get_admin_usernames() -> Array:
	var result: Array = []
	var env_value := OS.get_environment(ADMIN_USERNAMES_ENV).strip_edges()
	if not env_value.is_empty():
		for part in env_value.split(","):
			var admin_name := part.strip_edges().to_lower()
			if not admin_name.is_empty():
				result.append(admin_name)
	if result.is_empty():
		result.append("sprush")
	return result

func _is_admin_username(username: String) -> bool:
	return username.strip_edges().to_lower() in _get_admin_usernames()

func _get_server_version() -> String:
	return AppReleaseInfoScript.get_current_version()

## Always-on connection breadcrumb for the spectator rendezvous. Unlike the
## optional network trace, this print is meant to be visible on a public server
## console so host and spectator logs can be compared line for line.
func _spectate_breadcrumb(stage: String, details: Dictionary = {}) -> void:
	var line := "Spectate breadcrumb role=lobby stage=%s t=%d" % [stage, Time.get_ticks_msec()]
	for key in details.keys():
		line += " %s=%s" % [str(key), str(details[key])]
	print(line)

func _trace(message: String) -> void:
	if not trace_network and trace_file_path.is_empty():
		return
	var line := "LobbyServer[%s] @%s: %s" % [name, str(snappedf(Time.get_unix_time_from_system(), 0.001)), message]
	if trace_network:
		print(line)
	if trace_file_path.is_empty():
		return
	var file := FileAccess.open(trace_file_path, FileAccess.READ_WRITE)
	if file == null:
		file = FileAccess.open(trace_file_path, FileAccess.WRITE)
	if file == null:
		return
	file.seek_end()
	file.store_line(line)
	file.flush()
	file.close()
