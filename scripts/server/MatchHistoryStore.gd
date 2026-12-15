extends RefCounted
class_name MatchHistoryStore

const ServerPathsScript = preload("res://scripts/server/ServerPaths.gd")
const JsonStoreScript = preload("res://scripts/server/JsonStore.gd")
const RankedProgressionScript = preload("res://scripts/server/RankedProgression.gd")
const DeckValidatorScript = preload("res://scripts/server/DeckValidator.gd")
const DEFAULT_STORAGE_FILE_NAME := "match_history.json"
const SERVE_QUARANTINED_STORAGE_FILE := "serve_quarantined_next.json"
const RECORD_FIELD_BY_RESULT := {"win": "wins", "loss": "losses", "draw": "draws"}
## Dedicated result files are written by match runtimes, not by every query.
## Re-parsing the whole results cache on each ladder/profile/pool/bracket read
## made main-thread cost scale with total history, so only rescan when the
## results directory changed, and fall back to a slow periodic rescan for
## filesystems whose directory mtime does not move on create/delete.
const DEDICATED_RESULTS_FALLBACK_SCAN_MSEC := 30000
## Full parsed results are sharded by the first byte of their filename hash.
## The archive is disposable. Each result JSON remains the durable record.
const DEDICATED_RESULTS_ARCHIVE_VERSION := 1
## Initial-load entries are indexed in batches of this size on the main thread
## so the apply step never freezes the lobby in one long frame.
const DEDICATED_APPLY_BATCH_ENTRIES := 2000

var _storage_file_name: String = DEFAULT_STORAGE_FILE_NAME
var _uses_dedicated_results: bool
var _writes_dedicated_results_archive: bool
var _archive_write_thread: Thread
var _pending_archive_updates: Dictionary = {}
var _archive_write_generation := 0
var _matches_by_id: Dictionary = {}
var _history_ids_by_profile_id: Dictionary = {}
var _ranked_history_ids_by_account_id: Dictionary = {}
var _bot_deck_match_ids: Array[String] = []
var _sorted_bot_match_ids: Array[String] = []
var _bot_results: Array[Dictionary] = []
# Ladder responses rebuild per request, so keep the per-account/per-bot history
# views indexed instead of re-sorting every stored match on each row.
var _sorted_ranked_ids_by_account_id: Dictionary = {}
var _bot_match_ids_by_list_id: Dictionary = {}
var _sorted_bot_ids_by_list_id: Dictionary = {}
# Cached full-history ordering for activity feeds; kept append-only in finish
# order like the other sorted views, with a full re-sort only on reorder.
var _all_match_ids: Array[String] = []
var _sorted_all_match_ids: Array[String] = []
# Cached per-profile history ordering (see _get_profile_history_ids).
var _sorted_history_ids_by_profile_id: Dictionary = {}
var _dedicated_result_files_loaded: Dictionary = {}
var _dedicated_results_loaded: bool = false
var _dedicated_results_loading: bool = false
var _dedicated_load_thread: Thread = null
var _dedicated_results_dir_mtime: int = 0
var _dedicated_results_last_scan_msec: int = 0
var _dedicated_load_started_msec: int = -1
var _last_load_stats: Dictionary = {}
var _pending_apply_entries: Array = []
var _pending_apply_next_index: int = 0
var _pending_apply_cache_data: Dictionary = {}
var _pending_apply_stats: Dictionary = {}
var _player_ladder_cache: Dictionary = {}
var _player_ladder_cache_season: int = -1
# Cached replay per account and format. A result or season configuration
# change invalidates the relevant entries.
var _ranked_replay_cache: Dictionary = {}
var ranked_season_cutover_unix := 0.0
var _loaded: bool = false
# Per-account matchmaking state: when true, the next ranked match for an Iron
# or Bronze player who just lost is served against a quarantined bad bot.
var _serve_quarantined_next: Dictionary = {}

func _init(storage_file_name: String = DEFAULT_STORAGE_FILE_NAME, uses_dedicated_results: bool = false,
		writes_dedicated_results_archive: bool = false) -> void:
	_uses_dedicated_results = uses_dedicated_results
	_writes_dedicated_results_archive = writes_dedicated_results_archive
	_storage_file_name = storage_file_name.strip_edges()
	if _storage_file_name.is_empty():
		_storage_file_name = DEFAULT_STORAGE_FILE_NAME

func get_storage_file_name() -> String:
	return _storage_file_name

func set_ranked_season_cutover(cutover_unix: float) -> void:
	ranked_season_cutover_unix = cutover_unix
	_ranked_replay_cache.clear()
	_player_ladder_cache.clear()

func _ranked_season_for_time(unix_time: float) -> int:
	if ranked_season_cutover_unix > 0.0:
		return RankedProgressionScript.FIRST_SEASON if unix_time < ranked_season_cutover_unix else RankedProgressionScript.SECOND_SEASON
	return RankedProgressionScript.season_for_time(unix_time)

func _is_current_ranked_match(entry: Dictionary) -> bool:
	return float(entry.get("played_unix", 0)) >= ranked_season_cutover_unix

func record_completed_match(
	match_session,
	winner_index: int,
	loser_index: int,
	winner_god_name: String,
	loser_god_name: String,
	bot_battle: Dictionary = {}
) -> Dictionary:
	if match_session == null:
		return {"success": false, "message": "Missing match session.", "entry": {}}

	var match_id: String = str(match_session.match_id).strip_edges()
	if match_id.is_empty():
		return {"success": false, "message": "Missing match id.", "entry": {}}

	var player_entries: Array[Dictionary] = []
	var session_ids: Array[String] = match_session.player_session_ids
	for player_index in range(session_ids.size()):
		var session_id: String = str(session_ids[player_index]).strip_edges()
		if session_id.is_empty():
			continue
		player_entries.append(_build_player_entry(match_session, session_id, player_index, winner_index, loser_index, winner_god_name, loser_god_name))

	if player_entries.is_empty():
		return {"success": false, "message": "The match had no player entries to record.", "entry": {}}

	var entry := {
		"match_id": match_id,
		"room_id": str(match_session.room_id),
		"best_of": int(match_session.series_best_of),
		"played_unix": Time.get_unix_time_from_system(),
		"status": "finished",
		"players": player_entries,
	}
	var series_snapshot: Dictionary = match_session.get_series_snapshot()
	if not series_snapshot.is_empty():
		entry["series"] = series_snapshot
	var tournament_id := str(match_session.tournament_id).strip_edges()
	if not tournament_id.is_empty():
		entry["tournament_id"] = tournament_id
		entry["tournament_match_key"] = str(match_session.tournament_match_key).strip_edges()
		entry["tournament_round_label"] = str(match_session.tournament_round_label).strip_edges()
		# Durable supervision proof: the launch config is removed on close, but
		# the bracket result must show that authority stayed on a dedicated
		# headless server and that a server-owned bot seat was present.
		entry["server_mode"] = str(match_session.server_mode)
		entry["has_bot"] = match_session.get_human_player_count() < match_session.player_session_ids.size()
		entry["is_bot_self_play"] = match_session.is_bot_self_play()
	if _uses_dedicated_results:
		# Each match subprocess writes its own file. Both players' results are
		# committed together and no subprocess rewrites another match's history.
		entry["advances_rank"] = _is_ranked_ladder_match(match_session, player_entries)
		var bot_results := _build_bot_deck_results(match_session, player_entries)
		if not bot_results.is_empty():
			entry["bot_deck_results"] = bot_results
		if match_session.is_bot_self_play():
			entry["bot_battle"] = bot_battle.duplicate(true)
		var file_name := dedicated_result_file_name(match_id)
		var result_path := _get_dedicated_results_dir().path_join(file_name)
		if FileAccess.file_exists(result_path):
			var existing := JsonStoreScript.load_dictionary(result_path, {}, "MatchHistoryStore")
			if not existing.is_empty():
				_ensure_loaded()
				_dedicated_result_files_loaded[file_name] = true
				if not _matches_by_id.has(match_id):
					_matches_by_id[match_id] = existing
					_index_result(existing)
					_queue_archive_entry(file_name)
				return {"success": true, "message": "", "entry": existing}
		if not JsonStoreScript.save_json(result_path, entry, "MatchHistoryStore"):
			return {"success": false, "message": "Could not save dedicated match result.", "entry": {}}
		_queue_archive_entry(file_name)
		_ensure_loaded()
		_dedicated_result_files_loaded[file_name] = true
		if not _matches_by_id.has(match_id):
			_matches_by_id[match_id] = entry
			_index_result(entry)
		return {"success": true, "message": "", "entry": entry}

	_ensure_loaded()
	if _matches_by_id.has(match_id):
		return {"success": true, "message": "", "entry": _get_match_entry(match_id)}
	var previous_matches_by_id := _matches_by_id.duplicate(true)
	var previous_history_ids_by_profile_id := _history_ids_by_profile_id.duplicate(true)
	_matches_by_id[match_id] = entry
	_index_result(entry)

	if not _save():
		_matches_by_id = previous_matches_by_id
		_history_ids_by_profile_id = previous_history_ids_by_profile_id
		return {"success": false, "message": "Could not save match history.", "entry": {}}
	return {"success": true, "message": "", "entry": entry.duplicate(true)}

func get_profile_summary(profile_id: String, recent_limit: int = 5, account_id: String = "") -> Dictionary:
	_ensure_loaded()
	if _uses_dedicated_results:
		_load_dedicated_results()
	var resolved_profile_id: String = profile_id.strip_edges()
	if resolved_profile_id.is_empty():
		return _make_empty_summary("")

	var total_wins: int = 0
	var total_losses: int = 0
	var total_draws: int = 0
	var god_records_map: Dictionary = {}
	var deck_records_map: Dictionary = {}
	var recent_matches: Array[Dictionary] = []
	var history_ids: Array[String] = _get_profile_history_ids(resolved_profile_id)
	var remaining_recent: int = maxi(1, recent_limit)

	for index in range(history_ids.size() - 1, -1, -1):
		var match_id: String = history_ids[index]
		# Read-only traversal: use the stored entry directly instead of the
		# deep-copying _get_match_entry, which duplicates the profile's whole
		# match history on every profile view.
		var raw_entry = _matches_by_id.get(match_id, {})
		if not (raw_entry is Dictionary):
			continue
		var entry: Dictionary = raw_entry
		if entry.is_empty():
			continue
		var player_entry: Dictionary = _get_player_entry_for_profile(entry, resolved_profile_id)
		if player_entry.is_empty():
			continue
		var opponent_entry: Dictionary = _get_opponent_entry(entry, resolved_profile_id)
		var result: String = str(player_entry.get("result", "")).strip_edges().to_lower()
		if result == "win":
			total_wins += 1
		elif result == "loss":
			total_losses += 1
		elif result == "draw":
			total_draws += 1

		var god_name: String = str(player_entry.get("god_name", "Unknown God")).strip_edges()
		if god_name.is_empty():
			god_name = "Unknown God"
		var god_record: Dictionary = god_records_map.get(god_name, {
			"god_name": god_name,
			"wins": 0,
			"losses": 0,
			"draws": 0,
			"games": 0,
		})
		god_record["games"] = int(god_record.get("games", 0)) + 1
		if result == "win":
			god_record["wins"] = int(god_record.get("wins", 0)) + 1
		elif result == "loss":
			god_record["losses"] = int(god_record.get("losses", 0)) + 1
		elif result == "draw":
			god_record["draws"] = int(god_record.get("draws", 0)) + 1
		god_records_map[god_name] = god_record

		var deck_id: String = str(player_entry.get("deck_id", "")).strip_edges()
		var deck_name: String = str(player_entry.get("deck_name", "")).strip_edges()
		var deck_display_name: String = deck_name if not deck_name.is_empty() else "Unknown Deck"
		var deck_record_key: String = _get_deck_record_key(deck_id, deck_display_name)
		var deck_record: Dictionary = deck_records_map.get(deck_record_key, {
			"deck_id": deck_id,
			"deck_name": deck_display_name,
			"wins": 0,
			"losses": 0,
			"draws": 0,
			"games": 0,
		})
		deck_record["games"] = int(deck_record.get("games", 0)) + 1
		if result == "win":
			deck_record["wins"] = int(deck_record.get("wins", 0)) + 1
		elif result == "loss":
			deck_record["losses"] = int(deck_record.get("losses", 0)) + 1
		elif result == "draw":
			deck_record["draws"] = int(deck_record.get("draws", 0)) + 1
		deck_records_map[deck_record_key] = deck_record

		if recent_matches.size() < remaining_recent:
			recent_matches.append({
				"match_id": str(entry.get("match_id", "")),
				"played_unix": int(entry.get("played_unix", 0)),
				"result": result,
				"god_name": god_name,
				"deck_name": deck_name,
				"opponent_name": str(opponent_entry.get("player_name", "Opponent")),
				"opponent_god_name": str(opponent_entry.get("god_name", "Unknown God")),
				"opponent_deck_name": str(opponent_entry.get("deck_name", "")),
			})

	var god_records: Array[Dictionary] = []
	for record in god_records_map.values():
		if record is Dictionary:
			god_records.append((record as Dictionary).duplicate(true))
	god_records.sort_custom(_sort_god_records)

	var deck_records: Array[Dictionary] = []
	for record in deck_records_map.values():
		if record is Dictionary:
			deck_records.append((record as Dictionary).duplicate(true))
	deck_records.sort_custom(_sort_deck_records)

	var season := _ranked_season_for_time(Time.get_unix_time_from_system())
	return {
		"profile_id": resolved_profile_id,
		"total_wins": total_wins,
		"total_losses": total_losses,
		"total_draws": total_draws,
		"total_matches": total_wins + total_losses + total_draws,
		"god_records": god_records,
		"deck_records": deck_records,
		"recent_matches": recent_matches,
		"ranked_progress": _get_ranked_progress(account_id, 1, season),
		"ranked_bo3_progress": _get_ranked_progress(account_id, 3, season),
	}

func _is_ranked_ladder_match(match_session, player_entries: Array[Dictionary]) -> bool:
	if not match_session.is_ranked or player_entries.size() != 2:
		return false
	var account_ids: Array[String] = []
	for player_entry in player_entries:
		if match_session.is_bot_session(player_entry["session_id"]):
			continue
		var account_id := str(player_entry["account_id"]).strip_edges()
		if account_id.is_empty() or account_ids.has(account_id):
			return false
		account_ids.append(account_id)
	return not account_ids.is_empty()

func _build_bot_deck_results(match_session, player_entries: Array[Dictionary]) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if not match_session.is_ranked or player_entries.size() != 2:
		return results
	for player_entry in player_entries:
		var session_id: String = player_entry["session_id"]
		if not match_session.is_bot_session(session_id):
			continue
		var deck: Dictionary = match_session.registered_player_decks_by_session.get(session_id, {})
		if str(deck.get("bot_god_name", "")).is_empty() or deck.get("cards", {}).is_empty():
			continue
		var list_id := str(deck.get("bot_list_id", deck.get("list_id", ""))).strip_edges()
		var bot_name := str(deck.get("bot_name", "")).strip_edges()
		if bot_name.is_empty():
			bot_name = str(player_entry.get("player_name", "")).strip_edges()
		if bot_name.is_empty():
			bot_name = str(deck.get("deck_name", "")).strip_edges()
		results.append({
			"god_name": deck["bot_god_name"],
			"bot_name": bot_name,
			"list_id": list_id,
			"owner_name": str(deck.get("owner_name", "")).strip_edges(),
			"is_community_bot": bool(deck.get("is_community_bot", false)),
			"cards": deck["cards"],
			"reinforcements": deck.get("reinforcements", {}),
			"special_setup": deck.get("special_setup", {}),
			"result": player_entry["result"],
			"player_index": player_entry["player_index"],
			"is_self_play": match_session.is_bot_self_play(),
			"best_of": int(match_session.series_best_of),
		})
	return results

func get_bot_deck_results() -> Array[Dictionary]:
	_ensure_loaded()
	_load_dedicated_results()
	if _sorted_bot_match_ids.size() == _bot_deck_match_ids.size():
		return _bot_results
	install_bot_results_cache(_build_bot_results_cache(_matches_by_id, _bot_deck_match_ids, _sorted_bot_match_ids, _bot_results))
	return _bot_results

## The lobby takes this snapshot after the initial history load. Match entries
## are replaced, rather than edited, once indexed. Their result rows can be
## read by the pool worker while new entries are added on the lobby thread.
func snapshot_bot_results() -> Dictionary:
	return {
		"ids": _bot_deck_match_ids.duplicate(), "entries": _matches_by_id.duplicate(),
		"cached_ids": _sorted_bot_match_ids, "cached_results": _bot_results,
	}

static func build_bot_results_cache(snapshot: Dictionary) -> Dictionary:
	return _build_bot_results_cache(snapshot["entries"], snapshot["ids"], snapshot["cached_ids"], snapshot["cached_results"])

static func _build_bot_results_cache(
	entries: Dictionary, ids: Array[String], cached_ids: Array[String], cached_results: Array[Dictionary]
) -> Dictionary:
	var old_count := cached_ids.size()
	# Sort only the newly indexed ids when they land in finish order after the
	# cached tail (the normal case). A late-arriving older result re-sorts the
	# whole stream, mirroring RankedBotDeckPool.refresh's cursor validation.
	var sort_by_finish := func(left: String, right: String) -> bool:
		return _entry_finished_before(entries, left, right)
	var appended_ids: Array[String] = ids.slice(old_count)
	var reordered := old_count > ids.size()
	if old_count > 0 and not reordered:
		for id in appended_ids:
			if _entry_finished_before(entries, id, cached_ids.back()):
				reordered = true
				break
	var results: Array[Dictionary] = []
	var updated_ids: Array[String]
	if reordered:
		updated_ids = ids.duplicate()
		updated_ids.sort_custom(sort_by_finish)
	else:
		appended_ids.sort_custom(sort_by_finish)
		updated_ids = cached_ids.duplicate()
		updated_ids.append_array(appended_ids)
		results = cached_results.duplicate()
	_append_bot_deck_results(results, entries, updated_ids, 0 if reordered else old_count)
	return {"ids": updated_ids, "results": results}

func install_bot_results_cache(cache: Dictionary) -> void:
	_sorted_bot_match_ids = cache["ids"]
	_bot_results = cache["results"]

static func _append_bot_deck_results(results: Array[Dictionary], entries: Dictionary, ids: Array[String], start: int) -> void:
	for index in range(start, ids.size()):
		var match_id := ids[index]
		# Stale ids (compaction, an older counting scheme, or a result file that
		# vanished between scans) must skip instead of aborting the whole page.
		var entry_variant = entries.get(match_id, {})
		if not (entry_variant is Dictionary) or (entry_variant as Dictionary).is_empty():
			continue
		var entry: Dictionary = entry_variant
		if entry.has("bot_deck_result"):
			var legacy: Dictionary = entry["bot_deck_result"].duplicate(true)
			legacy["match_id"] = match_id
			if not legacy.has("played_unix"):
				legacy["played_unix"] = float(entry.get("played_unix", 0.0))
			if not legacy.has("best_of"):
				legacy["best_of"] = int(entry.get("best_of", 1))
			results.append(legacy)
		for row: Dictionary in entry.get("bot_deck_results", []):
			var result := row.duplicate(true)
			result["match_id"] = _get_bot_result_match_id(entry, result)
			result["parent_match_id"] = match_id
			result["bot_eliminated"] = false
			if not result.has("played_unix"):
				result["played_unix"] = float(entry.get("played_unix", 0.0))
			if not result.has("best_of"):
				result["best_of"] = int(entry.get("best_of", 1))
			results.append(result)

func get_recent_bot_matches(limit: int = 50, before_match_id: String = "") -> Dictionary:
	get_bot_deck_results()
	var matches: Array[Dictionary] = []
	var start := _sorted_bot_match_ids.size() - 1 if before_match_id.is_empty() else _sorted_bot_match_ids.find(before_match_id) - 1
	var next_cursor := ""
	for index in range(start, -1, -1):
		var match_id := _sorted_bot_match_ids[index]
		var entry_variant = _matches_by_id.get(match_id, {})
		if not (entry_variant is Dictionary) or (entry_variant as Dictionary).is_empty():
			continue
		var entry: Dictionary = entry_variant
		if entry.get("bot_deck_results", []).size() != 2:
			continue
		if matches.size() >= limit:
			next_cursor = matches.back()["match_id"]
			break
		var seats: Array[Dictionary] = []
		for seat: Dictionary in entry["players"]:
			var start_stars := int(seat.get("bot_stars", 0))
			var rank := RankedProgressionScript.summarize_bot_stars(start_stars)
			seats.append({"name": seat["player_name"], "result": seat["result"], "rank": rank["name"], "stars": rank["stars"]})
		matches.append({"match_id": match_id, "played_unix": entry["played_unix"], "players": seats, "battle": entry.get("bot_battle", {})})
	return {"matches": matches, "next_cursor": next_cursor}

func get_recent_match_activities(limit: int = 12, eliminated_bot_match_ids: Dictionary = {}) -> Array[Dictionary]:
	_ensure_loaded()
	_load_dedicated_results()
	var activities: Array[Dictionary] = []
	var match_ids := _get_sorted_all_match_ids()
	for index in range(match_ids.size() - 1, -1, -1):
		if activities.size() >= maxi(1, limit):
			break
		var entry_variant = _matches_by_id.get(match_ids[index], {})
		if not (entry_variant is Dictionary) or (entry_variant as Dictionary).is_empty():
			continue
		var entry: Dictionary = entry_variant
		var has_bot_results: bool = not entry.get("bot_deck_results", []).is_empty()
		if not bool(entry.get("advances_rank", false)) and not has_bot_results:
			continue
		var winner: Dictionary = {}
		var loser: Dictionary = {}
		for player: Dictionary in entry.get("players", []):
			if str(player.get("result", "")) == "win":
				winner = player
			elif str(player.get("result", "")) == "loss":
				loser = player
		if winner.is_empty() or loser.is_empty():
			continue
		var winner_name := _activity_player_name(winner)
		var loser_name := _activity_player_name(loser)
		var activity := {
			"match_id": str(entry["match_id"]),
			"played_unix": int(entry.get("played_unix", 0)),
			"best_of": int(entry.get("best_of", 1)),
			"message": "%s defeated %s" % [winner_name, loser_name],
			"winner_name": winner_name,
			"loser_name": loser_name,
			"rank_achievement": "",
			"winner_account_id": str(winner.get("account_id", "")),
			"winner_bot_list_id": "",
			"winner_before_points": -1,
			"winner_after_points": -1,
		}
		var winner_bot_result: Dictionary = {}
		var loser_bot_result: Dictionary = {}
		for bot_result: Dictionary in entry.get("bot_deck_results", []):
			if int(bot_result.get("player_index", -1)) == int(winner.get("player_index", -2)):
				winner_bot_result = bot_result
			elif int(bot_result.get("player_index", -1)) == int(loser.get("player_index", -2)):
				loser_bot_result = bot_result
		var loser_bot_match_id := "%s_%d" % [str(entry["match_id"]), int(loser.get("player_index", -1))] if entry.get("bot_deck_results", []).size() > 1 else str(entry["match_id"])
		if not loser_bot_result.is_empty() and eliminated_bot_match_ids.has(loser_bot_match_id):
			activity["message"] = "%s lost to %s and has been eliminated from the ladder." % [loser_name, winner_name]
		if not winner_bot_result.is_empty():
			var previous_points := int(winner.get("bot_stars", 0))
			var star_delta := RankedProgressionScript.win_bonus_stars(
				int(winner.get("bot_win_streak", 0)) + 1, previous_points) \
				* RankedProgressionScript.star_multiplier_for_format(int(entry.get("best_of", 1)))
			var previous_bot_rank := RankedProgressionScript.summarize_bot_stars(previous_points)
			var after_bot_rank := RankedProgressionScript.summarize_bot_stars(previous_points + star_delta)
			if previous_bot_rank["name"] != after_bot_rank["name"]:
				activity["rank_achievement"] = str(after_bot_rank["name"])
			activity["winner_before_points"] = previous_points
			activity["winner_after_points"] = previous_points + star_delta
			activity["winner_bot_list_id"] = str(winner_bot_result.get("list_id", ""))
		elif bool(entry.get("advances_rank", false)):
			var ranked_results := get_ranked_match_results(entry)
			var result: Dictionary = ranked_results.get(int(winner.get("player_index", -1)), {})
			var previous_rank := str(result.get("previous_rank_name", ""))
			var rank_name := str(result.get("rank_name", ""))
			if not previous_rank.is_empty() and previous_rank != rank_name:
				activity["rank_achievement"] = rank_name
			activity["winner_before_points"] = int(result.get("previous_points", -1))
			activity["winner_after_points"] = int(result.get("points", -1))
		activities.append(activity)
	return activities

func _activity_player_name(player: Dictionary) -> String:
	var player_name := str(player.get("player_name", "Player")).strip_edges()
	return player_name if not player_name.is_empty() else "Player"

func get_human_ladder(usernames: Dictionary, best_of: int) -> Array[Dictionary]:
	_ensure_loaded()
	_load_dedicated_results()
	var season := _ranked_season_for_time(Time.get_unix_time_from_system())
	if _player_ladder_cache_season != season:
		_player_ladder_cache.clear()
		_player_ladder_cache_season = season
	var players: Array[Dictionary] = []
	for account_id in usernames:
		var account_str := str(account_id)
		var cached_by_bo: Dictionary = _player_ladder_cache.get(account_str, {})
		var cached_entry = cached_by_bo.get(best_of, null)
		if cached_entry is Dictionary:
			var entry: Dictionary = (cached_entry as Dictionary).duplicate(true)
			entry["name"] = usernames[account_id]
			players.append(entry)
			continue
		var progress := _get_ranked_progress(account_id, best_of, season)
		var record := _get_ranked_stats(account_str, best_of, season if ranked_season_cutover_unix > 0.0 else -1)
		var player_entry := {"account_id": account_id, "name": usernames[account_id], "points": progress["points"],
			"rank": progress["rank_name"], "stars": progress["stars"],
			"wins": int(record["wins"]), "losses": int(record["losses"]), "draws": int(record["draws"]),
			"main_gods": record["main_gods"], "season_1": progress["season_1"],
			"recent_matches": get_recent_ranked_matches_for_player(account_str, 10, false, best_of)}
		if not _player_ladder_cache.has(account_str):
			_player_ladder_cache[account_str] = {}
		_player_ladder_cache[account_str][best_of] = player_entry.duplicate(true)
		players.append(player_entry)
	return players

func get_ranked_god_records(account_id: String, best_of: int) -> Array[Dictionary]:
	_ensure_loaded()
	_load_dedicated_results()
	var season := _ranked_season_for_time(Time.get_unix_time_from_system())
	return _get_ranked_stats(account_id, best_of, season)["god_records"]

func _get_ranked_stats(account_id: String, best_of: int, season: int = -1) -> Dictionary:
	var record := {"wins": 0, "losses": 0, "draws": 0, "main_gods": []}
	var god_records: Dictionary = {}
	var total_games := 0
	var match_ids := _get_sorted_ranked_ids_for_account(account_id)
	for index in range(match_ids.size() - 1, -1, -1):
		var entry: Dictionary = _matches_by_id.get(match_ids[index], {})
		if season >= 0:
			var match_season := _ranked_season_for_time(float(entry.get("played_unix", 0)))
			if match_season < season:
				break
			if match_season != season:
				continue
		if not bool(entry.get("advances_rank", false)):
			continue
		# Keep older results without a format on the original Bo1 ladder.
		if int(entry.get("best_of", 1)) != best_of:
			continue
		for raw_player_entry in entry.get("players", []):
			if not (raw_player_entry is Dictionary):
				continue
			var player_entry: Dictionary = raw_player_entry as Dictionary
			if str(player_entry.get("account_id", "")) != account_id:
				continue
			var result := str(player_entry.get("result", "")).strip_edges().to_lower()
			total_games += 1
			var god_name := str(player_entry.get("god_name", "")).strip_edges()
			var god_record: Dictionary = god_records.get(god_name, {
				"god_name": god_name, "wins": 0, "losses": 0, "draws": 0, "games": 0,
			})
			god_record["games"] += 1
			if RECORD_FIELD_BY_RESULT.has(result):
				var field: String = RECORD_FIELD_BY_RESULT[result]
				record[field] += 1
				god_record[field] += 1
			god_records[god_name] = god_record
			break
	var sorted_records: Array[Dictionary] = []
	sorted_records.assign(god_records.values())
	sorted_records.sort_custom(_sort_god_records)
	record["god_records"] = sorted_records
	var gods: Array[String] = []
	for god_name: String in god_records:
		if not god_name.is_empty():
			gods.append(god_name)
	gods.sort_custom(func(a: String, b: String) -> bool:
		var a_count := int(god_records[a]["games"])
		var b_count := int(god_records[b]["games"])
		return a < b if a_count == b_count else a_count > b_count
	)
	if not gods.is_empty():
		if float(god_records[gods[0]]["games"]) / float(total_games) > 0.5:
			record["main_gods"] = [gods[0]]
		else:
			record["main_gods"] = gods.slice(0, mini(2, gods.size()))
	return record

func get_recent_ranked_matches_for_player(account_id: String, limit: int = 10, rescan: bool = true, best_of: int = 1) -> Array[Dictionary]:
	_ensure_loaded()
	if rescan:
		_load_dedicated_results()
	var matches: Array[Dictionary] = []
	var match_ids := _get_sorted_ranked_ids_for_account(account_id)
	for index in range(match_ids.size() - 1, -1, -1):
		if matches.size() >= maxi(1, limit):
			break
		var entry: Dictionary = _matches_by_id.get(match_ids[index], {})
		if not _is_current_ranked_match(entry):
			break
		if not bool(entry.get("advances_rank", false)):
			continue
		# Keep older results without a format on the original Bo1 ladder.
		if int(entry.get("best_of", 1)) != best_of:
			continue
		var player: Dictionary = _get_player_entry_for_account(entry, account_id)
		if player.is_empty():
			continue
		var opponent: Dictionary = _get_opponent_entry_for_account(entry, account_id)
		matches.append({
			"played_unix": int(entry.get("played_unix", 0)),
			"best_of": int(entry.get("best_of", 1)),
			"result": str(player.get("result", "draw")),
			"opponent_name": _activity_player_name(opponent),
			"opponent_god_name": str(opponent.get("god_name", "")),
		})
	return matches

func get_recent_ranked_bot_matches_for_list(list_id: String, limit: int = 10, rescan: bool = true, best_of: int = 1) -> Array[Dictionary]:
	return get_ranked_bot_record_page(list_id, best_of, limit, "", rescan)["matches"]

func get_ranked_bot_record_page(list_id: String, best_of: int, limit: int, before_match_id: String, rescan: bool = true) -> Dictionary:
	_ensure_loaded()
	if rescan:
		_load_dedicated_results()
	var matches: Array[Dictionary] = []
	var match_ids := _get_sorted_bot_ids_for_list(list_id)
	var start := match_ids.size() - 1 if before_match_id.is_empty() else match_ids.find(before_match_id) - 1
	var last_match_id := ""
	var next_cursor := ""
	for index in range(start, -1, -1):
		var match_id := match_ids[index]
		var entry: Dictionary = _matches_by_id.get(match_id, {})
		if not _is_current_ranked_match(entry):
			break
		var bot_result: Dictionary = {}
		for result: Dictionary in _get_indexable_bot_results(entry):
			if int(result.get("best_of", entry.get("best_of", 1))) == best_of and _get_bot_record_list_id(entry, result) == list_id:
				bot_result = result
				break
		if bot_result.is_empty():
			continue
		if matches.size() >= maxi(1, limit):
			next_cursor = last_match_id
			break
		var player_index := int(bot_result.get("player_index", -1))
		var opponent: Dictionary = _get_opponent_entry_for_index(entry, player_index)
		matches.append({
			"played_unix": int(entry.get("played_unix", 0)),
			"best_of": best_of,
			"result": str(bot_result.get("result", "draw")),
			"opponent_name": _activity_player_name(opponent),
			"opponent_god_name": str(opponent.get("god_name", "")),
		})
		last_match_id = match_id
	return {"matches": matches, "next_cursor": next_cursor}

func _get_indexable_bot_results(entry: Dictionary) -> Array:
	if entry.has("bot_deck_results"):
		return entry["bot_deck_results"]
	return [entry["bot_deck_result"]] if entry.has("bot_deck_result") else []

func _get_bot_record_list_id(entry: Dictionary, result: Dictionary) -> String:
	var list_id := str(result.get("list_id", "")).strip_edges()
	# The pool uses the first result's ID when it adopts an anonymous bot.
	return _get_bot_result_match_id(entry, result) if list_id.is_empty() else list_id

static func _get_bot_result_match_id(entry: Dictionary, result: Dictionary) -> String:
	var match_id := str(entry["match_id"])
	if entry.get("bot_deck_results", []).size() > 1:
		return "%s_%d" % [match_id, int(result["player_index"])]
	return match_id

func _get_player_entry_for_account(entry: Dictionary, account_id: String) -> Dictionary:
	for player: Dictionary in entry.get("players", []):
		if str(player.get("account_id", "")) == account_id:
			return player
	return {}

func _get_opponent_entry_for_account(entry: Dictionary, account_id: String) -> Dictionary:
	for player: Dictionary in entry.get("players", []):
		if str(player.get("account_id", "")) != account_id:
			return player
	return {}

func _get_opponent_entry_for_index(entry: Dictionary, player_index: int) -> Dictionary:
	for player: Dictionary in entry.get("players", []):
		if int(player.get("player_index", -1)) != player_index:
			return player
	return {}

func get_current_ranked_progress(account_id: String, best_of: int) -> Dictionary:
	_ensure_loaded()
	if _uses_dedicated_results:
		_load_dedicated_results()
	return _get_ranked_progress(account_id, best_of, _ranked_season_for_time(Time.get_unix_time_from_system()))

## The replayed ladder progress itself (the dict RankedProgression.apply_result
## mutates, not a summarize() view). Clients keep a copy so they can preview a
## result they have not delivered yet with the same math the lobby uses.
func get_ranked_progress_state(account_id: String, best_of: int) -> Dictionary:
	if account_id.is_empty():
		return {}
	_ensure_loaded()
	if _uses_dedicated_results:
		_load_dedicated_results()
	return _get_replayed_ranked_progress(account_id, best_of).duplicate(true)

func _get_ranked_progress(account_id: String, best_of: int, season: int) -> Dictionary:
	if account_id.is_empty():
		return {}
	# summarize() only mutates the duplicate's season label, so the cached
	# replay is never exposed to callers that write progress (apply_result).
	return RankedProgressionScript.summarize(_get_replayed_ranked_progress(account_id, best_of).duplicate(), season)

func _get_replayed_ranked_progress(account_id: String, best_of: int) -> Dictionary:
	var by_format := {}
	var cached_by_format = _ranked_replay_cache.get(account_id, null)
	if cached_by_format is Dictionary:
		by_format = cached_by_format
		if by_format.has(best_of):
			var cached: Dictionary = by_format[best_of]
			return cached
	var progress := _replay_ranked_history(account_id, best_of)
	by_format[best_of] = progress
	_ranked_replay_cache[account_id] = by_format
	return progress

func get_ranked_match_results(entry: Dictionary) -> Dictionary:
	if not bool(entry.get("advances_rank", false)):
		return {}
	_ensure_loaded()
	_load_dedicated_results()
	var match_id := str(entry["match_id"])
	var stored_entry := _get_match_entry(match_id)
	if not bool(stored_entry.get("advances_rank", false)):
		return {}
	var best_of := int(stored_entry.get("best_of", 1))
	var season := _ranked_season_for_time(float(stored_entry["played_unix"]))
	var star_multiplier := RankedProgressionScript.star_multiplier_for_format(best_of)
	var results := {}
	for player_entry in stored_entry["players"]:
		var account_id := str(player_entry["account_id"])
		if account_id.is_empty():
			continue
		var progress := _replay_ranked_history(account_id, best_of, match_id)
		var before := RankedProgressionScript.summarize(progress, season)
		var outcome := str(player_entry["result"])
		RankedProgressionScript.apply_result(progress, outcome, season, star_multiplier)
		var after := RankedProgressionScript.summarize(progress, season)
		results[int(player_entry["player_index"])] = {
			"best_of": best_of,
			"previous_points": int(before["points"]),
			"previous_rank_name": before["rank_name"],
			"previous_stars": before["stars"],
			"previous_stars_required": before["stars_required"],
			"rank_name": after["rank_name"],
			"points": int(after["points"]),
			"stars": after["stars"],
			"stars_required": after["stars_required"],
			"star_delta": after["last_delta"],
			"loss_protected": outcome == "loss" and int(after["last_delta"]) == 0,
		}
	return results

func _replay_ranked_history(account_id: String, best_of: int, stop_before_match_id: String = "") -> Dictionary:
	var progress := {}
	if ranked_season_cutover_unix > 0.0:
		RankedProgressionScript.advance_to_season(progress, RankedProgressionScript.FIRST_SEASON)
	var match_ids := _get_sorted_ranked_ids_for_account(account_id)
	var star_multiplier := RankedProgressionScript.star_multiplier_for_format(best_of)
	for match_id in match_ids:
		if match_id == stop_before_match_id:
			break
		var entry_variant = _matches_by_id.get(match_id, {})
		if not (entry_variant is Dictionary) or (entry_variant as Dictionary).is_empty():
			continue
		var entry: Dictionary = entry_variant
		# Keep older results without a format on the original Bo1 ladder.
		if int(entry.get("best_of", 1)) != best_of:
			continue
		var season := _ranked_season_for_time(float(entry["played_unix"]))
		for player_entry in entry["players"]:
			if str(player_entry["account_id"]) == account_id:
				RankedProgressionScript.apply_result(progress, str(player_entry["result"]), season, star_multiplier)
				break
	return progress

func _index_result(entry: Dictionary) -> void:
	var match_id := str(entry["match_id"])
	_all_match_ids.append(match_id)
	if entry.has("bot_deck_result") or entry.has("bot_deck_results"):
		_bot_deck_match_ids.append(match_id)
		for bot_result in _get_indexable_bot_results(entry):
			if not (bot_result is Dictionary):
				continue
			var list_id := _get_bot_record_list_id(entry, bot_result)
			var list_match_ids: Array = _bot_match_ids_by_list_id.get_or_add(list_id, [])
			if not list_match_ids.is_empty() and list_match_ids.back() == match_id:
				continue
			list_match_ids.append(match_id)
			_sorted_bot_ids_by_list_id.erase(list_id)
	for player_entry in entry["players"]:
		var profile_id := str(player_entry["profile_id"])
		_add_history_id(_history_ids_by_profile_id, profile_id, match_id)
		_sorted_history_ids_by_profile_id.erase(profile_id)
		if bool(entry.get("advances_rank", false)):
			var account_id := str(player_entry["account_id"])
			_add_history_id(_ranked_history_ids_by_account_id, account_id, match_id)
			_sorted_ranked_ids_by_account_id.erase(account_id)
			_player_ladder_cache.erase(account_id)
			_ranked_replay_cache.erase(account_id)

func _add_history_id(history_index: Dictionary, owner_id: String, match_id: String) -> void:
	if owner_id.is_empty():
		return
	var history_ids: Array = history_index.get_or_add(owner_id, [])
	if not history_ids.has(match_id):
		history_ids.append(match_id)

func _build_player_entry(
	match_session,
	session_id: String,
	player_index: int,
	winner_index: int,
	loser_index: int,
	winner_god_name: String,
	loser_god_name: String
) -> Dictionary:
	var identity: Dictionary = {}
	if match_session != null and match_session.has_method("get_player_identity"):
		identity = match_session.get_player_identity(session_id)
	var submission: Dictionary = {}
	if match_session != null:
		var raw_submission = match_session.player_decks_by_session.get(session_id, {})
		if raw_submission is Dictionary:
			submission = (raw_submission as Dictionary).duplicate(true)

	var result := "draw"
	if player_index == winner_index:
		result = "win"
	elif player_index == loser_index:
		result = "loss"

	var profile_id: String = str(identity.get("profile_id", "")).strip_edges()
	if profile_id.is_empty():
		profile_id = "session_%s" % session_id

	var god_name := ""
	if player_index == winner_index:
		god_name = winner_god_name.strip_edges()
	elif player_index == loser_index:
		god_name = loser_god_name.strip_edges()
	if god_name.is_empty():
		# Draws have no winner or loser seat. The registered deck identifies each god.
		var registered_deck: Dictionary = match_session.registered_player_decks_by_session.get(session_id, submission)
		var cards: Dictionary = registered_deck.get("cards", {})
		if not cards.is_empty():
			var catalog := DeckValidatorScript.get_shared_cards_by_name()
			for card_name in cards:
				var card: Card = catalog.get(card_name)
				if card != null and card.is_god:
					god_name = card.card_name
					break

	return {
		"session_id": session_id,
		"profile_id": profile_id,
		"account_id": str(identity.get("account_id", "")),
		"username": str(identity.get("username", "")),
		"player_name": str(identity.get("player_name", "Player %d" % [player_index + 1])),
		"player_index": player_index,
		"result": result,
		"god_name": god_name,
		"deck_name": str(submission.get("deck_name", "")),
		"deck_id": str(submission.get("deck_id", "")),
		"bot_stars": int(submission.get("bot_stars", 0)),
		"bot_win_streak": int(submission.get("bot_win_streak", 0)),
	}

func _get_profile_history_ids(profile_id: String) -> Array[String]:
	# Cached sorted view; invalidated per profile in _index_result when new
	# history ids land, so profile views do not re-sort the whole history.
	var cached = _sorted_history_ids_by_profile_id.get(profile_id, null)
	if cached is Array:
		return cached
	var sorted_ids := _get_sorted_match_ids(_history_ids_by_profile_id.get(profile_id, []))
	_sorted_history_ids_by_profile_id[profile_id] = sorted_ids
	return sorted_ids

func _get_sorted_match_ids(raw_history_ids) -> Array[String]:
	var history_ids: Array[String] = []
	if not (raw_history_ids is Array):
		return history_ids
	for raw_match_id in raw_history_ids:
		history_ids.append(str(raw_match_id))
	history_ids.sort_custom(_match_finished_before)
	return history_ids

## True when any of the given ids would sort strictly before the cached tail in
## finish order, meaning the cached prefix can no longer be kept as-is.
func _has_id_sorting_before(ids: Array[String], tail_id: String) -> bool:
	for id in ids:
		if _match_finished_before(id, tail_id):
			return true
	return false

## Full-history finish order for the activity feed. Maintained append-only like
## the other sorted views: only newly indexed ids are sorted per call, and a
## late-arriving older result triggers one full re-sort.
func _get_sorted_all_match_ids() -> Array[String]:
	if _sorted_all_match_ids.size() == _all_match_ids.size():
		return _sorted_all_match_ids
	var old_count := _sorted_all_match_ids.size()
	var appended_ids: Array[String] = _all_match_ids.slice(old_count)
	if old_count > _all_match_ids.size() \
			or (old_count > 0 and _has_id_sorting_before(appended_ids, _sorted_all_match_ids[old_count - 1])):
		_sorted_all_match_ids = _get_sorted_match_ids(_all_match_ids)
	else:
		_sorted_all_match_ids = _sorted_all_match_ids.duplicate()
		if not appended_ids.is_empty():
			_sorted_all_match_ids.append_array(_get_sorted_match_ids(appended_ids))
	return _sorted_all_match_ids

## Cached sorted ranked history for one account. `_index_result` invalidates the
## entry whenever a new ranked match id is appended for that account.
func _get_sorted_ranked_ids_for_account(account_id: String) -> Array[String]:
	if _sorted_ranked_ids_by_account_id.has(account_id):
		return _sorted_ranked_ids_by_account_id[account_id]
	var sorted_ids := _get_sorted_match_ids(_ranked_history_ids_by_account_id.get(account_id, []))
	_sorted_ranked_ids_by_account_id[account_id] = sorted_ids
	return sorted_ids

func _get_sorted_bot_ids_for_list(list_id: String) -> Array[String]:
	if _sorted_bot_ids_by_list_id.has(list_id):
		return _sorted_bot_ids_by_list_id[list_id]
	var sorted_ids := _get_sorted_match_ids(_bot_match_ids_by_list_id.get(list_id, []))
	_sorted_bot_ids_by_list_id[list_id] = sorted_ids
	return sorted_ids

func _match_finished_before(left_id: String, right_id: String) -> bool:
	return _entry_finished_before(_matches_by_id, left_id, right_id)

static func _entry_finished_before(entries: Dictionary, left_id: String, right_id: String) -> bool:
	var left_time := float(entries.get(left_id, {}).get("played_unix", 0))
	var right_time := float(entries.get(right_id, {}).get("played_unix", 0))
	return left_time < right_time if left_time != right_time else left_id < right_id

## Public read used by server consumers (for example tournament brackets) that
## need the authoritative result after a dedicated match closes.
func get_match_entry(match_id: String) -> Dictionary:
	var resolved_match_id := match_id.strip_edges()
	if resolved_match_id.is_empty():
		return {}
	_ensure_loaded()
	if _uses_dedicated_results:
		_load_dedicated_results()
	var entry := _get_match_entry(resolved_match_id)
	if entry.is_empty() and _uses_dedicated_results:
		# The runtime writes its result file before it reports STATUS_FINISHED,
		# so a miss here means the scan gate has not noticed the file yet. Force
		# one scan before the caller concludes there is no authoritative result.
		_load_dedicated_results(true)
		entry = _get_match_entry(resolved_match_id)
	return entry

## Result files are named after their match id (see record_completed_match).
static func dedicated_result_file_name(match_id: String) -> String:
	return "%s.json" % match_id.sha256_text()

## A recorded result by match id, for a caller that only needs to know whether
## that one result already exists, such as a client resubmitting a result it
## never saw confirmed. Never scans the results directory: a miss in memory is
## settled by looking for the one file named after the match id, so a batch of
## new results costs a batch of file checks rather than a batch of directory
## scans. get_match_entry() remains the call for a result a match runtime may
## have just committed, where noticing it promptly is the point.
func get_recorded_match_entry(match_id: String) -> Dictionary:
	var resolved_match_id := match_id.strip_edges()
	if resolved_match_id.is_empty():
		return {}
	_ensure_loaded()
	var entry := _get_match_entry(resolved_match_id)
	if not entry.is_empty() or not _uses_dedicated_results:
		return entry
	var file_name := dedicated_result_file_name(resolved_match_id)
	var result_path := _get_dedicated_results_dir().path_join(file_name)
	var loaded := JsonStoreScript.load_dictionary(result_path, {}, "MatchHistoryStore")
	if loaded.is_empty() or str(loaded.get("match_id", "")) != resolved_match_id:
		return {}
	_dedicated_result_files_loaded[file_name] = true
	_matches_by_id[resolved_match_id] = loaded
	_index_result(loaded)
	_queue_archive_entry(file_name)
	return loaded.duplicate(true)


## Every recorded result for one bracket pairing, used to recover a result when
## the bracket lost the match id (for example a restart void from an older
## build that cleared it).
func find_tournament_match_entries(tournament_id: String, match_key: String) -> Array[Dictionary]:
	var resolved_tournament_id := tournament_id.strip_edges()
	var resolved_key := match_key.strip_edges()
	var entries: Array[Dictionary] = []
	if resolved_tournament_id.is_empty() or resolved_key.is_empty():
		return entries
	_ensure_loaded()
	if _uses_dedicated_results:
		_load_dedicated_results()
	for match_id_variant in _matches_by_id.keys():
		var entry_variant = _matches_by_id.get(match_id_variant, {})
		if not (entry_variant is Dictionary):
			continue
		var entry: Dictionary = entry_variant
		if str(entry.get("tournament_id", "")).strip_edges() != resolved_tournament_id:
			continue
		if str(entry.get("tournament_match_key", "")).strip_edges() != resolved_key:
			continue
		entries.append(entry.duplicate(true))
	if entries.is_empty() and _uses_dedicated_results:
		# Same reasoning as get_match_entry(): a pairing's result file can be
		# newer than the scan gate, and this lookup is what recovers a bracket
		# slot whose match id was lost.
		_load_dedicated_results(true)
		for match_id_variant in _matches_by_id.keys():
			var entry_variant = _matches_by_id.get(match_id_variant, {})
			if not (entry_variant is Dictionary):
				continue
			var entry: Dictionary = entry_variant
			if str(entry.get("tournament_id", "")).strip_edges() != resolved_tournament_id:
				continue
			if str(entry.get("tournament_match_key", "")).strip_edges() != resolved_key:
				continue
			entries.append(entry.duplicate(true))
	return entries


func _get_match_entry(match_id: String) -> Dictionary:
	var entry = _matches_by_id.get(match_id, {})
	return (entry as Dictionary).duplicate(true) if entry is Dictionary else {}

func _get_player_entry_for_profile(entry: Dictionary, profile_id: String) -> Dictionary:
	for raw_player_entry in entry.get("players", []):
		if not (raw_player_entry is Dictionary):
			continue
		var player_entry: Dictionary = raw_player_entry as Dictionary
		if str(player_entry.get("profile_id", "")).strip_edges() == profile_id:
			return player_entry.duplicate(true)
	return {}

func _get_opponent_entry(entry: Dictionary, profile_id: String) -> Dictionary:
	for raw_player_entry in entry.get("players", []):
		if not (raw_player_entry is Dictionary):
			continue
		var player_entry: Dictionary = raw_player_entry as Dictionary
		if str(player_entry.get("profile_id", "")).strip_edges() != profile_id:
			return player_entry.duplicate(true)
	return {}

func _make_empty_summary(profile_id: String) -> Dictionary:
	return {
		"profile_id": profile_id,
		"total_wins": 0,
		"total_losses": 0,
		"total_draws": 0,
		"total_matches": 0,
		"god_records": [],
		"deck_records": [],
		"recent_matches": [],
	}

func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_matches_by_id = {}
	_history_ids_by_profile_id = {}
	_sorted_ranked_ids_by_account_id = {}
	_sorted_bot_ids_by_list_id = {}
	_bot_match_ids_by_list_id = {}
	_all_match_ids = []
	_sorted_all_match_ids = []
	_sorted_history_ids_by_profile_id = {}
	_player_ladder_cache = {}
	_player_ladder_cache_season = -1
	_ranked_replay_cache = {}
	_load_serve_quarantined()
	var storage_path: String = _get_storage_path()
	if not FileAccess.file_exists(storage_path):
		return
	var root := JsonStoreScript.load_dictionary(storage_path, {}, "MatchHistoryStore")
	if root.is_empty():
		return
	var stored_matches = root.get("matches_by_id", {})
	var stored_history_ids = root.get("history_ids_by_profile_id", {})
	if stored_matches is Dictionary:
		_matches_by_id = (stored_matches as Dictionary).duplicate(true)
		for match_id in _matches_by_id.keys():
			_all_match_ids.append(str(match_id))
	if stored_history_ids is Dictionary:
		_history_ids_by_profile_id = (stored_history_ids as Dictionary).duplicate(true)

func _serve_quarantined_path() -> String:
	return ServerPathsScript.get_server_data_file_path(SERVE_QUARANTINED_STORAGE_FILE)

func _load_serve_quarantined() -> void:
	var path := _serve_quarantined_path()
	if not FileAccess.file_exists(path):
		return
	var loaded := JsonStoreScript.load_dictionary(path, {}, "ServeQuarantinedNext")
	if loaded is Dictionary:
		_serve_quarantined_next = (loaded as Dictionary).duplicate(true)

func _save_serve_quarantined() -> void:
	var path := _serve_quarantined_path()
	JsonStoreScript.save_json(path, _serve_quarantined_next, "ServeQuarantinedNext")

# Marks (or clears) whether an Iron/Bronze account that just lost should be
# served a quarantined bad bot on its next ranked match.
func set_serve_quarantined_next(account_id: String, value: bool) -> void:
	if account_id.is_empty():
		return
	_ensure_loaded()
	if value:
		_serve_quarantined_next[account_id] = Time.get_unix_time_from_system()
	else:
		_serve_quarantined_next.erase(account_id)
	_save_serve_quarantined()

func should_serve_quarantined_next(account_id: String) -> bool:
	_ensure_loaded()
	var served_after: Variant = _serve_quarantined_next.get(account_id, false)
	if ranked_season_cutover_unix > 0.0:
		return (served_after is int or served_after is float) and float(served_after) >= ranked_season_cutover_unix
	return bool(served_after)

func _save() -> bool:
	var storage_path: String = _get_storage_path()
	return JsonStoreScript.save_json(storage_path, {
		"matches_by_id": _matches_by_id,
		"history_ids_by_profile_id": _history_ids_by_profile_id,
	}, "MatchHistoryStore")

func _get_storage_path() -> String:
	return ServerPathsScript.get_server_data_file_path(_storage_file_name)

func _get_dedicated_results_dir() -> String:
	return _get_storage_path().get_basename() + "_results"

func _get_dedicated_results_cache_path() -> String:
	return _get_dedicated_results_dir() + "_archive"

## `force` skips the mtime/interval gates. Bracket resolution asks for one
## specific match id at the moment its runtime reports STATUS_FINISHED, and on
## Windows a directory's modified time is not guaranteed to move for every new
## file, so the gate could otherwise hide a just-written result for up to 30
## seconds — long enough to void a finished tournament pairing.
func _load_dedicated_results(force: bool = false) -> void:
	# Never parse on the main thread: if the dedicated results have not been
	# loaded yet, kick off the async loader and join it. The parsing work stays
	# on the loader thread, so this waits for off-thread work instead of doing
	# it here. Synchronous callers (bracket recovery, ladder reads, preflight)
	# must see committed results instead of an empty store; callers that must
	# not wait check is_dedicated_results_loading() first, like LobbyServer's
	# bot pool refresh, which defers until the background load lands.
	if not _dedicated_results_loaded and not _dedicated_results_loading:
		begin_load_dedicated_results_async()
	if _dedicated_results_loading:
		wait_for_async_load()
		return
	# From here on _dedicated_results_loaded is true; the normal (fast) scan
	# only re-parses when the directory mtime moved. A moved mtime means a
	# match runtime just committed a result file, and read-after-write (another
	# store instance in this process, or a match subprocess) has to see it on
	# the next query, so that case is never throttled. The fallback gate only
	# collapses repeat scans from several callers in the same frame, after a
	# scan has already recorded the current mtime.
	var results_dir := _get_dedicated_results_dir()
	var dir_modified := FileAccess.get_modified_time(results_dir)
	if _dedicated_results_loaded and not force:
		var now_msec := Time.get_ticks_msec()
		var since_scan := now_msec - _dedicated_results_last_scan_msec
		if dir_modified == _dedicated_results_dir_mtime:
			if since_scan < DEDICATED_RESULTS_FALLBACK_SCAN_MSEC:
				return
	var scan_result := _scan_dedicated_results_worker(results_dir, "", _dedicated_result_files_loaded.duplicate(),
		_writes_dedicated_results_archive)
	_apply_dedicated_results_scan(scan_result)
	_dedicated_results_loaded = true
	_dedicated_results_dir_mtime = dir_modified
	_dedicated_results_last_scan_msec = Time.get_ticks_msec()

static func _scan_dedicated_results_worker(
	results_dir: String, archive_dir: String, already_loaded: Dictionary, collect_updates: bool
) -> Dictionary:
	var started_msec := Time.get_ticks_msec()
	var loaded_entries: Array[Dictionary] = []
	var stats := {"files": 0, "cached": 0, "parsed": 0, "shards": 0}
	var updates := {}
	if not DirAccess.dir_exists_absolute(results_dir):
		return {"loaded_entries": loaded_entries, "cache_data": updates, "stats": stats}
	var files_by_shard := {}
	for file_name in DirAccess.get_files_at(results_dir):
		if not file_name.ends_with(".json"):
			continue
		stats["files"] += 1
		if not already_loaded.has(file_name):
			var shard := _archive_shard_name(file_name) if not archive_dir.is_empty() else ""
			(files_by_shard.get_or_add(shard, []) as Array).append(file_name)
	stats["list_msec"] = Time.get_ticks_msec() - started_msec
	var cache_usec := 0
	var parse_usec := 0
	for shard: String in files_by_shard:
		var cache_start := Time.get_ticks_usec()
		var cached := _read_archive_shard(archive_dir.path_join(shard)) if not shard.is_empty() else {}
		if not cached.is_empty():
			stats["shards"] += 1
		cache_usec += Time.get_ticks_usec() - cache_start
		for file_name: String in files_by_shard[shard]:
			var result_path := results_dir.path_join(file_name)
			var cached_record = cached.get(file_name, {})
			var entry: Dictionary = {}
			if cached_record is Dictionary and not cached_record.is_empty():
				cache_start = Time.get_ticks_usec()
				var modified := FileAccess.get_modified_time(result_path)
				# Modification times are in seconds. A file read in the same
				# second it was written must be verified again on the next boot.
				if modified > 0 and modified == int(cached_record.get("modified", 0)) \
						and modified < int(cached_record.get("read_at", 0)):
					var cached_entry = cached_record.get("entry", {})
					if _is_dedicated_result(cached_entry):
						entry = cached_entry
				cache_usec += Time.get_ticks_usec() - cache_start
			if entry.is_empty():
				var parse_start := Time.get_ticks_usec()
				var record := _read_archive_record(result_path)
				parse_usec += Time.get_ticks_usec() - parse_start
				entry = record["entry"]
				stats["parsed"] += 1
				if not _is_dedicated_result(entry):
					continue
				if collect_updates and int(record["modified"]) > 0:
					updates[file_name] = record
			else:
				stats["cached"] += 1
			loaded_entries.append({"file_name": file_name, "entry": entry})
	@warning_ignore("integer_division")
	stats["cache_msec"] = cache_usec / 1000
	@warning_ignore("integer_division")
	stats["parse_msec"] = parse_usec / 1000
	stats["scan_msec"] = Time.get_ticks_msec() - started_msec
	return {"loaded_entries": loaded_entries, "cache_data": updates, "stats": stats}

static func _is_dedicated_result(entry: Variant) -> bool:
	return entry is Dictionary and not str(entry.get("match_id", "")).is_empty() and entry.get("players") is Array

static func _read_archive_record(result_path: String) -> Dictionary:
	var read_at := int(Time.get_unix_time_from_system())
	var modified := FileAccess.get_modified_time(result_path)
	var entry := JsonStoreScript.load_primary_dictionary(result_path)
	if not _is_dedicated_result(entry):
		# A backup can still supply an in-memory result. Its contents cannot
		# stand in for the primary's modification time in the archive.
		return {"entry": JsonStoreScript.load_dictionary(result_path, {}, "MatchHistoryStore"), "modified": 0}
	if FileAccess.get_modified_time(result_path) != modified:
		modified = 0
	return {"entry": entry, "modified": modified, "read_at": read_at}

static func _archive_shard_name(file_name: String) -> String:
	var prefix := file_name.left(2)
	if prefix.length() != 2 or not "0123456789abcdef".contains(prefix[0]) or not "0123456789abcdef".contains(prefix[1]):
		prefix = file_name.sha256_text().left(2)
	return prefix + ".bin"

static func _read_archive_shard(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 4:
		return {}
	# bytes_to_var decodes built-in values without instantiating objects.
	var decoded = bytes_to_var(file.get_buffer(file.get_length()))
	if not decoded is Dictionary or int(decoded.get("version", 0)) != DEDICATED_RESULTS_ARCHIVE_VERSION:
		return {}
	var entries = decoded.get("entries", {})
	return entries if entries is Dictionary else {}

## Synchronous full apply, used by the incremental rescan path where only a
## handful of new files were parsed. The initial load goes through
## _begin_apply_dedicated_results_scan so it can index in batches instead.
func _apply_dedicated_results_scan(scan_result: Dictionary) -> void:
	var entries: Array = scan_result.get("loaded_entries", [])
	_apply_dedicated_results_entries(entries, 0, entries.size())
	_queue_scan_cache_save(scan_result.get("cache_data", {}))

func _apply_dedicated_results_entries(entries: Array, start_index: int, stop_index: int) -> void:
	for index in range(start_index, stop_index):
		var item_variant = entries[index]
		if not (item_variant is Dictionary):
			continue
		var item := item_variant as Dictionary
		var file_name := str(item.get("file_name", ""))
		var raw_entry = item.get("entry", {})
		if file_name.is_empty() or not (raw_entry is Dictionary):
			continue
		var entry := raw_entry as Dictionary
		var match_id := str(entry.get("match_id", ""))
		if match_id.is_empty() or not (entry.get("players") is Array):
			continue
		_dedicated_result_files_loaded[file_name] = true
		if _matches_by_id.has(match_id):
			continue
		_matches_by_id[match_id] = entry
		_index_result(entry)

func _queue_archive_entry(file_name: String) -> void:
	# A direct write or lookup skips the next directory scan. Have the archive
	# worker read the committed file so the archived value matches its JSON.
	_queue_scan_cache_save({file_name: null})

func _queue_scan_cache_save(cache_data: Dictionary) -> void:
	if not _writes_dedicated_results_archive or cache_data.is_empty():
		return
	var schedule_save := _pending_archive_updates.is_empty() and _archive_write_thread == null
	_pending_archive_updates.merge(cache_data, true)
	if schedule_save:
		call_deferred("_flush_archive_updates")

func _flush_archive_updates() -> void:
	if _archive_write_thread != null or _pending_archive_updates.is_empty():
		return
	var updates := _pending_archive_updates
	_pending_archive_updates = {}
	_save_dedicated_results_cache(_get_dedicated_results_cache_path(), updates)

func _save_dedicated_results_cache(cache_path: String, cache_data: Dictionary) -> void:
	_archive_write_generation += 1
	_archive_write_thread = Thread.new()
	var start_error := _archive_write_thread.start(_thread_save_results_archive.bind(
		cache_path, _get_dedicated_results_dir(), cache_data, _archive_write_generation
	), Thread.PRIORITY_LOW)
	if start_error != OK:
		_archive_write_thread = null
		push_warning("MatchHistoryStore: could not start the result archive writer (%s)." % error_string(start_error))

func _thread_save_results_archive(archive_dir: String, results_dir: String, updates: Dictionary, generation: int) -> void:
	_write_results_archive(archive_dir, results_dir, updates)
	call_deferred("_finish_results_archive_write", generation)

func _finish_results_archive_write(generation: int) -> void:
	if _archive_write_thread == null or generation != _archive_write_generation:
		return
	_archive_write_thread.wait_to_finish()
	_archive_write_thread = null
	_flush_archive_updates()

func wait_for_archive_save() -> void:
	_flush_archive_updates()
	while _archive_write_thread != null:
		_finish_results_archive_write(_archive_write_generation)

static func _write_results_archive(archive_dir: String, results_dir: String, updates: Dictionary) -> void:
	if DirAccess.make_dir_recursive_absolute(archive_dir) != OK:
		push_warning("MatchHistoryStore: could not create result archive at %s." % archive_dir)
		return
	var updates_by_shard := {}
	for file_name: String in updates:
		var shard_updates: Dictionary = updates_by_shard.get_or_add(_archive_shard_name(file_name), {})
		shard_updates[file_name] = updates[file_name]
	for shard: String in updates_by_shard:
		var path := archive_dir.path_join(shard)
		var entries := _read_archive_shard(path)
		var shard_updates: Dictionary = updates_by_shard[shard]
		var changed := false
		for file_name: String in shard_updates:
			var record = shard_updates[file_name]
			if record == null or int(record["modified"]) >= int(record["read_at"]):
				var result_path := results_dir.path_join(file_name)
				var now := Time.get_unix_time_from_system()
				# Wait out the timestamp's one-second granularity on the writer
				# thread, then read the file again before committing the archive.
				if FileAccess.get_modified_time(result_path) == int(now):
					OS.delay_msec(ceili((floorf(now) + 1.0 - now) * 1000.0) + 1)
				record = _read_archive_record(result_path)
			if int(record["modified"]) > 0:
				entries[file_name] = record
				changed = true
		if not changed:
			continue
		var temp_path := "%s.%d.tmp" % [path, OS.get_process_id()]
		var file := FileAccess.open(temp_path, FileAccess.WRITE)
		if file == null:
			push_warning("MatchHistoryStore: could not write archive shard %s." % path)
			continue
		var saved := file.store_buffer(var_to_bytes({"version": DEDICATED_RESULTS_ARCHIVE_VERSION, "entries": entries}))
		file.close()
		if not saved or DirAccess.rename_absolute(temp_path, path) != OK:
			DirAccess.remove_absolute(temp_path)
			push_warning("MatchHistoryStore: could not replace archive shard %s." % path)

func begin_load_dedicated_results_async() -> void:
	if _dedicated_results_loaded or _dedicated_results_loading:
		return
	_ensure_loaded()
	if not _uses_dedicated_results:
		_dedicated_results_loaded = true
		return
	_dedicated_results_loading = true
	_dedicated_load_started_msec = Time.get_ticks_msec()
	var results_dir := _get_dedicated_results_dir()
	var cache_path := _get_dedicated_results_cache_path()
	var already_loaded := _dedicated_result_files_loaded.duplicate()
	var collect_updates := _writes_dedicated_results_archive
	_dedicated_load_thread = Thread.new()
	var start_error := _dedicated_load_thread.start(
		Callable(self, "_thread_load_dedicated_results").bind(results_dir, cache_path, already_loaded, collect_updates)
	)
	if start_error != OK:
		_dedicated_load_thread = null
		push_warning("MatchHistoryStore: could not start the history loader (%s); scanning synchronously." % error_string(start_error))
		_dedicated_results_dir_mtime = FileAccess.get_modified_time(results_dir)
		_begin_apply_dedicated_results_scan(_scan_dedicated_results_worker(results_dir, cache_path, already_loaded, collect_updates))
		_drain_apply_dedicated_results_scan()

func _thread_load_dedicated_results(
	results_dir: String,
	cache_path: String,
	already_loaded: Dictionary,
	collect_updates: bool
) -> Dictionary:
	# Capture the mtime before the scan: files committed while the thread is
	# parsing must leave the recorded mtime stale so the next query rescans.
	var dir_mtime := FileAccess.get_modified_time(results_dir)
	var scan_result := _scan_dedicated_results_worker(results_dir, cache_path, already_loaded, collect_updates)
	scan_result["dir_mtime"] = dir_mtime
	call_deferred("_on_dedicated_load_thread_done")
	return scan_result

func _join_dedicated_load_thread() -> Dictionary:
	# Joins the loader thread (if it is still running) and returns its scan
	# result. The handle is cleared before joining so a late deferred callback,
	# or a second wait during shutdown, cannot join the same thread twice.
	if _dedicated_load_thread == null:
		return {}
	var load_thread := _dedicated_load_thread
	_dedicated_load_thread = null
	if not load_thread.is_started():
		return {}
	var scan_result = load_thread.wait_to_finish()
	if scan_result is Dictionary:
		return scan_result
	return {}

func _on_dedicated_load_thread_done() -> void:
	if _dedicated_load_thread == null:
		# A synchronous waiter already joined the thread and applied its scan.
		return
	var scan_result := _join_dedicated_load_thread()
	if not scan_result.is_empty():
		# Use the pre-scan mtime (see _thread_load_dedicated_results) so files
		# committed during the parse still look new to the next query.
		_dedicated_results_dir_mtime = int(scan_result.get("dir_mtime", 0))
		_begin_apply_dedicated_results_scan(scan_result)
	_step_apply_dedicated_results_scan()

## Takes ownership of a finished scan and indexes it in main-thread batches so
## one deferred call never blocks the lobby for the whole history. While
## batching runs, is_dedicated_results_loading() stays true, so request paths
## keep deferring and must-see-committed callers keep draining synchronously.
func _begin_apply_dedicated_results_scan(scan_result: Dictionary) -> void:
	_pending_apply_entries = scan_result.get("loaded_entries", [])
	_pending_apply_next_index = 0
	_pending_apply_cache_data = scan_result.get("cache_data", {})
	_pending_apply_stats = scan_result.get("stats", {})

func _step_apply_dedicated_results_scan() -> void:
	if not _dedicated_results_loading:
		return
	if _pending_apply_entries.is_empty():
		_finalize_dedicated_results_load()
		return
	var batch_started_msec := Time.get_ticks_msec()
	var stop_index: int = mini(_pending_apply_next_index + DEDICATED_APPLY_BATCH_ENTRIES, _pending_apply_entries.size())
	_apply_dedicated_results_entries(_pending_apply_entries, _pending_apply_next_index, stop_index)
	_pending_apply_next_index = stop_index
	_pending_apply_stats["apply_msec"] = int(_pending_apply_stats.get("apply_msec", 0)) + (Time.get_ticks_msec() - batch_started_msec)
	if _pending_apply_next_index < _pending_apply_entries.size():
		# Chaining call_deferred would drain every batch in the same frame.
		var tree := Engine.get_main_loop() as SceneTree
		if tree == null:
			_drain_apply_dedicated_results_scan()
		else:
			tree.process_frame.connect(_step_apply_dedicated_results_scan, CONNECT_DEFERRED | CONNECT_ONE_SHOT)
		return
	_finalize_dedicated_results_load()

## Waits are synchronous by contract: bracket recovery, ladder reads, preflight
## and shutdown must see committed results instead of a partially applied
## store, so a wait drains every remaining batch before returning.
func _drain_apply_dedicated_results_scan() -> void:
	if not _dedicated_results_loading:
		return
	if not _pending_apply_entries.is_empty():
		var batch_started_msec := Time.get_ticks_msec()
		while _pending_apply_next_index < _pending_apply_entries.size():
			var stop_index: int = mini(_pending_apply_next_index + DEDICATED_APPLY_BATCH_ENTRIES, _pending_apply_entries.size())
			_apply_dedicated_results_entries(_pending_apply_entries, _pending_apply_next_index, stop_index)
			_pending_apply_next_index = stop_index
		_pending_apply_stats["apply_msec"] = int(_pending_apply_stats.get("apply_msec", 0)) + (Time.get_ticks_msec() - batch_started_msec)
	_finalize_dedicated_results_load()

func _finalize_dedicated_results_load() -> void:
	_queue_scan_cache_save(_pending_apply_cache_data)
	if not _pending_apply_stats.is_empty():
		if _dedicated_load_started_msec >= 0:
			_pending_apply_stats["total_msec"] = Time.get_ticks_msec() - _dedicated_load_started_msec
		_last_load_stats = _pending_apply_stats.duplicate()
	_pending_apply_stats = {}
	_pending_apply_entries = []
	_pending_apply_next_index = 0
	_pending_apply_cache_data = {}
	_dedicated_results_loaded = true
	_dedicated_results_loading = false
	_dedicated_results_last_scan_msec = Time.get_ticks_msec()
	if _dedicated_results_dir_mtime == 0:
		_dedicated_results_dir_mtime = FileAccess.get_modified_time(_get_dedicated_results_dir())

func wait_for_async_load() -> void:
	var scan_result := _join_dedicated_load_thread()
	if not scan_result.is_empty():
		_dedicated_results_dir_mtime = int(scan_result.get("dir_mtime", 0))
		_begin_apply_dedicated_results_scan(scan_result)
	_drain_apply_dedicated_results_scan()

func get_last_load_stats() -> Dictionary:
	return _last_load_stats.duplicate()

func is_dedicated_results_loading() -> bool:
	return _dedicated_results_loading

func is_dedicated_results_loaded() -> bool:
	return _dedicated_results_loaded

func _sort_god_records(a: Dictionary, b: Dictionary) -> bool:
	var a_games: int = int(a.get("games", 0))
	var b_games: int = int(b.get("games", 0))
	if a_games != b_games:
		return a_games > b_games
	var a_wins: int = int(a.get("wins", 0))
	var b_wins: int = int(b.get("wins", 0))
	if a_wins != b_wins:
		return a_wins > b_wins
	return str(a.get("god_name", "")).to_lower() < str(b.get("god_name", "")).to_lower()

func _get_deck_record_key(deck_id: String, deck_name: String) -> String:
	var resolved_deck_id := deck_id.strip_edges()
	if not resolved_deck_id.is_empty():
		return "id:%s" % resolved_deck_id
	var resolved_deck_name := deck_name.strip_edges()
	if not resolved_deck_name.is_empty():
		return "name:%s" % resolved_deck_name.to_lower()
	return "unknown"

func _sort_deck_records(a: Dictionary, b: Dictionary) -> bool:
	var a_games: int = int(a.get("games", 0))
	var b_games: int = int(b.get("games", 0))
	if a_games != b_games:
		return a_games > b_games
	var a_wins: int = int(a.get("wins", 0))
	var b_wins: int = int(b.get("wins", 0))
	if a_wins != b_wins:
		return a_wins > b_wins
	return str(a.get("deck_name", "")).to_lower() < str(b.get("deck_name", "")).to_lower()
