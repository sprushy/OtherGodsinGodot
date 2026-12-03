extends RefCounted
class_name LobbyRoom

const LobbyProtocolScript = preload("res://scripts/network/LobbyProtocol.gd")

const MAX_PLAYERS: int = 2
const STATUS_WAITING := LobbyProtocolScript.STATUS_WAITING
const STATUS_READY := LobbyProtocolScript.STATUS_READY
const STATUS_IN_MATCH := LobbyProtocolScript.STATUS_IN_MATCH

var room_id: String = ""
var host_session_id: String = ""
var assigned_match_id: String = ""
var status: String = STATUS_WAITING
var is_ranked: bool = true
var is_bot_self_play: bool = false
var best_of: int = 1
## Set only by server-authoritative tournament pairings. Public rooms leave
## these blank so normal seek/bot-challenge behavior is unchanged.
var tournament_id: String = ""
var tournament_match_key: String = ""
var tournament_name: String = ""
var tournament_round_label: String = ""
var members: Array[String] = []
var ready_by_session_id: Dictionary = {}
var deck_submission_by_session_id: Dictionary = {}
var waiting_for_opponent_since_msec: int = 0

func _init(p_room_id: String = "", p_host_session_id: String = "") -> void:
	room_id = p_room_id
	host_session_id = p_host_session_id
	_refresh_seek_timeout_state()

func add_member(session_id: String) -> bool:
	if members.has(session_id):
		return true
	if members.size() >= MAX_PLAYERS:
		return false
	members.append(session_id)
	ready_by_session_id[session_id] = false
	deck_submission_by_session_id[session_id] = {}
	if host_session_id.is_empty():
		host_session_id = session_id
	refresh_status()
	return true

func remove_member(session_id: String) -> void:
	members.erase(session_id)
	ready_by_session_id.erase(session_id)
	deck_submission_by_session_id.erase(session_id)
	if host_session_id == session_id:
		host_session_id = members[0] if not members.is_empty() else ""
	assigned_match_id = ""
	if status == STATUS_IN_MATCH:
		status = STATUS_WAITING
	refresh_status()

func contains_session(session_id: String) -> bool:
	return members.has(session_id)

func is_empty() -> bool:
	return members.is_empty()

func is_full() -> bool:
	return members.size() >= MAX_PLAYERS

func can_start() -> bool:
	if members.size() != MAX_PLAYERS:
		return false
	for session_id in members:
		if not bool(ready_by_session_id.get(session_id, false)):
			return false
		if not has_valid_deck(session_id):
			return false
	return true

func set_ready(session_id: String, is_ready: bool) -> bool:
	if not contains_session(session_id):
		return false
	ready_by_session_id[session_id] = is_ready
	refresh_status()
	return true

func reset_after_match() -> void:
	assigned_match_id = ""
	status = STATUS_WAITING
	for session_id in ready_by_session_id.keys():
		ready_by_session_id[session_id] = false
	refresh_status()

func get_ready(session_id: String) -> bool:
	return bool(ready_by_session_id.get(session_id, false))

func submit_deck(
	session_id: String,
	deck_name: String,
	deck_id: String,
	deck_cards: Dictionary,
	validation: Dictionary,
	special_setup: Dictionary = {},
	reinforcements: Dictionary = {},
	is_purpose_deck: bool = false
) -> bool:
	if not contains_session(session_id):
		return false
	deck_submission_by_session_id[session_id] = {
		"deck_name": deck_name.strip_edges(),
		"deck_id": deck_id.strip_edges(),
		"cards": deck_cards.duplicate(true),
		"reinforcements": reinforcements.duplicate(true),
		"special_setup": special_setup.duplicate(true),
		"deck_hash": compute_deck_hash(deck_name, deck_cards, special_setup, reinforcements),
		"validation": validation.duplicate(true),
		"is_purpose_deck": is_purpose_deck,
	}
	refresh_status()
	return true

func has_valid_deck(session_id: String) -> bool:
	var submission: Dictionary = deck_submission_by_session_id.get(session_id, {})
	if submission.is_empty():
		return false
	var validation: Dictionary = submission.get("validation", {})
	return bool(validation.get("is_valid", false))

func get_deck_submission(session_id: String) -> Dictionary:
	var submission = deck_submission_by_session_id.get(session_id, {})
	if submission is Dictionary:
		return (submission as Dictionary).duplicate(true)
	return {}

func refresh_status() -> void:
	if status != STATUS_IN_MATCH:
		status = STATUS_READY if can_start() else STATUS_WAITING
	_refresh_seek_timeout_state()

func is_waiting_for_opponent() -> bool:
	return status != STATUS_IN_MATCH and not members.is_empty() and members.size() < MAX_PLAYERS

func has_waited_for_opponent_too_long(timeout_seconds: int) -> bool:
	if timeout_seconds <= 0 or not is_waiting_for_opponent():
		return false
	if waiting_for_opponent_since_msec <= 0:
		return false
	return _get_current_time_msec() - waiting_for_opponent_since_msec >= timeout_seconds * 1000

func _refresh_seek_timeout_state() -> void:
	if not is_waiting_for_opponent():
		waiting_for_opponent_since_msec = 0
		return
	if waiting_for_opponent_since_msec <= 0:
		waiting_for_opponent_since_msec = _get_current_time_msec()

func _get_current_time_msec() -> int:
	return Time.get_ticks_msec()

func to_snapshot(sessions_by_id: Dictionary) -> Dictionary:
	var member_snapshots: Array[Dictionary] = []
	for session_id in members:
		var session: Dictionary = sessions_by_id.get(session_id, {})
		var submission: Dictionary = get_deck_submission(session_id)
		var validation: Dictionary = submission.get("validation", {})
		member_snapshots.append({
			"session_id": session_id,
			"player_name": str(session.get("player_name", "Guest")),
			"is_bot": bool(session.get("is_bot", false)),
			"is_host": session_id == host_session_id,
			"is_ready": bool(ready_by_session_id.get(session_id, false)),
			"is_connected": bool(session.get("connected", false)),
			"selected_deck_id": str(submission.get("deck_id", "")),
			"selected_deck_name": str(submission.get("deck_name", "")),
			"selected_deck_hash": str(submission.get("deck_hash", "")),
			"has_valid_deck": bool(validation.get("is_valid", false)),
			"deck_error": str(validation.get("error", "")),
		})

	return {
		"room_id": room_id,
		"host_session_id": host_session_id,
		"assigned_match_id": assigned_match_id,
		"status": status,
		"is_ranked": is_ranked,
		"best_of": best_of,
		"tournament_id": tournament_id,
		"tournament_match_key": tournament_match_key,
		"tournament_name": tournament_name,
		"tournament_round_label": tournament_round_label,
		"member_count": members.size(),
		"max_players": MAX_PLAYERS,
		"members": member_snapshots,
	}

func to_room_list_entry(sessions_by_id: Dictionary) -> Dictionary:
	var host_name := "Host"
	if sessions_by_id.has(host_session_id):
		host_name = str(sessions_by_id[host_session_id].get("player_name", "Host"))
	var host_is_bot := false
	if sessions_by_id.has(host_session_id):
		host_is_bot = bool(sessions_by_id[host_session_id].get("is_bot", false))
	var is_bot_challenge := host_is_bot and status != STATUS_IN_MATCH
	var entry := {
		"room_id": room_id,
		"host_name": "Challenge" if is_bot_challenge else host_name,
		"host_is_bot": host_is_bot,
		"is_ranked": is_ranked,
		"best_of": best_of,
		"tournament_id": tournament_id,
		"tournament_match_key": tournament_match_key,
		"tournament_name": tournament_name,
		"tournament_round_label": tournament_round_label,
		"member_count": members.size(),
		"max_players": MAX_PLAYERS,
		"status": status,
	}
	if host_is_bot and not is_bot_challenge:
		entry["bot_stars"] = int(get_deck_submission(host_session_id).get("bot_stars", 0))
	if is_bot_self_play:
		entry["is_bot_self_play"] = true
		var bot_names: Array[String] = []
		var bot_stars_list: Array = []
		for session_id in members:
			bot_names.append(str(sessions_by_id.get(session_id, {}).get("player_name", "Bot")))
			var submission := get_deck_submission(session_id)
			bot_stars_list.append(maxi(-1, int(submission.get("bot_stars", 0))) if not submission.is_empty() else -1)
		entry["bot_names"] = bot_names
		entry["bot_stars_list"] = bot_stars_list
	return entry

static func compute_deck_hash(
	deck_name: String,
	deck_cards: Dictionary,
	special_setup: Dictionary = {},
	reinforcements: Dictionary = {}
) -> String:
	# Shared implementation lives in LobbyProtocol so the client can use it
	# without compiling the server-side lobby room.
	return LobbyProtocolScript.compute_deck_hash(deck_name, deck_cards, special_setup, reinforcements)

## Serializable snapshot for the maintenance live-state file. Rooms survive a
## lobby restart during server updates so players keep their seats and rematch
## flow. Seek timers restart fresh on restore, so they are not persisted.
func to_persist_state() -> Dictionary:
	return {
		"room_id": room_id,
		"host_session_id": host_session_id,
		"assigned_match_id": assigned_match_id,
		"status": status,
		"is_ranked": is_ranked,
		"is_bot_self_play": is_bot_self_play,
		"best_of": best_of,
		"tournament_id": tournament_id,
		"tournament_match_key": tournament_match_key,
		"tournament_name": tournament_name,
		"tournament_round_label": tournament_round_label,
		"members": members.duplicate(),
		"ready_by_session_id": ready_by_session_id.duplicate(true),
		"deck_submission_by_session_id": deck_submission_by_session_id.duplicate(true),
	}

static func from_persist_state(value) -> LobbyRoom:
	if not (value is Dictionary) or (value as Dictionary).is_empty():
		return null
	var state := value as Dictionary
	var resolved_room_id := str(state.get("room_id", "")).strip_edges()
	if resolved_room_id.is_empty():
		return null
	var room := LobbyRoom.new(resolved_room_id, str(state.get("host_session_id", "")))
	room.assigned_match_id = str(state.get("assigned_match_id", ""))
	room.status = str(state.get("status", STATUS_WAITING))
	room.is_ranked = bool(state.get("is_ranked", true))
	room.is_bot_self_play = bool(state.get("is_bot_self_play", false))
	room.best_of = int(state.get("best_of", 1))
	room.tournament_id = str(state.get("tournament_id", ""))
	room.tournament_match_key = str(state.get("tournament_match_key", ""))
	room.tournament_name = str(state.get("tournament_name", ""))
	room.tournament_round_label = str(state.get("tournament_round_label", ""))
	var stored_members = state.get("members", [])
	if stored_members is Array:
		for member in (stored_members as Array):
			var member_id := str(member).strip_edges()
			if not member_id.is_empty() and not room.members.has(member_id):
				room.members.append(member_id)
	var stored_ready = state.get("ready_by_session_id", {})
	if stored_ready is Dictionary:
		room.ready_by_session_id = (stored_ready as Dictionary).duplicate(true)
	var stored_decks = state.get("deck_submission_by_session_id", {})
	if stored_decks is Dictionary:
		room.deck_submission_by_session_id = (stored_decks as Dictionary).duplicate(true)
	room.waiting_for_opponent_since_msec = 0
	return room
