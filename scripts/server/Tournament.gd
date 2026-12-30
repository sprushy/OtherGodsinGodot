extends RefCounted
class_name Tournament

## Server-side bracket state for an admin-run tournament. This is data only:
## the LobbyServer/TournamentRunner owns all matchmaking and result validation.

const LobbyProtocolScript = preload("res://scripts/network/LobbyProtocol.gd")

const STATUS_DRAFT := "draft"
const STATUS_REGISTRATION := "registration"
const STATUS_SEEDED := "seeded"
const STATUS_LIVE := "live"
const STATUS_PAUSED := "paused"
const STATUS_FINISHED := "finished"
const STATUS_CANCELLED := "cancelled"

const FORMAT_SINGLE_ELIM := "single_elim"

const DECK_POLICY_LOCKED := "locked"
const DECK_POLICY_PER_ROUND := "per_round"

const ENTRANT_REGISTERED := "registered"
const ENTRANT_CHECKED_IN := "checked_in"
const ENTRANT_ELIMINATED := "eliminated"
const ENTRANT_DISQUALIFIED := "disqualified"
const ENTRANT_WINNER := "winner"

const MATCH_PENDING := "pending"
const MATCH_WAITING := "waiting_for_players"
const MATCH_ROOM_OPEN := "room_open"
const MATCH_ASSIGNED := "assigned"
const MATCH_DONE := "done"
const MATCH_VOID := "void"

const SEED_RANDOM := "random"
const SEED_RANK := "rank"
const SEED_MANUAL := "manual"

const DEFAULT_REGISTRATION_SECONDS := 24 * 60 * 60
const DEFAULT_ROUND_DEADLINE_BO1_SECONDS := 20 * 60
const DEFAULT_ROUND_DEADLINE_BO3_SECONDS := 45 * 60

var id: String = ""
var name: String = "Tournament"
var organizer_account_id: String = ""
var status: String = STATUS_DRAFT
var format: String = FORMAT_SINGLE_ELIM
var size: int = 4
var best_of: int = 1
var deck_policy: String = DECK_POLICY_LOCKED
var auto_advance: bool = true
var max_concurrent_matches: int = 4
var registration_closes_unix: int = 0
var round_deadline_seconds: int = DEFAULT_ROUND_DEADLINE_BO1_SECONDS
var created_unix: int = 0
var finished_unix: int = 0
@warning_ignore("shadowed_global_identifier")
var round: int = 0
var bracket_size: int = 0
var champion_entrant_id: String = ""
var entrants: Array[Dictionary] = []
var matches: Array[Dictionary] = []
var standings: Array[String] = []
var admin_log: Array[Dictionary] = []


func _init(
	p_id: String = "",
	p_name: String = "Tournament",
	p_organizer_account_id: String = "",
	p_size: int = 4,
	p_best_of: int = 1,
	p_deck_policy: String = DECK_POLICY_LOCKED
) -> void:
	id = p_id.strip_edges()
	name = p_name.strip_edges().substr(0, 80)
	if name.is_empty():
		name = "Tournament"
	organizer_account_id = p_organizer_account_id.strip_edges()
	size = p_size if p_size in LobbyProtocolScript.TOURNAMENT_SIZES else 4
	best_of = 3 if p_best_of == 3 else 1
	deck_policy = p_deck_policy if p_deck_policy in [DECK_POLICY_LOCKED, DECK_POLICY_PER_ROUND] else DECK_POLICY_LOCKED
	created_unix = int(Time.get_unix_time_from_system())
	registration_closes_unix = created_unix + DEFAULT_REGISTRATION_SECONDS
	round_deadline_seconds = DEFAULT_ROUND_DEADLINE_BO3_SECONDS if best_of == 3 else DEFAULT_ROUND_DEADLINE_BO1_SECONDS


static func make_human_entrant_id(account_id: String) -> String:
	return "account:%s" % account_id.strip_edges()


static func make_bot_entrant_id(session_id: String) -> String:
	return "bot:%s" % session_id.strip_edges()


func is_registration_open() -> bool:
	return status == STATUS_REGISTRATION and registration_closes_unix > 0 \
			and int(Time.get_unix_time_from_system()) < registration_closes_unix


func is_publicly_active() -> bool:
	if status in [STATUS_REGISTRATION, STATUS_LIVE, STATUS_PAUSED]:
		return true
	# A seeded bracket can also be an unpublished draft. Keep a tournament
	# visible between public registration and the start of the bracket.
	return status == STATUS_SEEDED and admin_log.any(func(entry: Dictionary) -> bool:
		return entry.get("action") == "open_registration"
	)


func can_accept_entrants() -> bool:
	return can_edit_roster() and entrants.size() < size


func can_edit_roster() -> bool:
	return status in [STATUS_DRAFT, STATUS_REGISTRATION, STATUS_SEEDED]


func entrant_count() -> int:
	return entrants.size()


func human_count() -> int:
	var count := 0
	for entrant in entrants:
		if str(entrant.get("kind", "human")) == "human":
			count += 1
	return count


func bot_count() -> int:
	return entrants.size() - human_count()


func find_entrant(p_entrant_id: String) -> Dictionary:
	var resolved := p_entrant_id.strip_edges()
	for entrant in entrants:
		if str(entrant.get("entrant_id", "")) == resolved:
			return entrant
	return {}


func find_entrant_by_account(account_id: String) -> Dictionary:
	var resolved := account_id.strip_edges()
	if resolved.is_empty():
		return {}
	return find_entrant(make_human_entrant_id(resolved))


func find_entrant_by_session(session_id: String) -> Dictionary:
	var resolved := session_id.strip_edges()
	if resolved.is_empty():
		return {}
	for entrant in entrants:
		if str(entrant.get("lobby_session_id", "")) == resolved:
			return entrant
	return {}


func add_entrant(entrant: Dictionary) -> bool:
	var entrant_id := str(entrant.get("entrant_id", "")).strip_edges()
	if entrant_id.is_empty() or not find_entrant(entrant_id).is_empty():
		return false
	var kind := str(entrant.get("kind", "human"))
	if kind == "human" and not find_entrant_by_account(str(entrant.get("account_id", ""))).is_empty():
		return false
	var entry := entrant.duplicate(true)
	entry["entrant_id"] = entrant_id
	entry["kind"] = kind
	entry["status"] = str(entry.get("status", ENTRANT_REGISTERED))
	entry["seed"] = int(entry.get("seed", 0))
	entry["rating"] = float(entry.get("rating", 0.0))
	entry["deck"] = (entry.get("deck", {}) as Dictionary).duplicate(true) if entry.get("deck", {}) is Dictionary else {}
	entry["bot"] = (entry.get("bot", {}) as Dictionary).duplicate(true) if entry.get("bot", {}) is Dictionary else {}
	entrants.append(entry)
	return true


func remove_entrant(p_entrant_id: String) -> bool:
	if not can_edit_roster():
		return false
	var entrant_id := p_entrant_id.strip_edges()
	for index in range(entrants.size()):
		if str(entrants[index].get("entrant_id", "")) == entrant_id:
			var removed_seed := int(entrants[index].get("seed", 0))
			entrants.remove_at(index)
			if removed_seed > 0:
				for entrant in entrants:
					var entrant_seed := int(entrant.get("seed", 0))
					if entrant_seed > removed_seed:
						entrant["seed"] = entrant_seed - 1
			return true
	return false


func set_entrant_status(p_entrant_id: String, new_status: String) -> bool:
	var entrant := find_entrant(p_entrant_id)
	if entrant.is_empty():
		return false
	entrant["status"] = new_status
	return true


func set_entrant_deck(p_entrant_id: String, deck: Dictionary) -> bool:
	var entrant := find_entrant(p_entrant_id)
	if entrant.is_empty():
		return false
	entrant["deck"] = deck.duplicate(true)
	return true


func add_admin_log(action: String, account_id: String, details: Dictionary = {}) -> void:
	admin_log.append({
		"unix": int(Time.get_unix_time_from_system()),
		"action": action,
		"account_id": account_id.strip_edges(),
		"details": details.duplicate(true),
	})
	if admin_log.size() > 200:
		admin_log.remove_at(0)


func seed_entrants(mode: String = SEED_RANDOM, preferred_ids: Array = []) -> bool:
	if entrants.size() < 2:
		return false
	var ordered: Array[Dictionary] = []
	for entrant in entrants:
		ordered.append(entrant.duplicate(true))
	if mode == SEED_MANUAL:
		var by_id: Dictionary = {}
		for entrant in ordered:
			by_id[str(entrant.get("entrant_id", ""))] = entrant
		var rebuilt: Array[Dictionary] = []
		for raw_id in preferred_ids:
			var entrant_id := str(raw_id)
			if by_id.has(entrant_id):
				rebuilt.append(by_id[entrant_id])
				by_id.erase(entrant_id)
		for entrant in ordered:
			if by_id.has(str(entrant.get("entrant_id", ""))):
				rebuilt.append(entrant)
				by_id.erase(str(entrant.get("entrant_id", "")))
		ordered = rebuilt
	elif mode == SEED_RANK:
		for entrant in ordered:
			entrant["_sort_key"] = -float(entrant.get("rating", 0.0))
			entrant["_sort_name"] = str(entrant.get("player_name", entrant.get("entrant_id", ""))).to_lower()
		ordered.sort_custom(_compare_sort_key)
	else:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		for entrant in ordered:
			entrant["_sort_key"] = float(rng.randi())
		ordered.sort_custom(_compare_sort_key)
	for entrant in ordered:
		entrant.erase("_sort_key")
		entrant.erase("_sort_name")
	for index in range(ordered.size()):
		var entrant_id := str(ordered[index].get("entrant_id", ""))
		var entrant := find_entrant(entrant_id)
		if not entrant.is_empty():
			entrant["seed"] = index + 1
	return true


static func _compare_sort_key(a: Dictionary, b: Dictionary) -> bool:
	var a_key := float(a.get("_sort_key", 0.0))
	var b_key := float(b.get("_sort_key", 0.0))
	if a_key != b_key:
		return a_key < b_key
	return str(a.get("_sort_name", "")) < str(b.get("_sort_name", ""))


## Standard single-elimination seed placement. The first half of the returned
## order fills the top half of the bracket, so seed 1 is at the top of the upper
## half and seed 2 is at the top of the lower half. The mirror construction also
## gives the highest seeds the byes in a non-full bracket.
static func standard_seed_order(total_size: int) -> Array[int]:
	var order: Array[int] = [1]
	while order.size() < total_size:
		var next_order: Array[int] = []
		var mirror_total := order.size() * 2 + 1
		for seed_value in order:
			next_order.append(seed_value)
			next_order.append(mirror_total - seed_value)
		order = next_order
	return order


func build_bracket() -> bool:
	if entrants.size() < 2:
		return false
	bracket_size = 2
	while bracket_size < entrants.size() and bracket_size < size:
		bracket_size *= 2
	matches.clear()
	champion_entrant_id = ""
	standings.clear()
	var round_count := 0
	@warning_ignore("integer_division")
	var match_count := bracket_size / 2
	while match_count > 0:
		round_count += 1
		match_count /= 2
	for round_index in range(1, round_count + 1):
		@warning_ignore("integer_division")
		var slots := bracket_size / (1 << round_index)
		for slot in range(slots):
			matches.append({
				"key": "r%dm%d" % [round_index, slot + 1],
				"round": round_index,
				"slot": slot,
				"a_entrant_id": "",
				"b_entrant_id": "",
				"winner_entrant_id": "",
				"state": MATCH_PENDING,
				"lobby_room_id": "",
				"server_match_id": "",
				"score": {"a": 0, "b": 0},
				"deadline_unix": 0,
				"last_assignment_error": "",
				"note": "",
			})
	var positions := standard_seed_order(bracket_size)
	for entrant in entrants:
		var seed_value := int(entrant.get("seed", 0))
		var position_index := positions.find(seed_value)
		if position_index < 0:
			continue
		@warning_ignore("integer_division")
		var bracket_match := get_match("r1m%d" % (position_index / 2 + 1))
		if bracket_match.is_empty():
			continue
		var side := "a" if position_index % 2 == 0 else "b"
		bracket_match[side + "_entrant_id"] = str(entrant.get("entrant_id", ""))
	# Resolve byes only after both feeding matches are settled. A later-round
	# match can have one filled seat while the other feeder is still playing;
	# treating that as a bye would advance the filled entrant prematurely.
	for round_index in range(1, round_count + 1):
		for bracket_match in get_round_matches(round_index):
			var a_id := str(bracket_match.get("a_entrant_id", ""))
			var b_id := str(bracket_match.get("b_entrant_id", ""))
			if a_id.is_empty() and b_id.is_empty():
				continue
			if not a_id.is_empty() and not b_id.is_empty():
				continue
			if not _feeders_resolved(bracket_match):
				continue
			var winner := a_id if not a_id.is_empty() else b_id
			bracket_match["state"] = MATCH_DONE
			bracket_match["winner_entrant_id"] = winner
			bracket_match["note"] = "Bye"
			_propagate_winner(bracket_match, winner)
	return true


func _feeders_resolved(bracket_match: Dictionary) -> bool:
	var round_number := int(bracket_match.get("round", 0))
	if round_number <= 1:
		return true
	var slot := int(bracket_match.get("slot", 0))
	for feeder_slot in [slot * 2, slot * 2 + 1]:
		var feeder := get_match("r%dm%d" % [round_number - 1, feeder_slot + 1])
		if feeder.is_empty():
			return false
		if str(feeder.get("state", "")) not in [MATCH_DONE, MATCH_VOID]:
			return false
	return true


func get_match(match_key: String) -> Dictionary:
	for bracket_match in matches:
		if str(bracket_match.get("key", "")) == match_key.strip_edges():
			return bracket_match
	return {}


func get_round_matches(round_number: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for bracket_match in matches:
		if int(bracket_match.get("round", 0)) == round_number:
			result.append(bracket_match)
	return result


func is_round_complete(round_number: int) -> bool:
	var round_matches := get_round_matches(round_number)
	if round_matches.is_empty():
		return false
	for bracket_match in round_matches:
		if str(bracket_match.get("state", "")) not in [MATCH_DONE, MATCH_VOID]:
			return false
	return true


func has_void_matches(round_number: int) -> bool:
	for bracket_match in get_round_matches(round_number):
		if str(bracket_match.get("state", "")) == MATCH_VOID:
			return true
	return false


func get_retryable_void_matches(bot_only: bool = false) -> Array[Dictionary]:
	var retryable: Array[Dictionary] = []
	if status not in [STATUS_LIVE, STATUS_PAUSED]:
		return retryable
	for bracket_match in get_round_matches(round):
		if bracket_match.get("state") != MATCH_VOID:
			continue
		var a := find_entrant(str(bracket_match.get("a_entrant_id", "")))
		var b := find_entrant(str(bracket_match.get("b_entrant_id", "")))
		if a.is_empty() or b.is_empty():
			continue
		if bot_only and (a.get("kind") != "bot" or b.get("kind") != "bot"):
			continue
		if a.get("status") not in [ENTRANT_ELIMINATED, ENTRANT_DISQUALIFIED] \
				and b.get("status") not in [ENTRANT_ELIMINATED, ENTRANT_DISQUALIFIED]:
			retryable.append(bracket_match)
	return retryable


func record_match_result(match_key: String, winner_entrant_id: String, score: Dictionary = {}) -> bool:
	var bracket_match := get_match(match_key)
	if bracket_match.is_empty() or winner_entrant_id.strip_edges().is_empty():
		return false
	if find_entrant(winner_entrant_id).is_empty():
		return false
	bracket_match["state"] = MATCH_DONE
	bracket_match["winner_entrant_id"] = winner_entrant_id.strip_edges()
	if not score.is_empty():
		bracket_match["score"] = score.duplicate(true)
	bracket_match["note"] = ""
	_propagate_winner(bracket_match, winner_entrant_id.strip_edges())
	var final_bracket_match := get_final_match()
	if not final_bracket_match.is_empty() and str(final_bracket_match.get("key", "")) == match_key:
		set_champion(winner_entrant_id.strip_edges())
	return true


func void_match(match_key: String, note: String = "") -> bool:
	var bracket_match := get_match(match_key)
	if bracket_match.is_empty():
		return false
	bracket_match["state"] = MATCH_VOID
	bracket_match["winner_entrant_id"] = ""
	bracket_match["note"] = note.strip_edges().substr(0, 200)
	return true


func set_match_assignment(match_key: String, room_id: String, match_id: String) -> bool:
	var bracket_match := get_match(match_key)
	if bracket_match.is_empty():
		return false
	bracket_match["lobby_room_id"] = room_id.strip_edges()
	bracket_match["server_match_id"] = match_id.strip_edges()
	bracket_match["state"] = MATCH_ASSIGNED
	return true


func get_final_match() -> Dictionary:
	var final_round := 0
	for bracket_match in matches:
		final_round = maxi(final_round, int(bracket_match.get("round", 0)))
	if final_round <= 0:
		return {}
	for bracket_match in matches:
		if int(bracket_match.get("round", 0)) == final_round:
			return bracket_match
	return {}


func set_champion(entrant_id: String) -> void:
	var resolved := entrant_id.strip_edges()
	if find_entrant(resolved).is_empty():
		return
	champion_entrant_id = resolved
	standings.clear()
	standings.append(resolved)
	# Later rounds first: champion, runner-up, then semifinal/quarterfinal losers.
	var ordered: Array[Dictionary] = matches.duplicate(true)
	ordered.sort_custom(_compare_round_descending)
	for bracket_match in ordered:
		var loser := _other_side(bracket_match, resolved)
		if not loser.is_empty() and not standings.has(loser):
			standings.append(loser)
	set_entrant_status(resolved, ENTRANT_WINNER)


static func _compare_round_descending(a: Dictionary, b: Dictionary) -> bool:
	return int(a.get("round", 0)) > int(b.get("round", 0))


func _other_side(bracket_match: Dictionary, entrant_id: String) -> String:
	var a_id := str(bracket_match.get("a_entrant_id", ""))
	var b_id := str(bracket_match.get("b_entrant_id", ""))
	if a_id == entrant_id:
		return b_id
	if b_id == entrant_id:
		return a_id
	return ""


func _propagate_winner(bracket_match: Dictionary, winner_entrant_id: String) -> void:
	var next_round := int(bracket_match.get("round", 0)) + 1
	@warning_ignore("integer_division")
	var next_slot := int(bracket_match.get("slot", 0)) / 2
	var next := get_match("r%dm%d" % [next_round, next_slot + 1])
	if next.is_empty():
		return
	var side := "a" if int(bracket_match.get("slot", 0)) % 2 == 0 else "b"
	next[side + "_entrant_id"] = winner_entrant_id


func display_name_for_entrant(p_entrant_id: String) -> String:
	var entrant := find_entrant(p_entrant_id)
	if entrant.is_empty():
		return ""
	var kind := str(entrant.get("kind", "human"))
	if kind == "bot":
		var bot_data: Dictionary = entrant.get("bot", {})
		var bot_name := str(bot_data.get("bot_name", "")).strip_edges()
		if not bot_name.is_empty():
			return bot_name
		var god_name := str(bot_data.get("god_name", "")).strip_edges()
		if not god_name.is_empty():
			return "%s Bot" % god_name
		return "Bot"
	var player_name := str(entrant.get("player_name", "")).strip_edges()
	if not player_name.is_empty():
		return player_name
	var username := str(entrant.get("username", "")).strip_edges()
	return username if not username.is_empty() else "Player"


func to_snapshot(viewer_account_id: String = "", include_decks: bool = false, rank_badges: Dictionary = {}) -> Dictionary:
	var viewer_account := viewer_account_id.strip_edges()
	var viewer_entrant := find_entrant_by_account(viewer_account)
	var viewer_entrant_id := str(viewer_entrant.get("entrant_id", ""))
	var entrant_snapshots: Array[Dictionary] = []
	for entrant in entrants:
		var entrant_id := str(entrant.get("entrant_id", ""))
		var snapshot := {
			"entrant_id": entrant_id,
			"kind": str(entrant.get("kind", "human")),
			"player_name": display_name_for_entrant(entrant_id),
			"seed": int(entrant.get("seed", 0)),
			"rating": float(entrant.get("rating", 0.0)),
			"status": str(entrant.get("status", ENTRANT_REGISTERED)),
			"bot": (entrant.get("bot", {}) as Dictionary).duplicate(true) if entrant.get("bot", {}) is Dictionary else {},
		}
		if rank_badges.has(entrant_id):
			snapshot["rank_badge"] = rank_badges[entrant_id]
		if entrant_id == viewer_entrant_id or include_decks:
			snapshot["deck_name"] = str((entrant.get("deck", {}) as Dictionary).get("deck_name", ""))
			snapshot["has_deck"] = not (entrant.get("deck", {}) as Dictionary).is_empty()
			if entrant_id == viewer_entrant_id:
				snapshot["deck_id"] = str((entrant.get("deck", {}) as Dictionary).get("deck_id", ""))
			if include_decks:
				snapshot["deck"] = (entrant.get("deck", {}) as Dictionary).duplicate(true)
		entrant_snapshots.append(snapshot)
	var match_snapshots: Array[Dictionary] = []
	for bracket_match in matches:
		var a_id := str(bracket_match.get("a_entrant_id", ""))
		var b_id := str(bracket_match.get("b_entrant_id", ""))
		var score: Dictionary = bracket_match.get("score", {})
		match_snapshots.append({
			"key": str(bracket_match.get("key", "")),
			"round": int(bracket_match.get("round", 0)),
			"slot": int(bracket_match.get("slot", 0)),
			"a_entrant_id": a_id,
			"b_entrant_id": b_id,
			"a_name": display_name_for_entrant(a_id),
			"b_name": display_name_for_entrant(b_id),
			"winner_entrant_id": str(bracket_match.get("winner_entrant_id", "")),
			"state": str(bracket_match.get("state", MATCH_PENDING)),
			"lobby_room_id": str(bracket_match.get("lobby_room_id", "")),
			"score": score.duplicate(true) if score is Dictionary else {},
			"note": str(bracket_match.get("note", "")),
			"viewer_is_participant": not viewer_entrant_id.is_empty() and (viewer_entrant_id == a_id or viewer_entrant_id == b_id),
		})
	return {
		"tournament_id": id,
		"id": id,
		"name": name,
		"status": status,
		"format": format,
		"size": size,
		"bracket_size": bracket_size,
		"best_of": best_of,
		"deck_policy": deck_policy,
		"auto_advance": auto_advance,
		"max_concurrent_matches": max_concurrent_matches,
		"registration_closes_unix": registration_closes_unix,
		"registration_open": is_registration_open(),
		"round_deadline_seconds": round_deadline_seconds,
		"round": round,
		"retryable_void_matches": get_retryable_void_matches().size(),
		"retryable_void_bot_matches": get_retryable_void_matches(true).size(),
		"entrant_count": entrants.size(),
		"human_count": human_count(),
		"bot_count": bot_count(),
		"entrants": entrant_snapshots,
		"matches": match_snapshots,
		"champion_entrant_id": champion_entrant_id,
		"champion_name": display_name_for_entrant(champion_entrant_id),
		"standings": standings.duplicate(),
		"viewer_entrant_id": viewer_entrant_id,
		"can_register": is_registration_open() and viewer_entrant_id.is_empty() and entrants.size() < size,
		"can_edit_roster": can_edit_roster(),
		"can_unregister": status in [STATUS_DRAFT, STATUS_REGISTRATION] and not viewer_entrant_id.is_empty(),
	}


func to_dict() -> Dictionary:
	return {
		"id": id,
		"name": name,
		"organizer_account_id": organizer_account_id,
		"status": status,
		"format": format,
		"size": size,
		"best_of": best_of,
		"deck_policy": deck_policy,
		"auto_advance": auto_advance,
		"max_concurrent_matches": max_concurrent_matches,
		"registration_closes_unix": registration_closes_unix,
		"round_deadline_seconds": round_deadline_seconds,
		"created_unix": created_unix,
		"finished_unix": finished_unix,
		"round": round,
		"bracket_size": bracket_size,
		"champion_entrant_id": champion_entrant_id,
		"entrants": entrants.duplicate(true),
		"matches": matches.duplicate(true),
		"standings": standings.duplicate(),
		"admin_log": admin_log.duplicate(true),
	}


static func from_dict(data: Dictionary) -> Tournament:
	var tournament := Tournament.new(
		str(data.get("id", "")),
		str(data.get("name", "Tournament")),
		str(data.get("organizer_account_id", "")),
		int(data.get("size", 4)),
		int(data.get("best_of", 1)),
		str(data.get("deck_policy", DECK_POLICY_LOCKED))
	)
	tournament.status = str(data.get("status", STATUS_DRAFT))
	tournament.format = str(data.get("format", FORMAT_SINGLE_ELIM))
	tournament.auto_advance = bool(data.get("auto_advance", true))
	tournament.max_concurrent_matches = maxi(1, int(data.get("max_concurrent_matches", 4)))
	tournament.registration_closes_unix = int(data.get("registration_closes_unix", 0))
	tournament.round_deadline_seconds = maxi(60, int(data.get("round_deadline_seconds", tournament.round_deadline_seconds)))
	tournament.created_unix = int(data.get("created_unix", tournament.created_unix))
	tournament.finished_unix = int(data.get("finished_unix", 0))
	tournament.round = int(data.get("round", 0))
	tournament.bracket_size = int(data.get("bracket_size", 0))
	tournament.champion_entrant_id = str(data.get("champion_entrant_id", ""))
	tournament.entrants = _dictionary_array(data.get("entrants", []))
	tournament.matches = _dictionary_array(data.get("matches", []))
	tournament.standings = _string_array(data.get("standings", []))
	tournament.admin_log = _dictionary_array(data.get("admin_log", []))
	return tournament


static func _dictionary_array(value) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if value is Array:
		for item in value:
			if item is Dictionary:
				result.append(item)
	return result


static func _string_array(value) -> Array[String]:
	var result: Array[String] = []
	if value is Array:
		for item in value:
			result.append(str(item))
	return result
