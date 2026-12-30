extends SceneTree

## Rated bot seeks that outlive the lobby connection. Covers the shared
## league-band matchmaking rule, the deferred-result protocol, the result
## preview math, and the lobby's handling of a deferred batch: a result for an
## assignment it still holds, one it already recorded, and one it has never
## seen (recorded from what the client kept, within the offline limits). Also
## pins down that none of this triggers the bot pool's history replay.

const RankedBotDeckPoolScript = preload("res://scripts/server/RankedBotDeckPool.gd")
const RankedProgressionScript = preload("res://scripts/server/RankedProgression.gd")
const MatchHistoryStoreScript = preload("res://scripts/server/MatchHistoryStore.gd")
const MatchSessionScript = preload("res://scripts/server/MatchSession.gd")
const LobbyServerScript = preload("res://scripts/server/LobbyServer.gd")
const LobbyProtocolScript = preload("res://scripts/network/LobbyProtocol.gd")
const LobbyClientScript = preload("res://scripts/client/LobbyClient.gd")

const ACCOUNT_A := "offline_test_account_a"
const ACCOUNT_B := "offline_test_account_b"


class TestServer extends LobbyServerScript:
	var responses: Array[Dictionary] = []
	var pool_refreshes: int = 0
	func _ready() -> void:
		pass
	func _send_to_peer(_peer_id: int, message_type: String, payload: Dictionary) -> void:
		responses.append({"type": message_type, "payload": payload.duplicate(true)})
	func _trace(_message: String) -> void:
		pass
	## Counting calls proves the pack and deferred-result paths never trigger
	## the pool's history replay.
	func _refresh_ranked_bot_deck_pool() -> void:
		pool_refreshes += 1
		super._refresh_ranked_bot_deck_pool()


class TestClient extends LobbyClientScript:
	var requests: Array[Dictionary] = []
	func _ensure_network_manager() -> void:
		pass
	func _start_next_transport_attempt() -> Error:
		return OK
	func _send_request(message_type: String, payload: Dictionary = {}) -> void:
		requests.append({"type": message_type, "payload": payload.duplicate(true)})
	func _arm_auth_response_timeout() -> void:
		pass


## Counts the directory scans a lookup forces. With tens of thousands of
## result files one scan is expensive on the lobby thread, so a backlog must
## never need one.
class TestStore extends MatchHistoryStoreScript:
	var forced_scans: int = 0
	func _load_dedicated_results(force: bool = false) -> void:
		if force:
			forced_scans += 1
		super._load_dedicated_results(force)


var _failures: int = 0
var _checks: int = 0
var _test_dir_name: String = ""
var _human_deck: Dictionary = {}


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(description)


func _run() -> void:
	_check_shared_band_selection()
	_check_protocol_validation()
	_check_preview_math()
	_check_client_requests()
	_check_lobby_round_trip()
	print("Offline bot match checks: %s (%d checks)" % ["PASS" if _failures == 0 else "FAIL (%d)" % _failures, _checks])
	quit(0 if _failures == 0 else 1)


func _check_shared_band_selection() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# Ladder points: Iron 0-8, Bronze 9-23, Silver 24-38, Gold 39-53, Ascendant 69-83.
	var candidates: Array = [
		{"list_id": "iron", "stars": 2},
		{"list_id": "bronze", "stars": 12},
		{"list_id": "silver", "stars": 27},
		{"list_id": "gold", "stars": 42},
		{"list_id": "divine", "stars": 80},
	]
	var seen: Dictionary = {}
	for _draw in range(120):
		var picked: Dictionary = RankedBotDeckPoolScript.select_from_candidates(candidates, 27, rng)
		seen[str(picked.get("list_id", ""))] = true
	var band_only := true
	for list_id in seen.keys():
		if not list_id in ["bronze", "silver", "gold"]:
			band_only = false
	_check(band_only, "Cached opponents come from the target league and its neighbours")
	_check(seen.size() == 3, "Every opponent in the band is a possible pick")
	var fallback: Dictionary = RankedBotDeckPoolScript.select_from_candidates([candidates[0], candidates[4]], 27, rng)
	_check(str(fallback.get("list_id", "")) == "iron", "With no bot in the band the closest league is used")
	_check(RankedBotDeckPoolScript.select_from_candidates([], 27, rng).is_empty(), "No candidates means no opponent")
	# The lobby matchmaker delegates to the same rule.
	var pool := RankedBotDeckPoolScript.new()
	var god_pool: Dictionary = pool._new_god_pool()
	for spec in [["a", 2], ["b", 27], ["c", 42], ["d", 80]]:
		god_pool["lists"].append({
			"list_id": "league_%s" % spec[0], "deck_name": "Test: %s" % spec[0], "stars": spec[1],
			"wins": 0, "losses": 0, "draws": 0,
		})
	pool._by_god["Test"] = god_pool
	var lobby_picks_stay_in_band := true
	for _draw in range(60):
		var picked = pool.select_deck({}, rng, 27)
		if not str(picked.get("list_id", "")) in ["league_b", "league_c"]:
			lobby_picks_stay_in_band = false
	_check(lobby_picks_stay_in_band, "The lobby matchmaker keeps pairing within the league band")
	var candidates_list: Array[Dictionary] = pool.get_matchmaking_candidates()
	_check(candidates_list.size() == 4 and candidates_list.all(func(candidate: Dictionary) -> bool: return candidate.has("list_id") and candidate.has("stars")),
		"Matchmaking candidates list every available ladder bot")
	god_pool["quarantined_ids"].append("league_b")
	candidates_list = pool.get_matchmaking_candidates()
	_check(candidates_list.size() == 3, "Quarantined bots are not offered as candidates")


func _check_protocol_validation() -> void:
	var valid := {
		"match_id": "offline_0123456789abcdef",
		"played_unix": 1700000000,
		"human_result": "win",
		"bot_list_id": "league_thor_000",
		"human_deck": {"cards": {"Thor": 1}},
	}
	var batch := func(results: Array) -> String:
		return LobbyProtocolScript.validate_request(LobbyProtocolScript.make_message(
			LobbyProtocolScript.SUBMIT_OFFLINE_BOT_RESULTS, {"results": results}
		))
	_check(batch.call([valid]).is_empty(), "Protocol accepts a well-formed deferred result")
	var too_many: Array = []
	for _index in range(LobbyProtocolScript.OFFLINE_BOT_RESULT_BATCH_LIMIT + 1):
		too_many.append(valid)
	_check(not batch.call([]).is_empty(), "Protocol rejects an empty batch")
	_check(not batch.call(too_many).is_empty(), "Protocol rejects an oversized batch")
	_check(not batch.call(["not a dict"]).is_empty(), "Protocol rejects a malformed entry")
	var wrong_outcome := valid.duplicate(true)
	wrong_outcome["human_result"] = "victory"
	_check(not batch.call([wrong_outcome]).is_empty(), "Protocol rejects an unknown outcome")
	var missing_id := valid.duplicate(true)
	missing_id["match_id"] = ""
	_check(not batch.call([missing_id]).is_empty(), "Protocol rejects a missing match id")
	var float_time := valid.duplicate(true)
	float_time["played_unix"] = 1700000000.0
	_check(batch.call([float_time]).is_empty(), "Protocol accepts a timestamp that survived a JSON round trip")
	var bad_deck := valid.duplicate(true)
	bad_deck["human_deck"] = {"cards": "none"}
	_check(not batch.call([bad_deck]).is_empty(), "Protocol rejects a malformed deck")
	_check(LobbyProtocolScript.validate_request(LobbyProtocolScript.make_message(
		LobbyProtocolScript.REQUEST_OFFLINE_BOT_PACK
	)).is_empty(), "Protocol accepts the pack request")


func _check_preview_math() -> void:
	var progress := {}
	RankedProgressionScript.advance_to_season(progress, RankedProgressionScript.FIRST_SEASON)
	var preview := RankedProgressionScript.apply_result_summary(progress, "win", 1)
	_check(int(preview["star_delta"]) == 1 and int(preview["points"]) == 1, "A first win previews one star")
	_check(str(preview["rank_name"]).begins_with("Iron") and bool(preview["loss_protected"]) == false,
		"Preview carries the rank the result screen shows")
	RankedProgressionScript.apply_result_summary(progress, "win", 1)
	preview = RankedProgressionScript.apply_result_summary(progress, "win", 1)
	_check(int(preview["star_delta"]) == 2, "Third straight win previews the streak bonus")
	preview = RankedProgressionScript.apply_result_summary(progress, "loss", 1)
	_check(int(preview["star_delta"]) == 0 and bool(preview["loss_protected"]), "An Iron loss previews as protected")
	preview = RankedProgressionScript.apply_result_summary(progress, "draw", 1)
	_check(int(preview["star_delta"]) == 0 and bool(preview["loss_protected"]) == false, "A draw previews no change")
	# The stored state comes back from JSON with floats; the ladder math must
	# still run on it.
	var restored = JSON.parse_string(JSON.stringify(progress))
	_check(restored is Dictionary and (restored as Dictionary)["points"] is float, "JSON turns ladder points into floats")
	var normalized := RankedProgressionScript.normalize_progress(restored)
	_check(normalized["points"] is int and normalized["season"] is int, "normalize_progress casts ladder numbers back to ints")
	preview = RankedProgressionScript.apply_result_summary(normalized, "win", 3)
	_check(int(preview["star_delta"]) == 2 and int(preview["best_of"]) == 3, "Bo3 previews move stars at double rate")
	var empty_preview := RankedProgressionScript.apply_result_summary({}, "win", 1)
	_check(int(empty_preview["star_delta"]) == 1, "An account with no history previews from a fresh ladder")
	_check(RankedProgressionScript.normalize_progress({}).is_empty(), "normalize_progress leaves an empty state empty")


func _check_client_requests() -> void:
	var client := TestClient.new()
	client.request_offline_bot_pack()
	_check(client.requests.size() == 1 and client.requests.back()["type"] == LobbyProtocolScript.REQUEST_OFFLINE_BOT_PACK,
		"Client requests the bot pack with the protocol's message")
	client.submit_offline_bot_results([{
		"match_id": "offline_1", "played_unix": 5.0, "human_result": "win",
		"bot_list_id": "", "bot_stars": 2.0, "best_of": 3.0, "human_deck": {},
	}])
	_check(client.requests.size() == 2 and client.requests.back()["type"] == LobbyProtocolScript.SUBMIT_OFFLINE_BOT_RESULTS,
		"Client submits deferred results with the protocol's message")
	var sent: Dictionary = client.requests.back()["payload"]["results"][0]
	_check(LobbyProtocolScript.validate_offline_bot_result(sent).is_empty(),
		"What the client sends passes the protocol check after a JSON round trip")
	client.submit_offline_bot_results([])
	_check(client.requests.size() == 2, "Client sends nothing for an empty queue")
	client.free()


func _check_lobby_round_trip() -> void:
	_test_dir_name = "offline_bot_match_test_%d" % Time.get_ticks_usec()
	var test_dir := ProjectSettings.globalize_path("user://server_data").path_join(_test_dir_name)
	var server := TestServer.new()
	# A history store of its own, under a directory this test deletes afterwards.
	server.match_history_store = TestStore.new("%s/match_history.json" % _test_dir_name, true)
	get_root().add_child(server)
	for spec in [[ACCOUNT_A, 1, "sess_a"], [ACCOUNT_B, 2, "sess_b"], [ACCOUNT_A, 4, "sess_a_fresh"]]:
		server.sessions_by_id[spec[2]] = {
			"session_id": spec[2],
			"profile_id": "profile_%s" % spec[0],
			"account_id": spec[0],
			"username": spec[0],
			"player_name": spec[0],
			"auth_mode": LobbyProtocolScript.LOGIN_ACCOUNT,
			"peer_id": spec[1],
			"connected": true,
		}
		server.session_id_by_peer[spec[1]] = spec[2]

	server._ensure_server_bot_deck_factory()
	var factory = server.server_bot_deck_factory
	var god_names: Array[String] = factory.get_ranked_god_names()
	var god_name := god_names[0] if not god_names.is_empty() else "Thor"
	# Five ladder bots, one per league step, in both rated formats.
	var stars_by_index: Array = [2, 12, 27, 42, 80]
	var list_ids: Array[String] = []
	var deck_seed := 1000
	while list_ids.size() < stars_by_index.size() and deck_seed < 1400:
		var deck: Dictionary = factory.build_random_deck(deck_seed, god_name, true)
		deck_seed += 1
		if deck.is_empty() or (deck.get("cards", {}) as Dictionary).is_empty():
			continue
		var list_id: String = server._ranked_bot_deck_pool.register_league_list(god_name, deck)
		if list_id.is_empty():
			continue
		server._ranked_bot_deck_pool_bo3.register_league_list(god_name, deck, list_id)
		list_ids.append(list_id)
	_check(list_ids.size() == stars_by_index.size(), "Ladder bots registered for the test")
	deck_seed = 5000
	while _human_deck.is_empty() and deck_seed < 5100:
		var built: Dictionary = factory.build_random_deck(deck_seed, god_name, true)
		deck_seed += 1
		if built.is_empty() or (built.get("cards", {}) as Dictionary).is_empty():
			continue
		_human_deck = {
			"deck_id": "",
			"deck_name": str(built.get("deck_name", "Test Deck")),
			"cards": (built.get("cards", {}) as Dictionary).duplicate(true),
			"special_setup": (built.get("special_setup", {}) as Dictionary).duplicate(true),
			"reinforcements": (built.get("reinforcements", {}) as Dictionary).duplicate(true),
		}
	if list_ids.size() != stars_by_index.size() or _human_deck.is_empty():
		push_error("Could not build the decks the lobby round trip needs.")
		_failures += 1
		server.free()
		_remove_dir(test_dir)
		return
	for target_pool in [server._ranked_bot_deck_pool, server._ranked_bot_deck_pool_bo3]:
		for ladder_list: Dictionary in target_pool._by_god[god_name]["lists"]:
			ladder_list["stars"] = int(stars_by_index[list_ids.find(str(ladder_list["list_id"]))])

	# --- The pack ---
	server._handle_request_offline_bot_pack(9)
	_check(_last_response_type(server) == LobbyProtocolScript.ROOM_ERROR, "A peer that is not signed in gets no pack")
	server.session_id_by_peer[3] = "sess_guest"
	server.sessions_by_id["sess_guest"] = {"session_id": "sess_guest", "account_id": "", "peer_id": 3}
	server._handle_request_offline_bot_pack(3)
	_check(_last_response_type(server) == LobbyProtocolScript.ROOM_ERROR, "A guest gets no pack")
	var pool_dirty_before := bool(server._pool_dirty)
	var refreshes_before := server.pool_refreshes
	server._handle_request_offline_bot_pack(1)
	var response := _last_response(server, LobbyProtocolScript.OFFLINE_BOT_PACK)
	_check(not response.is_empty(), "Lobby answers a bot pack request with a pack")
	if response.is_empty():
		server.free()
		_remove_dir(test_dir)
		return
	var pack: Dictionary = response["payload"]
	_check(str(pack.get("account_id", "")) == ACCOUNT_A, "Pack belongs to the requesting account")
	_check(bool(server._pool_dirty) == pool_dirty_before and server.pool_refreshes == refreshes_before,
		"A pack request neither refreshes the pool nor marks it dirty")
	var pack_lists: Dictionary = {}
	var formats_seen: Dictionary = {}
	for bot in pack.get("bots", []):
		pack_lists[str(bot.get("bot_list_id", ""))] = true
		formats_seen[int(bot.get("best_of", 0))] = true
		_check(str(bot.get("deck_name", "")) != "" and str(bot.get("deck_id", "")) != "",
			"Pack bot carries the lobby's deck submission shape")
		_check(bool((bot.get("validation", {}) as Dictionary).get("is_valid", false)) \
			and not (bot.get("cards", {}) as Dictionary).is_empty() \
			and not (bot.get("reinforcements", {}) as Dictionary).is_empty(),
			"Pack bot carries a validated deck with its reinforcements")
	_check(pack_lists.has(list_ids[0]) and pack_lists.has(list_ids[1]) and pack_lists.has(list_ids[2]),
		"Pack covers the leagues around the player's rank")
	_check(not pack_lists.has(list_ids[3]) and not pack_lists.has(list_ids[4]),
		"Pack leaves out bots far from the player's rank")
	_check(formats_seen.has(1) and formats_seen.has(3), "Pack carries both rated formats")
	var pack_state: Dictionary = pack.get("ranked_state", {}) if pack.get("ranked_state", {}) is Dictionary else {}
	_check(int(pack_state.get("points", -1)) == 0 and int(pack.get("target_league", -1)) == 0,
		"Pack carries the player's ladder state and league, even with no history yet")
	var pack_bot: Dictionary = (pack.get("bots", []) as Array)[0] if not (pack.get("bots", []) as Array).is_empty() else {}

	# --- A lookup for an unknown result is settled without scanning ---
	_check(server.match_history_store.get_recorded_match_entry("offline_never0001").is_empty() and server.match_history_store.forced_scans == 0,
		"Looking up a result that was never recorded does not scan the results directory")

	# --- A result the lobby has never seen ---
	var now_unix := int(Time.get_unix_time_from_system())
	var match_win := "offline_win0001"
	var outcomes := _submit(server, 1, [{
		"match_id": match_win, "played_unix": now_unix, "human_result": "win",
		"winner_god_name": god_name, "loser_god_name": god_name,
		"is_ranked": true, "best_of": 1, "bot_list_id": list_ids[2], "bot_name": "Silver Bot", "bot_stars": 27,
		"human_deck": _human_deck,
	}])
	_check(outcomes.size() == 1, "The batch is answered with one verdict per result")
	if outcomes.size() == 1:
		_check(bool(outcomes[0].get("success", false)),
			"A result the lobby never assigned is recorded (%s)" % str(outcomes[0].get("message", "")))
	var entry: Dictionary = server.match_history_store.get_match_entry(match_win)
	_check(not entry.is_empty() and bool(entry.get("advances_rank", false)), "It is recorded as a rated ladder match")
	var human_entry := _player_entry_by_account(entry, ACCOUNT_A)
	_check(str(human_entry.get("result", "")) == "win" and int(human_entry.get("player_index", -1)) == 0,
		"The challenger is recorded in seat 0 with the outcome")
	_check(str(_player_entry_by_seat(entry, 1).get("account_id", "x")) == "" \
		and str(_player_entry_by_seat(entry, 1).get("result", "")) == "loss",
		"The bot is recorded as the opponent")
	_check((entry.get("bot_deck_results", []) as Array).size() == 1, "The ladder bot's record is updated too")
	var ranked: Dictionary = outcomes[0].get("ranked_result", {}) if outcomes[0].get("ranked_result", {}) is Dictionary else {}
	_check(int(ranked.get("star_delta", 0)) == 1 and str(ranked.get("rank_name", "")).begins_with("Iron"),
		"Confirmation carries the challenger's ranked result")
	_check(int(server.match_history_store.get_current_ranked_progress(ACCOUNT_A, 1).get("points", -1)) == 1,
		"The ladder advanced one star")
	_check(server.pool_refreshes == refreshes_before, "Recording a deferred result does not trigger a pool replay")

	# --- The same result again: answered, not recorded twice ---
	var budget_after_first := _budget(server, ACCOUNT_A)
	_check(budget_after_first == 1, "Recording an unseen result spends one of the day's offline results")
	outcomes = _submit(server, 1, [_minimal_result(match_win, now_unix)])
	_check(bool(outcomes[0].get("success", false)) and int((outcomes[0].get("ranked_result", {}) as Dictionary).get("star_delta", 0)) == 1,
		"A result the lobby already recorded is answered with its ranked result")
	_check(int(server.match_history_store.get_current_ranked_progress(ACCOUNT_A, 1).get("points", -1)) == 1,
		"Resubmitting a recorded result does not count it twice")
	_check(_budget(server, ACCOUNT_A) == budget_after_first, "An already recorded result does not spend the offline budget")
	outcomes = _submit(server, 2, [_minimal_result(match_win, now_unix)])
	_check(not bool(outcomes[0].get("success", false)), "Another account's match is not answered as this account's")

	# --- Refusals ---
	var match_expired := "offline_old00001"
	outcomes = _submit(server, 1, [_minimal_result(match_expired, now_unix - LobbyProtocolScript.OFFLINE_BOT_RESULT_MAX_AGE_SECONDS - 60)])
	_check(not bool(outcomes[0].get("success", false)) and server.match_history_store.get_recorded_match_entry(match_expired).is_empty(),
		"A result older than the window is not recorded")
	var match_future := "offline_new00001"
	outcomes = _submit(server, 1, [_minimal_result(match_future, now_unix + LobbyProtocolScript.OFFLINE_BOT_RESULT_MAX_CLOCK_SKEW_SECONDS + 600)])
	_check(not bool(outcomes[0].get("success", false)), "A result dated well in the future is not recorded")
	var illegal := _minimal_result("offline_bad00001", now_unix)
	illegal["human_deck"] = {"deck_name": "Broken", "cards": {"No Such Card": 40}}
	outcomes = _submit(server, 1, [illegal])
	_check(not bool(outcomes[0].get("success", false)) and server.match_history_store.get_recorded_match_entry("offline_bad00001").is_empty(),
		"A result with an illegal deck is not recorded")
	_check(_budget(server, ACCOUNT_A) == budget_after_first, "Refused results do not spend the offline budget")
	server._handle_offline_bot_match_results(9, {"results": []})
	_check(_last_response_type(server) == LobbyProtocolScript.ROOM_ERROR, "A peer that is not signed in cannot submit results")
	server._handle_offline_bot_match_results(3, {"results": []})
	_check(_last_response_type(server) == LobbyProtocolScript.ROOM_ERROR, "A guest cannot submit results")

	# --- A loss against a ladder bot ---
	var match_loss := "offline_loss001"
	outcomes = _submit(server, 1, [{
		"match_id": match_loss, "played_unix": now_unix, "human_result": "loss",
		"is_ranked": true, "best_of": 1, "bot_list_id": list_ids[2], "bot_stars": 27, "human_deck": _human_deck,
	}])
	entry = server.match_history_store.get_match_entry(match_loss)
	_check(bool(outcomes[0].get("success", false)) and str(_player_entry_by_account(entry, ACCOUNT_A).get("result", "")) == "loss",
		"A loss is recorded as faithfully as a win")
	ranked = outcomes[0].get("ranked_result", {}) if outcomes[0].get("ranked_result", {}) is Dictionary else {}
	_check(int(ranked.get("star_delta", -1)) == 0 and bool(ranked.get("loss_protected", false)),
		"An Iron loss keeps the challenger's stars")

	# --- A bot the ladder has retired ---
	var match_retired := "offline_gone0001"
	outcomes = _submit(server, 1, [{
		"match_id": match_retired, "played_unix": now_unix, "human_result": "win",
		"is_ranked": true, "best_of": 1, "bot_list_id": "league_retired_000", "bot_stars": 30, "human_deck": _human_deck,
	}])
	entry = server.match_history_store.get_match_entry(match_retired)
	_check(bool(outcomes[0].get("success", false)) and not entry.is_empty(),
		"A result against a retired bot still records the challenger's side")
	_check((entry.get("bot_deck_results", []) as Array).is_empty(), "A retired bot is not brought back by a late result")

	# --- An unranked match ---
	var match_unranked := "offline_fun0001"
	outcomes = _submit(server, 2, [{
		"match_id": match_unranked, "played_unix": now_unix, "human_result": "win",
		"is_ranked": false, "best_of": 1, "bot_list_id": list_ids[1], "bot_stars": 12, "human_deck": _human_deck,
	}])
	entry = server.match_history_store.get_match_entry(match_unranked)
	_check(bool(outcomes[0].get("success", false)) and not entry.is_empty() and not bool(entry.get("advances_rank", true)),
		"An unranked match is recorded without moving the ladder")
	_check(int(server.match_history_store.get_current_ranked_progress(ACCOUNT_B, 1).get("points", -1)) == 0,
		"An unranked result leaves the account's ladder untouched")

	# --- The daily cap ---
	@warning_ignore("integer_division")
	var day := now_unix / 86400
	var budget_spent := _budget(server, ACCOUNT_A)
	server._offline_bot_result_counts_by_account[ACCOUNT_A] = {"day": day, "count": LobbyProtocolScript.OFFLINE_BOT_RESULTS_PER_DAY}
	var match_capped := "offline_cap00001"
	outcomes = _submit(server, 1, [_minimal_result(match_capped, now_unix)])
	_check(not bool(outcomes[0].get("success", false)) and bool(outcomes[0].get("retry", false)),
		"Past the daily cap a result is held for tomorrow rather than dropped")
	_check(int(outcomes[0].get("retry_after_unix", 0)) > now_unix \
		and int(outcomes[0].get("retry_after_unix", 0)) <= now_unix + 86400 + 60,
		"The lobby says when its day rolls over, on its own clock")
	_check(server.match_history_store.get_recorded_match_entry(match_capped).is_empty(), "A capped result is not recorded")
	server._offline_bot_result_counts_by_account[ACCOUNT_A] = {"day": day, "count": budget_spent}

	# --- An assignment this lobby still holds ---
	var live_match := "match_live0001"
	var bot_session_id := "%slive0001" % MatchSessionScript.BOT_SESSION_PREFIX
	server._local_bot_matches_by_id[live_match] = _live_entry(live_match, "sess_a", bot_session_id, pack_bot)
	outcomes = _submit(server, 4, [{
		"match_id": live_match, "played_unix": now_unix, "human_result": "loss",
		"winner_session_id": bot_session_id, "loser_session_id": "sess_a",
		"bot_list_id": list_ids[2], "bot_stars": 27, "human_deck": _minimal_deck(),
	}])
	_check(outcomes.size() == 1 and bool(outcomes[0].get("success", false)),
		"A result for an assignment the lobby still holds is recorded")
	_check(not server._local_bot_matches_by_id.has(live_match), "Recording it releases the assignment")
	entry = server.match_history_store.get_match_entry(live_match)
	var live_human := _player_entry_by_account(entry, ACCOUNT_A)
	_check(str(live_human.get("result", "")) == "loss" and str(live_human.get("profile_id", "")) == "profile_a" \
		and str(live_human.get("deck_name", "")) == str(_human_deck.get("deck_name", "?")),
		"The lobby's own record of the assignment was used, not what the client sent")
	_check(_budget(server, ACCOUNT_A) == budget_spent, "A late report of the lobby's own assignment does not spend the offline budget")
	var stolen_match := "match_live0002"
	var stolen_bot := "%slive0002" % MatchSessionScript.BOT_SESSION_PREFIX
	server._local_bot_matches_by_id[stolen_match] = _live_entry(stolen_match, "sess_a", stolen_bot, pack_bot)
	outcomes = _submit(server, 2, [_minimal_result(stolen_match, now_unix)])
	_check(not bool(outcomes[0].get("success", false)) and server._local_bot_matches_by_id.has(stolen_match),
		"Only the challenger's account may report an assignment")
	server._local_bot_matches_by_id.erase(stolen_match)

	# --- The live report path still works ---
	var live_match_two := "match_live0003"
	var live_bot_two := "%slive0003" % MatchSessionScript.BOT_SESSION_PREFIX
	server._local_bot_matches_by_id[live_match_two] = _live_entry(live_match_two, "sess_a", live_bot_two, pack_bot)
	server._handle_local_bot_match_result(1, {
		"match_id": live_match_two, "winner_session_id": "sess_a", "loser_session_id": live_bot_two,
		"winner_god_name": god_name, "loser_god_name": god_name,
	})
	response = _last_response(server, LobbyProtocolScript.LOCAL_BOT_MATCH_CONFIRMED)
	_check(not response.is_empty() and bool(response.get("payload", {}).get("success", false)),
		"An on-time report is still confirmed the usual way")
	_check(int((response.get("payload", {}).get("ranked_result", {}) as Dictionary).get("star_delta", 0)) == 1,
		"The usual confirmation carries the ranked result")
	_check(not server._local_bot_matches_by_id.has(live_match_two), "An on-time report releases the assignment")
	server._handle_local_bot_match_result(1, {"match_id": live_match_two, "winner_session_id": "sess_a"})
	_check(_last_response_type(server) == LobbyProtocolScript.ROOM_ERROR, "A released assignment is unknown to the live path")

	_check(server.pool_refreshes == refreshes_before, "Nothing in the deferred path triggered a pool replay")
	_check(server.match_history_store.forced_scans == 0,
		"A deferred backlog is settled without one forced directory scan")
	# A lobby that has just restarted knows nothing in memory yet, and must
	# still recognise a result by its file alone.
	var restarted_store := TestStore.new("%s/match_history.json" % _test_dir_name, true)
	var found := restarted_store.get_recorded_match_entry(match_win)
	_check(not found.is_empty() and bool(found.get("advances_rank", false)) and restarted_store.forced_scans == 0,
		"A recorded result is recognised by its file name, without a scan")

	# Leave no trace of the test accounts behind.
	server.match_history_store._serve_quarantined_next.erase(ACCOUNT_A)
	server.match_history_store._serve_quarantined_next.erase(ACCOUNT_B)
	server.match_history_store._save_serve_quarantined()
	server.free()
	_remove_dir(test_dir)
	_check(not DirAccess.dir_exists_absolute(test_dir), "Test data directory removed")


func _live_entry(match_id: String, human_session_id: String, bot_session_id: String, pack_bot: Dictionary) -> Dictionary:
	return {
		"match_id": match_id, "room_id": "", "human_session_id": human_session_id, "bot_session_id": bot_session_id,
		"is_ranked": true, "best_of": 1, "reported": false,
		"decks_by_session": {human_session_id: _human_deck.duplicate(true), bot_session_id: pack_bot.duplicate(true)},
		"identity_by_session": {
			human_session_id: {"profile_id": "profile_a", "account_id": ACCOUNT_A, "username": ACCOUNT_A, "is_bot": false},
			bot_session_id: {"profile_id": "", "account_id": "", "username": "Bot", "is_bot": true},
		},
	}


func _budget(server: TestServer, account_id: String) -> int:
	return int((server._offline_bot_result_counts_by_account.get(account_id, {}) as Dictionary).get("count", 0))


## The most recent response of a type, skipping the room list broadcasts that
## recording a result also sends.
func _last_response(server: TestServer, message_type: String) -> Dictionary:
	for index in range(server.responses.size() - 1, -1, -1):
		if str(server.responses[index]["type"]) == message_type:
			return server.responses[index]
	return {}


func _last_response_type(server: TestServer) -> String:
	return str(server.responses.back()["type"]) if not server.responses.is_empty() else ""


## A result the lobby already knows about, so nothing in it needs validating.
func _minimal_result(match_id: String, played_unix: int) -> Dictionary:
	return {
		"match_id": match_id, "played_unix": played_unix, "human_result": "draw",
		"is_ranked": true, "best_of": 1, "bot_list_id": "", "human_deck": _human_deck,
	}


## A deck the lobby would refuse, to show an assignment it holds is recorded
## from its own copy regardless of what the client sends.
func _minimal_deck() -> Dictionary:
	return {"deck_name": "Not the deck that was assigned", "cards": {"No Such Card": 1}}


func _submit(server: TestServer, peer_id: int, results: Array) -> Array:
	server._handle_offline_bot_match_results(peer_id, {"results": results})
	var response := _last_response(server, LobbyProtocolScript.OFFLINE_BOT_RESULTS_CONFIRMED)
	_check(not response.is_empty(), "Lobby answers a deferred batch with per-result verdicts")
	return response.get("payload", {}).get("results", [])


func _player_entry_by_account(entry: Dictionary, account_id: String) -> Dictionary:
	for player_entry in entry.get("players", []):
		if player_entry is Dictionary and str((player_entry as Dictionary).get("account_id", "")) == account_id:
			return player_entry
	return {}


func _player_entry_by_seat(entry: Dictionary, player_index: int) -> Dictionary:
	for player_entry in entry.get("players", []):
		if player_entry is Dictionary and int((player_entry as Dictionary).get("player_index", -1)) == player_index:
			return player_entry
	return {}


func _remove_dir(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while not name.is_empty():
		var child_path := path.path_join(name)
		if dir.current_is_dir():
			_remove_dir(child_path)
		else:
			DirAccess.remove_absolute(child_path)
		name = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(path)
