extends RefCounted
class_name LobbyProtocol

const PORT: int = 22345
const PUNCH_REFLECTOR_PORT: int = 22346
# Plain WebSocket backend, reached through a TLS reverse proxy on public 443.
const WS_PORT: int = 24443
const MATCH_PORT: int = 12345
const PASSWORD_RESET_CODE_LENGTH := 6
# Account rules shared by the lobby server's account store and the client's
# local validation. They live here so the menu can check a username/password
# without compiling the whole server-side AccountStore.
const MIN_USERNAME_LENGTH := 3
const MAX_USERNAME_LENGTH := 24
const MIN_PASSWORD_LENGTH := 8
# Room states reported by the lobby server (LobbyRoom uses these directly).
const STATUS_WAITING := "waiting"
const STATUS_READY := "ready"
const STATUS_IN_MATCH := "in_match"
const LADDER_PAGE_SIZE := 50
const LADDER_FILTER_EVERYONE := "everyone"
const LADDER_FILTER_PLAYERS := "players"
const LADDER_FILTER_BOTS := "bots"
const MAX_TOURNAMENT_SIZE := 64
const TOURNAMENT_SIZES := [4, 8, 16, 32, MAX_TOURNAMENT_SIZE]

const LOGIN_GUEST := "login_guest"
const LOGIN_ACCOUNT := "login_account"
const REGISTER_ACCOUNT := "register_account"
const CLAIM_LEGACY_ACCOUNT := "claim_legacy_account"
const UPDATE_ACCOUNT_SETTINGS := "update_account_settings"
const REQUEST_PASSWORD_RESET := "request_password_reset"
const RESET_PASSWORD := "reset_password"
const CREATE_ROOM := "create_room"
const LIST_ROOMS := "list_rooms"
const JOIN_ROOM := "join_room"
const REJOIN_ROOM := "rejoin_room"
const OBSERVE_ROOM := "observe_room"
## Watch a volunteer-hosted bot match (client bot worker) that has no lobby room.
const OBSERVE_BOT_MATCH := "observe_bot_match"
const OBSERVE_ROOM_AUTH_ERROR := "Join the lobby before observing a match."
const REQUEST_NEXT := "request_next"
const LEAVE_ROOM := "leave_room"
const SET_READY := "set_ready"
const SELECT_DECK := "select_deck"
const REQUEST_ACCOUNT_DECKS := "request_account_decks"
const SAVE_ACCOUNT_DECK := "save_account_deck"
const DELETE_ACCOUNT_DECK := "delete_account_deck"
const SET_ACCOUNT_PREFERRED_DECK := "set_account_preferred_deck"
const SET_OBSERVER_FRIEND_CARD_VISIBILITY := "set_observer_friend_card_visibility"
const REQUEST_PROFILE_SUMMARY := "request_profile_summary"
const ACK_RANKED_SEASON := "ack_ranked_season"
const SET_RANK_BADGE := "set_rank_badge"
const REQUEST_BOT_LADDER := "request_bot_ladder"
const REQUEST_BOT_DECK := "request_bot_deck"
const REQUEST_BOT_RECORD := "request_bot_record"
const REQUEST_RANKED_GOD_RECORDS := "request_ranked_god_records"
const REQUEST_BOT_MATCH_HISTORY := "request_bot_match_history"
const REQUEST_BOT_WORK := "request_bot_work"
const REPORT_BOT_WORK_STARTED := "report_bot_work_started"
const CANCEL_BOT_WORK := "cancel_bot_work"
const SUBMIT_BOT_WORK_RESULT := "submit_bot_work_result"
const REQUEST_FRIENDS := "request_friends"
const SEND_FRIEND_REQUEST := "send_friend_request"
const RESPOND_FRIEND_REQUEST := "respond_friend_request"
const SEND_DECK_TO_FRIEND := "send_deck_to_friend"
const RESPOND_DECK_SHARE := "respond_deck_share"
const REQUEST_RECONNECT_LOBBY := "request_reconnect_lobby"
const REPORT_HOST_VIABILITY := "report_host_viability"
const SUBMIT_ISSUE_REPORT := "submit_issue_report"
const SUBMIT_BOT_PROPOSAL := "submit_bot_proposal"
const SUBMIT_BOT_DECK := "submit_bot_deck"
const REQUEST_MY_BOTS := "request_my_bots"
const DELETE_BOT := "delete_bot"
const QUARANTINE_BOT := "quarantine_bot"
const SEED_BOT_LEAGUE := "seed_bot_league"
const FINALIZE_BOT_LEAGUE := "finalize_bot_league"
const REQUEST_BOT_LEAGUE_STATUS := "request_bot_league_status"
const BOT_LEAGUE_STATUS := "bot_league_status"
const RUN_LEAGUE_ROUND_ROBIN := "run_league_round_robin"
const LEAGUE_ROUND_ROBIN_RESULT := "league_round_robin_result"
const CLEAR_LEAGUE_BOTS := "clear_league_bots"
const CLEAR_LEAGUE_BOTS_RESULT := "clear_league_bots_result"
const REBUILD_LEAGUE_RECORDS := "rebuild_league_records"
const REBUILD_LEAGUE_RECORDS_RESULT := "rebuild_league_records_result"
const DUMP_BOT_DECK_RESULTS := "dump_bot_deck_results"
const DUMP_BOT_DECK_RESULTS_RESULT := "dump_bot_deck_results_result"
const BOT_LEAGUE_RESULT := "bot_league_result"

# Admin-run tournaments
const LIST_TOURNAMENTS := "list_tournaments"
const REQUEST_TOURNAMENT := "request_tournament"
const REGISTER_TOURNAMENT := "register_tournament"
const UNREGISTER_TOURNAMENT := "unregister_tournament"
const SUBMIT_TOURNAMENT_DECK := "submit_tournament_deck"
const ADMIN_CREATE_TOURNAMENT := "admin_create_tournament"
const ADMIN_UPDATE_TOURNAMENT := "admin_update_tournament"
const ADMIN_SET_TOURNAMENT_STATUS := "admin_set_tournament_status"
const ADMIN_ADD_TOURNAMENT_BOT := "admin_add_tournament_bot"
const ADMIN_ADD_TOURNAMENT_USER := "admin_add_tournament_user"
const ADMIN_REMOVE_TOURNAMENT_ENTRANT := "admin_remove_tournament_entrant"
const ADMIN_ADVANCE_TOURNAMENT_ROUND := "admin_advance_tournament_round"
const ADMIN_REPORT_TOURNAMENT_RESULT := "admin_report_tournament_result"
const ADMIN_DISQUALIFY_ENTRANT := "admin_disqualify_entrant"

const HELLO_OK := "hello_ok"
# Server-push notice: the lobby is going down for a managed update, active
# matches pause, and play resumes automatically when the server returns.
const SERVER_MAINTENANCE := "server_maintenance"
const ROOM_LIST := "room_list"
const ROOM_SNAPSHOT := "room_snapshot"
const ROOM_ERROR := "room_error"
const MATCH_ASSIGNED := "match_assigned"
const LOCAL_BOT_MATCH_ASSIGNED := "local_bot_match_assigned"
const LOCAL_BOT_MATCH_RESULT := "local_bot_match_result"
const LOCAL_BOT_MATCH_CONFIRMED := "local_bot_match_confirmed"
const LOCAL_BOT_MATCH_SPECTATE_INFO := "local_bot_match_spectate_info"
# Rated bot seeks that outlive the lobby connection. While signed in, the
# lobby hands the client a pack of rank-matched ladder bots to keep locally so
# its seek list still offers rated bot matches when the lobby is unreachable.
# Local bot match results the lobby never confirmed come back later through
# SUBMIT_OFFLINE_BOT_RESULTS, whether the match came from the pack or from an
# assignment the lobby lost to a restart.
const REQUEST_OFFLINE_BOT_PACK := "request_offline_bot_pack"
const OFFLINE_BOT_PACK := "offline_bot_pack"
const SUBMIT_OFFLINE_BOT_RESULTS := "submit_offline_bot_results"
const OFFLINE_BOT_RESULTS_CONFIRMED := "offline_bot_results_confirmed"
const OFFLINE_BOT_MATCH_ID_PREFIX := "offline_"
const OFFLINE_BOT_HUMAN_RESULTS := ["win", "loss", "draw"]
# A result the lobby has never seen is only recorded this long after it was
# played, and only up to this many per account per day. Results for matches
# the lobby itself assigned are not subject to either limit.
const OFFLINE_BOT_RESULT_MAX_AGE_SECONDS := 7 * 24 * 60 * 60
const OFFLINE_BOT_RESULT_MAX_CLOCK_SKEW_SECONDS := 10 * 60
const OFFLINE_BOT_RESULTS_PER_DAY := 15
const OFFLINE_BOT_RESULT_BATCH_LIMIT := 20
# The client asks for a fresh pack once its rank leaves the band the cached
# pack covers, or this long after the last one. The band is this many leagues
# on either side of the player's rank, one more than matchmaking pairs within.
const OFFLINE_BOT_PACK_MAX_AGE_SECONDS := 7 * 24 * 60 * 60
const OFFLINE_BOT_PACK_LEAGUE_SPAN := 2
const MATCH_SPECTATOR_APPROVED := "match_spectator_approved"
const MATCH_SPECTATOR_ACK := "match_spectator_ack"
const LOCAL_BOT_MATCH_PUNCH_READY := "local_bot_match_punch_ready"
const MATCH_SPECTATOR_PUNCH := "match_spectator_punch"
const MATCH_SPECTATOR_PUNCH_RELAYED := "match_spectator_punch_relayed"
const REQUEST_NEXT_RECEIVED := "request_next_received"
const REQUEST_NEXT_RESULT := "request_next_result"
const LOBBY_RECONNECT_OK := "lobby_reconnect_ok"
const ACCOUNT_DECK_LIST := "account_deck_list"
const ACCOUNT_DECK_SAVED := "account_deck_saved"
const ACCOUNT_DECK_DELETED := "account_deck_deleted"
const ACCOUNT_DECK_NAME_MAX_LENGTH := 80
const PROFILE_SUMMARY := "profile_summary"
const RANK_BADGE_RESULT := "rank_badge_result"
const BOT_LADDER := "bot_ladder"
const BOT_DECK := "bot_deck"
const BOT_RECORD := "bot_record"
const RANKED_GOD_RECORDS := "ranked_god_records"
const BOT_MATCH_HISTORY := "bot_match_history"
const BOT_WORK_ASSIGNMENT := "bot_work_assignment"
const BOT_WORK_RESULT := "bot_work_result"
const FRIENDS_STATE := "friends_state"
const ACCOUNT_SETTINGS_UPDATED := "account_settings_updated"
const PASSWORD_RESET_RESULT := "password_reset_result"
const MATCH_HOST_VIABILITY_REQUEST := "match_host_viability_request"
const ISSUE_REPORT_RESULT := "issue_report_result"
const BOT_PROPOSAL_RESULT := "bot_proposal_result"
const BOT_DECK_SUBMISSION_RESULT := "bot_deck_submission_result"
const MY_BOTS := "my_bots"
const BOT_DELETED := "bot_deleted"
const BOT_QUARANTINED := "bot_quarantined"
## Debug-only roster of every account signed in to the lobby. The server only
## answers on debug/editor builds, so release builds never expose this list.
const REQUEST_PLAYERS_ONLINE := "request_players_online"
const PLAYERS_ONLINE := "players_online"
const TOURNAMENT_LIST := "tournament_list"
const TOURNAMENT_SNAPSHOT := "tournament_snapshot"
const TOURNAMENT_RESULT := "tournament_result"

# Deck fingerprint shared by the lobby server (LobbyRoom) and the client. It
# lives in the protocol so the menu can compare its selected deck without
# compiling the server-side lobby room.
static func compute_deck_hash(
	deck_name: String,
	deck_cards: Dictionary,
	special_setup: Dictionary = {},
	reinforcements: Dictionary = {}
) -> String:
	var card_rows: Array[String] = []
	for raw_card_name in deck_cards.keys():
		var card_name := str(raw_card_name).strip_edges()
		if card_name.is_empty():
			continue
		card_rows.append("%s=%d" % [card_name, int(deck_cards[raw_card_name])])
	card_rows.sort()
	var reinforcement_rows: Array[String] = []
	for raw_card_name in reinforcements.keys():
		var reinforcement_name := str(raw_card_name).strip_edges()
		if reinforcement_name.is_empty():
			continue
		reinforcement_rows.append("%s=%d" % [reinforcement_name, int(reinforcements[raw_card_name])])
	reinforcement_rows.sort()
	var special_rows: Array[String] = []
	var tiamat_slots = special_setup.get("tiamat_slots", [])
	if tiamat_slots is Array:
		for slot_index in range((tiamat_slots as Array).size()):
			var raw_slot = (tiamat_slots as Array)[slot_index]
			if raw_slot is not Array:
				continue
			var slot_rows: Array[String] = []
			for raw_card_name in raw_slot:
				var card_name := str(raw_card_name).strip_edges()
				if not card_name.is_empty():
					slot_rows.append(card_name)
			slot_rows.sort()
			if not slot_rows.is_empty():
				special_rows.append("slot%d=%s" % [slot_index + 1, ",".join(slot_rows)])
	var art_variants = special_setup.get("art_variants", {})
	if art_variants is Dictionary:
		for raw_card_name in (art_variants as Dictionary).keys():
			var card_name := str(raw_card_name).strip_edges()
			var variant_index := int((art_variants as Dictionary)[raw_card_name])
			if not card_name.is_empty() and variant_index > 0:
				special_rows.append("art:%s=%d" % [card_name, variant_index])
	special_rows.sort()
	return "%s|%s|%s|%s" % [
		deck_name.strip_edges(),
		"|".join(card_rows),
		"|".join(reinforcement_rows),
		"|".join(special_rows)
	]

## Shape check for one deferred local bot match result. The lobby rebuilds
## everything it records from the authenticated session and its own bot pool,
## so this only guards the payload's structure.
static func validate_offline_bot_result(raw_result: Variant) -> String:
	if not raw_result is Dictionary:
		return "Invalid offline bot match result."
	var result: Dictionary = raw_result
	var match_id := str(result.get("match_id", ""))
	if match_id.strip_edges().is_empty() or match_id.length() > 64:
		return "Invalid match id."
	if not str(result.get("human_result", "")) in OFFLINE_BOT_HUMAN_RESULTS:
		return "Invalid match outcome."
	# JSON round trips turn ints into floats, so accept either.
	var played_unix = result.get("played_unix", 0)
	if not (played_unix is int or played_unix is float) or int(played_unix) <= 0:
		return "Invalid match time."
	if str(result.get("bot_list_id", "")).length() > 64:
		return "Invalid bot list id."
	if str(result.get("bot_name", "")).length() > 160:
		return "Invalid bot name."
	var human_deck = result.get("human_deck", {})
	if not human_deck is Dictionary or not (human_deck as Dictionary).get("cards", {}) is Dictionary:
		return "Invalid match deck."
	return ""

static func make_message(message_type: String, payload: Dictionary = {}) -> Dictionary:
	return {
		"type": message_type,
		"payload": payload,
	}

static func get_type(message: Dictionary) -> String:
	return str(message.get("type", ""))

static func get_payload(message: Dictionary) -> Dictionary:
	var payload = message.get("payload", {})
	if payload is Dictionary:
		return payload
	return {}

static func validate_request(message: Dictionary) -> String:
	var message_type := get_type(message)
	var payload := get_payload(message)

	if message_type.is_empty():
		return "Missing lobby message type."

	match message_type:
		REQUEST_PASSWORD_RESET, RESET_PASSWORD:
			var email := str(payload.get("email", "")).strip_edges()
			if email.is_empty() or email.length() > 254:
				return "Enter a valid account email address."
			if message_type == RESET_PASSWORD:
				if not is_valid_password_reset_code(str(payload.get("token", ""))):
					return "Enter the 6-digit recovery code from your email."
				var password := str(payload.get("new_password", ""))
				if password.is_empty() or password.length() > 1024:
					return "Enter a new password (at most 1024 characters)."
		LOGIN_GUEST:
			return "Guest sign-in is no longer supported."
		LOGIN_ACCOUNT, REGISTER_ACCOUNT:
			if str(payload.get("email", "")).strip_edges().is_empty():
				return "Missing email address."
			if str(payload.get("password", "")).strip_edges().is_empty():
				return "Missing password."
			if message_type == REGISTER_ACCOUNT and str(payload.get("username", "")).strip_edges().is_empty():
				return "Missing username."
		CLAIM_LEGACY_ACCOUNT:
			if str(payload.get("username", "")).strip_edges().is_empty():
				return "Missing username."
			if str(payload.get("email", "")).strip_edges().is_empty():
				return "Missing email address."
			if str(payload.get("password", "")).strip_edges().is_empty():
				return "Missing password."
		UPDATE_ACCOUNT_SETTINGS:
			var changing_email := not str(payload.get("new_email", "")).strip_edges().is_empty()
			var changing_password := not str(payload.get("new_password", "")).is_empty()
			if (changing_email or changing_password) and str(payload.get("current_password", "")).is_empty():
				return "Missing current password."
		JOIN_ROOM, REJOIN_ROOM:
			if str(payload.get("room_id", "")).strip_edges().is_empty():
				return "Missing room code."
		OBSERVE_ROOM:
			if str(payload.get("room_id", "")).strip_edges().is_empty():
				return "Missing room code."
		OBSERVE_BOT_MATCH:
			var observe_bot_match_id = payload.get("match_id", "")
			if not observe_bot_match_id is String or observe_bot_match_id.strip_edges().is_empty() \
					or observe_bot_match_id.length() > 64:
				return "Invalid match id."
		REQUEST_NEXT:
			var match_id = payload.get("match_id", "")
			if not match_id is String or match_id.strip_edges().is_empty() or match_id.length() > 64:
				return "Invalid match id."
		LOCAL_BOT_MATCH_RESULT:
			var match_id = payload.get("match_id", "")
			if not match_id is String or match_id.strip_edges().is_empty() or match_id.length() > 64:
				return "Invalid match id."
		LOCAL_BOT_MATCH_SPECTATE_INFO:
			var match_id = payload.get("match_id", "")
			if not match_id is String or match_id.strip_edges().is_empty() or match_id.length() > 64:
				return "Invalid match id."
		REQUEST_OFFLINE_BOT_PACK:
			pass
		SUBMIT_OFFLINE_BOT_RESULTS:
			var results = payload.get("results", [])
			if not results is Array or (results as Array).is_empty() or (results as Array).size() > OFFLINE_BOT_RESULT_BATCH_LIMIT:
				return "Invalid offline bot match results."
			for raw_result in results:
				var result_error := validate_offline_bot_result(raw_result)
				if not result_error.is_empty():
					return result_error
		MATCH_SPECTATOR_ACK:
			var match_id = payload.get("match_id", "")
			if not match_id is String or match_id.strip_edges().is_empty() or match_id.length() > 64:
				return "Invalid match id."
			var observer_session_id = payload.get("observer_session_id", "")
			if not observer_session_id is String or observer_session_id.strip_edges().is_empty() or observer_session_id.length() > 64:
				return "Invalid observer session id."
		LOCAL_BOT_MATCH_PUNCH_READY:
			var punch_match_id = payload.get("match_id", "")
			if not punch_match_id is String or punch_match_id.strip_edges().is_empty() or punch_match_id.length() > 64:
				return "Invalid match id."
		SELECT_DECK:
			var has_deck_id := not str(payload.get("deck_id", "")).strip_edges().is_empty()
			var has_cards := payload.has("cards") and payload.get("cards") is Dictionary
			if not has_deck_id and not has_cards:
				return "Missing saved deck id or deck cards."
			if has_cards and str(payload.get("deck_name", "")).strip_edges().is_empty():
				return "Missing deck name."
			if payload.has("reinforcements") and not (payload.get("reinforcements") is Dictionary):
				return "Invalid Reinforcements."
		SAVE_ACCOUNT_DECK:
			if str(payload.get("deck_name", "")).strip_edges().is_empty():
				return "Missing deck name."
			if not payload.has("cards") or not (payload.get("cards") is Dictionary):
				return "Missing deck cards."
			if payload.has("reinforcements") and not (payload.get("reinforcements") is Dictionary):
				return "Invalid Reinforcements."
		DELETE_ACCOUNT_DECK:
			if str(payload.get("deck_id", "")).strip_edges().is_empty():
				return "Missing deck id."
		SET_ACCOUNT_PREFERRED_DECK:
			if str(payload.get("deck_id", "")).strip_edges().is_empty():
				return "Missing deck id."
		SET_OBSERVER_FRIEND_CARD_VISIBILITY:
			if not payload.has("allow_friend_observers_to_see_cards"):
				return "Missing observe visibility setting."
		SET_RANK_BADGE:
			var league = payload.get("league")
			if payload.get("best_of") not in [1, 3] or not (league is int or league is float) \
					or not payload.get("portrait") is Dictionary:
				return "Invalid rank badge selection."
		SEND_FRIEND_REQUEST:
			if str(payload.get("username", "")).strip_edges().is_empty():
				return "Missing friend username."
		RESPOND_FRIEND_REQUEST:
			if str(payload.get("request_id", "")).strip_edges().is_empty():
				return "Missing friend request id."
			if not payload.has("accept"):
				return "Missing friend request response."
		SEND_DECK_TO_FRIEND:
			if str(payload.get("username", "")).strip_edges().is_empty():
				return "Missing friend username."
			if str(payload.get("deck_name", "")).strip_edges().is_empty():
				return "Missing deck name."
			if not payload.has("cards") or not (payload.get("cards") is Dictionary):
				return "Missing deck cards."
			if payload.has("reinforcements") and not (payload.get("reinforcements") is Dictionary):
				return "Invalid Reinforcements."
		RESPOND_DECK_SHARE:
			if str(payload.get("share_id", "")).strip_edges().is_empty():
				return "Missing deck share id."
			if not payload.has("accept"):
				return "Missing deck share response."
		SET_READY:
			if not payload.has("is_ready"):
				return "Missing ready state."
		CREATE_ROOM:
			if payload.has("best_of"):
				var best_of := int(payload.get("best_of", 1))
				if best_of not in [1, 3]:
					return "Invalid match format."
		REQUEST_RECONNECT_LOBBY:
			if str(payload.get("session_id", "")).strip_edges().is_empty():
				return "Missing session id."
			if str(payload.get("reconnect_token", "")).strip_edges().is_empty():
				return "Missing reconnect token."
		LIST_ROOMS, LEAVE_ROOM, REQUEST_ACCOUNT_DECKS, REQUEST_PROFILE_SUMMARY, ACK_RANKED_SEASON, REQUEST_FRIENDS, REQUEST_PLAYERS_ONLINE:
			pass
		REQUEST_BOT_LADDER:
			var quarantined_only = payload.get("quarantined_only", false)
			if not quarantined_only is bool or (quarantined_only and not payload.has("request_id")):
				return "Invalid quarantined bot list request."
			if payload.has("request_id"):
				var request_id = payload["request_id"]
				var page = payload.get("page")
				if not request_id is int or not page is int or page < 0 or payload.get("best_of") not in [1, 3]:
					return "Invalid ladder page request."
				if payload.get("player_type", LADDER_FILTER_EVERYONE) not in [LADDER_FILTER_EVERYONE, LADDER_FILTER_PLAYERS, LADDER_FILTER_BOTS]:
					return "Invalid ladder player filter."
			if payload.has("search_query"):
				var search_query = payload["search_query"]
				if not search_query is String or search_query.length() > 64:
					return "Invalid ladder search query."
		REQUEST_BOT_DECK, REQUEST_BOT_RECORD:
			var list_id = payload.get("list_id", "")
			if not list_id is String or list_id.is_empty() or list_id.length() > 64:
				return "Invalid bot list id."
			if not payload.get("quarantined_only", false) is bool:
				return "Invalid quarantined bot deck request."
			if payload.has("best_of") and payload.get("best_of") not in [1, 3]:
				return "Invalid bot deck match format."
			if message_type == REQUEST_BOT_RECORD:
				var cursor = payload.get("before_match_id", "")
				if not cursor is String or cursor.length() > 64 or not payload.get("request_id") is int:
					return "Invalid bot record request."
		REQUEST_RANKED_GOD_RECORDS:
			var username = payload.get("username", "")
			if not username is String or username.strip_edges().is_empty() or username.length() > 64 \
					or payload.get("best_of") not in [1, 3] or not payload.get("request_id") is int:
				return "Invalid ranked god records request."
		REQUEST_BOT_MATCH_HISTORY:
			var cursor = payload.get("before_match_id", "")
			if not cursor is String or cursor.length() > 64:
				return "Invalid bot match history cursor."
		REQUEST_BOT_WORK:
			var bot_id = payload.get("bot_id", "")
			if not bot_id is String or bot_id.length() > 80:
				return "Invalid community bot id."
			var excluded_list_ids = payload.get("excluded_list_ids", [])
			if not excluded_list_ids is Array or excluded_list_ids.size() > 10:
				return "Invalid bot gauntlet exclusions."
			var top_50 = payload.get("top_50", false)
			if not top_50 is bool or (top_50 and not bot_id.is_empty()):
				return "Invalid top 50 bot match request."
			var below_top_50 = payload.get("below_top_50", false)
			if not below_top_50 is bool or (below_top_50 and (top_50 or not bot_id.is_empty())):
				return "Invalid below top 50 bot match request."
			var new_bots_only = payload.get("new_bots_only", false)
			if not new_bots_only is bool or (new_bots_only and (top_50 or below_top_50 or not bot_id.is_empty())):
				return "Invalid new bot batch match request."
			var tournament_only = payload.get("tournament_only", false)
			if not tournament_only is bool or (tournament_only and (top_50 or below_top_50 or new_bots_only or not bot_id.is_empty())):
				return "Invalid tournament bot work request."
			if payload.has("best_of") and payload.get("best_of") not in [1, 3]:
				return "Invalid bot work match format."
		SEED_BOT_LEAGUE, FINALIZE_BOT_LEAGUE:
			if payload.has("count_per_god"):
				var count := int(payload.get("count_per_god", 10))
				if count < 1 or count > 64:
					return "Invalid bot league count per god."
		REQUEST_BOT_LEAGUE_STATUS:
			pass
		RUN_LEAGUE_ROUND_ROBIN:
			if payload.has("matches_per_bot"):
				var count := int(payload.get("matches_per_bot", 50))
				if count < 1 or count > 500:
					return "Invalid matches per bot."
		CLEAR_LEAGUE_BOTS:
			pass
		REBUILD_LEAGUE_RECORDS:
			pass
		DUMP_BOT_DECK_RESULTS:
			pass
		REQUEST_MY_BOTS:
			pass
		DELETE_BOT:
			var bot_id = payload.get("bot_id", "")
			if not bot_id is String or bot_id.is_empty() or bot_id.length() > 80:
				return "Invalid community bot id."
		QUARANTINE_BOT:
			var bot_id = payload.get("bot_id", "")
			if not bot_id is String or bot_id.is_empty() or bot_id.length() > 80:
				return "Invalid community bot id."
			if payload.has("quarantined") and not payload.get("quarantined") is bool:
				return "Invalid quarantine state."
		SUBMIT_BOT_DECK:
			var deck = payload.get("deck", {})
			if not deck is Dictionary or JSON.stringify(deck).length() > 30000:
				return "The submitted bot deck is invalid or too large."
		REPORT_BOT_WORK_STARTED:
			var started_job_id = payload.get("job_id", "")
			if not started_job_id is String or started_job_id.is_empty() or started_job_id.length() > 64:
				return "Invalid bot worker job id."
			if payload.has("spectate") and not payload.get("spectate") is Dictionary:
				return "Invalid bot worker spectate info."
		CANCEL_BOT_WORK:
			var canceled_job_id = payload.get("job_id", "")
			if not canceled_job_id is String or canceled_job_id.is_empty() or canceled_job_id.length() > 64:
				return "Invalid bot worker job id."
		SUBMIT_BOT_WORK_RESULT:
			var job_id = payload.get("job_id", "")
			var winner = payload.get("winner_index", -1)
			if not job_id is String or job_id.length() > 64 or not winner is int or winner not in [0, 1]:
				return "Invalid bot worker result."
		REPORT_HOST_VIABILITY:
			if not payload.has("viable"):
				return "Missing viability flag."
		SUBMIT_ISSUE_REPORT:
			var expected = payload.get("expected", "")
			var actual = payload.get("actual", "")
			var screenshot_jpeg = payload.get("screenshot_jpeg", "")
			if not expected is String or expected.strip_edges().is_empty() or expected.length() > 1200:
				return "Enter what you expected to happen (at most 1200 characters)."
			if not actual is String or actual.strip_edges().is_empty() or actual.length() > 1200:
				return "Enter what happened (at most 1200 characters)."
			if not screenshot_jpeg is String or screenshot_jpeg.length() > 16000:
				return "The screenshot is too large. Choose a smaller image."
		SUBMIT_BOT_PROPOSAL:
			var strategy = payload.get("strategy", "")
			var deck_code = payload.get("deck_code", "")
			var deck_text = payload.get("deck_text", "")
			if not strategy is String or strategy.strip_edges().is_empty() or strategy.length() > 2000:
				return "Describe the strategy in at most 2000 characters."
			if not deck_code is String or not deck_code.begins_with("OGDECK1:") or deck_code.length() > 12000:
				return "The deck import code is invalid or too large."
			if not deck_text is String or deck_text.strip_edges().is_empty() or deck_text.length() > 12000:
				return "The deck list is invalid or too large."
		LIST_TOURNAMENTS:
			pass
		REQUEST_TOURNAMENT, UNREGISTER_TOURNAMENT, ADMIN_ADVANCE_TOURNAMENT_ROUND:
			if not _is_valid_tournament_id(payload.get("tournament_id", "")):
				return "Invalid tournament id."
		REGISTER_TOURNAMENT, SUBMIT_TOURNAMENT_DECK:
			if not _is_valid_tournament_id(payload.get("tournament_id", "")):
				return "Invalid tournament id."
			if payload.has("deck_id"):
				var deck_id = payload.get("deck_id", "")
				if not deck_id is String or (deck_id as String).length() > 80:
					return "Invalid saved deck selection."
		ADMIN_CREATE_TOURNAMENT:
			var tournament_name = payload.get("name", "")
			if not tournament_name is String or (tournament_name as String).strip_edges().is_empty() \
					or (tournament_name as String).length() > 80:
				return "Enter a tournament name of at most 80 characters."
			if not (int(payload.get("size", 4)) in TOURNAMENT_SIZES):
				return "Unsupported bracket size."
			if not (payload.get("best_of", 1) in [1, 3]):
				return "Invalid match format."
			if not (str(payload.get("deck_policy", "locked")) in ["locked", "per_round"]):
				return "Invalid deck policy."
			var concurrent := int(payload.get("max_concurrent_matches", 4))
			if concurrent < 1 or concurrent > 16:
				return "Invalid concurrent match limit."
			if payload.has("auto_advance") and not payload.get("auto_advance") is bool:
				return "Invalid auto-advance setting."
		ADMIN_UPDATE_TOURNAMENT:
			if not _is_valid_tournament_id(payload.get("tournament_id", "")):
				return "Invalid tournament id."
			if payload.has("size"):
				var tournament_size = payload["size"]
				if not (tournament_size is int or tournament_size is float) \
						or tournament_size != int(tournament_size) or int(tournament_size) not in TOURNAMENT_SIZES:
					return "Invalid tournament size."
			if payload.has("name"):
				var updated_name = payload.get("name", "")
				if not updated_name is String or (updated_name as String).strip_edges().is_empty() \
						or (updated_name as String).length() > 80:
					return "Enter a tournament name of at most 80 characters."
			if payload.has("round_deadline_seconds"):
				var deadline := int(payload.get("round_deadline_seconds", 0))
				if deadline < 60 or deadline > 24 * 60 * 60:
					return "Invalid round deadline."
			if payload.has("registration_closes_unix"):
				if not _is_valid_tournament_unix_timestamp(payload.get("registration_closes_unix", 0)):
					return "Invalid registration deadline."
			if payload.has("auto_advance") and not payload.get("auto_advance") is bool:
				return "Invalid auto-advance setting."
			if payload.has("max_concurrent_matches"):
				var update_concurrent_value = payload.get("max_concurrent_matches", 4)
				if not (update_concurrent_value is int or update_concurrent_value is float):
					return "Invalid concurrent match limit."
				var update_concurrent := int(update_concurrent_value)
				if update_concurrent < 1 or update_concurrent > 16:
					return "Invalid concurrent match limit."
		ADMIN_SET_TOURNAMENT_STATUS:
			if not _is_valid_tournament_id(payload.get("tournament_id", "")):
				return "Invalid tournament id."
			if not (str(payload.get("action", "")) in [
				"open_registration", "close_registration", "seed", "start", "pause", "resume",
				"retry_void_matches", "retry_void_bot_matches", "cancel"
			]):
				return "Invalid tournament action."
			if payload.has("seeds"):
				var seeds = payload.get("seeds")
				if not seeds is Array or seeds.size() > MAX_TOURNAMENT_SIZE:
					return "Invalid seed order."
			if payload.has("require_current_roster") and not payload.get("require_current_roster") is bool:
				return "Invalid roster check."
			if payload.has("registration_closes_unix"):
				if not _is_valid_tournament_unix_timestamp(payload.get("registration_closes_unix", 0)):
					return "Invalid registration deadline."
		ADMIN_ADD_TOURNAMENT_BOT:
			if not _is_valid_tournament_id(payload.get("tournament_id", "")):
				return "Invalid tournament id."
			var bot_count := int(payload.get("count", 1))
			if bot_count < 1 or bot_count > MAX_TOURNAMENT_SIZE:
				return "Invalid bot count."
			if payload.has("god_name"):
				var god_name = payload.get("god_name", "")
				if not god_name is String or (god_name as String).length() > 64:
					return "Invalid bot god name."
			if payload.has("list_id"):
				var list_id = payload.get("list_id", "")
				if not list_id is String or (list_id as String).length() > 80:
					return "Invalid bot list id."
		ADMIN_ADD_TOURNAMENT_USER:
			if not _is_valid_tournament_id(payload.get("tournament_id", "")):
				return "Invalid tournament id."
			var username = payload.get("username", "")
			if not username is String or username.strip_edges().is_empty() or username.length() > 24:
				return "Enter a public username of at most 24 characters."
		ADMIN_REMOVE_TOURNAMENT_ENTRANT, ADMIN_DISQUALIFY_ENTRANT:
			if not _is_valid_tournament_id(payload.get("tournament_id", "")):
				return "Invalid tournament id."
			var entrant_id = payload.get("entrant_id", "")
			if not entrant_id is String or (entrant_id as String).strip_edges().is_empty() \
					or (entrant_id as String).length() > 96:
				return "Invalid entrant id."
			if message_type == ADMIN_DISQUALIFY_ENTRANT and str(payload.get("reason", "")).length() > 300:
				return "Disqualification reason is too long."
		ADMIN_REPORT_TOURNAMENT_RESULT:
			if not _is_valid_tournament_id(payload.get("tournament_id", "")):
				return "Invalid tournament id."
			var match_key = payload.get("match_key", "")
			if not match_key is String or (match_key as String).length() > 32:
				return "Invalid bracket match id."
			var winner_id = payload.get("winner_entrant_id", "")
			if not winner_id is String or (winner_id as String).strip_edges().is_empty() \
					or (winner_id as String).length() > 96:
				return "Invalid winner selection."
			if payload.has("score_a") or payload.has("score_b"):
				if not (payload.has("score_a") and payload.has("score_b")):
					return "Both scores are required for an override."
				var score_a_value = payload.get("score_a", 0)
				var score_b_value = payload.get("score_b", 0)
				if not (score_a_value is int or score_a_value is float) \
						or not (score_b_value is int or score_b_value is float):
					return "Invalid override score."
				if int(score_a_value) < 0 or int(score_a_value) > 99 \
						or int(score_b_value) < 0 or int(score_b_value) > 99:
					return "Invalid override score."
		_:
			return "Unknown lobby message type: %s" % message_type

	return ""

static func _is_valid_tournament_id(value) -> bool:
	if not value is String:
		return false
	var resolved := (value as String).strip_edges()
	return not resolved.is_empty() and resolved.length() <= 64


static func _is_valid_tournament_unix_timestamp(value, allow_zero: bool = true) -> bool:
	if not (value is int or value is float):
		return false
	var resolved := int(value)
	if resolved == 0:
		return allow_zero
	return resolved > 0 and resolved <= 4102444800 # 2100-01-01 UTC

static func is_valid_password_reset_code(code: String) -> bool:
	if code.length() != PASSWORD_RESET_CODE_LENGTH:
		return false
	for index in range(code.length()):
		var digit := code.unicode_at(index)
		if digit < 48 or digit > 57:
			return false
	return true
