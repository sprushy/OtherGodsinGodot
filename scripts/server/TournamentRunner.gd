extends RefCounted
class_name TournamentRunner

## Server-side bracket engine. The lobby owns sessions, rooms, and the match
## supervisor; this class only sequences tournament pairings and turns
## authoritative match results into bracket transitions.

const TournamentScript = preload("res://scripts/server/Tournament.gd")
const TournamentStoreScript = preload("res://scripts/server/TournamentStore.gd")
const LobbyProtocolScript = preload("res://scripts/network/LobbyProtocol.gd")
const LobbyRoomScript = preload("res://scripts/server/LobbyRoom.gd")
const MatchSessionScript = preload("res://scripts/server/MatchSession.gd")

const ASSIGNMENT_TICK_SECONDS := 1.0
const MAINTENANCE_TICK_SECONDS := 5.0
const INTERMISSION_SECONDS := 90
const CAPACITY_LOG_COOLDOWN_SECONDS := 60
const RESTART_VOID_NOTE := "Match server was gone after lobby restart."
const RESTART_RECOVERY_NOTE := "Result recovered after the lobby restart."
## A void from this note only ever meant "the bracket could not see a recorded
## winner yet", so a recorded result may still recover the pairing later.
const MISSING_RESULT_VOID_NOTE := "No authoritative winner was recorded."

var lobby = null
var store = null
var tournaments: Dictionary = {}
var has_active_tournament := false
var viewer_peer_ids_by_tournament: Dictionary = {}
var pending_assignments: Array[String] = []
var pending_advances: Dictionary = {}
var _bot_batches_in_progress: Dictionary = {}
var assignment_failures_by_key: Dictionary = {}

var _assignment_elapsed: float = 0.0
var _maintenance_elapsed: float = 0.0
var _last_capacity_log_unix: int = 0
var _restore_reconciled := false


func _init(p_lobby = null) -> void:
	lobby = p_lobby
	store = TournamentStoreScript.new()
	restore_from_disk()


func get_tournament(tournament_id: String) -> Tournament:
	var resolved := tournament_id.strip_edges()
	if resolved.is_empty():
		return null
	if tournaments.has(resolved) and tournaments[resolved] is Tournament:
		return tournaments[resolved] as Tournament
	var entry := store.load_tournament(resolved) as Tournament
	if entry == null:
		return null
	tournaments[resolved] = entry
	return entry


func restore_from_disk() -> void:
	_restore_reconciled = false
	tournaments.clear()
	for entry in store.list_tournaments():
		tournaments[entry.id] = entry
	for tournament_id in tournaments.keys():
		var tournament: Tournament = tournaments[tournament_id]
		if tournament.status not in [TournamentScript.STATUS_FINISHED, TournamentScript.STATUS_CANCELLED]:
			_recreate_bot_sessions(tournament)
			store.save_tournament(tournament)
	_refresh_tournament_availability()


func is_bot_session_in_use(session_id: String) -> bool:
	var resolved := session_id.strip_edges()
	if resolved.is_empty():
		return false
	for tournament_variant in tournaments.values():
		var tournament: Tournament = tournament_variant as Tournament
		if tournament == null or tournament.status in [TournamentScript.STATUS_FINISHED, TournamentScript.STATUS_CANCELLED]:
			continue
		for entrant in tournament.entrants:
			if str(entrant.get("lobby_session_id", "")).strip_edges() == resolved:
				return true
	return false


func tick(delta: float) -> void:
	if lobby == null:
		return
	# Reconcile pairings after the first tick, not in _init: the lobby restores
	# and adopts match runtimes in start_server, which runs after this runner is
	# constructed. Recovering the authoritative result before voiding also keeps
	# a crash after the match server wrote its result from dropping the bracket
	# result while recent games and the ladder already show it.
	if not _restore_reconciled and _match_history_results_ready():
		_restore_reconciled = true
		# The first pass may also repair a restart void left by an older build.
		_reconcile_stale_tournaments(true)
	_assignment_elapsed += delta
	_maintenance_elapsed += delta
	if _assignment_elapsed >= ASSIGNMENT_TICK_SECONDS:
		_assignment_elapsed = 0.0
		_tick_assignments()
	if _maintenance_elapsed >= MAINTENANCE_TICK_SECONDS:
		_maintenance_elapsed = 0.0
		# Also settles a pairing whose match runtime vanished without a restart
		# (for example, the lobby room was closed before match_closed ran).
		# Wait for the async dedicated-result scan: while it runs, a recovered
		# result would look missing and the pairing would be voided.
		if _match_history_results_ready():
			_reconcile_stale_tournaments()
		_tick_round_advances()
		_tick_deadlines()


func _match_history_results_ready() -> bool:
	if lobby == null or lobby.match_history_store == null:
		return true
	if lobby.match_history_store.has_method("is_dedicated_results_loading"):
		return not bool(lobby.match_history_store.is_dedicated_results_loading())
	return true


# --- Client requests ---------------------------------------------------------

func handle_list(peer_id: int, session: Dictionary) -> void:
	if session.is_empty():
		_send_action_result(peer_id, false, "Join the lobby before viewing tournaments.", "", "list")
		return
	_send_tournament_list(peer_id, str(session.get("account_id", "")))


func handle_snapshot(peer_id: int, session: Dictionary, payload: Dictionary) -> void:
	if session.is_empty():
		_send_action_result(peer_id, false, "Join the lobby before viewing tournaments.", "", "snapshot")
		return
	var tournament := get_tournament(str(payload.get("tournament_id", "")))
	if tournament == null:
		_send_action_result(peer_id, false, "That tournament was not found.", "", "snapshot")
		return
	_register_viewer(tournament.id, peer_id)
	_send_snapshot(peer_id, tournament, str(session.get("account_id", "")))


func handle_register(peer_id: int, session: Dictionary, payload: Dictionary) -> void:
	var account_id := str(session.get("account_id", "")).strip_edges()
	if account_id.is_empty():
		_send_action_result(peer_id, false, "Sign in with an account to enter a tournament.", "", "register")
		return
	var tournament := get_tournament(str(payload.get("tournament_id", "")))
	if tournament == null:
		_send_action_result(peer_id, false, "That tournament was not found.", "", "register")
		return
	var existing_entrant := tournament.find_entrant_by_account(account_id)
	if not existing_entrant.is_empty():
		if not tournament.can_edit_roster():
			_send_action_result(peer_id, false, "You can no longer change your deck for this tournament.", tournament.id, "register")
			return
		if str(existing_entrant.get("status", "")) != TournamentScript.ENTRANT_REGISTERED:
			_send_action_result(peer_id, false, "You can no longer change your deck for this tournament.", tournament.id, "register")
			return
		var update_deck_id := str(payload.get("deck_id", "")).strip_edges()
		var update_submission: Dictionary = {}
		if not update_deck_id.is_empty() or tournament.deck_policy == TournamentScript.DECK_POLICY_LOCKED:
			var resolved: Dictionary = lobby._resolve_account_deck_submission(account_id, update_deck_id, false)
			if not bool(resolved.get("found", false)):
				_send_action_result(peer_id, false, str(resolved.get("message", "Unable to load that deck.")), tournament.id, "register")
				return
			if tournament.deck_policy == TournamentScript.DECK_POLICY_LOCKED and not bool(resolved.get("valid", false)):
				var error_message := str(resolved.get("message", "Choose a legal deck."))
				if error_message.is_empty():
					error_message = "Choose a legal deck."
				_send_action_result(peer_id, false, error_message, tournament.id, "register")
				return
			update_submission = resolved.get("deck", {}) as Dictionary
		var existing_entrant_id := str(existing_entrant.get("entrant_id", ""))
		if not tournament.set_entrant_deck(existing_entrant_id, update_submission):
			_send_action_result(peer_id, false, "Unable to update your deck.", tournament.id, "register")
			return
		_register_viewer(tournament.id, peer_id)
		_store(tournament)
		_send_action_result(peer_id, true, "Your deck was updated for %s." % tournament.name, tournament.id, "register")
		broadcast_snapshot(tournament)
		return

	if not tournament.can_accept_entrants() or not tournament.is_registration_open():
		_send_action_result(peer_id, false, "Registration is closed for this tournament.", tournament.id, "register")
		return

	var submission: Dictionary = {}
	var deck_id := str(payload.get("deck_id", "")).strip_edges()
	if deck_id.is_empty() and tournament.deck_policy == TournamentScript.DECK_POLICY_LOCKED:
		if lobby.profile_store != null:
			deck_id = lobby.profile_store.get_preferred_deck_id_for_account(account_id)
		if deck_id.is_empty() and lobby.deck_store != null:
			var saved_decks: Array = lobby.deck_store.list_decks(account_id)
			if not saved_decks.is_empty():
				deck_id = str(saved_decks[0].get("deck_id", saved_decks[0].get("id", "")))
	if not deck_id.is_empty() or tournament.deck_policy == TournamentScript.DECK_POLICY_LOCKED:
		var resolved: Dictionary = lobby._resolve_account_deck_submission(account_id, deck_id, false)
		if not bool(resolved.get("found", false)):
			_send_action_result(peer_id, false, str(resolved.get("message", "Unable to load that deck.")), tournament.id, "register")
			return
		if tournament.deck_policy == TournamentScript.DECK_POLICY_LOCKED and not bool(resolved.get("valid", false)):
			var error_message := str(resolved.get("message", "Choose a legal deck."))
			if error_message.is_empty():
				error_message = "Choose a legal deck."
			_send_action_result(peer_id, false, error_message, tournament.id, "register")
			return
		submission = resolved.get("deck", {}) as Dictionary

	var entrant := _build_human_entrant(tournament, session, submission)
	if not tournament.add_entrant(entrant):
		_send_action_result(peer_id, false, "Unable to add that entrant.", tournament.id, "register")
		return
	_register_viewer(tournament.id, peer_id)
	_store(tournament)
	_send_action_result(peer_id, true, "You are registered for %s." % tournament.name, tournament.id, "register")
	broadcast_snapshot(tournament)


func handle_submit_deck(peer_id: int, session: Dictionary, payload: Dictionary) -> void:
	var account_id := str(session.get("account_id", "")).strip_edges()
	if account_id.is_empty():
		_send_action_result(peer_id, false, "Sign in with an account to choose a deck.", "", "submit_deck")
		return
	var tournament := get_tournament(str(payload.get("tournament_id", "")))
	if tournament == null:
		_send_action_result(peer_id, false, "That tournament was not found.", "", "submit_deck")
		return
	var entrant := tournament.find_entrant_by_account(account_id)
	if entrant.is_empty():
		_send_action_result(peer_id, false, "You are not registered for this tournament.", tournament.id, "submit_deck")
		return
	if str(entrant.get("kind", "")) != "human":
		_send_action_result(peer_id, false, "Only players choose decks.", tournament.id, "submit_deck")
		return
	var entrant_id := str(entrant.get("entrant_id", ""))
	if tournament.status not in [TournamentScript.STATUS_LIVE, TournamentScript.STATUS_PAUSED, TournamentScript.STATUS_SEEDED, TournamentScript.STATUS_REGISTRATION]:
		_send_action_result(peer_id, false, "This tournament is not accepting deck choices.", tournament.id, "submit_deck")
		return
	var deck_id := str(payload.get("deck_id", "")).strip_edges()
	var resolved: Dictionary = lobby._resolve_account_deck_submission(account_id, deck_id, false)
	if not bool(resolved.get("found", false)):
		_send_action_result(peer_id, false, str(resolved.get("message", "Unable to load that deck.")), tournament.id, "submit_deck")
		return
	if not bool(resolved.get("valid", false)):
		var error_message := str(resolved.get("message", "Choose a legal deck."))
		if error_message.is_empty():
			error_message = "Choose a legal deck."
		_send_action_result(peer_id, false, error_message, tournament.id, "submit_deck")
		return
	var submission: Dictionary = resolved.get("deck", {}) as Dictionary
	if not tournament.set_entrant_deck(entrant_id, submission):
		_send_action_result(peer_id, false, "Unable to update your deck.", tournament.id, "submit_deck")
		return
	_register_viewer(tournament.id, peer_id)
	_store(tournament)
	# If all humans have chosen, open the round now.
	if tournament.status in [TournamentScript.STATUS_LIVE, TournamentScript.STATUS_PAUSED]:
		_open_round(tournament)
		_store(tournament)
	_send_action_result(peer_id, true, "Your deck was chosen for %s." % tournament.name, tournament.id, "submit_deck")
	broadcast_snapshot(tournament)


func handle_unregister(peer_id: int, session: Dictionary, payload: Dictionary) -> void:
	var account_id := str(session.get("account_id", "")).strip_edges()
	if account_id.is_empty():
		_send_action_result(peer_id, false, "Sign in with an account to leave a tournament.", "", "unregister")
		return
	var tournament := get_tournament(str(payload.get("tournament_id", "")))
	if tournament == null:
		_send_action_result(peer_id, false, "That tournament was not found.", "", "unregister")
		return
	var entrant := tournament.find_entrant_by_account(account_id)
	if entrant.is_empty():
		_send_action_result(peer_id, false, "You are not entered in this tournament.", tournament.id, "unregister")
		return
	if tournament.status not in [TournamentScript.STATUS_DRAFT, TournamentScript.STATUS_REGISTRATION]:
		_send_action_result(peer_id, false, "You can no longer leave this tournament.", tournament.id, "unregister")
		return
	var entrant_id := str(entrant.get("entrant_id", ""))
	if not tournament.remove_entrant(entrant_id):
		_send_action_result(peer_id, false, "Unable to remove your entry.", tournament.id, "unregister")
		return
	_register_viewer(tournament.id, peer_id)
	_store(tournament)
	_send_action_result(peer_id, true, "You left %s." % tournament.name, tournament.id, "unregister")
	broadcast_snapshot(tournament)


func handle_create(peer_id: int, session: Dictionary, payload: Dictionary) -> void:
	if not _require_admin(peer_id, session, "create"):
		return
	var tournament := TournamentScript.new(
		lobby._generate_id(8),
		str(payload.get("name", "Tournament")),
		str(session.get("account_id", "")),
		int(payload.get("size", 4)),
		int(payload.get("best_of", 1)),
		str(payload.get("deck_policy", TournamentScript.DECK_POLICY_LOCKED))
	)
	tournament.auto_advance = bool(payload.get("auto_advance", true))
	tournament.max_concurrent_matches = clampi(int(payload.get("max_concurrent_matches", 4)), 1, 16)
	tournaments[tournament.id] = tournament
	tournament.add_admin_log("create", tournament.organizer_account_id, tournament.to_snapshot("", true))
	_store(tournament)
	_register_viewer(tournament.id, peer_id)
	_send_action_result(peer_id, true, "Created %s." % tournament.name, tournament.id, "create")
	_send_tournament_list(peer_id, str(session.get("account_id", "")))
	broadcast_snapshot(tournament)


func handle_update(peer_id: int, session: Dictionary, payload: Dictionary) -> void:
	if not _require_admin(peer_id, session, "update"):
		return
	var tournament := get_tournament(str(payload.get("tournament_id", "")))
	if tournament == null:
		_send_action_result(peer_id, false, "That tournament was not found.", "", "update")
		return
	var expanded := payload.has("size")
	if expanded:
		if not tournament.can_edit_roster():
			_send_action_result(peer_id, false, "A tournament can only be expanded before the bracket starts.", tournament.id, "update")
			return
		var new_size := int(payload["size"])
		if new_size not in LobbyProtocolScript.TOURNAMENT_SIZES or new_size <= tournament.size:
			_send_action_result(peer_id, false, "Choose a larger tournament size.", tournament.id, "update")
			return
		tournament.size = new_size
	if payload.has("name"):
		tournament.name = str(payload.get("name", "")).strip_edges().substr(0, 80)
	if payload.has("registration_closes_unix"):
		tournament.registration_closes_unix = int(payload.get("registration_closes_unix", 0))
	if payload.has("round_deadline_seconds"):
		tournament.round_deadline_seconds = maxi(60, int(payload.get("round_deadline_seconds", tournament.round_deadline_seconds)))
	if payload.has("max_concurrent_matches"):
		tournament.max_concurrent_matches = clampi(int(payload.get("max_concurrent_matches", 4)), 1, 16)
	if payload.has("auto_advance"):
		tournament.auto_advance = bool(payload.get("auto_advance", true))
	tournament.add_admin_log("update", str(session.get("account_id", "")), payload)
	_store(tournament)
	var message := "Tournament expanded to %d seats." % tournament.size if expanded else "Tournament settings updated."
	_send_action_result(peer_id, true, message, tournament.id, "update")
	broadcast_snapshot(tournament)


func handle_status(peer_id: int, session: Dictionary, payload: Dictionary) -> void:
	if not _require_admin(peer_id, session, "status"):
		return
	var tournament := get_tournament(str(payload.get("tournament_id", "")))
	if tournament == null:
		_send_action_result(peer_id, false, "That tournament was not found.", "", "status")
		return
	var action := str(payload.get("action", ""))
	var message := _apply_status_action(tournament, action, payload, str(session.get("account_id", "")))
	if not message.is_empty():
		_send_action_result(peer_id, false, message, tournament.id, action)
		return
	_store(tournament, action == "cancel")
	var success_message := "Tournament %s." % action.replace("_", " ")
	if action == "cancel":
		success_message = "Tournament cancelled."
	elif action in ["retry_void_matches", "retry_void_bot_matches"]:
		success_message = "Eligible void matches requeued."
	_send_action_result(peer_id, true, success_message, tournament.id, action)
	broadcast_snapshot(tournament)
	_send_tournament_list(peer_id, str(session.get("account_id", "")))


func handle_add_user(peer_id: int, session: Dictionary, payload: Dictionary) -> void:
	const ACTION := "add_user"
	if not _require_admin(peer_id, session, ACTION):
		return
	var tournament := get_tournament(str(payload.get("tournament_id", "")))
	if tournament == null:
		_send_action_result(peer_id, false, "That tournament was not found.", "", ACTION)
		return
	if not tournament.can_accept_entrants():
		_send_action_result(peer_id, false, "Users can only be added before the bracket starts and while seats are open.", tournament.id, ACTION)
		return
	lobby._ensure_account_store()
	var account: Dictionary = lobby.account_store.get_account_by_username(str(payload.get("username", "")).strip_edges())
	var account_id := str(account.get("account_id", ""))
	if account_id.is_empty():
		_send_action_result(peer_id, false, "No account with that public username was found.", tournament.id, ACTION)
		return
	var username := str(account.get("username", ""))
	if not tournament.find_entrant_by_account(account_id).is_empty():
		_send_action_result(peer_id, false, "%s is already entered." % username, tournament.id, ACTION)
		return
	# Leave the deck unset so the added player can choose their own deck. The
	# tournament cannot start until every human entrant has chosen a legal deck.
	var entrant := _build_human_entrant(tournament, account, {})
	if not tournament.add_entrant(entrant):
		_send_action_result(peer_id, false, "Unable to add %s." % username, tournament.id, ACTION)
		return
	tournament.add_admin_log(ACTION, str(session.get("account_id", "")), {"entrant_id": entrant["entrant_id"]})
	_register_viewer(tournament.id, peer_id)
	_store(tournament)
	_send_action_result(peer_id, true, "Added %s to the tournament. They can choose their deck before the bracket starts." % username, tournament.id, ACTION)
	broadcast_snapshot(tournament)


func handle_add_bot(peer_id: int, session: Dictionary, payload: Dictionary) -> void:
	if not _require_admin(peer_id, session, "add_bot"):
		return
	var tournament := get_tournament(str(payload.get("tournament_id", "")))
	if tournament == null:
		_send_action_result(peer_id, false, "That tournament was not found.", "", "add_bot")
		return
	if not tournament.can_edit_roster():
		_send_action_result(peer_id, false, "Bots can only be added before the bracket starts.", tournament.id, "add_bot")
		return
	if _bot_batches_in_progress.has(tournament.id):
		_send_action_result(peer_id, false, "Bots are already being generated for this tournament.", tournament.id, "add_bot")
		return
	var remaining := tournament.size - tournament.entrant_count()
	if remaining <= 0:
		_send_action_result(peer_id, false, "The bracket is already full.", tournament.id, "add_bot")
		return
	var count := clampi(int(payload.get("count", 1)), 1, remaining)
	var god_name := str(payload.get("god_name", "")).strip_edges()
	var list_id := str(payload.get("list_id", "")).strip_edges()
	if not list_id.is_empty():
		count = 1
	var added := 0
	var reserved: Dictionary = {}
	for entrant in tournament.entrants:
		if str(entrant.get("kind", "")) != "bot":
			continue
		var bot_data: Dictionary = entrant.get("bot", {})
		if not list_id.is_empty() and str(bot_data.get("list_id", "")) == list_id:
			_send_action_result(peer_id, false, "That ladder bot is already entered.", tournament.id, "add_bot")
			return
		var reserved_god := str(bot_data.get("god_name", ""))
		if not reserved_god.is_empty():
			reserved[reserved_god] = int(reserved.get(reserved_god, 0)) + 1
	_bot_batches_in_progress[tournament.id] = true
	for index in range(count):
		if count > 4 and index > 0:
			# Deck generation can take many seconds in a large bracket. Let
			# the lobby service connections between decks.
			await Engine.get_main_loop().process_frame
			if not is_instance_valid(lobby):
				_bot_batches_in_progress.erase(tournament.id)
				return
			if not tournament.can_accept_entrants():
				break
		var entrant := _build_bot_entrant(tournament, reserved, god_name, list_id, index + 1)
		if entrant.is_empty():
			break
		if not tournament.add_entrant(entrant):
			lobby._remove_server_bot_session(str(entrant.get("lobby_session_id", "")))
			break
		var bot_data: Dictionary = entrant.get("bot", {})
		var bot_god := str(bot_data.get("god_name", ""))
		if not bot_god.is_empty():
			reserved[bot_god] = int(reserved.get(bot_god, 0)) + 1
		added += 1
	_bot_batches_in_progress.erase(tournament.id)
	if added <= 0:
		var message := "No legal bot deck could be prepared." if list_id.is_empty() else "That ladder bot is unavailable or its deck is no longer legal."
		_send_action_result(peer_id, false, message, tournament.id, "add_bot")
		return
	tournament.add_admin_log("add_bot", str(session.get("account_id", "")), {"count": added, "god_name": god_name, "list_id": list_id})
	_register_viewer(tournament.id, peer_id)
	_store(tournament)
	_send_action_result(peer_id, true, "Added %d bot entrant(s)." % added, tournament.id, "add_bot")
	broadcast_snapshot(tournament)


func handle_remove_entrant(peer_id: int, session: Dictionary, payload: Dictionary) -> void:
	if not _require_admin(peer_id, session, "remove_entrant"):
		return
	var tournament := get_tournament(str(payload.get("tournament_id", "")))
	if tournament == null:
		_send_action_result(peer_id, false, "That tournament was not found.", "", "remove_entrant")
		return
	var entrant_id := str(payload.get("entrant_id", "")).strip_edges()
	var entrant := tournament.find_entrant(entrant_id)
	if entrant.is_empty():
		_send_action_result(peer_id, false, "That entrant was not found.", tournament.id, "remove_entrant")
		return
	if tournament.status in [TournamentScript.STATUS_LIVE, TournamentScript.STATUS_PAUSED]:
		_send_action_result(peer_id, false, "Disqualify the entrant instead of removing them mid-bracket.", tournament.id, "remove_entrant")
		return
	if not tournament.remove_entrant(entrant_id):
		_send_action_result(peer_id, false, "Entrants can only be removed before the bracket starts.", tournament.id, "remove_entrant")
		return
	_cleanup_entrant_bot_session(tournament, entrant)
	if not tournament.matches.is_empty():
		_ensure_unique_seeds(tournament)
		if not tournament.build_bracket():
			tournament.matches.clear()
			tournament.bracket_size = 0
	tournament.add_admin_log("remove_entrant", str(session.get("account_id", "")), {"entrant_id": entrant_id})
	_register_viewer(tournament.id, peer_id)
	_store(tournament)
	_send_action_result(peer_id, true, "Entrant removed.", tournament.id, "remove_entrant")
	broadcast_snapshot(tournament)


func handle_disqualify(peer_id: int, session: Dictionary, payload: Dictionary) -> void:
	if not _require_admin(peer_id, session, "disqualify"):
		return
	var tournament := get_tournament(str(payload.get("tournament_id", "")))
	if tournament == null:
		_send_action_result(peer_id, false, "That tournament was not found.", "", "disqualify")
		return
	var entrant_id := str(payload.get("entrant_id", "")).strip_edges()
	var entrant := tournament.find_entrant(entrant_id)
	if entrant.is_empty():
		_send_action_result(peer_id, false, "That entrant was not found.", tournament.id, "disqualify")
		return
	tournament.set_entrant_status(entrant_id, TournamentScript.ENTRANT_DISQUALIFIED)
	for bracket_match in tournament.matches:
		var side_a := str(bracket_match.get("a_entrant_id", ""))
		var side_b := str(bracket_match.get("b_entrant_id", ""))
		if (side_a != entrant_id and side_b != entrant_id) \
				or str(bracket_match.get("state", "")) in [TournamentScript.MATCH_DONE, TournamentScript.MATCH_VOID]:
			continue
		if str(bracket_match.get("state", "")) == TournamentScript.MATCH_ASSIGNED:
			_abort_tournament_match(tournament, bracket_match, "Entrant disqualified by admin.")
		tournament.void_match(str(bracket_match.get("key", "")), "Entrant disqualified")
	tournament.add_admin_log("disqualify", str(session.get("account_id", "")), {
		"entrant_id": entrant_id,
		"reason": str(payload.get("reason", "")).strip_edges().substr(0, 300),
	})
	_store(tournament)
	_send_action_result(peer_id, true, "Entrant disqualified.", tournament.id, "disqualify")
	broadcast_snapshot(tournament)


func handle_advance_round(peer_id: int, session: Dictionary, payload: Dictionary) -> void:
	if not _require_admin(peer_id, session, "advance_round"):
		return
	var tournament := get_tournament(str(payload.get("tournament_id", "")))
	if tournament == null:
		_send_action_result(peer_id, false, "That tournament was not found.", "", "advance_round")
		return
	var message := _advance_round(tournament, str(session.get("account_id", "")))
	if not message.is_empty():
		_send_action_result(peer_id, false, message, tournament.id, "advance_round")
		return
	_store(tournament)
	_send_action_result(peer_id, true, "Round %d is open." % tournament.round, tournament.id, "advance_round")
	broadcast_snapshot(tournament)


func handle_report_result(peer_id: int, session: Dictionary, payload: Dictionary) -> void:
	if not _require_admin(peer_id, session, "report_result"):
		return
	var tournament := get_tournament(str(payload.get("tournament_id", "")))
	if tournament == null:
		_send_action_result(peer_id, false, "That tournament was not found.", "", "report_result")
		return
	var bracket_match := tournament.get_match(str(payload.get("match_key", "")))
	if bracket_match.is_empty():
		_send_action_result(peer_id, false, "That bracket match was not found.", tournament.id, "report_result")
		return
	var bracket_state := str(bracket_match.get("state", ""))
	if bracket_state not in [
		TournamentScript.MATCH_VOID,
		TournamentScript.MATCH_WAITING,
		TournamentScript.MATCH_ROOM_OPEN,
		TournamentScript.MATCH_ASSIGNED,
	]:
		_send_action_result(peer_id, false, "Only unresolved matches can be overridden.", tournament.id, "report_result")
		return
	var winner_id := str(payload.get("winner_entrant_id", "")).strip_edges()
	if winner_id != str(bracket_match.get("a_entrant_id", "")) and winner_id != str(bracket_match.get("b_entrant_id", "")):
		_send_action_result(peer_id, false, "The winner must be one of the paired entrants.", tournament.id, "report_result")
		return
	var score: Dictionary = bracket_match.get("score", {})
	if payload.has("score_a") and payload.has("score_b"):
		score = {"a": maxi(0, int(payload.get("score_a", 0))), "b": maxi(0, int(payload.get("score_b", 0)))}
		bracket_match["score"] = score
	# Abort only after the override is known to be valid. The match_closed
	# handler runs synchronously and can void the bracket match, so this must
	# happen before the override result is recorded.
	if bracket_state == TournamentScript.MATCH_ASSIGNED:
		_abort_tournament_match(tournament, bracket_match, "Admin result override.")
	if not tournament.record_match_result(str(bracket_match.get("key", "")), winner_id, score):
		_send_action_result(peer_id, false, "Unable to record that result.", tournament.id, "report_result")
		return
	tournament.add_admin_log("report_result", str(session.get("account_id", "")), {
		"match_key": str(bracket_match.get("key", "")),
		"winner_entrant_id": winner_id,
		"reason": str(payload.get("reason", "")).strip_edges().substr(0, 300),
	})
	_close_match_room(tournament, bracket_match)
	_store(tournament)
	_send_action_result(peer_id, true, "Result recorded.", tournament.id, "report_result")
	broadcast_snapshot(tournament)
	_check_round_complete(tournament)


# --- Match lifecycle ---------------------------------------------------------

func on_match_closed(room, final_status: String, match_result: Dictionary = {}) -> void:
	if lobby == null or room == null:
		return
	var tournament := get_tournament(str(room.tournament_id).strip_edges())
	if tournament == null:
		return
	var bracket_match := tournament.get_match(str(room.tournament_match_key).strip_edges())
	if bracket_match.is_empty():
		return
	# Cancelled/finished brackets and already settled matches are immutable;
	# a late supervisor close should not rewrite the result.
	if tournament.status in [TournamentScript.STATUS_FINISHED, TournamentScript.STATUS_CANCELLED]:
		return
	if str(bracket_match.get("state", "")) in [TournamentScript.MATCH_DONE, TournamentScript.MATCH_VOID]:
		return
	var match_id := str(room.assigned_match_id).strip_edges()
	if final_status == MatchSessionScript.STATUS_FINISHED:
		# The match runtime reports the winner through the supervisor's close
		# signal. That is the primary path: it cannot race the result-file cache.
		var result := _resolve_reported_result(tournament, bracket_match, match_result, match_id)
		if str(result.get("winner_entrant_id", "")).strip_edges().is_empty():
			result = _resolve_authoritative_winner(tournament, bracket_match, match_id)
		var winner_id := str(result.get("winner_entrant_id", ""))
		var score: Dictionary = result.get("score", bracket_match.get("score", {}))
		var recovered_by_slot := false
		if winner_id.is_empty():
			# Last resort before a void: the result file is durable even when the
			# supervisor's report and the match-id lookup both lost the pairing.
			# A void is terminal, and this match was actually played.
			var recovered := _recover_void_from_history(tournament, bracket_match)
			winner_id = str(recovered.get("winner_entrant_id", ""))
			if not winner_id.is_empty():
				score = recovered.get("score", score)
				recovered_by_slot = true
		if not winner_id.is_empty():
			if recovered_by_slot:
				print("TournamentRunner: recovered the recorded result for %s/%s after the close report missed it." % [
					tournament.id, str(bracket_match.get("key", ""))
				])
				tournament.add_admin_log("bracket_result_recovery", "", {
					"match_key": str(bracket_match.get("key", "")),
					"server_match_id": match_id,
					"winner_entrant_id": winner_id,
				})
			tournament.record_match_result(
				str(bracket_match.get("key", "")),
				winner_id,
				score
			)
		else:
			tournament.void_match(str(bracket_match.get("key", "")), MISSING_RESULT_VOID_NOTE)
	else:
		# An abandoned close does not always mean no result was recorded: the
		# match runtime writes the ladder result before it writes STATUS_FINISHED,
		# so a crash in the series-completion path (or an external kill during
		# the reconnect window) can leave a valid result file behind. Recover it
		# before voiding so the bracket does not drop a match that was actually
		# played.
		var abandoned_result := _resolve_authoritative_winner(tournament, bracket_match, match_id)
		var abandoned_winner := str(abandoned_result.get("winner_entrant_id", ""))
		var abandoned_score: Dictionary = abandoned_result.get("score", bracket_match.get("score", {}))
		var abandoned_recovered := false
		if abandoned_winner.is_empty():
			var recovered := _recover_void_from_history(tournament, bracket_match)
			abandoned_winner = str(recovered.get("winner_entrant_id", ""))
			if not abandoned_winner.is_empty():
				abandoned_score = recovered.get("score", abandoned_score)
				abandoned_recovered = true
		if not abandoned_winner.is_empty():
			if abandoned_recovered:
				print("TournamentRunner: recovered the recorded result for %s/%s after an abandoned close." % [
					tournament.id, str(bracket_match.get("key", ""))
				])
				tournament.add_admin_log("bracket_result_recovery", "", {
					"match_key": str(bracket_match.get("key", "")),
					"server_match_id": match_id,
					"winner_entrant_id": abandoned_winner,
				})
			tournament.record_match_result(
				str(bracket_match.get("key", "")),
				abandoned_winner,
				abandoned_score
			)
		else:
			tournament.void_match(str(bracket_match.get("key", "")), "Match ended with status %s." % final_status)
	_close_match_room(tournament, bracket_match)
	_store(tournament)
	broadcast_snapshot(tournament)
	_check_round_complete(tournament)


## A launch failure leaves the pairing unplayable; record why and void it so the
## round can still complete, instead of retrying forever.
func on_match_launch_failed(room, reason: String) -> void:
	if lobby == null or room == null:
		return
	var tournament := get_tournament(str(room.tournament_id).strip_edges())
	if tournament == null:
		return
	var bracket_match := tournament.get_match(str(room.tournament_match_key).strip_edges())
	if bracket_match.is_empty() or str(bracket_match.get("state", "")) == TournamentScript.MATCH_DONE:
		return
	bracket_match["last_assignment_error"] = reason.strip_edges().substr(0, 200)
	tournament.void_match(str(bracket_match.get("key", "")), "Match server launch failed")
	_store(tournament)
	broadcast_snapshot(tournament)
	_check_round_complete(tournament)


## A bot-vs-bot pairing has been handed to a volunteer client's local worker.
## It is not a live supervisor session, but the bracket still needs the
## authoritative result id so a completed report can resolve this match.
func on_match_assigned(room) -> void:
	if lobby == null or room == null:
		return
	var tournament := get_tournament(str(room.tournament_id).strip_edges())
	if tournament == null or tournament.status != TournamentScript.STATUS_LIVE:
		return
	var key := str(room.tournament_match_key).strip_edges()
	var bracket_match := tournament.get_match(key)
	if bracket_match.is_empty() or str(bracket_match.get("state", "")) != TournamentScript.MATCH_ROOM_OPEN:
		return
	tournament.set_match_assignment(key, str(room.room_id), str(room.assigned_match_id))
	_store(tournament)
	broadcast_snapshot(tournament)


## The volunteer stopped before reporting. Reopen the pairing so it can be
## offered to another local host; a settled/cancelled bracket is immutable.
func on_match_assignment_released(room, reason: String) -> void:
	if lobby == null or room == null:
		return
	var tournament := get_tournament(str(room.tournament_id).strip_edges())
	if tournament == null or tournament.status in [TournamentScript.STATUS_FINISHED, TournamentScript.STATUS_CANCELLED]:
		return
	var bracket_match := tournament.get_match(str(room.tournament_match_key).strip_edges())
	if bracket_match.is_empty() or str(bracket_match.get("state", "")) != TournamentScript.MATCH_ASSIGNED:
		return
	bracket_match["state"] = TournamentScript.MATCH_ROOM_OPEN
	bracket_match["server_match_id"] = ""
	bracket_match["note"] = reason.strip_edges().substr(0, 200)
	_pending_append(str(room.room_id))
	_store(tournament)
	broadcast_snapshot(tournament)


## Resolve the bracket from the outcome the match runtime reported over the
## supervisor's close signal. Same seat mapping the result file uses, but it
## cannot miss a result that a 30-second cache-scan gate has not picked up yet.
func _resolve_reported_result(
	tournament: Tournament,
	bracket_match: Dictionary,
	match_result: Dictionary,
	match_id: String
) -> Dictionary:
	if match_result.is_empty():
		return {}
	var winner_index := int(match_result.get("winner_index", -1))
	var session_ids_variant = match_result.get("player_session_ids", [])
	if winner_index < 0 or not (session_ids_variant is Array):
		return {}
	var session_ids: Array = session_ids_variant as Array
	if winner_index >= session_ids.size():
		return {}
	var players: Array[Dictionary] = []
	for player_index in session_ids.size():
		var session_id := str(session_ids[player_index]).strip_edges()
		if session_id.is_empty():
			continue
		players.append({
			"session_id": session_id,
			"player_index": player_index,
			"result": "win" if player_index == winner_index else "loss",
		})
	if players.is_empty():
		return {}
	var series_data = match_result.get("series", {})
	return _resolve_winner_from_entry(tournament, bracket_match, {
		"players": players,
		"series": series_data if series_data is Dictionary else {},
	}, match_id)


func _resolve_authoritative_winner(tournament: Tournament, bracket_match: Dictionary, match_id: String) -> Dictionary:
	lobby._ensure_match_history_store()
	var entry: Dictionary = lobby.match_history_store.get_match_entry(match_id)
	return _resolve_winner_from_entry(tournament, bracket_match, _validated_tournament_entry(tournament, bracket_match, entry), match_id)


func _validated_tournament_entry(tournament: Tournament, bracket_match: Dictionary, entry: Dictionary) -> Dictionary:
	if entry.is_empty():
		return {}
	var expected_key := str(bracket_match.get("key", "")).strip_edges()
	var result_key := str(entry.get("tournament_match_key", "")).strip_edges()
	if not result_key.is_empty() and not expected_key.is_empty() and result_key != expected_key:
		return {}
	var result_tournament_id := str(entry.get("tournament_id", "")).strip_edges()
	if not result_tournament_id.is_empty() and result_tournament_id != tournament.id:
		return {}
	return entry


func _resolve_winner_from_entry(tournament: Tournament, bracket_match: Dictionary, entry: Dictionary, match_id: String) -> Dictionary:
	var a_entrant_id := str(bracket_match.get("a_entrant_id", ""))
	var b_entrant_id := str(bracket_match.get("b_entrant_id", ""))
	var a_session := _session_id_for_entrant(tournament, a_entrant_id)
	var b_session := _session_id_for_entrant(tournament, b_entrant_id)
	var score: Dictionary = {"a": 0, "b": 0}
	var match_session = lobby.get_match_session(match_id)
	if match_session != null:
		score = {
			"a": int(match_session.series_wins_by_session.get(a_session, 0)),
			"b": int(match_session.series_wins_by_session.get(b_session, 0)),
		}
	if not entry.is_empty():
		# Result files are written before the supervisor erases the in-memory
		# session, so the recorded series snapshot is the durable score source.
		var series_data = entry.get("series", {})
		if series_data is Dictionary:
			var wins_variant = (series_data as Dictionary).get("wins", [])
			var wins: Array = []
			if wins_variant is Array:
				wins = wins_variant as Array
			var wins_by_entrant: Dictionary = {}
			for player_variant in entry.get("players", []):
				if not (player_variant is Dictionary):
					continue
				var player_entry: Dictionary = player_variant as Dictionary
				var player_index := int(player_entry.get("player_index", -1))
				if player_index < 0 or player_index >= wins.size():
					continue
				var wins_entrant_id := _entrant_id_for_result_player(tournament, bracket_match, player_entry)
				if wins_entrant_id.is_empty():
					continue
				wins_by_entrant[wins_entrant_id] = int(wins[player_index])
			if not wins_by_entrant.is_empty():
				score = {
					"a": int(wins_by_entrant.get(a_entrant_id, 0)),
					"b": int(wins_by_entrant.get(b_entrant_id, 0)),
				}
		for player_variant in entry.get("players", []):
			if not (player_variant is Dictionary):
				continue
			var player_entry: Dictionary = player_variant as Dictionary
			if str(player_entry.get("result", "")).strip_edges().to_lower() != "win":
				continue
			var winner_entrant_id := _entrant_id_for_result_player(tournament, bracket_match, player_entry)
			if winner_entrant_id.is_empty():
				continue
			return {
				"winner_entrant_id": winner_entrant_id,
				"score": score,
			}
	# Fallback: a decisive in-memory series is still authoritative enough when
	# the result file was lost during a supervisor restart.
	if match_session != null and int(score.get("a", 0)) != int(score.get("b", 0)):
		var winner_session := a_session if int(score.get("a", 0)) > int(score.get("b", 0)) else b_session
		var entrant := tournament.find_entrant_by_session(winner_session)
		if not entrant.is_empty():
			return {"winner_entrant_id": str(entrant.get("entrant_id", "")), "score": score}
	return {"winner_entrant_id": "", "score": score}


## Map one player entry from a result file back to a bracket entrant. The seat
## map persisted at pairing time is the durable path: after a lobby restart a
## bot entrant gets a new lobby session, so the launch-time session id in the
## result file no longer matches the entrant's current session.
func _entrant_id_for_result_player(tournament: Tournament, bracket_match: Dictionary, player_entry: Dictionary) -> String:
	var session_id := str(player_entry.get("session_id", "")).strip_edges()
	var seat_map = bracket_match.get("seat_entrant_by_session", {})
	if seat_map is Dictionary and not session_id.is_empty():
		var seat_entrant_id := str((seat_map as Dictionary).get(session_id, "")).strip_edges()
		if not seat_entrant_id.is_empty() and not tournament.find_entrant(seat_entrant_id).is_empty():
			return seat_entrant_id
	if not session_id.is_empty():
		var session_entrant := tournament.find_entrant_by_session(session_id)
		if not session_entrant.is_empty():
			return str(session_entrant.get("entrant_id", ""))
	var account_id := str(player_entry.get("account_id", "")).strip_edges()
	if not account_id.is_empty():
		var account_entrant := tournament.find_entrant_by_account(account_id)
		if not account_entrant.is_empty():
			return str(account_entrant.get("entrant_id", ""))
	# Older brackets have no seat map. Match the display name only when it
	# identifies exactly one side of this pairing.
	return _entrant_id_by_display_name(tournament, bracket_match, player_entry)


func _entrant_id_by_display_name(tournament: Tournament, bracket_match: Dictionary, player_entry: Dictionary) -> String:
	var player_name := str(player_entry.get("player_name", "")).strip_edges()
	var username := str(player_entry.get("username", "")).strip_edges()
	if player_name.is_empty() and username.is_empty():
		return ""
	var candidates: Array[String] = []
	for side in ["a_entrant_id", "b_entrant_id"]:
		var entrant := tournament.find_entrant(str(bracket_match.get(side, "")))
		if entrant.is_empty():
			continue
		var entrant_name := str(entrant.get("player_name", "")).strip_edges()
		var entrant_username := str(entrant.get("username", "")).strip_edges()
		if (not player_name.is_empty() and player_name == entrant_name) \
				or (not username.is_empty() and username == entrant_username):
			candidates.append(str(entrant.get("entrant_id", "")))
	if candidates.size() == 1:
		return candidates[0]
	return ""


# --- Status actions ----------------------------------------------------------

func _apply_status_action(tournament: Tournament, action: String, payload: Dictionary, admin_account_id: String) -> String:
	match action:
		"open_registration":
			if tournament.status not in [TournamentScript.STATUS_DRAFT, TournamentScript.STATUS_REGISTRATION]:
				return "Registration can only be opened before the bracket starts."
			tournament.status = TournamentScript.STATUS_REGISTRATION
			if payload.has("registration_closes_unix"):
				tournament.registration_closes_unix = int(payload.get("registration_closes_unix", 0))
			if tournament.registration_closes_unix <= 0:
				tournament.registration_closes_unix = int(Time.get_unix_time_from_system()) + TournamentScript.DEFAULT_REGISTRATION_SECONDS
		"close_registration":
			if tournament.status != TournamentScript.STATUS_REGISTRATION:
				return "Registration is not open."
			tournament.registration_closes_unix = int(Time.get_unix_time_from_system())
			tournament.status = TournamentScript.STATUS_SEEDED
			# Refresh ratings so the seeding page previews the current ladder
			# order even before the admin saves or starts the bracket.
			_apply_rating_seeds(tournament)
		"seed":
			if not tournament.can_edit_roster():
				return "Seeding can only be changed before the bracket starts."
			if tournament.entrants.size() < 2:
				return "At least two entrants are required to seed a bracket."
			var seeds: Array = payload.get("seeds", []) if payload.get("seeds") is Array else []
			if bool(payload.get("require_current_roster", false)) and not _seeds_cover_roster(tournament, seeds):
				return "The roster changed. Refresh the bracket and review the seeding again."
			var mode := str(payload.get("seed_mode", TournamentScript.SEED_MANUAL if not seeds.is_empty() else TournamentScript.SEED_RANK))
			if mode == TournamentScript.SEED_RANK:
				_apply_rating_seeds(tournament)
				tournament.seed_entrants(TournamentScript.SEED_RANK)
			else:
				tournament.seed_entrants(mode, seeds)
			tournament.status = TournamentScript.STATUS_SEEDED
			tournament.build_bracket()
		"start":
			if tournament.status in [TournamentScript.STATUS_FINISHED, TournamentScript.STATUS_CANCELLED]:
				return "This tournament is already closed."
			if tournament.entrants.size() < 2:
				return "At least two entrants are required to start."
			_ensure_unique_seeds(tournament)
			if not tournament.build_bracket():
				return "Unable to build the bracket."
			# Humans choose their decks on a dedicated screen once the tournament is
			# live; do not block starting on missing human decks. Bots already have
			# their normal decklists assigned at entrant creation.
			tournament.status = TournamentScript.STATUS_LIVE
			tournament.round = 1
			pending_advances.erase(tournament.id)
			_open_round(tournament)
		"pause":
			if tournament.status != TournamentScript.STATUS_LIVE:
				return "Only a live tournament can be paused."
			tournament.status = TournamentScript.STATUS_PAUSED
		"resume":
			if tournament.status != TournamentScript.STATUS_PAUSED:
				return "Only a paused tournament can be resumed."
			tournament.status = TournamentScript.STATUS_LIVE
			_open_round(tournament)
		"retry_void_matches", "retry_void_bot_matches":
			return _retry_void_matches(tournament, admin_account_id, action)
		"cancel":
			if tournament.status in [TournamentScript.STATUS_FINISHED, TournamentScript.STATUS_CANCELLED]:
				return "This tournament is already closed."
			var room_ids := _tournament_room_ids(tournament)
			tournament.status = TournamentScript.STATUS_CANCELLED
			tournament.finished_unix = int(Time.get_unix_time_from_system())
			for bracket_match in tournament.matches:
				var match_state := str(bracket_match.get("state", ""))
				if match_state == TournamentScript.MATCH_ASSIGNED:
					_abort_tournament_match(tournament, bracket_match, "Tournament %s was cancelled." % tournament.name)
				if match_state in [
					TournamentScript.MATCH_PENDING,
					TournamentScript.MATCH_WAITING,
					TournamentScript.MATCH_ROOM_OPEN,
					TournamentScript.MATCH_ASSIGNED,
				]:
					tournament.void_match(str(bracket_match.get("key", "")), "Tournament cancelled")
					bracket_match["lobby_room_id"] = ""
					bracket_match["server_match_id"] = ""
					bracket_match["deadline_unix"] = 0
			var remaining_assignments: Array[String] = []
			for room_id_variant in pending_assignments:
				var room_id := str(room_id_variant)
				if not room_ids.has(room_id):
					remaining_assignments.append(room_id)
			pending_assignments = remaining_assignments
			pending_advances.erase(tournament.id)
			for failure_key in assignment_failures_by_key.keys():
				if str(failure_key).begins_with("%s:" % tournament.id):
					assignment_failures_by_key.erase(failure_key)
			for room_id in room_ids:
				lobby._close_room(room_id, "Tournament %s was cancelled." % tournament.name)
			_cleanup_tournament_bots(tournament)
			broadcast_tournament_list()
		_:
			return "Unknown tournament action."
	tournament.add_admin_log(action, admin_account_id)
	return ""


func _retry_void_matches(tournament: Tournament, admin_account_id: String, action: String) -> String:
	var retryable := tournament.get_retryable_void_matches(action == "retry_void_bot_matches")
	if retryable.is_empty():
		return "The current round has no eligible void matches to retry."
	var requeued_keys: Array[String] = []
	for bracket_match in retryable:
		pending_assignments.erase(str(bracket_match.get("lobby_room_id", "")))
		_close_match_room(tournament, bracket_match)
		bracket_match["state"] = TournamentScript.MATCH_PENDING
		bracket_match["server_match_id"] = ""
		bracket_match["score"] = {"a": 0, "b": 0}
		bracket_match["note"] = ""
		bracket_match["last_assignment_error"] = ""
		bracket_match["deadline_unix"] = 0
		var match_key := str(bracket_match["key"])
		assignment_failures_by_key.erase("%s:%s" % [tournament.id, match_key])
		requeued_keys.append(match_key)
	tournament.status = TournamentScript.STATUS_LIVE
	pending_advances.erase(tournament.id)
	tournament.add_admin_log(action, admin_account_id, {"match_keys": requeued_keys})
	_open_round(tournament)
	return ""


func _seeds_cover_roster(tournament: Tournament, seeds: Array) -> bool:
	if seeds.size() != tournament.entrant_count():
		return false
	var seen: Dictionary = {}
	for entrant_id in seeds:
		if not entrant_id is String or seen.has(entrant_id) or tournament.find_entrant(entrant_id).is_empty():
			return false
		seen[entrant_id] = true
	return true


func _advance_round(tournament: Tournament, admin_account_id: String) -> String:
	if tournament.status not in [TournamentScript.STATUS_LIVE, TournamentScript.STATUS_PAUSED]:
		return "The tournament is not live."
	if not tournament.is_round_complete(tournament.round):
		return "Round %d is still in progress." % tournament.round
	if tournament.has_void_matches(tournament.round):
		return "Resolve the voided matches in round %d first." % tournament.round
	var final_match := tournament.get_final_match()
	var final_match_settled := not final_match.is_empty() \
		and int(final_match.get("round", 0)) == tournament.round \
		and str(final_match.get("state", "")) == TournamentScript.MATCH_DONE \
		and not str(final_match.get("winner_entrant_id", "")).strip_edges().is_empty()
	if not tournament.champion_entrant_id.is_empty() or final_match_settled:
		_finish_tournament(tournament, admin_account_id)
		return ""
	tournament.round += 1
	tournament.status = TournamentScript.STATUS_LIVE
	pending_advances.erase(tournament.id)
	tournament.add_admin_log("advance_round", admin_account_id, {"round": tournament.round})
	_open_round(tournament)
	return ""


# --- Pairing ----------------------------------------------------------------

func _open_round(tournament: Tournament) -> void:
	# Wait for every human entrant to choose their deck before preparing rooms.
	var missing_deck := _first_entrant_missing_deck(tournament)
	if not missing_deck.is_empty() and tournament.find_entrant(missing_deck).get("kind", "") == "human":
		_store(tournament)
		broadcast_snapshot(tournament)
		return
	for bracket_match in tournament.get_round_matches(tournament.round):
		var state := str(bracket_match.get("state", ""))
		if state in [TournamentScript.MATCH_DONE, TournamentScript.MATCH_VOID, TournamentScript.MATCH_ASSIGNED]:
			continue
		if state == TournamentScript.MATCH_ROOM_OPEN and not _pending_has(str(bracket_match.get("lobby_room_id", ""))):
			_pending_append(str(bracket_match.get("lobby_room_id", "")))
		if state in [TournamentScript.MATCH_PENDING, TournamentScript.MATCH_WAITING]:
			var prepared := _prepare_pairing_room(tournament, bracket_match)
			if prepared:
				_pending_append(str(bracket_match.get("lobby_room_id", "")))
			else:
				bracket_match["state"] = TournamentScript.MATCH_WAITING
				if int(bracket_match.get("deadline_unix", 0)) <= 0:
					bracket_match["deadline_unix"] = int(Time.get_unix_time_from_system()) + tournament.round_deadline_seconds
	_store(tournament)


func _prepare_pairing_room(tournament: Tournament, bracket_match: Dictionary) -> bool:
	var a_id := str(bracket_match.get("a_entrant_id", ""))
	var b_id := str(bracket_match.get("b_entrant_id", ""))
	if a_id.is_empty() or b_id.is_empty():
		return false
	var a_entrant := tournament.find_entrant(a_id)
	var b_entrant := tournament.find_entrant(b_id)
	if a_entrant.is_empty() or b_entrant.is_empty():
		return false
	var a_session := _session_id_for_entrant(tournament, a_id)
	var b_session := _session_id_for_entrant(tournament, b_id)
	if a_session.is_empty() or b_session.is_empty() or a_session == b_session:
		bracket_match["last_assignment_error"] = "An entrant is offline."
		return false
	if not _is_session_available_for_tournament(a_session) or not _is_session_available_for_tournament(b_session):
		bracket_match["last_assignment_error"] = "An entrant is still in another match."
		return false

	var a_submission := _deck_for_entrant(tournament, a_entrant, a_session)
	var b_submission := _deck_for_entrant(tournament, b_entrant, b_session)
	if a_submission.is_empty() or b_submission.is_empty():
		bracket_match["last_assignment_error"] = "An entrant has no legal deck."
		return false

	# Mixed human/bot rooms must be hosted by the human. Otherwise _assign_match
	# treats the bot host as a ranked challenge and rewrites its deck locally.
	var host_session := a_session
	var guest_session := b_session
	if str(a_entrant.get("kind", "")) != "human" and str(b_entrant.get("kind", "")) == "human":
		host_session = b_session
		guest_session = a_session
	_leave_existing_room_if_open(host_session)
	_leave_existing_room_if_open(guest_session)
	var room = lobby._create_room_for_session(host_session, true, tournament.best_of)
	if room == null:
		return false
	if not room.add_member(guest_session):
		lobby._close_room(str(room.room_id))
		return false
	lobby.room_id_by_session[guest_session] = str(room.room_id)
	room.is_ranked = true
	room.best_of = tournament.best_of
	room.tournament_id = tournament.id
	room.tournament_match_key = str(bracket_match.get("key", ""))
	room.tournament_name = tournament.name
	room.tournament_round_label = "Round %d" % tournament.round
	room.is_bot_self_play = str(a_entrant.get("kind", "")) == "bot" and str(b_entrant.get("kind", "")) == "bot"
	var host_submission := a_submission if host_session == a_session else b_submission
	var guest_submission := b_submission if host_session == a_session else a_submission
	if not lobby._store_deck_submission_in_room(room, host_session, host_submission) \
			or not lobby._store_deck_submission_in_room(room, guest_session, guest_submission):
		lobby._close_room(str(room.room_id))
		bracket_match["last_assignment_error"] = "Could not submit tournament decks."
		return false
	room.set_ready(host_session, true)
	room.set_ready(guest_session, true)
	# Persist the launch session for each bracket seat so a result file can be
	# mapped back to its entrant after a restart recreates bot sessions.
	bracket_match["seat_entrant_by_session"] = {
		a_session: a_id,
		b_session: b_id,
	}
	bracket_match["lobby_room_id"] = str(room.room_id)
	bracket_match["state"] = TournamentScript.MATCH_ROOM_OPEN
	bracket_match["deadline_unix"] = int(Time.get_unix_time_from_system()) + tournament.round_deadline_seconds
	bracket_match["last_assignment_error"] = ""
	lobby._emit_room_updates(room)
	return true


func _is_session_available_for_tournament(session_id: String) -> bool:
	var session: Dictionary = lobby.sessions_by_id.get(session_id, {})
	if session.is_empty():
		return false
	if bool(session.get("is_bot", false)):
		return true
	if not bool(session.get("connected", false)):
		return false
	var room_id := str(lobby.room_id_by_session.get(session_id, ""))
	if room_id.is_empty() or not lobby.rooms_by_id.has(room_id):
		return true
	var room = lobby.rooms_by_id[room_id]
	return str(room.status) != LobbyRoomScript.STATUS_IN_MATCH


func _leave_existing_room_if_open(session_id: String) -> void:
	var room_id := str(lobby.room_id_by_session.get(session_id, ""))
	if room_id.is_empty() or not lobby.rooms_by_id.has(room_id):
		return
	var room = lobby.rooms_by_id[room_id]
	if str(room.status) == LobbyRoomScript.STATUS_IN_MATCH:
		return
	lobby._leave_room_for_session(session_id)


func _tick_assignments() -> void:
	if lobby == null or lobby.match_supervisor == null:
		return
	pending_assignments = _filter_pending_assignments()
	if pending_assignments.is_empty():
		return
	var human_rooms: Array[String] = []
	var bot_rooms: Array[String] = []
	for room_id in pending_assignments:
		if _tournament_room_has_human(room_id):
			human_rooms.append(room_id)
		else:
			bot_rooms.append(room_id)
	var live_by_tournament := _live_match_counts()
	for room_id in human_rooms + bot_rooms:
		var room = lobby.rooms_by_id.get(room_id, null)
		if room == null:
			continue
		var tournament := get_tournament(str(room.tournament_id))
		if tournament == null or tournament.status != TournamentScript.STATUS_LIVE:
			continue
		var live_count := int(live_by_tournament.get(tournament.id, 0))
		if live_count >= tournament.max_concurrent_matches:
			continue
		var has_human := _tournament_room_has_human(room_id)
		if has_human:
			var blocker := str(lobby.match_supervisor.get_human_match_capacity_blocker()).strip_edges()
			if not blocker.is_empty():
				_log_capacity_blocker(tournament.id, blocker)
				continue
		lobby._assign_match(room)
		# Bot-vs-bot pairings wait for a volunteer local worker instead of a
		# supervisor match id. They are not launch failures and must not be
		# voided while a worker is being found.
		if lobby.is_tournament_bot_work_pending(str(room.room_id)):
			_store(tournament)
			broadcast_snapshot(tournament)
			continue
		var bracket_match := tournament.get_match(str(room.tournament_match_key))
		if bracket_match.is_empty():
			continue
		if not str(room.assigned_match_id).strip_edges().is_empty():
			var match_key := str(bracket_match.get("key", ""))
			tournament.set_match_assignment(match_key, str(room.room_id), str(room.assigned_match_id))
			assignment_failures_by_key.erase("%s:%s" % [tournament.id, match_key])
			bracket_match["deadline_unix"] = 0
			live_by_tournament[tournament.id] = live_count + 1
		else:
			bracket_match["last_assignment_error"] = str(lobby.match_supervisor.last_create_match_error).strip_edges().substr(0, 200)
			_record_assignment_failure(tournament, bracket_match)
		_store(tournament)
		broadcast_snapshot(tournament)
	pending_assignments = _filter_pending_assignments()


func _filter_pending_assignments() -> Array[String]:
	var result: Array[String] = []
	for room_id_variant in pending_assignments:
		var room_id := str(room_id_variant)
		if not lobby.rooms_by_id.has(room_id):
			continue
		var room = lobby.rooms_by_id[room_id]
		if str(room.tournament_id).strip_edges().is_empty():
			continue
		if str(room.status) == LobbyRoomScript.STATUS_IN_MATCH or not str(room.assigned_match_id).strip_edges().is_empty():
			continue
		result.append(room_id)
	return result


func _pending_has(room_id: String) -> bool:
	var resolved := room_id.strip_edges()
	if resolved.is_empty():
		return false
	return pending_assignments.has(resolved)


func _pending_append(room_id: String) -> void:
	var resolved := room_id.strip_edges()
	if resolved.is_empty() or pending_assignments.has(resolved):
		return
	pending_assignments.append(resolved)


func _live_match_counts() -> Dictionary:
	var result: Dictionary = {}
	for tournament_variant in tournaments.values():
		var tournament: Tournament = tournament_variant as Tournament
		if tournament == null:
			continue
		var count := 0
		for bracket_match in tournament.matches:
			# Only a launched match consumes a concurrency slot. A prepared room
			# is still waiting in pending_assignments; counting it here would
			# deadlock max_concurrent_matches=1 before its first assignment.
			if str(bracket_match.get("state", "")) == TournamentScript.MATCH_ASSIGNED:
				count += 1
		result[tournament.id] = count
	return result


func _tournament_room_has_human(room_id: String) -> bool:
	var room = lobby.rooms_by_id.get(room_id.strip_edges(), null)
	if room == null:
		return false
	for session_id in room.members:
		var session: Dictionary = lobby.sessions_by_id.get(str(session_id), {})
		if not bool(session.get("is_bot", false)):
			return true
	return false


func _record_assignment_failure(tournament: Tournament, bracket_match: Dictionary) -> void:
	# A failed create leaves the room open so the next tick can retry. Repeated
	# failure (or a vanished room) resolves the bracket instead of spinning.
	var match_key := str(bracket_match.get("key", ""))
	var failure_key := "%s:%s" % [tournament.id, match_key]
	var failures := int(assignment_failures_by_key.get(failure_key, 0)) + 1
	assignment_failures_by_key[failure_key] = failures
	var room_id := str(bracket_match.get("lobby_room_id", ""))
	if room_id.is_empty() or not lobby.rooms_by_id.has(room_id):
		tournament.void_match(match_key, "Tournament room disappeared before assignment.")
		assignment_failures_by_key.erase(failure_key)
	elif failures >= 3:
		tournament.void_match(match_key, "Match server launch failed repeatedly.")
		assignment_failures_by_key.erase(failure_key)
		_close_match_room(tournament, bracket_match)


func _log_capacity_blocker(tournament_id: String, blocker: String) -> void:
	var now := int(Time.get_unix_time_from_system())
	if now - _last_capacity_log_unix < CAPACITY_LOG_COOLDOWN_SECONDS:
		return
	_last_capacity_log_unix = now
	print("[Tournament] %s match queue waiting on capacity: %s" % [tournament_id, blocker])


# --- Deadlines and round transitions ----------------------------------------

func _tick_deadlines() -> void:
	var now := int(Time.get_unix_time_from_system())
	for tournament_variant in tournaments.values():
		var tournament: Tournament = tournament_variant as Tournament
		if tournament == null or tournament.status != TournamentScript.STATUS_LIVE:
			continue
		var changed := false
		for bracket_match in tournament.get_round_matches(tournament.round):
			var state := str(bracket_match.get("state", ""))
			if state not in [TournamentScript.MATCH_WAITING, TournamentScript.MATCH_ROOM_OPEN]:
				continue
			var deadline := int(bracket_match.get("deadline_unix", 0))
			if deadline <= 0 or now < deadline:
				if state == TournamentScript.MATCH_WAITING and _prepare_pairing_room(tournament, bracket_match):
					_pending_append(str(bracket_match.get("lobby_room_id", "")))
					changed = true
				continue
			var a_id := str(bracket_match.get("a_entrant_id", ""))
			var b_id := str(bracket_match.get("b_entrant_id", ""))
			var a_available := _entrant_is_available(tournament, a_id)
			var b_available := _entrant_is_available(tournament, b_id)
			# Ready pairings can wait through multiple waves of other matches.
			if state == TournamentScript.MATCH_ROOM_OPEN and a_available and b_available \
					and _pending_has(str(bracket_match.get("lobby_room_id", ""))):
				continue
			if a_available != b_available:
				var winner_id := a_id if a_available else b_id
				tournament.record_match_result(str(bracket_match.get("key", "")), winner_id, bracket_match.get("score", {}))
				bracket_match["note"] = "Opponent did not appear"
				tournament.add_admin_log("auto_forfeit", "", {
					"tournament_id": tournament.id,
					"match_key": str(bracket_match.get("key", "")),
					"winner_entrant_id": winner_id,
				})
			else:
				tournament.void_match(str(bracket_match.get("key", "")), "Both entrants missed the round deadline.")
				tournament.add_admin_log("deadline_void", "", {
					"tournament_id": tournament.id,
					"match_key": str(bracket_match.get("key", "")),
				})
			_close_match_room(tournament, bracket_match)
			changed = true
		if changed:
			_store(tournament)
			broadcast_snapshot(tournament)
			_check_round_complete(tournament)


func _tick_round_advances() -> void:
	var now := int(Time.get_unix_time_from_system())
	for tournament_id in pending_advances.keys():
		if int(pending_advances[tournament_id]) > now:
			continue
		pending_advances.erase(tournament_id)
		var tournament := get_tournament(str(tournament_id))
		if tournament == null or tournament.status != TournamentScript.STATUS_LIVE:
			continue
		var message := _advance_round(tournament, "")
		if message.is_empty():
			_store(tournament)
			broadcast_snapshot(tournament)


func _check_round_complete(tournament: Tournament) -> void:
	# A paused tournament is still reconcilable once its current round is fully
	# settled without voids: a void's self-heal, an admin result report, or a
	# recovered pairing can all clear the round while the bracket is paused.
	# Without this, any single void freezes the tournament forever.
	if tournament.status not in [TournamentScript.STATUS_LIVE, TournamentScript.STATUS_PAUSED]:
		return
	if not tournament.is_round_complete(tournament.round):
		return
	var final_match := tournament.get_final_match()
	var final_match_settled := not final_match.is_empty() \
		and int(final_match.get("round", 0)) == tournament.round \
		and str(final_match.get("state", "")) == TournamentScript.MATCH_DONE \
		and not str(final_match.get("winner_entrant_id", "")).strip_edges().is_empty()
	if not tournament.champion_entrant_id.is_empty() or final_match_settled:
		tournament.status = TournamentScript.STATUS_LIVE
		_finish_tournament(tournament, "")
		_store(tournament)
		broadcast_snapshot(tournament)
		return
	if tournament.has_void_matches(tournament.round):
		tournament.status = TournamentScript.STATUS_PAUSED
		tournament.add_admin_log("voids_require_review", "", {"round": tournament.round})
		_store(tournament)
		broadcast_snapshot(tournament)
		return
	tournament.status = TournamentScript.STATUS_LIVE
	if tournament.auto_advance:
		pending_advances[tournament.id] = int(Time.get_unix_time_from_system()) + INTERMISSION_SECONDS
	else:
		_store(tournament)
		broadcast_snapshot(tournament)

func _finish_tournament(tournament: Tournament, admin_account_id: String) -> void:
	if tournament.status == TournamentScript.STATUS_FINISHED:
		return
	if tournament.champion_entrant_id.is_empty():
		var final_match := tournament.get_final_match()
		if not final_match.is_empty() and not str(final_match.get("winner_entrant_id", "")).is_empty():
			tournament.set_champion(str(final_match.get("winner_entrant_id", "")))
	tournament.status = TournamentScript.STATUS_FINISHED
	tournament.finished_unix = int(Time.get_unix_time_from_system())
	tournament.add_admin_log("finish", admin_account_id, {"champion_entrant_id": tournament.champion_entrant_id})
	_cleanup_tournament_bots(tournament)
	broadcast_tournament_list()


# --- Session and deck helpers ------------------------------------------------

func _entrant_is_available(tournament: Tournament, entrant_id: String) -> bool:
	var entrant := tournament.find_entrant(entrant_id)
	if entrant.is_empty():
		return false
	if str(entrant.get("status", "")) in [TournamentScript.ENTRANT_ELIMINATED, TournamentScript.ENTRANT_DISQUALIFIED]:
		return false
	var session_id := _session_id_for_entrant(tournament, entrant_id)
	if session_id.is_empty():
		return false
	return _is_session_available_for_tournament(session_id)


func _find_connected_session_id_for_account(account_id: String) -> String:
	var resolved := account_id.strip_edges()
	if resolved.is_empty():
		return ""
	for session_id in lobby.sessions_by_id.keys():
		var session: Dictionary = lobby.sessions_by_id.get(session_id, {})
		if str(session.get("account_id", "")).strip_edges() != resolved:
			continue
		if bool(session.get("is_bot", false)):
			continue
		if bool(session.get("connected", false)):
			return str(session_id)
	return ""


func _session_id_for_entrant(tournament: Tournament, entrant_id: String) -> String:
	var entrant := tournament.find_entrant(entrant_id)
	if entrant.is_empty():
		return ""
	if str(entrant.get("kind", "")) == "bot":
		return _ensure_bot_session(tournament, entrant)
	return _find_connected_session_id_for_account(str(entrant.get("account_id", "")))


func _ensure_bot_session(tournament: Tournament, entrant: Dictionary) -> String:
	var session_id := str(entrant.get("lobby_session_id", "")).strip_edges()
	if not session_id.is_empty() and lobby.sessions_by_id.has(session_id):
		var existing: Dictionary = lobby.sessions_by_id.get(session_id, {})
		existing["connected"] = true
		existing["room_disconnected_since_unix"] = 0
		lobby.sessions_by_id[session_id] = existing
		return session_id
	var new_session_id := str(lobby._create_server_bot_session()).strip_edges()
	if new_session_id.is_empty():
		return ""
	var submission: Dictionary = entrant.get("deck", {})
	var display_name := tournament.display_name_for_entrant(str(entrant.get("entrant_id", "")))
	var session: Dictionary = lobby.sessions_by_id.get(new_session_id, {})
	session["player_name"] = display_name
	session["username"] = display_name
	lobby.sessions_by_id[new_session_id] = session
	entrant["lobby_session_id"] = new_session_id
	return new_session_id


func _recreate_bot_sessions(tournament: Tournament) -> void:
	for entrant in tournament.entrants:
		if str(entrant.get("kind", "")) != "bot":
			continue
		var session_id := str(entrant.get("lobby_session_id", "")).strip_edges()
		if session_id.is_empty() or not lobby.sessions_by_id.has(session_id):
			_ensure_bot_session(tournament, entrant)


func _cleanup_entrant_bot_session(tournament: Tournament, entrant: Dictionary) -> void:
	if str(entrant.get("kind", "")) != "bot":
		return
	var session_id := str(entrant.get("lobby_session_id", "")).strip_edges()
	if session_id.is_empty():
		return
	lobby._remove_server_bot_session(session_id)
	entrant["lobby_session_id"] = ""


func _cleanup_tournament_bots(tournament: Tournament) -> void:
	for entrant in tournament.entrants:
		if str(entrant.get("kind", "")) != "bot":
			continue
		var session_id := str(entrant.get("lobby_session_id", "")).strip_edges()
		if session_id.is_empty():
			continue
		lobby._remove_server_bot_session(session_id)
		entrant["lobby_session_id"] = ""


func _reconcile_stale_tournaments(include_void_recovery: bool = false) -> void:
	for tournament_variant in tournaments.values():
		var tournament: Tournament = tournament_variant as Tournament
		if tournament == null or tournament.status in [TournamentScript.STATUS_FINISHED, TournamentScript.STATUS_CANCELLED]:
			continue
		if not _reconcile_stale_matches(tournament, include_void_recovery):
			continue
		_store(tournament)
		broadcast_snapshot(tournament)
		_check_round_complete(tournament)


## Settle pairings whose match runtime did not survive the restart. A finished
## match is still authoritative when its result file is on disk even if the
## lobby died before _on_match_closed ran, so recover that result before
## falling back to a void.
func _reconcile_stale_matches(tournament: Tournament, include_void_recovery: bool = false) -> bool:
	var changed := false
	for bracket_match in tournament.matches:
		var state := str(bracket_match.get("state", ""))
		if state == TournamentScript.MATCH_VOID:
			# Older builds cleared the match id when voiding after a restart, and
			# a finished match could be voided just because the bracket could not
			# see its result yet. Recover from any recorded result for this
			# pairing on the first pass.
			var void_note := str(bracket_match.get("note", "")).strip_edges()
			if not include_void_recovery or void_note not in [RESTART_VOID_NOTE, MISSING_RESULT_VOID_NOTE]:
				continue
			var history_result := _recover_void_from_history(tournament, bracket_match)
			var history_winner := str(history_result.get("winner_entrant_id", ""))
			if history_winner.is_empty():
				continue
			if not tournament.record_match_result(
				str(bracket_match.get("key", "")),
				history_winner,
				history_result.get("score", bracket_match.get("score", {}))
			):
				continue
			bracket_match["note"] = RESTART_RECOVERY_NOTE
			tournament.add_admin_log("restart_result_recovery", "", {
				"match_key": str(bracket_match.get("key", "")),
				"winner_entrant_id": history_winner,
			})
			changed = true
			continue
		if state not in [TournamentScript.MATCH_ASSIGNED, TournamentScript.MATCH_ROOM_OPEN]:
			continue
		var match_id := str(bracket_match.get("server_match_id", "")).strip_edges()
		if match_id.is_empty():
			# Nothing settles an assigned pairing without a match id through the
			# match lifecycle, and an older build could clear it while voiding.
			# Recover a recorded result for this bracket slot before giving up;
			# otherwise void it, because a silently stuck pairing blocks its round
			# (and therefore the rest of the bracket) forever.
			if state != TournamentScript.MATCH_ASSIGNED:
				continue
			var orphan_result := _recover_void_from_history(tournament, bracket_match)
			var orphan_winner := str(orphan_result.get("winner_entrant_id", ""))
			if not orphan_winner.is_empty() and tournament.record_match_result(
				str(bracket_match.get("key", "")),
				orphan_winner,
				orphan_result.get("score", bracket_match.get("score", {}))
			):
				bracket_match["note"] = RESTART_RECOVERY_NOTE
				tournament.add_admin_log("restart_result_recovery", "", {
					"match_key": str(bracket_match.get("key", "")),
					"winner_entrant_id": orphan_winner,
				})
			elif str(bracket_match.get("state", "")) != TournamentScript.MATCH_VOID \
					and not tournament.void_match(str(bracket_match.get("key", "")), RESTART_VOID_NOTE):
				continue
			_close_match_room(tournament, bracket_match)
			changed = true
			continue
		# Local bot workers only exist in _client_bot_jobs, not in the match
		# supervisor, but they are still live pairings.
		if lobby.is_tournament_bot_work_match(match_id):
			continue
		# A session object is not proof the match is still playing: sessions in the
		# non-dedicated modes are never swept, so a leaked one pins this pairing as
		# assigned forever with no note and no recovery. Settle it through the
		# supervisor's normal close path first so a recorded winner is recovered.
		if lobby.get_match_session(match_id) != null:
			if lobby.is_match_session_live(match_id):
				continue
			lobby.refresh_match_session(match_id)
			if str(bracket_match.get("state", "")) in [TournamentScript.MATCH_DONE, TournamentScript.MATCH_VOID]:
				changed = true
				continue
			lobby.discard_stale_match_session(match_id)
		var result := _resolve_authoritative_winner(tournament, bracket_match, match_id)
		var winner_id := str(result.get("winner_entrant_id", ""))
		if not winner_id.is_empty():
			if not tournament.record_match_result(
				str(bracket_match.get("key", "")),
				winner_id,
				result.get("score", bracket_match.get("score", {}))
			):
				continue
			bracket_match["note"] = RESTART_RECOVERY_NOTE
			tournament.add_admin_log("restart_result_recovery", "", {
				"match_key": str(bracket_match.get("key", "")),
				"server_match_id": match_id,
				"winner_entrant_id": winner_id,
			})
			_close_match_room(tournament, bracket_match)
			changed = true
			continue
		tournament.void_match(str(bracket_match.get("key", "")), RESTART_VOID_NOTE)
		bracket_match["server_match_id"] = ""
		_close_match_room(tournament, bracket_match)
		changed = true
	return changed


## A void left by a restart in an older build no longer carries its match id, so
## find recorded results for this pairing by tournament id + bracket key. Only a
## single consistent winner is accepted; conflicting files stay void for the
## admin to resolve.
func _recover_void_from_history(tournament: Tournament, bracket_match: Dictionary) -> Dictionary:
	var match_key := str(bracket_match.get("key", "")).strip_edges()
	if match_key.is_empty():
		return {}
	lobby._ensure_match_history_store()
	if lobby.match_history_store == null:
		return {}
	var entries: Array[Dictionary] = lobby.match_history_store.find_tournament_match_entries(tournament.id, match_key)
	var recovered_winner := ""
	var recovered_score: Dictionary = {}
	for entry in entries:
		var result := _resolve_winner_from_entry(
			tournament,
			bracket_match,
			_validated_tournament_entry(tournament, bracket_match, entry),
			str(entry.get("match_id", ""))
		)
		var candidate_winner := str(result.get("winner_entrant_id", ""))
		if candidate_winner.is_empty():
			continue
		if not recovered_winner.is_empty() and recovered_winner != candidate_winner:
			return {}
		recovered_winner = candidate_winner
		recovered_score = result.get("score", {})
	if recovered_winner.is_empty():
		return {}
	return {"winner_entrant_id": recovered_winner, "score": recovered_score}


func _ranked_points_for_account(account_id: String, best_of: int) -> float:
	lobby._ensure_match_history_store()
	if lobby.match_history_store == null or account_id.is_empty():
		return 0.0
	var progress: Dictionary = lobby.match_history_store.get_current_ranked_progress(account_id, best_of)
	return float(progress.get("points", 0))


func _apply_rating_seeds(tournament: Tournament) -> void:
	lobby._ensure_match_history_store()
	lobby._refresh_ranked_bot_deck_pool()
	var bot_pool = lobby._bot_pool(tournament.best_of)
	for entrant in tournament.entrants:
		var account_id := str(entrant.get("account_id", "")).strip_edges()
		if not account_id.is_empty():
			entrant["rating"] = _ranked_points_for_account(account_id, tournament.best_of)
			continue
		var deck: Dictionary = entrant.get("deck", {}) if entrant.get("deck", {}) is Dictionary else {}
		var rating := float(deck.get("bot_stars", 0))
		var bot_data: Dictionary = entrant.get("bot", {}) if entrant.get("bot", {}) is Dictionary else {}
		var list_id := str(bot_data.get("list_id", "")).strip_edges()
		if not list_id.is_empty() and bot_pool != null:
			var details: Dictionary = bot_pool.get_deck_details(list_id, false)
			if not details.is_empty():
				rating = float(details.get("stars", 0))
		entrant["rating"] = rating


func _ensure_unique_seeds(tournament: Tournament) -> void:
	var seeds: Array[int] = []
	for entrant in tournament.entrants:
		seeds.append(int(entrant.get("seed", 0)))
	var valid := true
	for seed in seeds:
		if seed <= 0 or seeds.count(seed) > 1:
			valid = false
			break
	if not valid:
		_apply_rating_seeds(tournament)
		tournament.seed_entrants(TournamentScript.SEED_RANK)


func _submission_is_valid(submission: Dictionary) -> bool:
	if submission.is_empty():
		return false
	var validation = submission.get("validation", {})
	if not (validation is Dictionary):
		return false
	return bool((validation as Dictionary).get("is_valid", false))


func _first_entrant_missing_deck(tournament: Tournament) -> String:
	for entrant in tournament.entrants:
		var submission: Dictionary = entrant.get("deck", {})
		if not _submission_is_valid(submission):
			var kind := str(entrant.get("kind", ""))
			if kind == "bot":
				var replacement := _build_bot_entrant_deck(tournament, entrant)
				if not replacement.is_empty():
					entrant["deck"] = replacement
					continue
			return str(entrant.get("entrant_id", ""))
	return ""


func _deck_for_entrant(tournament: Tournament, entrant: Dictionary, session_id: String) -> Dictionary:
	var submission: Dictionary = entrant.get("deck", {})
	if _submission_is_valid(submission):
		return submission
	if str(entrant.get("kind", "")) != "human":
		return _build_bot_entrant_deck(tournament, entrant)
	# Humans must choose their own deck on the tournament-start screen. Never
	# silently substitute a preferred/legal deck at pairing time.
	return {}


func _build_human_entrant(tournament: Tournament, identity: Dictionary, submission: Dictionary) -> Dictionary:
	var account_id := str(identity.get("account_id", ""))
	var username := str(identity.get("username", ""))
	return {
		"entrant_id": TournamentScript.make_human_entrant_id(account_id),
		"kind": "human",
		"account_id": account_id,
		"lobby_session_id": _find_connected_session_id_for_account(account_id),
		"username": username,
		"player_name": str(identity.get("player_name", username)),
		"status": TournamentScript.ENTRANT_REGISTERED,
		"seed": 0,
		"rating": _ranked_points_for_account(account_id, tournament.best_of),
		"deck": submission,
		"bot": {},
	}


func _find_legal_account_deck(account_id: String) -> Dictionary:
	lobby._ensure_profile_store()
	lobby._ensure_deck_store()
	var preferred_id: String = lobby.profile_store.get_preferred_deck_id_for_account(account_id)
	if not preferred_id.is_empty():
		var preferred: Dictionary = lobby._resolve_account_deck_submission(account_id, preferred_id, false)
		if bool(preferred.get("valid", false)):
			return preferred.get("deck", {})
	for saved_deck: Dictionary in lobby.deck_store.list_decks(account_id):
		var deck_id := str(saved_deck.get("deck_id", saved_deck.get("id", "")))
		if deck_id.is_empty() or deck_id == preferred_id:
			continue
		var resolved: Dictionary = lobby._resolve_account_deck_submission(account_id, deck_id, false)
		if bool(resolved.get("valid", false)):
			return resolved.get("deck", {})
	return {}


# --- Bot entrants ------------------------------------------------------------

func _build_bot_entrant(
	tournament: Tournament,
	reserved: Dictionary,
	forced_god_name: String,
	list_id: String,
	batch_index: int
) -> Dictionary:
	var session_id := str(lobby._create_server_bot_session()).strip_edges()
	if session_id.is_empty():
		return {}
	var submission := _build_bot_deck_submission(tournament, reserved, forced_god_name, list_id)
	if submission.is_empty():
		lobby._remove_server_bot_session(session_id)
		return {}
	var entrant_id := TournamentScript.make_bot_entrant_id(session_id)
	var display_name := str(submission.get("bot_name", "")).strip_edges()
	if display_name.is_empty():
		display_name = str(submission.get("deck_name", "Bot")).strip_edges()
	var session: Dictionary = lobby.sessions_by_id.get(session_id, {})
	session["player_name"] = display_name
	session["username"] = display_name
	lobby.sessions_by_id[session_id] = session
	var bot_data := {
		"god_name": str(submission.get("god_name", "")),
		"list_id": str(submission.get("bot_list_id", submission.get("list_id", ""))),
		"bot_name": display_name,
		"deck_source": "ladder_list" if not list_id.is_empty() else "fresh",
		"batch_index": batch_index,
	}
	var entrant_deck := _bot_deck_to_entrant_deck(submission)
	return {
		"entrant_id": entrant_id,
		"kind": "bot",
		"lobby_session_id": session_id,
		"username": display_name,
		"player_name": display_name,
		"status": TournamentScript.ENTRANT_REGISTERED,
		"seed": 0,
		"rating": float(entrant_deck.get("bot_stars", submission.get("stars", 0))),
		"deck": entrant_deck,
		"bot": bot_data,
	}


func _build_bot_entrant_deck(tournament: Tournament, entrant: Dictionary) -> Dictionary:
	var bot_data: Dictionary = entrant.get("bot", {})
	var source := str(bot_data.get("deck_source", "fresh"))
	var submission := _build_bot_deck_submission(
		tournament, {},
		str(bot_data.get("god_name", "")),
		str(bot_data.get("list_id", "")) if source == "ladder_list" else ""
	)
	if submission.is_empty():
		return {}
	entrant["bot"] = {
		"god_name": str(submission.get("god_name", "")),
		"list_id": str(submission.get("bot_list_id", submission.get("list_id", ""))),
		"bot_name": str(submission.get("bot_name", submission.get("deck_name", "Bot"))),
		"deck_source": bot_data.get("deck_source", "fresh"),
	}
	return _bot_deck_to_entrant_deck(submission)


func _build_bot_deck_submission(
	tournament: Tournament,
	reserved: Dictionary,
	forced_god_name: String,
	list_id: String
) -> Dictionary:
	if not list_id.is_empty():
		lobby._refresh_ranked_bot_deck_pool()
		var details: Dictionary = lobby._bot_pool(tournament.best_of).get_deck_details(list_id, false)
		var detail_cards = details.get("cards", {})
		if not details.is_empty() and detail_cards is Dictionary and not (detail_cards as Dictionary).is_empty():
			return lobby._validate_server_bot_deck(details)
		return {}
	if not forced_god_name.is_empty():
		return lobby._build_fresh_bot_deck_submission({}, tournament.best_of, forced_god_name)
	return lobby._build_fresh_bot_deck_submission(reserved, tournament.best_of)


func _bot_deck_to_entrant_deck(submission: Dictionary) -> Dictionary:
	var validation: Dictionary = submission.get("validation", {})
	return {
		"deck_name": str(submission.get("deck_name", "")),
		"deck_id": str(submission.get("bot_list_id", submission.get("list_id", ""))),
		"cards": _duplicate_dictionary(validation.get("cards", submission.get("cards", {}))),
		"special_setup": _duplicate_dictionary(validation.get("special_setup", submission.get("special_setup", {}))),
		"reinforcements": _duplicate_dictionary(validation.get("reinforcements", submission.get("reinforcements", {}))),
		"validation": validation.duplicate(true),
		"bot_list_id": str(submission.get("bot_list_id", "")),
		"bot_god_name": str(submission.get("god_name", "")),
		"bot_name": str(submission.get("bot_name", submission.get("deck_name", ""))),
		"bot_stars": int(submission.get("stars", 0)),
		"is_purpose_deck": false,
		"deck_hash": LobbyRoomScript.compute_deck_hash(
			str(submission.get("deck_name", "")),
			_duplicate_dictionary(validation.get("cards", submission.get("cards", {}))),
			_duplicate_dictionary(validation.get("special_setup", submission.get("special_setup", {}))),
			_duplicate_dictionary(validation.get("reinforcements", submission.get("reinforcements", {})))
		),
	}


func _duplicate_dictionary(value) -> Dictionary:
	if value is Dictionary:
		return (value as Dictionary).duplicate(true)
	return {}


# --- Persistence and messaging ----------------------------------------------

func _store(tournament: Tournament, refresh_rooms: bool = false) -> void:
	tournaments[tournament.id] = tournament
	store.save_tournament(tournament)
	var availability_changed := _refresh_tournament_availability()
	if lobby != null and (availability_changed or refresh_rooms):
		lobby._broadcast_room_lists()


func _refresh_tournament_availability() -> bool:
	var was_active := has_active_tournament
	has_active_tournament = tournaments.values().any(func(tournament: Tournament) -> bool:
		return tournament.is_publicly_active()
	)
	return has_active_tournament != was_active


func _close_match_room(tournament: Tournament, bracket_match: Dictionary) -> void:
	var room_id := str(bracket_match.get("lobby_room_id", "")).strip_edges()
	if room_id.is_empty():
		return
	lobby._close_room(room_id)
	bracket_match["lobby_room_id"] = ""


func _tournament_room_ids(tournament: Tournament) -> Array[String]:
	var result: Array[String] = []
	for bracket_match in tournament.matches:
		var room_id := str(bracket_match.get("lobby_room_id", "")).strip_edges()
		if not room_id.is_empty() and not result.has(room_id):
			result.append(room_id)
	return result


func _abort_tournament_match(tournament: Tournament, bracket_match: Dictionary, reason: String) -> void:
	var match_id := str(bracket_match.get("server_match_id", "")).strip_edges()
	if match_id.is_empty() and lobby.match_supervisor != null:
		var room_id := str(bracket_match.get("lobby_room_id", ""))
		var room = lobby.rooms_by_id.get(room_id, null)
		if room != null:
			match_id = str(room.assigned_match_id).strip_edges()
	if match_id.is_empty():
		return
	if lobby.is_tournament_bot_work_match(match_id):
		lobby.release_tournament_bot_work(match_id, reason)
		return
	if lobby.match_supervisor == null:
		return
	if lobby.match_supervisor.get_match(match_id) != null:
		lobby.match_supervisor.close_match(match_id, MatchSessionScript.STATUS_ABANDONED, true, reason)


func _require_admin(peer_id: int, session: Dictionary, action: String) -> bool:
	if session.is_empty() or not lobby._is_admin_account(session):
		_send_action_result(peer_id, false, "Only tournament admins can do that.", "", action)
		return false
	return true


func _register_viewer(tournament_id: String, peer_id: int) -> void:
	var resolved := tournament_id.strip_edges()
	if resolved.is_empty() or peer_id <= 0:
		return
	if not viewer_peer_ids_by_tournament.has(resolved):
		viewer_peer_ids_by_tournament[resolved] = {}
	var viewers: Dictionary = viewer_peer_ids_by_tournament[resolved]
	viewers[str(peer_id)] = true


func _viewer_peer_ids(tournament: Tournament) -> Array[int]:
	var result: Array[int] = []
	if viewer_peer_ids_by_tournament.has(tournament.id):
		var viewers: Dictionary = viewer_peer_ids_by_tournament[tournament.id]
		for peer_id in viewers.keys():
			result.append(int(peer_id))
	for entrant in tournament.entrants:
		# Snapshot delivery must not recreate a bot seat that was already cleaned
		# up after the tournament finished.
		var session_id := str(entrant.get("lobby_session_id", "")).strip_edges()
		if session_id.is_empty():
			continue
		var session: Dictionary = lobby.sessions_by_id.get(session_id, {})
		var peer_id := int(session.get("peer_id", 0))
		if peer_id > 0 and not result.has(peer_id):
			result.append(peer_id)
	return result


func _send_tournament_list(peer_id: int, account_id: String) -> void:
	var summaries: Array[Dictionary] = []
	for tournament_id in tournaments.keys():
		var tournament: Tournament = tournaments[tournament_id] as Tournament
		if tournament == null:
			continue
		var entrant := tournament.find_entrant_by_account(account_id)
		summaries.append({
			"id": tournament.id,
			"tournament_id": tournament.id,
			"name": tournament.name,
			"status": tournament.status,
			"is_active": tournament.is_publicly_active(),
			"size": tournament.size,
			"best_of": tournament.best_of,
			"round": tournament.round,
			"entrant_count": tournament.entrants.size(),
			"human_count": tournament.human_count(),
			"bot_count": tournament.bot_count(),
			"registration_closes_unix": tournament.registration_closes_unix,
			"registration_open": tournament.is_registration_open(),
			"champion_name": tournament.display_name_for_entrant(tournament.champion_entrant_id),
			"your_entrant_id": str(entrant.get("entrant_id", "")),
			"your_status": str(entrant.get("status", "")),
		})
	lobby._send_to_peer(peer_id, LobbyProtocolScript.TOURNAMENT_LIST, {"tournaments": summaries})


func _send_snapshot(peer_id: int, tournament: Tournament, account_id: String) -> void:
	var badges: Dictionary = lobby._get_tournament_rank_badges(tournament)
	lobby._send_to_peer(peer_id, LobbyProtocolScript.TOURNAMENT_SNAPSHOT, tournament.to_snapshot(account_id, false, badges))


func broadcast_tournament_list() -> void:
	if lobby == null:
		return
	for peer_id_variant in lobby.session_id_by_peer.keys():
		var peer_id := int(peer_id_variant)
		var session_id := str(lobby.session_id_by_peer.get(peer_id, "")).strip_edges()
		if session_id.is_empty():
			continue
		var session: Dictionary = lobby.sessions_by_id.get(session_id, {})
		if session.is_empty():
			continue
		_send_tournament_list(peer_id, str(session.get("account_id", "")))


func broadcast_snapshot(tournament: Tournament) -> void:
	var peer_ids := _viewer_peer_ids(tournament)
	if peer_ids.is_empty():
		return
	var badges: Dictionary = lobby._get_tournament_rank_badges(tournament)
	for peer_id in peer_ids:
		var session_id := str(lobby.session_id_by_peer.get(peer_id, ""))
		var account_id := ""
		if not session_id.is_empty():
			var session: Dictionary = lobby.sessions_by_id.get(session_id, {})
			account_id = str(session.get("account_id", ""))
		lobby._send_to_peer(peer_id, LobbyProtocolScript.TOURNAMENT_SNAPSHOT, tournament.to_snapshot(account_id, false, badges))


func _send_action_result(
	peer_id: int,
	success: bool,
	message: String,
	tournament_id: String,
	action: String
) -> void:
	lobby._send_to_peer(peer_id, LobbyProtocolScript.TOURNAMENT_RESULT, {
		"success": success,
		"message": message,
		"tournament_id": tournament_id,
		"action": action,
	})
