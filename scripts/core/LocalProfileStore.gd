extends RefCounted
class_name LocalProfileStore

const DeckCatalogUtilsScript = preload("res://scripts/core/DeckCatalogUtils.gd")
const CardArtVariantsScript = preload("res://scripts/core/CardArtVariants.gd")
const LobbyProtocolScript = preload("res://scripts/network/LobbyProtocol.gd")

const STORAGE_PATH := "user://player_profiles.json"
const STORAGE_TEMP_PATH := "user://player_profiles.json.tmp"
const STORAGE_BACKUP_PATH := "user://player_profiles.json.bak"
const LEGACY_DECK_PATH := "user://saved_deck.json"
const LEGACY_APP_USER_DIR_NAMES := [
	"ClaudeOtherGods",
]
const DEFAULT_PROFILE_NAME := "Player"
const DEFAULT_DECK_NAME := "Default Deck"
const AUTH_MODE_GUEST := "guest"
const AUTH_MODE_LOGIN := "login"
const AUTH_MODE_REGISTER := "register"
const AUTH_MODE_CLAIM_LEGACY := "claim_legacy_account"
const DISMISSED_RELEASE_VERSION_KEY := "dismissed_release_version"
# How stale the persisted last_seen_unix may get before ensure_profile() (with
# skip_save_when_unchanged) rewrites the whole store just for that timestamp.
const LAST_SEEN_PERSIST_INTERVAL_SECONDS := 3600

var _data: Dictionary = {}
var _loaded: bool = false
var _rng := RandomNumberGenerator.new()
var _pending_legacy_claim_username: String = ""
var _pending_legacy_claim_password: String = ""
var _background_save_thread: Thread = null
var _background_save_pending: bool = false
var _background_save_failed: bool = false

func _init() -> void:
	_rng.randomize()

func restore_last_profile(default_name: String = DEFAULT_PROFILE_NAME) -> Dictionary:
	_ensure_loaded()
	var current_profile_id: String = str(_data.get("current_profile_id", "")).strip_edges()
	if not current_profile_id.is_empty():
		var existing: Dictionary = get_profile(current_profile_id)
		if not existing.is_empty():
			# Usually nothing changed since the last launch, so skip the full
			# store write a plain remember_profile() would trigger every start.
			var restored: Dictionary = ensure_profile(
				current_profile_id,
				str(existing.get("display_name", default_name)),
				true,
				false,
				true
			)
			_import_legacy_deck_if_needed(str(restored.get("profile_id", "")))
			return restored
	var created: Dictionary = ensure_profile("", default_name, true)
	_import_legacy_deck_if_needed(str(created.get("profile_id", "")))
	return created

func ensure_guest_profile(display_name: String = DEFAULT_PROFILE_NAME, make_current: bool = true, defer_save: bool = false) -> Dictionary:
	_ensure_loaded()
	var guest_profile_id := str(_data.get("guest_profile_id", "")).strip_edges()
	if not guest_profile_id.is_empty():
		var existing := get_profile(guest_profile_id)
		if not existing.is_empty():
			var restored := ensure_profile(guest_profile_id, display_name, make_current, defer_save)
			_import_legacy_deck_if_needed(str(restored.get("profile_id", "")))
			return restored
	var created := ensure_profile("", display_name, make_current, defer_save)
	var created_profile_id := str(created.get("profile_id", "")).strip_edges()
	if created_profile_id.is_empty():
		return created
	_data["guest_profile_id"] = created_profile_id
	_save()
	_import_legacy_deck_if_needed(created_profile_id)
	return created

func get_guest_profile_id() -> String:
	_ensure_loaded()
	return str(_data.get("guest_profile_id", "")).strip_edges()

func ensure_account_profile(
	account_username: String,
	preferred_profile_id: String = "",
	make_current: bool = true,
	prefer_preferred_profile_id: bool = false,
	defer_save: bool = false
) -> Dictionary:
	_ensure_loaded()
	var normalized_username := account_username.strip_edges()
	if normalized_username.is_empty():
		return ensure_profile(preferred_profile_id, DEFAULT_PROFILE_NAME, make_current, defer_save)
	var normalized_key := normalized_username.to_lower()
	var resolved_preferred_id := preferred_profile_id.strip_edges()
	var matched_profile_id := _find_best_account_profile_id(
		normalized_username,
		resolved_preferred_id,
		prefer_preferred_profile_id
	)
	if not matched_profile_id.is_empty():
		return _remember_account_profile_mapping(
			normalized_key,
			ensure_profile(matched_profile_id, normalized_username, make_current, defer_save),
			defer_save
		)
	var created_profile := ensure_profile("", normalized_username, make_current, defer_save)
	return _remember_account_profile_mapping(normalized_key, created_profile, defer_save)

func find_profile_id_by_account_username(account_username: String) -> String:
	_ensure_loaded()
	return _find_best_account_profile_id(account_username)

func find_profile_id_by_display_name(display_name: String) -> String:
	_ensure_loaded()
	var normalized_name := display_name.strip_edges().to_lower()
	if normalized_name.is_empty():
		return ""
	var profiles := _get_profiles_ref()
	for profile_id in profiles.keys():
		var profile = profiles.get(profile_id, {})
		if not (profile is Dictionary):
			continue
		var stored_name := str((profile as Dictionary).get("display_name", "")).strip_edges().to_lower()
		if stored_name == normalized_name:
			return str(profile_id)
	return ""

func ensure_profile(
	profile_id: String = "",
	display_name: String = DEFAULT_PROFILE_NAME,
	make_current: bool = true,
	defer_save: bool = false,
	skip_save_when_unchanged: bool = false
) -> Dictionary:
	_ensure_loaded()
	var clean_name: String = display_name.strip_edges()
	if clean_name.is_empty():
		clean_name = DEFAULT_PROFILE_NAME

	var profiles: Dictionary = _get_profiles_ref().duplicate()
	var resolved_profile_id: String = profile_id.strip_edges()
	var now_unix: int = int(Time.get_unix_time_from_system())
	if resolved_profile_id.is_empty():
		resolved_profile_id = _generate_id("profile_", 12)

	var is_new_profile: bool = not profiles.has(resolved_profile_id)
	var profile: Dictionary = profiles.get(resolved_profile_id, {
		"profile_id": resolved_profile_id,
		"created_unix": now_unix,
	}).duplicate()
	var previous_display_name: String = str(profile.get("display_name", ""))
	var previous_last_seen: int = int(profile.get("last_seen_unix", 0))
	profile["profile_id"] = resolved_profile_id
	profile["display_name"] = clean_name
	if not profile.has("created_unix"):
		profile["created_unix"] = now_unix
	profile["last_seen_unix"] = now_unix
	profiles[resolved_profile_id] = profile
	_data["profiles"] = profiles
	var current_profile_changed: bool = false
	if make_current:
		current_profile_changed = str(_data.get("current_profile_id", "")) != resolved_profile_id
		_data["current_profile_id"] = resolved_profile_id
	if not defer_save:
		# Re-ensuring the profile that is already current only moves
		# last_seen_unix. Persisting that would rewrite the whole (multi-MB)
		# store on every launch, so callers that opt in only write when
		# something else changed or the timestamp is a full interval stale.
		# Only use this on a freshly loaded store (no deferred mutations).
		var only_last_seen_changed: bool = not is_new_profile \
			and previous_display_name == clean_name \
			and not current_profile_changed
		var skip_save: bool = skip_save_when_unchanged \
			and only_last_seen_changed \
			and now_unix - previous_last_seen < LAST_SEEN_PERSIST_INTERVAL_SECONDS
		if not skip_save:
			_save()
	return profile.duplicate(true)

func remember_profile(profile_id: String, display_name: String = DEFAULT_PROFILE_NAME) -> Dictionary:
	return ensure_profile(profile_id, display_name, true)

func get_profile(profile_id: String) -> Dictionary:
	_ensure_loaded()
	var profiles := _get_profiles_ref()
	var existing = profiles.get(profile_id, {})
	if existing is Dictionary:
		return (existing as Dictionary).duplicate(true)
	return {}

func get_profile_display_name(profile_id: String, default_name: String = DEFAULT_PROFILE_NAME) -> String:
	var profile := get_profile(profile_id)
	var resolved_default := default_name.strip_edges()
	if resolved_default.is_empty():
		resolved_default = DEFAULT_PROFILE_NAME
	var display_name := str(profile.get("display_name", resolved_default)).strip_edges()
	if display_name.is_empty():
		return resolved_default
	return display_name

func get_current_profile_id() -> String:
	_ensure_loaded()
	return str(_data.get("current_profile_id", "")).strip_edges()

func activate_guest_session(display_name: String = DEFAULT_PROFILE_NAME) -> Dictionary:
	_ensure_loaded()
	var resolved_display_name := display_name.strip_edges()
	if resolved_display_name.is_empty():
		resolved_display_name = DEFAULT_PROFILE_NAME
	# ensure_guest_profile defers its save so session activation persists
	# everything in one write instead of two.
	var profile := ensure_guest_profile(resolved_display_name, true, true)
	_data["preferred_auth_mode"] = AUTH_MODE_GUEST
	_save()
	return get_profile(str(profile.get("profile_id", "")))

func activate_account_session(
	account_email: String,
	preferred_profile_id: String = "",
	auth_mode: String = AUTH_MODE_LOGIN,
	_password: String = "",
	_persist_password: bool = false,
	prefer_preferred_profile_id: bool = false,
	public_username: String = "",
	defer_save: bool = false
) -> Dictionary:
	_ensure_loaded()
	var resolved_email := account_email.strip_edges().to_lower()
	if resolved_email.is_empty():
		return ensure_profile(preferred_profile_id, DEFAULT_PROFILE_NAME, true, defer_save)
	var previous_account_email := str(_data.get("last_account_email", "")).strip_edges().to_lower()
	var resolved_auth_mode := auth_mode.strip_edges().to_lower()
	if resolved_auth_mode not in [AUTH_MODE_LOGIN, AUTH_MODE_REGISTER, AUTH_MODE_CLAIM_LEGACY]:
		resolved_auth_mode = AUTH_MODE_LOGIN
	var stored_auth_mode := AUTH_MODE_LOGIN if resolved_auth_mode == AUTH_MODE_CLAIM_LEGACY else resolved_auth_mode
	var resolved_public_username := public_username.strip_edges()
	if resolved_public_username.is_empty():
		resolved_public_username = _display_name_from_email(resolved_email)
	var profile := {}
	if resolved_auth_mode == AUTH_MODE_CLAIM_LEGACY:
		profile = _activate_claimed_legacy_profile(resolved_email, resolved_public_username, preferred_profile_id, true)
	if profile.is_empty():
		profile = ensure_account_profile(
			resolved_email,
			preferred_profile_id,
			true,
			prefer_preferred_profile_id,
			true
		)
	var resolved_profile_id := str(profile.get("profile_id", "")).strip_edges()
	if resolved_profile_id.is_empty():
		return profile
	var profiles := _get_profiles_ref().duplicate()
	var stored_profile = profiles.get(resolved_profile_id, {})
	if stored_profile is Dictionary:
		var updated_profile := (stored_profile as Dictionary).duplicate()
		updated_profile["display_name"] = resolved_public_username
		updated_profile["account_email"] = resolved_email
		updated_profile["account_email_key"] = resolved_email.to_lower()
		updated_profile["account_username_key"] = resolved_public_username.to_lower()
		profiles[resolved_profile_id] = updated_profile
	_data["profiles"] = profiles
	_data["current_profile_id"] = resolved_profile_id
	_data["preferred_auth_mode"] = stored_auth_mode
	_data["last_account_email"] = resolved_email
	_data["last_account_username"] = resolved_email
	_data.erase("last_account_password")
	if _persist_password:
		_data["account_password_save_enabled"] = true
		if not _password.is_empty():
			_data["saved_account_password"] = _password
		elif previous_account_email != resolved_email:
			_data.erase("saved_account_password")
	else:
		clear_account_password(false)
	if not defer_save:
		_save()
	return get_profile(resolved_profile_id)

func save_deck(
	profile_id: String,
	deck_name: String,
	cards: Dictionary,
	deck_id: String = "",
	special_setup: Dictionary = {},
	reinforcements: Dictionary = {}
) -> Dictionary:
	_ensure_loaded()
	var previous_data := _data.duplicate()
	var profile := ensure_profile(profile_id, get_profile_display_name(profile_id), true, true)
	var resolved_profile_id := str(profile.get("profile_id", "")).strip_edges()
	var clean_name := deck_name.strip_edges()
	if clean_name.is_empty():
		clean_name = DEFAULT_DECK_NAME
	var sync_to_account := not str(profile.get("account_email", "")).is_empty()
	if sync_to_account:
		clean_name = clean_name.left(LobbyProtocolScript.ACCOUNT_DECK_NAME_MAX_LENGTH).strip_edges()

	var deck_bucket := _get_deck_bucket(resolved_profile_id, true)
	var resolved_deck_id := deck_id.strip_edges()
	if resolved_deck_id.is_empty() or resolved_deck_id in get_deleted_account_deck_ids(resolved_profile_id):
		resolved_deck_id = _generate_id("deck_", 12)

	var now_unix := int(Time.get_unix_time_from_system())
	var deck_entry: Dictionary = deck_bucket.get(resolved_deck_id, {
		"deck_id": resolved_deck_id,
		"created_unix": now_unix,
	})
	deck_entry["deck_id"] = resolved_deck_id
	deck_entry["name"] = clean_name
	deck_entry["cards"] = _sanitize_cards(cards)
	deck_entry["reinforcements"] = _sanitize_cards(reinforcements)
	deck_entry["special_setup"] = _sanitize_special_setup(special_setup)
	if not deck_entry.has("created_unix"):
		deck_entry["created_unix"] = now_unix
	deck_entry["updated_unix"] = now_unix
	if sync_to_account:
		deck_entry["pending_account_sync"] = true
	deck_bucket[resolved_deck_id] = deck_entry
	_set_deck_bucket(resolved_profile_id, deck_bucket)
	remember_last_selected_deck(resolved_profile_id, resolved_deck_id, true)
	if not _save():
		_data = previous_data
		return {}
	return deck_entry.duplicate(true)

func list_decks(profile_id: String) -> Array[Dictionary]:
	_ensure_loaded()
	var resolved_profile_id := profile_id.strip_edges()
	if resolved_profile_id.is_empty():
		return []
	var deck_bucket := _get_deck_bucket(resolved_profile_id, false)
	var decks: Array[Dictionary] = []
	for raw_deck in deck_bucket.values():
		if raw_deck is Dictionary:
			decks.append((raw_deck as Dictionary).duplicate(true))
	decks = _dedupe_exact_deck_copies(resolved_profile_id, decks)
	decks.sort_custom(_sort_decks)
	return decks

func get_deck(profile_id: String, deck_id: String) -> Dictionary:
	_ensure_loaded()
	var deck_bucket := _get_deck_bucket(profile_id.strip_edges(), false)
	var raw_deck = deck_bucket.get(deck_id.strip_edges(), {})
	if raw_deck is Dictionary:
		return (raw_deck as Dictionary).duplicate(true)
	return {}

func get_pending_account_deck_saves(profile_id: String) -> Dictionary:
	_ensure_loaded()
	var pending_saves: Dictionary = {}
	var deck_bucket := _get_deck_bucket(profile_id.strip_edges(), false)
	for deck_id in deck_bucket:
		var deck = deck_bucket[deck_id]
		if deck is Dictionary and bool(deck.get("pending_account_sync", false)):
			pending_saves[deck_id] = deck
	return pending_saves

func replace_decks(profile_id: String, decks: Array[Dictionary]) -> void:
	var profile := ensure_profile(profile_id, DEFAULT_PROFILE_NAME, true)
	var resolved_profile_id := str(profile.get("profile_id", "")).strip_edges()
	var replacement_bucket: Dictionary = {}
	for saved_deck in decks:
		var normalized_deck: Dictionary = _normalize_saved_deck(saved_deck)
		var deck_id := str(normalized_deck.get("deck_id", "")).strip_edges()
		if deck_id.is_empty():
			continue
		replacement_bucket[deck_id] = normalized_deck
	_set_deck_bucket(resolved_profile_id, replacement_bucket)
	var last_selected := _get_last_selected_deck_by_profile()
	var selected_deck_id := str(last_selected.get(resolved_profile_id, "")).strip_edges()
	if selected_deck_id.is_empty() or not replacement_bucket.has(selected_deck_id):
		if replacement_bucket.is_empty():
			last_selected.erase(resolved_profile_id)
		else:
			selected_deck_id = str(replacement_bucket.keys()[0])
			last_selected[resolved_profile_id] = selected_deck_id
		_data["last_selected_deck_by_profile"] = last_selected
	_save()

func merge_decks(profile_id: String, decks: Array[Dictionary]) -> void:
	var profile := ensure_profile(profile_id, DEFAULT_PROFILE_NAME, true)
	var resolved_profile_id := str(profile.get("profile_id", "")).strip_edges()
	var deck_bucket := _get_deck_bucket(resolved_profile_id, true)
	for saved_deck in decks:
		var normalized_deck: Dictionary = _normalize_saved_deck(saved_deck)
		var deck_id := str(normalized_deck.get("deck_id", "")).strip_edges()
		if deck_id.is_empty():
			continue
		deck_bucket[deck_id] = normalized_deck
	_set_deck_bucket(resolved_profile_id, deck_bucket)
	_save()

func upsert_saved_deck(profile_id: String, saved_deck: Dictionary, make_selected: bool = false) -> Dictionary:
	var profile := ensure_profile(profile_id, DEFAULT_PROFILE_NAME, true)
	var resolved_profile_id := str(profile.get("profile_id", "")).strip_edges()
	var normalized_deck: Dictionary = _normalize_saved_deck(saved_deck)
	var deck_id := str(normalized_deck.get("deck_id", "")).strip_edges()
	if deck_id.is_empty():
		return {}
	var deck_bucket := _get_deck_bucket(resolved_profile_id, true)
	deck_bucket[deck_id] = normalized_deck
	_set_deck_bucket(resolved_profile_id, deck_bucket)
	if make_selected:
		remember_last_selected_deck(resolved_profile_id, deck_id, true)
	_save()
	return normalized_deck.duplicate(true)

func upsert_saved_decks(
	profile_id: String,
	saved_decks: Array,
	defer_save: bool = false,
	confirm_pending_save: bool = false
) -> int:
	# Batched mirror for account_deck_list responses: one normalize pass with
	# per-deck change detection and a single _save(). Saving per deck made each
	# response rewrite the whole store ~24 times (~12s with a large profile).
	# defer_save lets adjacent store mutations (e.g. deck sync-state marking)
	# share one _save() via flush().
	_ensure_loaded()
	var resolved_profile_id := profile_id.strip_edges()
	if resolved_profile_id.is_empty():
		return 0
	var changed := 0
	var deck_bucket := _get_deck_bucket(resolved_profile_id, true)
	for raw_deck in saved_decks:
		if not (raw_deck is Dictionary):
			continue
		var normalized_deck: Dictionary = _normalize_saved_deck(raw_deck)
		var deck_id := str(normalized_deck.get("deck_id", "")).strip_edges()
		if deck_id.is_empty():
			continue
		var existing = deck_bucket.get(deck_id)
		if existing is Dictionary:
			if bool(existing.get("pending_account_sync", false)):
				if not confirm_pending_save:
					continue
				var local_deck := _normalize_saved_deck(existing)
				if local_deck["name"] != normalized_deck["name"] \
						or local_deck["cards"] != normalized_deck["cards"] \
						or local_deck["reinforcements"] != normalized_deck["reinforcements"] \
						or local_deck["special_setup"] != normalized_deck["special_setup"]:
					continue
			elif (existing as Dictionary).hash() == normalized_deck.hash():
				continue
		deck_bucket[deck_id] = normalized_deck
		changed += 1
	if changed > 0:
		_set_deck_bucket(resolved_profile_id, deck_bucket)
		if not defer_save:
			_save()
	return changed

func delete_deck(profile_id: String, deck_id: String) -> void:
	_ensure_loaded()
	var resolved_profile_id := profile_id.strip_edges()
	var resolved_deck_id := deck_id.strip_edges()
	if resolved_profile_id.is_empty() or resolved_deck_id.is_empty():
		return
	var deck_bucket := _get_deck_bucket(resolved_profile_id, false)
	if not deck_bucket.has(resolved_deck_id):
		return
	deck_bucket.erase(resolved_deck_id)
	_set_deck_bucket(resolved_profile_id, deck_bucket)
	var last_selected := _get_last_selected_deck_by_profile()
	if str(last_selected.get(resolved_profile_id, "")) == resolved_deck_id:
		last_selected.erase(resolved_profile_id)
		_data["last_selected_deck_by_profile"] = last_selected
	_save()

func get_last_selected_deck_id(profile_id: String) -> String:
	_ensure_loaded()
	return str(_get_last_selected_deck_by_profile().get(profile_id.strip_edges(), "")).strip_edges()

func remember_last_selected_deck(profile_id: String, deck_id: String, defer_save: bool = false) -> void:
	_ensure_loaded()
	var resolved_profile_id := profile_id.strip_edges()
	var resolved_deck_id := deck_id.strip_edges()
	if resolved_profile_id.is_empty() or resolved_deck_id.is_empty():
		return
	var last_selected := _get_last_selected_deck_by_profile()
	if str(last_selected.get(resolved_profile_id, "")) == resolved_deck_id:
		return
	last_selected[resolved_profile_id] = resolved_deck_id
	_data["last_selected_deck_by_profile"] = last_selected
	if not defer_save:
		_save()

func get_synced_account_deck_ids(profile_id: String) -> PackedStringArray:
	_ensure_loaded()
	var resolved_profile_id := profile_id.strip_edges()
	if resolved_profile_id.is_empty():
		return PackedStringArray()
	var synced_by_profile := _get_synced_account_deck_ids_by_profile()
	var synced_bucket = synced_by_profile.get(resolved_profile_id, {})
	var synced_ids := PackedStringArray()
	if synced_bucket is Dictionary:
		for raw_deck_id in (synced_bucket as Dictionary).keys():
			var deck_id := str(raw_deck_id).strip_edges()
			if deck_id.is_empty():
				continue
			synced_ids.append(deck_id)
	return synced_ids

func mark_account_decks_synced(profile_id: String, deck_ids: Array, defer_save: bool = false) -> bool:
	_ensure_loaded()
	var resolved_profile_id := profile_id.strip_edges()
	if resolved_profile_id.is_empty():
		return false
	var synced_by_profile := _get_synced_account_deck_ids_by_profile()
	var synced_bucket = synced_by_profile.get(resolved_profile_id, {})
	var bucket: Dictionary = {}
	if synced_bucket is Dictionary:
		bucket = (synced_bucket as Dictionary).duplicate(true)
	var deleted_by_profile := _get_deleted_account_deck_ids_by_profile()
	var deleted_bucket = deleted_by_profile.get(resolved_profile_id, {})
	var deleted_lookup: Dictionary = {}
	if deleted_bucket is Dictionary:
		deleted_lookup = (deleted_bucket as Dictionary).duplicate(true)
	var bucket_changed := false
	for raw_deck_id in deck_ids:
		var deck_id := str(raw_deck_id).strip_edges()
		if deck_id.is_empty():
			continue
		if deleted_lookup.has(deck_id):
			deleted_lookup.erase(deck_id)
			bucket_changed = true
		if bucket.has(deck_id):
			continue
		bucket[deck_id] = true
		bucket_changed = true
	if not bucket_changed:
		return false
	synced_by_profile[resolved_profile_id] = bucket
	_data["synced_account_deck_ids_by_profile"] = synced_by_profile
	if deleted_lookup.is_empty():
		deleted_by_profile.erase(resolved_profile_id)
	else:
		deleted_by_profile[resolved_profile_id] = deleted_lookup
	_data["deleted_account_deck_ids_by_profile"] = deleted_by_profile
	if not defer_save:
		_save()
	return true

# Persists deferred mutations in one write. Use after a group of defer_save
# calls that together form one logical store update.
func flush() -> void:
	_save()

func request_background_save() -> void:
	_background_save_pending = true

func poll_background_save() -> void:
	if _background_save_thread != null:
		if _background_save_thread.is_alive():
			return
		_join_background_save()
	if not _background_save_pending:
		return
	_background_save_pending = false
	_sanitize_loaded_auth_state()
	# The worker owns its snapshot. Login, reconnect and deck sync may keep
	# updating the live store while this write runs.
	var snapshot := _data.duplicate(true)
	_background_save_thread = Thread.new()
	if _background_save_thread.start(_persist_snapshot.bind(snapshot, false)) != OK:
		_background_save_thread = null
		_background_save_pending = true
		_save()

func finish_background_saves() -> void:
	_join_background_save()
	if _background_save_pending or _background_save_failed:
		_save()

func _join_background_save() -> void:
	if _background_save_thread == null:
		return
	_background_save_failed = not bool(_background_save_thread.wait_to_finish())
	_background_save_thread = null
	if _background_save_failed:
		push_warning("LocalProfileStore: background save failed.")

func get_deleted_account_deck_ids(profile_id: String) -> PackedStringArray:
	_ensure_loaded()
	var resolved_profile_id := profile_id.strip_edges()
	if resolved_profile_id.is_empty():
		return PackedStringArray()
	var deleted_by_profile := _get_deleted_account_deck_ids_by_profile()
	var deleted_bucket = deleted_by_profile.get(resolved_profile_id, {})
	var deleted_ids := PackedStringArray()
	if deleted_bucket is Dictionary:
		for raw_deck_id in (deleted_bucket as Dictionary).keys():
			var deck_id := str(raw_deck_id).strip_edges()
			if deck_id.is_empty():
				continue
			deleted_ids.append(deck_id)
	return deleted_ids

func mark_account_decks_deleted(profile_id: String, deck_ids: Array) -> void:
	_ensure_loaded()
	var resolved_profile_id := profile_id.strip_edges()
	if resolved_profile_id.is_empty():
		return
	var deleted_by_profile := _get_deleted_account_deck_ids_by_profile()
	var deleted_bucket = deleted_by_profile.get(resolved_profile_id, {})
	var bucket: Dictionary = {}
	if deleted_bucket is Dictionary:
		bucket = (deleted_bucket as Dictionary).duplicate(true)
	var bucket_changed := false
	for raw_deck_id in deck_ids:
		var deck_id := str(raw_deck_id).strip_edges()
		if deck_id.is_empty() or bucket.has(deck_id):
			continue
		bucket[deck_id] = true
		bucket_changed = true
	if not bucket_changed:
		return
	deleted_by_profile[resolved_profile_id] = bucket
	_data["deleted_account_deck_ids_by_profile"] = deleted_by_profile
	_save()

func get_preferred_auth_mode() -> String:
	_ensure_loaded()
	var mode := str(_data.get("preferred_auth_mode", AUTH_MODE_LOGIN)).strip_edges().to_lower()
	if mode in [AUTH_MODE_GUEST, AUTH_MODE_LOGIN, AUTH_MODE_REGISTER, AUTH_MODE_CLAIM_LEGACY]:
		return mode
	return AUTH_MODE_LOGIN

func get_allow_friend_observers_to_see_cards() -> bool:
	_ensure_loaded()
	return bool(_data.get("allow_friend_observers_to_see_cards", true))

func set_preferred_auth_mode(auth_mode: String) -> void:
	_ensure_loaded()
	var resolved_mode := auth_mode.strip_edges().to_lower()
	if not resolved_mode in [AUTH_MODE_GUEST, AUTH_MODE_LOGIN, AUTH_MODE_REGISTER, AUTH_MODE_CLAIM_LEGACY]:
		resolved_mode = AUTH_MODE_LOGIN
	_data["preferred_auth_mode"] = resolved_mode
	_save()

func get_account_auto_login_enabled() -> bool:
	_ensure_loaded()
	return bool(_data.get("account_auto_login_enabled", false))

func set_account_auto_login_enabled(enabled: bool) -> void:
	_ensure_loaded()
	_data["account_auto_login_enabled"] = enabled
	if not enabled:
		_data.erase("last_account_password")
	_save()

func get_account_password_save_enabled() -> bool:
	_ensure_loaded()
	return bool(_data.get("account_password_save_enabled", false))

func set_account_password_save_enabled(enabled: bool) -> void:
	_ensure_loaded()
	_data["account_password_save_enabled"] = enabled
	if not enabled:
		_data.erase("saved_account_password")
		_data.erase("last_account_password")
	_save()

func get_last_account_email() -> String:
	_ensure_loaded()
	var stored_email := str(_data.get("last_account_email", "")).strip_edges().to_lower()
	if not stored_email.is_empty():
		return stored_email
	var legacy_username := str(_data.get("last_account_username", "")).strip_edges()
	if legacy_username.find("@") > 0:
		return legacy_username.to_lower()
	return ""

func remember_account_email(email: String) -> void:
	_ensure_loaded()
	var resolved_email := email.strip_edges().to_lower()
	_data["last_account_email"] = resolved_email
	_data["last_account_username"] = resolved_email
	_save()

func get_last_account_username() -> String:
	return get_last_account_email()

func remember_account_username(username: String) -> void:
	remember_account_email(username)

func get_last_account_password() -> String:
	_ensure_loaded()
	if bool(_data.get("account_password_save_enabled", false)):
		return str(_data.get("saved_account_password", ""))
	return _pending_legacy_claim_password

func remember_account_password(password: String) -> void:
	_ensure_loaded()
	_data["account_password_save_enabled"] = true
	_data["saved_account_password"] = password
	_data.erase("last_account_password")
	_save()

func clear_account_password(save_immediately: bool = true) -> void:
	_ensure_loaded()
	_pending_legacy_claim_password = ""
	_data["account_password_save_enabled"] = false
	_data.erase("saved_account_password")
	_data.erase("last_account_password")
	if save_immediately:
		_save()

func get_pending_legacy_account_claim_username() -> String:
	_ensure_loaded()
	return _pending_legacy_claim_username

func get_pending_legacy_account_claim_password() -> String:
	_ensure_loaded()
	return _pending_legacy_claim_password

func clear_pending_legacy_account_claim() -> void:
	_ensure_loaded()
	_pending_legacy_claim_username = ""
	_pending_legacy_claim_password = ""
	if _data.get("preferred_auth_mode", "") == AUTH_MODE_CLAIM_LEGACY:
		_data["preferred_auth_mode"] = AUTH_MODE_LOGIN
	_save()

func get_dismissed_release_version() -> String:
	_ensure_loaded()
	return str(_data.get(DISMISSED_RELEASE_VERSION_KEY, "")).strip_edges()

func remember_dismissed_release_version(version: String) -> void:
	_ensure_loaded()
	var normalized := version.strip_edges()
	if normalized.is_empty():
		_data.erase(DISMISSED_RELEASE_VERSION_KEY)
	else:
		_data[DISMISSED_RELEASE_VERSION_KEY] = normalized
	_save()

func remember_lobby_resume(
	profile_id: String,
	session_id: String,
	reconnect_token: String,
	player_name: String,
	lobby_ip: String,
	lobby_port: int,
	username: String = "",
	auth_mode: String = AUTH_MODE_LOGIN,
	email: String = "",
	defer_save: bool = false
) -> Dictionary:
	_ensure_loaded()
	var resolved_profile_id := _resolve_profile_id(profile_id)
	if resolved_profile_id.is_empty():
		return {}
	var resolved_auth_mode := auth_mode.strip_edges().to_lower()
	if resolved_auth_mode not in [AUTH_MODE_LOGIN, AUTH_MODE_REGISTER]:
		resolved_auth_mode = AUTH_MODE_LOGIN
	var resume_entry := {
		"profile_id": resolved_profile_id,
		"session_id": session_id.strip_edges(),
		"reconnect_token": reconnect_token.strip_edges(),
		"player_name": player_name.strip_edges(),
		"lobby_ip": lobby_ip.strip_edges(),
		"lobby_port": lobby_port,
		"email": email.strip_edges().to_lower(),
		"username": username.strip_edges(),
		"auth_mode": resolved_auth_mode,
		"saved_unix": int(Time.get_unix_time_from_system()),
	}
	var lobby_resume_by_profile := _get_lobby_resume_by_profile()
	lobby_resume_by_profile[resolved_profile_id] = resume_entry
	_data["lobby_resume_by_profile"] = lobby_resume_by_profile
	if not defer_save:
		_save()
	return resume_entry.duplicate(true)

func get_lobby_resume(profile_id: String = "") -> Dictionary:
	_ensure_loaded()
	var resolved_profile_id := _resolve_profile_id(profile_id)
	if resolved_profile_id.is_empty():
		return {}
	var entry = _get_lobby_resume_by_profile().get(resolved_profile_id, {})
	if entry is Dictionary:
		return (entry as Dictionary).duplicate(true)
	return {}

func clear_lobby_resume(profile_id: String = "") -> void:
	_ensure_loaded()
	var resolved_profile_id := _resolve_profile_id(profile_id)
	if resolved_profile_id.is_empty():
		return
	var lobby_resume_by_profile := _get_lobby_resume_by_profile()
	if not lobby_resume_by_profile.has(resolved_profile_id):
		return
	lobby_resume_by_profile.erase(resolved_profile_id)
	_data["lobby_resume_by_profile"] = lobby_resume_by_profile
	_save()

func remember_active_match(profile_id: String, match_info: Dictionary) -> Dictionary:
	_ensure_loaded()
	var resolved_profile_id := _resolve_profile_id(profile_id)
	if resolved_profile_id.is_empty():
		return {}
	var normalized_match_info := match_info.duplicate(true)
	normalized_match_info["profile_id"] = resolved_profile_id
	normalized_match_info["saved_unix"] = int(Time.get_unix_time_from_system())
	var active_match_by_profile := _get_active_match_by_profile()
	active_match_by_profile[resolved_profile_id] = normalized_match_info
	_data["active_match_by_profile"] = active_match_by_profile
	_save()
	return normalized_match_info.duplicate(true)

func get_active_match(profile_id: String = "") -> Dictionary:
	_ensure_loaded()
	var resolved_profile_id := _resolve_profile_id(profile_id)
	if resolved_profile_id.is_empty():
		return {}
	var entry = _get_active_match_by_profile().get(resolved_profile_id, {})
	if entry is Dictionary:
		return (entry as Dictionary).duplicate(true)
	return {}

func clear_active_match(profile_id: String = "") -> void:
	_ensure_loaded()
	var resolved_profile_id := _resolve_profile_id(profile_id)
	if resolved_profile_id.is_empty():
		return
	var active_match_by_profile := _get_active_match_by_profile()
	if not active_match_by_profile.has(resolved_profile_id):
		return
	active_match_by_profile.erase(resolved_profile_id)
	_data["active_match_by_profile"] = active_match_by_profile
	_save()

## The pack of ladder bots the lobby handed this profile while it was signed
## in, so rated bot seeks stay available when the lobby is unreachable.
func get_offline_bot_pack(profile_id: String = "") -> Dictionary:
	_ensure_loaded()
	var packs = _data.get("offline_bot_pack_by_profile", {})
	if not packs is Dictionary:
		return {}
	var pack = (packs as Dictionary).get(_resolve_profile_id(profile_id), {})
	if pack is Dictionary and not (pack as Dictionary).is_empty():
		return (pack as Dictionary).duplicate(true)
	return {}

func remember_offline_bot_pack(profile_id: String, pack: Dictionary, defer_save: bool = false) -> bool:
	_ensure_loaded()
	var resolved_profile_id := _resolve_profile_id(profile_id)
	if resolved_profile_id.is_empty() or pack.is_empty():
		return false
	var packs = _data.get("offline_bot_pack_by_profile", {})
	if not packs is Dictionary:
		packs = {}
	(packs as Dictionary)[resolved_profile_id] = pack.duplicate(true)
	_data["offline_bot_pack_by_profile"] = packs
	if not defer_save:
		return _save()
	return true

func clear_offline_bot_pack(profile_id: String = "") -> void:
	_ensure_loaded()
	var resolved_profile_id := _resolve_profile_id(profile_id)
	var packs = _data.get("offline_bot_pack_by_profile", {})
	if resolved_profile_id.is_empty() or not packs is Dictionary:
		return
	if not (packs as Dictionary).has(resolved_profile_id):
		return
	(packs as Dictionary).erase(resolved_profile_id)
	_data["offline_bot_pack_by_profile"] = packs
	_save()

## Local bot match results the lobby has not confirmed yet, oldest first.
## They stay here until the lobby records them, across restarts.
func get_offline_bot_results(profile_id: String = "") -> Array[Dictionary]:
	_ensure_loaded()
	var results: Array[Dictionary] = []
	var queues = _data.get("offline_bot_results_by_profile", {})
	if not queues is Dictionary:
		return results
	var queue = (queues as Dictionary).get(_resolve_profile_id(profile_id), [])
	if queue is Array:
		for raw_entry in queue:
			if raw_entry is Dictionary:
				results.append((raw_entry as Dictionary).duplicate(true))
	return results

## Size of the queue without copying it, for cheap staleness checks.
func get_offline_bot_result_count(profile_id: String = "") -> int:
	_ensure_loaded()
	var queues = _data.get("offline_bot_results_by_profile", {})
	if not queues is Dictionary:
		return 0
	var queue = (queues as Dictionary).get(_resolve_profile_id(profile_id), [])
	return queue.size() if queue is Array else 0

## Returns false when the result could not be kept. A result already queued
## under the same match id is left as it is.
func queue_offline_bot_result(profile_id: String, result: Dictionary) -> bool:
	_ensure_loaded()
	var resolved_profile_id := _resolve_profile_id(profile_id)
	var match_id := str(result.get("match_id", "")).strip_edges()
	if resolved_profile_id.is_empty() or match_id.is_empty():
		return false
	var queues = _data.get("offline_bot_results_by_profile", {})
	if not queues is Dictionary:
		queues = {}
	var queue: Array = (queues as Dictionary).get(resolved_profile_id, [])
	for raw_entry in queue:
		if raw_entry is Dictionary and str((raw_entry as Dictionary).get("match_id", "")) == match_id:
			return true
	queue.append(result.duplicate(true))
	(queues as Dictionary)[resolved_profile_id] = queue
	_data["offline_bot_results_by_profile"] = queues
	return _save()

## Merge `changes` into the queued result with this match id. Used to note that
## the lobby will take a result later, so it is not offered again at once.
## Returns false when no queued result has that match id.
func update_offline_bot_result(profile_id: String, match_id: String, changes: Dictionary) -> bool:
	_ensure_loaded()
	var resolved_profile_id := _resolve_profile_id(profile_id)
	var resolved_match_id := match_id.strip_edges()
	if resolved_profile_id.is_empty() or resolved_match_id.is_empty():
		return false
	var queues = _data.get("offline_bot_results_by_profile", {})
	if not queues is Dictionary:
		return false
	var queue: Array = (queues as Dictionary).get(resolved_profile_id, [])
	for index in range(queue.size()):
		var raw_entry = queue[index]
		if not raw_entry is Dictionary or str((raw_entry as Dictionary).get("match_id", "")) != resolved_match_id:
			continue
		var updated: Dictionary = (raw_entry as Dictionary).duplicate(true)
		updated.merge(changes, true)
		queue[index] = updated
		(queues as Dictionary)[resolved_profile_id] = queue
		_data["offline_bot_results_by_profile"] = queues
		return _save()
	return false

## Drops the queued results whose match id is in `match_ids` (recorded, or
## rejected for good) and returns how many were removed.
func remove_offline_bot_results(profile_id: String, match_ids: Array) -> int:
	_ensure_loaded()
	var resolved_profile_id := _resolve_profile_id(profile_id)
	if resolved_profile_id.is_empty() or match_ids.is_empty():
		return 0
	var queues = _data.get("offline_bot_results_by_profile", {})
	if not queues is Dictionary:
		return 0
	var queue: Array = (queues as Dictionary).get(resolved_profile_id, [])
	var kept: Array = []
	var removed := 0
	for raw_entry in queue:
		if raw_entry is Dictionary and match_ids.has(str((raw_entry as Dictionary).get("match_id", ""))):
			removed += 1
			continue
		kept.append(raw_entry)
	if removed == 0:
		return 0
	(queues as Dictionary)[resolved_profile_id] = kept
	_data["offline_bot_results_by_profile"] = queues
	_save()
	return removed

func get_latest_resume_profile_id() -> String:
	_ensure_loaded()
	var latest_profile_id := ""
	var latest_saved_unix := -1
	var active_match_by_profile := _get_active_match_by_profile()
	var lobby_resume_by_profile := _get_lobby_resume_by_profile()
	for profile_id in active_match_by_profile.keys():
		var active_match = active_match_by_profile.get(profile_id, {})
		if not (active_match is Dictionary):
			continue
		if not lobby_resume_by_profile.has(profile_id):
			continue
		var saved_unix := int((active_match as Dictionary).get("saved_unix", 0))
		if saved_unix > latest_saved_unix:
			latest_saved_unix = saved_unix
			latest_profile_id = str(profile_id)
	return latest_profile_id

func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_data = {
		"current_profile_id": "",
		"guest_profile_id": "",
		"account_profile_id_by_email": {},
		"account_profile_id_by_username": {},
		"profiles": {},
		"decks_by_profile": {},
		"synced_account_deck_ids_by_profile": {},
		"deleted_account_deck_ids_by_profile": {},
		"last_selected_deck_by_profile": {},
		"lobby_resume_by_profile": {},
		"active_match_by_profile": {},
		"offline_bot_pack_by_profile": {},
		"offline_bot_results_by_profile": {},
		"preferred_auth_mode": AUTH_MODE_LOGIN,
		"account_auto_login_enabled": false,
		"account_password_save_enabled": false,
		"allow_friend_observers_to_see_cards": true,
		"last_account_email": "",
		"last_account_username": "",
		DISMISSED_RELEASE_VERSION_KEY: "",
	}
	var primary_snapshot: Dictionary = _read_storage_snapshot(STORAGE_PATH, "primary")
	if _merge_storage_snapshot(primary_snapshot):
		_try_migrate_legacy_storage_over_placeholder_data()
		var auth_storage_dirty := _sanitize_loaded_auth_state()
		var repaired_primary_mappings := _repair_account_profile_mappings()
		if bool(primary_snapshot.get("recovered", false)):
			print("LocalProfileStore: Repairing malformed primary snapshot.")
			_save(true)
			if not FileAccess.file_exists(STORAGE_BACKUP_PATH):
				_copy_storage_snapshot(STORAGE_PATH, STORAGE_BACKUP_PATH)
			return
		if repaired_primary_mappings or auth_storage_dirty:
			print("LocalProfileStore: Repairing account profile mappings in primary snapshot.")
			_save()
		if not FileAccess.file_exists(STORAGE_BACKUP_PATH):
			_copy_storage_snapshot(STORAGE_PATH, STORAGE_BACKUP_PATH)
		return

	var temp_snapshot: Dictionary = _read_storage_snapshot(STORAGE_TEMP_PATH, "temp")
	if _merge_storage_snapshot(temp_snapshot):
		_try_migrate_legacy_storage_over_placeholder_data()
		_sanitize_loaded_auth_state()
		_repair_account_profile_mappings()
		print("LocalProfileStore: Restoring profile data from temp snapshot.")
		_save(true)
		return

	var backup_snapshot: Dictionary = _read_storage_snapshot(STORAGE_BACKUP_PATH, "backup")
	if _merge_storage_snapshot(backup_snapshot):
		_try_migrate_legacy_storage_over_placeholder_data()
		_sanitize_loaded_auth_state()
		_repair_account_profile_mappings()
		print("LocalProfileStore: Restoring profile data from backup snapshot.")
		_save(true)
		return

	var legacy_snapshot: Dictionary = _read_legacy_storage_snapshot()
	if _merge_storage_snapshot(legacy_snapshot):
		_sanitize_loaded_auth_state()
		_repair_account_profile_mappings()
		print("LocalProfileStore: Migrating profile data from legacy app storage.")
		_save(true)

var _debug_save_counter: int = 0

func _save(skip_backup_refresh: bool = false) -> bool:
	# A synchronous save supersedes queued snapshots and runs after an active
	# writer, so an older background snapshot can never overwrite it.
	_join_background_save()
	var has_deferred_changes := _background_save_pending or _background_save_failed
	_background_save_pending = false
	_sanitize_loaded_auth_state()
	var saved := _persist_snapshot(_data, skip_backup_refresh)
	_background_save_failed = not saved and has_deferred_changes
	return saved

func _persist_snapshot(snapshot: Dictionary, skip_backup_refresh: bool) -> bool:
	if not _ensure_storage_parent_exists(STORAGE_PATH):
		return false
	var save_started_ms := Time.get_ticks_msec()
	var json_string := JSON.stringify(snapshot, "\t")
	if not skip_backup_refresh and FileAccess.file_exists(STORAGE_PATH):
		if FileAccess.file_exists(STORAGE_BACKUP_PATH):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(STORAGE_BACKUP_PATH))
		if not _copy_storage_snapshot(STORAGE_PATH, STORAGE_BACKUP_PATH):
			print("LocalProfileStore: Warning - could not refresh backup snapshot %s." % STORAGE_BACKUP_PATH)
	if not _write_storage_snapshot(STORAGE_PATH, json_string):
		if not FileAccess.file_exists(STORAGE_PATH) and FileAccess.file_exists(STORAGE_BACKUP_PATH):
			_copy_storage_snapshot(STORAGE_BACKUP_PATH, STORAGE_PATH)
		return false
	if not FileAccess.file_exists(STORAGE_BACKUP_PATH):
		_copy_storage_snapshot(STORAGE_PATH, STORAGE_BACKUP_PATH)
	_debug_save_counter += 1
	@warning_ignore("integer_division")
	print("[STARTUP] profile store save #%d took %dms (json=%dkB)" % [
		_debug_save_counter,
		Time.get_ticks_msec() - save_started_ms,
		json_string.length() / 1024
	])
	return true

func _read_storage_snapshot(storage_path: String, label: String) -> Dictionary:
	if not FileAccess.file_exists(storage_path):
		return {
			"ok": false,
			"data": {},
			"recovered": false,
		}
	var file := FileAccess.open(storage_path, FileAccess.READ)
	if file == null:
		print("LocalProfileStore: Error opening ", label, " snapshot for read: ", storage_path)
		return {
			"ok": false,
			"data": {},
			"recovered": false,
		}
	var length := file.get_length()
	var content_bytes := file.get_buffer(length)
	file.close()
	var decode_result := _decode_utf8_bytes_lossy(content_bytes)
	var content: String = str(decode_result.get("text", ""))
	var had_invalid_utf8 := bool(decode_result.get("had_invalid_utf8", false))
	if had_invalid_utf8:
		print(
			"LocalProfileStore: Recovered ",
			label,
			" snapshot text from invalid UTF-8 bytes: ",
			storage_path
		)
	if content.strip_edges().is_empty():
		print("LocalProfileStore: ", label, " snapshot was empty: ", storage_path)
		return {
			"ok": false,
			"data": {},
			"recovered": false,
		}
	var parsed_snapshot := _parse_storage_snapshot_content(content, storage_path, label)
	if had_invalid_utf8 and bool(parsed_snapshot.get("ok", false)):
		parsed_snapshot["recovered"] = true
	return parsed_snapshot

func _decode_utf8_bytes_lossy(content_bytes: PackedByteArray) -> Dictionary:
	if content_bytes.is_empty():
		return {
			"text": "",
			"had_invalid_utf8": false,
		}
	var text := content_bytes.get_string_from_utf8()
	if not text.is_empty() and text.unicode_at(0) == 0xfeff:
		text = text.substr(1)
	return {
		"text": text,
		"had_invalid_utf8": false,
	}

func _parse_storage_snapshot_content(content: String, storage_path: String, label: String) -> Dictionary:
	var json := JSON.new()
	var parse_err := json.parse(content)
	if parse_err == OK and json.data is Dictionary:
		return {
			"ok": true,
			"data": (json.data as Dictionary).duplicate(true),
			"recovered": false,
		}
	var recovered_prefix := _extract_root_json_object_prefix(content)
	if not recovered_prefix.is_empty() and recovered_prefix.strip_edges() != content.strip_edges():
		var recovered_json := JSON.new()
		if recovered_json.parse(recovered_prefix) == OK and recovered_json.data is Dictionary:
			print("LocalProfileStore: Recovered valid ", label, " snapshot prefix from malformed file: ", storage_path)
			return {
				"ok": true,
				"data": (recovered_json.data as Dictionary).duplicate(true),
				"recovered": true,
			}
	var error_message := json.get_error_message()
	if error_message.is_empty():
		print("LocalProfileStore: Error parsing ", label, " snapshot from ", storage_path)
	else:
		print(
			"LocalProfileStore: Error parsing ",
			label,
			" snapshot from ",
			storage_path,
			" at line ",
			json.get_error_line(),
			": ",
			error_message
		)
	return {
		"ok": false,
		"data": {},
		"recovered": false,
	}

func _extract_root_json_object_prefix(content: String) -> String:
	var start_index := -1
	for index in range(content.length()):
		var codepoint := content.unicode_at(index)
		if codepoint == 32 or codepoint == 9 or codepoint == 10 or codepoint == 13:
			continue
		start_index = index
		break
	if start_index < 0 or content.unicode_at(start_index) != 123:
		return ""
	var depth := 0
	var in_string := false
	var escaped := false
	for index in range(start_index, content.length()):
		var codepoint := content.unicode_at(index)
		if in_string:
			if escaped:
				escaped = false
			elif codepoint == 92:
				escaped = true
			elif codepoint == 34:
				in_string = false
			continue
		if codepoint == 34:
			in_string = true
			continue
		if codepoint == 123:
			depth += 1
			continue
		if codepoint != 125:
			continue
		depth -= 1
		if depth == 0:
			return content.substr(0, index + 1)
	return ""

func _read_legacy_storage_snapshot() -> Dictionary:
	for storage_path in _get_legacy_storage_paths():
		var label := "legacy %s" % storage_path.get_file()
		var snapshot := _read_storage_snapshot(storage_path, label)
		if bool(snapshot.get("ok", false)):
			return snapshot
	return {
		"ok": false,
		"data": {},
	}

func _get_legacy_storage_paths() -> Array[String]:
	var current_storage_dir := ProjectSettings.globalize_path("user://")
	var app_userdata_dir := current_storage_dir.get_base_dir()
	if app_userdata_dir.is_empty():
		return []
	var legacy_paths: Array[String] = []
	for legacy_dir_name in LEGACY_APP_USER_DIR_NAMES:
		var resolved_dir_name := str(legacy_dir_name).strip_edges()
		if resolved_dir_name.is_empty():
			continue
		var legacy_dir := app_userdata_dir.path_join(resolved_dir_name)
		for file_name in [
			STORAGE_PATH.get_file(),
			STORAGE_TEMP_PATH.get_file(),
			STORAGE_BACKUP_PATH.get_file(),
		]:
			legacy_paths.append(legacy_dir.path_join(file_name))
	return legacy_paths

func _try_migrate_legacy_storage_over_placeholder_data() -> void:
	if _has_meaningful_persisted_state(_data):
		return
	var legacy_snapshot := _read_legacy_storage_snapshot()
	if not bool(legacy_snapshot.get("ok", false)):
		return
	var legacy_data = legacy_snapshot.get("data", {})
	if not (legacy_data is Dictionary):
		return
	if not _has_meaningful_persisted_state(legacy_data as Dictionary):
		return
	print("LocalProfileStore: Replacing placeholder profile data with legacy app storage.")
	_data.merge(legacy_data as Dictionary, true)

func _has_meaningful_persisted_state(data: Dictionary) -> bool:
	if not str(data.get("last_account_email", "")).strip_edges().is_empty():
		return true
	if not str(data.get("last_account_username", "")).strip_edges().is_empty():
		return true
	var account_email_mappings = data.get("account_profile_id_by_email", {})
	if account_email_mappings is Dictionary and not (account_email_mappings as Dictionary).is_empty():
		return true
	var account_mappings = data.get("account_profile_id_by_username", {})
	if account_mappings is Dictionary and not (account_mappings as Dictionary).is_empty():
		return true
	var lobby_resume = data.get("lobby_resume_by_profile", {})
	if lobby_resume is Dictionary and not (lobby_resume as Dictionary).is_empty():
		return true
	var active_match = data.get("active_match_by_profile", {})
	if active_match is Dictionary and not (active_match as Dictionary).is_empty():
		return true
	var profiles = data.get("profiles", {})
	if profiles is Dictionary:
		for profile_value in (profiles as Dictionary).values():
			if not (profile_value is Dictionary):
				continue
			if not str((profile_value as Dictionary).get("account_email_key", "")).strip_edges().is_empty():
				return true
			if not str((profile_value as Dictionary).get("account_username_key", "")).strip_edges().is_empty():
				return true
	return false

func _merge_storage_snapshot(snapshot: Dictionary) -> bool:
	if not bool(snapshot.get("ok", false)):
		return false
	var snapshot_data = snapshot.get("data", {})
	if not (snapshot_data is Dictionary):
		return false
	_data.merge(snapshot_data as Dictionary, true)
	return true

func _sanitize_loaded_auth_state() -> bool:
	var changed := false
	var legacy_username := str(_data.get("last_account_username", "")).strip_edges()
	if _data.has("last_account_password"):
		var legacy_password := str(_data.get("last_account_password", ""))
		if not legacy_username.is_empty() and legacy_username.find("@") < 0 and not legacy_password.is_empty():
			_pending_legacy_claim_username = legacy_username
			_pending_legacy_claim_password = legacy_password
			_data["preferred_auth_mode"] = AUTH_MODE_CLAIM_LEGACY
		_data.erase("last_account_password")
		changed = true
	var stored_email := str(_data.get("last_account_email", "")).strip_edges().to_lower()
	if stored_email.is_empty() and legacy_username.find("@") > 0:
		stored_email = legacy_username.to_lower()
		_data["last_account_email"] = stored_email
		changed = true
	if not stored_email.is_empty() and legacy_username != stored_email:
		_data["last_account_username"] = stored_email
		changed = true
	if not bool(_data.get("account_password_save_enabled", false)) and _data.has("saved_account_password"):
		_data.erase("saved_account_password")
		changed = true
	var profiles := _get_profiles_ref()
	var updated_profiles := {}
	for profile_id in profiles.keys():
		var profile = profiles.get(profile_id, {})
		if not (profile is Dictionary):
			continue
		var stored_account_email := str(profile.get("account_email", "")).strip_edges().to_lower()
		var account_email := stored_account_email
		var account_email_key := str(profile.get("account_email_key", "")).strip_edges().to_lower()
		var account_username_key := str(profile.get("account_username_key", "")).strip_edges().to_lower()
		if account_email.is_empty() and account_email_key.find("@") > 0:
			account_email = account_email_key
		if account_email.is_empty() and account_username_key.find("@") > 0:
			account_email = account_username_key
		if account_email.is_empty() or (stored_account_email == account_email and account_email_key == account_email):
			continue
		if updated_profiles.is_empty():
			updated_profiles = profiles.duplicate()
		var updated_profile := (profile as Dictionary).duplicate()
		if stored_account_email != account_email:
			updated_profile["account_email"] = account_email
		if account_email_key != account_email:
			updated_profile["account_email_key"] = account_email
		updated_profiles[profile_id] = updated_profile
	if not updated_profiles.is_empty():
		_data["profiles"] = updated_profiles
		changed = true
	return changed

func _ensure_storage_parent_exists(storage_path: String) -> bool:
	var global_path := ProjectSettings.globalize_path(storage_path)
	var parent_dir := global_path.get_base_dir()
	if parent_dir.is_empty() or DirAccess.dir_exists_absolute(parent_dir):
		return true
	var err := DirAccess.make_dir_recursive_absolute(parent_dir)
	if err != OK:
		print("LocalProfileStore: Error creating directory ", parent_dir, " : ", err)
		return false
	return true

func _write_storage_snapshot(storage_path: String, content: String) -> bool:
	return _write_storage_snapshot_bytes(storage_path, content.to_utf8_buffer())

func _write_storage_snapshot_bytes(storage_path: String, content_bytes: PackedByteArray) -> bool:
	if not _ensure_storage_parent_exists(storage_path):
		return false
	var file := FileAccess.open(storage_path, FileAccess.WRITE)
	if file == null:
		print("LocalProfileStore: Error opening file for write: ", storage_path, " (Error: ", FileAccess.get_open_error(), ")")
		return false
	file.store_buffer(content_bytes)
	file.flush()
	file.close()
	if not FileAccess.file_exists(storage_path):
		print("LocalProfileStore: Critical - file does not exist immediately after save: ", storage_path)
		return false
	return true

func _copy_storage_snapshot(source_path: String, target_path: String) -> bool:
	if not FileAccess.file_exists(source_path):
		return false
	if not _ensure_storage_parent_exists(target_path):
		return false
	var source_file := FileAccess.open(source_path, FileAccess.READ)
	if source_file == null:
		print("LocalProfileStore: Error opening source snapshot for read: ", source_path)
		return false
	var content_bytes := source_file.get_buffer(source_file.get_length())
	source_file.close()
	return _write_storage_snapshot_bytes(target_path, content_bytes)

func _get_profiles() -> Dictionary:
	var profiles = _data.get("profiles", {})
	if profiles is Dictionary:
		return (profiles as Dictionary).duplicate(true)
	return {}

# Internal read-only access to the live profiles dictionary. duplicate(true) on
# the full profiles map (hundreds of profiles with nested data) costs seconds,
# and read-only scans like account-profile lookup paid it several times per
# call during startup. Only mutate through _data; never mutate the returned
# reference as if it were a private copy.
func _get_profiles_ref() -> Dictionary:
	var profiles = _data.get("profiles", {})
	if profiles is Dictionary:
		return profiles as Dictionary
	return {}

func _get_account_profile_id_by_username() -> Dictionary:
	var merged: Dictionary = {}
	var email_mappings = _data.get("account_profile_id_by_email", {})
	if email_mappings is Dictionary:
		merged.merge(email_mappings as Dictionary, true)
	var mappings = _data.get("account_profile_id_by_username", {})
	if mappings is Dictionary:
		merged.merge(mappings as Dictionary, false)
	return merged.duplicate(true)

# Non-copying single-key read used by hot lookup paths.
func _lookup_account_profile_id_mapping(normalized_key: String) -> String:
	if normalized_key.is_empty():
		return ""
	var mappings = _data.get("account_profile_id_by_username", {})
	if mappings is Dictionary:
		var mapped = (mappings as Dictionary).get(normalized_key, "")
		if not str(mapped).strip_edges().is_empty():
			return str(mapped).strip_edges()
	var email_mappings = _data.get("account_profile_id_by_email", {})
	if email_mappings is Dictionary:
		return str((email_mappings as Dictionary).get(normalized_key, "")).strip_edges()
	return ""

func _remember_account_profile_mapping(account_username_key: String, profile: Dictionary, defer_save: bool = false) -> Dictionary:
	var resolved_key := account_username_key.strip_edges().to_lower()
	if resolved_key.is_empty():
		return profile.duplicate(true)
	var resolved_profile_id := str(profile.get("profile_id", "")).strip_edges()
	if resolved_profile_id.is_empty():
		return profile.duplicate(true)
	var mappings := _get_account_profile_id_by_username()
	mappings[resolved_key] = resolved_profile_id
	_data["account_profile_id_by_email"] = mappings
	_data["account_profile_id_by_username"] = mappings
	if not defer_save:
		_save()
	return profile.duplicate(true)

func _activate_claimed_legacy_profile(account_email: String, legacy_username: String, preferred_profile_id: String = "", defer_save: bool = false) -> Dictionary:
	var resolved_email := account_email.strip_edges().to_lower()
	var resolved_username := legacy_username.strip_edges()
	if resolved_email.is_empty() or resolved_username.is_empty():
		return {}
	var resolved_profile_id := _find_best_legacy_claim_profile_id(resolved_email, resolved_username, preferred_profile_id)
	if resolved_profile_id.is_empty():
		return {}
	var profile := ensure_profile(resolved_profile_id, resolved_username, true, defer_save)
	var profile_id := str(profile.get("profile_id", "")).strip_edges()
	if profile_id.is_empty():
		return {}
	var mappings := _get_account_profile_id_by_username()
	mappings[resolved_email] = profile_id
	mappings[resolved_username.to_lower()] = profile_id
	_data["account_profile_id_by_email"] = mappings
	_data["account_profile_id_by_username"] = mappings
	return profile.duplicate(true)

func _find_best_legacy_claim_profile_id(account_email: String, legacy_username: String, preferred_profile_id: String = "") -> String:
	var email_key := account_email.strip_edges().to_lower()
	var username_key := legacy_username.strip_edges().to_lower()
	if email_key.is_empty() or username_key.is_empty():
		return ""
	var preferred_id := preferred_profile_id.strip_edges()
	var current_profile_id := str(_data.get("current_profile_id", "")).strip_edges()
	var profiles := _get_profiles()
	var best_profile_id := ""
	var best_score := -999999
	var best_last_seen := -1
	for profile_id_variant in profiles.keys():
		var profile_id := str(profile_id_variant).strip_edges()
		if profile_id.is_empty():
			continue
		var profile = profiles.get(profile_id, {})
		if not (profile is Dictionary):
			continue
		var profile_dict := profile as Dictionary
		var stored_email_key := str(profile_dict.get("account_email_key", "")).strip_edges().to_lower()
		var stored_username_key := str(profile_dict.get("account_username_key", "")).strip_edges().to_lower()
		var display_key := str(profile_dict.get("display_name", "")).strip_edges().to_lower()
		if stored_username_key != username_key and display_key != username_key:
			continue
		var deck_count := _get_saved_deck_count_for_profile(profile_id)
		var score := 0
		if deck_count > 0:
			score += 10000 + mini(deck_count, 50) * 100
		if stored_email_key.is_empty():
			score += 600
		elif stored_email_key == email_key:
			score += 100
			if deck_count == 0:
				score -= 500
		else:
			score -= 2000
		if stored_username_key == username_key:
			score += 500
		if display_key == username_key:
			score += 250
		if profile_id == preferred_id:
			score += 100
		if profile_id == current_profile_id:
			score += 75
		var last_seen := int(profile_dict.get("last_seen_unix", 0))
		if score > best_score or (score == best_score and last_seen > best_last_seen):
			best_score = score
			best_last_seen = last_seen
			best_profile_id = profile_id
	return best_profile_id

func _find_best_account_profile_id(
	account_username: String,
	preferred_profile_id: String = "",
	prefer_preferred_profile_id: bool = false
) -> String:
	var normalized_username := account_username.strip_edges()
	var normalized_key := normalized_username.to_lower()
	if normalized_key.is_empty():
		return ""

	var resolved_preferred_id := preferred_profile_id.strip_edges()
	var mapped_profile_id := _lookup_account_profile_id_mapping(normalized_key)
	var profiles := _get_profiles_ref()
	var candidate_ids: Array[String] = []
	var seen_candidate_ids: Dictionary = {}

	if not mapped_profile_id.is_empty():
		_append_account_profile_candidate(candidate_ids, seen_candidate_ids, mapped_profile_id)
	if not resolved_preferred_id.is_empty():
		_append_account_profile_candidate(candidate_ids, seen_candidate_ids, resolved_preferred_id)
	for profile_id_variant in profiles.keys():
		var profile_id := str(profile_id_variant).strip_edges()
		if profile_id.is_empty():
			continue
		var profile = profiles.get(profile_id, {})
		if not (profile is Dictionary):
			continue
		if not _profile_matches_account_username(profile as Dictionary, normalized_key):
			continue
		_append_account_profile_candidate(candidate_ids, seen_candidate_ids, profile_id)
	for profile_id_variant in profiles.keys():
		var profile_id := str(profile_id_variant).strip_edges()
		if profile_id.is_empty():
			continue
		var profile = profiles.get(profile_id, {})
		if not (profile is Dictionary):
			continue
		if str((profile as Dictionary).get("display_name", "")).strip_edges().to_lower() != normalized_key:
			continue
		_append_account_profile_candidate(candidate_ids, seen_candidate_ids, profile_id)

	var best_profile_id := ""
	var best_score := -1
	var best_last_seen := -1
	for candidate_profile_id in candidate_ids:
		var candidate_profile = profiles.get(candidate_profile_id, {})
		if not (candidate_profile is Dictionary):
			continue
		var candidate_dict := candidate_profile as Dictionary
		if candidate_dict.is_empty():
			continue
		var score := _score_account_profile_candidate(
			candidate_profile_id,
			candidate_dict,
			normalized_key,
			normalized_username,
			mapped_profile_id,
			resolved_preferred_id,
			prefer_preferred_profile_id
		)
		var last_seen := int(candidate_dict.get("last_seen_unix", 0))
		if score > best_score or (score == best_score and last_seen > best_last_seen):
			best_score = score
			best_last_seen = last_seen
			best_profile_id = candidate_profile_id
	return best_profile_id

func _append_account_profile_candidate(candidate_ids: Array[String], seen_candidate_ids: Dictionary, profile_id: String) -> void:
	var resolved_profile_id := profile_id.strip_edges()
	if resolved_profile_id.is_empty() or seen_candidate_ids.has(resolved_profile_id):
		return
	seen_candidate_ids[resolved_profile_id] = true
	candidate_ids.append(resolved_profile_id)

func _profile_matches_account_username(profile: Dictionary, normalized_key: String) -> bool:
	if profile.is_empty() or normalized_key.is_empty():
		return false
	var stored_email_key := str(profile.get("account_email_key", "")).strip_edges().to_lower()
	if not stored_email_key.is_empty() and stored_email_key == normalized_key:
		return true
	var stored_username_key := str(profile.get("account_username_key", "")).strip_edges().to_lower()
	if not stored_username_key.is_empty():
		return stored_username_key == normalized_key
	return str(profile.get("display_name", "")).strip_edges().to_lower() == normalized_key

func _score_account_profile_candidate(
	profile_id: String,
	profile: Dictionary,
	normalized_key: String,
	normalized_username: String,
	mapped_profile_id: String,
	preferred_profile_id: String,
	prefer_preferred_profile_id: bool
) -> int:
	if profile.is_empty():
		return -1
	var score := 0
	var stored_email_key := str(profile.get("account_email_key", "")).strip_edges().to_lower()
	if stored_email_key == normalized_key:
		score += 1200
	var stored_username_key := str(profile.get("account_username_key", "")).strip_edges().to_lower()
	if stored_username_key == normalized_key:
		score += 1000
	elif not stored_username_key.is_empty():
		score -= 2000
	var display_name := str(profile.get("display_name", "")).strip_edges()
	if display_name.to_lower() == normalized_key:
		score += 150
	elif display_name == normalized_username:
		score += 125
	if profile_id == mapped_profile_id:
		score += 10
	if profile_id == preferred_profile_id:
		score += 40 if prefer_preferred_profile_id else 15
	var deck_count := _get_saved_deck_count_for_profile(profile_id)
	if deck_count > 0:
		score += 500
	score += mini(deck_count, 50) * 5
	score += mini(_get_synced_account_deck_count_for_profile(profile_id), 50) * 2
	if _has_lobby_resume_for_profile(profile_id):
		score += 25
	if _has_active_match_for_profile(profile_id):
		score += 25
	return score

func _get_saved_deck_count_for_profile(profile_id: String) -> int:
	# Read-only size check: avoid _get_deck_bucket(), which deep-copies the
	# entire decks_by_profile map per call.
	var resolved_id := profile_id.strip_edges()
	if resolved_id.is_empty():
		return 0
	var decks_by_profile = _data.get("decks_by_profile", {})
	if decks_by_profile is Dictionary:
		var bucket = (decks_by_profile as Dictionary).get(resolved_id, {})
		if bucket is Dictionary:
			return (bucket as Dictionary).size()
	return 0

func _get_synced_account_deck_count_for_profile(profile_id: String) -> int:
	var resolved_id := profile_id.strip_edges()
	if resolved_id.is_empty():
		return 0
	var synced_by_profile = _data.get("synced_account_deck_ids_by_profile", {})
	if synced_by_profile is Dictionary:
		var synced_bucket = (synced_by_profile as Dictionary).get(resolved_id, {})
		if synced_bucket is Dictionary:
			return (synced_bucket as Dictionary).size()
	return 0

func _has_lobby_resume_for_profile(profile_id: String) -> bool:
	var resolved_id := profile_id.strip_edges()
	if resolved_id.is_empty():
		return false
	var resume_by_profile = _data.get("lobby_resume_by_profile", {})
	if resume_by_profile is Dictionary:
		var resume = (resume_by_profile as Dictionary).get(resolved_id, {})
		return resume is Dictionary and not (resume as Dictionary).is_empty()
	return false

func _has_active_match_for_profile(profile_id: String) -> bool:
	var resolved_id := profile_id.strip_edges()
	if resolved_id.is_empty():
		return false
	var active_by_profile = _data.get("active_match_by_profile", {})
	if active_by_profile is Dictionary:
		var active = (active_by_profile as Dictionary).get(resolved_id, {})
		return active is Dictionary and not (active as Dictionary).is_empty()
	return false

func _repair_account_profile_mappings() -> bool:
	var mappings_changed := false
	var account_mappings := _get_account_profile_id_by_username()
	var profiles := _get_profiles()
	if _account_profile_mappings_look_complete(profiles, account_mappings):
		return false
	var normalized_usernames: Dictionary = {}

	for raw_username_key in account_mappings.keys():
		var normalized_key := str(raw_username_key).strip_edges().to_lower()
		if normalized_key.is_empty():
			continue
		normalized_usernames[normalized_key] = true
	for profile in profiles.values():
		if not (profile is Dictionary):
			continue
		var stored_email_key := str((profile as Dictionary).get("account_email_key", "")).strip_edges().to_lower()
		if not stored_email_key.is_empty():
			normalized_usernames[stored_email_key] = true
		var stored_username_key := str((profile as Dictionary).get("account_username_key", "")).strip_edges().to_lower()
		if stored_username_key.is_empty():
			continue
		normalized_usernames[stored_username_key] = true

	for normalized_username_key in normalized_usernames.keys():
		var best_profile_id := _find_best_account_profile_id(str(normalized_username_key))
		if best_profile_id.is_empty():
			continue
		if str(account_mappings.get(normalized_username_key, "")).strip_edges() == best_profile_id:
			continue
		account_mappings[normalized_username_key] = best_profile_id
		mappings_changed = true

	if mappings_changed:
		_data["account_profile_id_by_email"] = account_mappings
		_data["account_profile_id_by_username"] = account_mappings

	var current_profile_id := str(_data.get("current_profile_id", "")).strip_edges()
	if current_profile_id.is_empty():
		return mappings_changed
	var current_profile := get_profile(current_profile_id)
	if current_profile.is_empty():
		return mappings_changed
	var current_username_key := str(current_profile.get("account_email_key", "")).strip_edges().to_lower()
	if current_username_key.is_empty():
		current_username_key = str(current_profile.get("account_username_key", "")).strip_edges().to_lower()
	if current_username_key.is_empty():
		return mappings_changed
	var repaired_current_profile_id := str(account_mappings.get(current_username_key, "")).strip_edges()
	if repaired_current_profile_id.is_empty() or repaired_current_profile_id == current_profile_id:
		return mappings_changed
	_data["current_profile_id"] = repaired_current_profile_id
	return true

func _account_profile_mappings_look_complete(profiles: Dictionary, account_mappings: Dictionary) -> bool:
	var current_profile_id := str(_data.get("current_profile_id", "")).strip_edges()
	if not current_profile_id.is_empty() and not profiles.has(current_profile_id):
		return false
	for raw_mapping_key in account_mappings.keys():
		var mapping_key := str(raw_mapping_key).strip_edges().to_lower()
		if mapping_key.is_empty():
			return false
		var mapped_profile_id := str(account_mappings.get(raw_mapping_key, "")).strip_edges()
		if mapped_profile_id.is_empty() or not profiles.has(mapped_profile_id):
			return false
	for profile_id_variant in profiles.keys():
		var profile_id := str(profile_id_variant).strip_edges()
		if profile_id.is_empty():
			continue
		var profile = profiles.get(profile_id, {})
		if not (profile is Dictionary):
			continue
		var profile_dict := profile as Dictionary
		var account_email_key := str(profile_dict.get("account_email_key", "")).strip_edges().to_lower()
		if not account_email_key.is_empty() and not account_mappings.has(account_email_key):
			return false
		var account_username_key := str(profile_dict.get("account_username_key", "")).strip_edges().to_lower()
		if not account_username_key.is_empty() and not account_mappings.has(account_username_key):
			return false
	return true

func _get_decks_by_profile() -> Dictionary:
	var decks_by_profile = _data.get("decks_by_profile", {})
	if decks_by_profile is Dictionary:
		return (decks_by_profile as Dictionary).duplicate(true)
	return {}

func _get_last_selected_deck_by_profile() -> Dictionary:
	var selected = _data.get("last_selected_deck_by_profile", {})
	if selected is Dictionary:
		return (selected as Dictionary).duplicate(true)
	return {}

func _get_synced_account_deck_ids_by_profile() -> Dictionary:
	var synced = _data.get("synced_account_deck_ids_by_profile", {})
	if synced is Dictionary:
		return (synced as Dictionary).duplicate(true)
	return {}

func _get_deleted_account_deck_ids_by_profile() -> Dictionary:
	var deleted = _data.get("deleted_account_deck_ids_by_profile", {})
	if deleted is Dictionary:
		return (deleted as Dictionary).duplicate(true)
	return {}

func _get_lobby_resume_by_profile() -> Dictionary:
	var resume = _data.get("lobby_resume_by_profile", {})
	if resume is Dictionary:
		return (resume as Dictionary).duplicate(true)
	return {}

func _get_active_match_by_profile() -> Dictionary:
	var active = _data.get("active_match_by_profile", {})
	if active is Dictionary:
		return (active as Dictionary).duplicate(true)
	return {}

func _get_deck_bucket(profile_id: String, create_if_missing: bool) -> Dictionary:
	var decks_by_profile := _get_decks_by_profile()
	var deck_bucket = decks_by_profile.get(profile_id, {})
	if deck_bucket is Dictionary:
		return (deck_bucket as Dictionary).duplicate(true)
	if create_if_missing:
		return {}
	return {}

func _set_deck_bucket(profile_id: String, deck_bucket: Dictionary) -> void:
	var decks_by_profile := _get_decks_by_profile()
	decks_by_profile[profile_id] = deck_bucket.duplicate(true)
	_data["decks_by_profile"] = decks_by_profile

func _sanitize_cards(cards: Dictionary) -> Dictionary:
	var sanitized: Dictionary = {}
	for raw_card_name in cards.keys():
		var card_name := str(raw_card_name).strip_edges()
		var count := int(cards[raw_card_name])
		if card_name.is_empty() or count <= 0:
			continue
		sanitized[card_name] = count
	return sanitized

func _sanitize_special_setup(special_setup: Dictionary) -> Dictionary:
	if special_setup == null or special_setup.is_empty():
		return {}
	return CardArtVariantsScript.sanitize_special_setup(special_setup)

func _normalize_saved_deck(saved_deck: Dictionary) -> Dictionary:
	var now_unix := int(Time.get_unix_time_from_system())
	var resolved_deck_id := str(saved_deck.get("deck_id", "")).strip_edges()
	if resolved_deck_id.is_empty():
		resolved_deck_id = _generate_id("deck_", 12)
	var normalized_deck := {
		"deck_id": resolved_deck_id,
		"name": str(saved_deck.get("name", DEFAULT_DECK_NAME)).strip_edges(),
		"cards": _sanitize_cards(saved_deck.get("cards", {})),
		"reinforcements": _sanitize_cards(saved_deck.get("reinforcements", {})),
		"special_setup": _sanitize_special_setup(saved_deck.get("special_setup", {})),
		"created_unix": int(saved_deck.get("created_unix", now_unix)),
		"updated_unix": int(saved_deck.get("updated_unix", now_unix)),
	}
	if str(normalized_deck.get("name", "")).strip_edges().is_empty():
		normalized_deck["name"] = DEFAULT_DECK_NAME
	return normalized_deck

func _dedupe_exact_deck_copies(profile_id: String, decks: Array[Dictionary]) -> Array[Dictionary]:
	if decks.size() < 2:
		return decks
	var resolved_profile_id := profile_id.strip_edges()
	var selected_deck_id := str(_get_last_selected_deck_by_profile().get(resolved_profile_id, "")).strip_edges()
	var deduped_decks := DeckCatalogUtilsScript.dedupe_exact_copies(decks, "", selected_deck_id)
	if deduped_decks.size() == decks.size():
		return deduped_decks
	# Keep every pending save on disk, including IDs hidden as exact copies.
	for deck in decks:
		if bool(deck.get("pending_account_sync", false)):
			return deduped_decks
	_replace_decks_after_dedupe(resolved_profile_id, decks, deduped_decks)
	return deduped_decks

func _replace_decks_after_dedupe(
	profile_id: String,
	original_decks: Array[Dictionary],
	deduped_decks: Array[Dictionary]
) -> void:
	var resolved_profile_id := profile_id.strip_edges()
	if resolved_profile_id.is_empty():
		return
	var replacement_bucket: Dictionary = {}
	var signature_to_retained_id: Dictionary = {}
	for deck in deduped_decks:
		var normalized_deck := _normalize_saved_deck(deck)
		var deck_id := str(normalized_deck.get("deck_id", "")).strip_edges()
		if deck_id.is_empty():
			continue
		replacement_bucket[deck_id] = normalized_deck
		signature_to_retained_id[DeckCatalogUtilsScript.semantic_signature(normalized_deck)] = deck_id
	_set_deck_bucket(resolved_profile_id, replacement_bucket)
	_remap_synced_account_deck_ids_after_dedupe(resolved_profile_id, original_decks, signature_to_retained_id)
	var last_selected := _get_last_selected_deck_by_profile()
	var selected_deck_id := str(last_selected.get(resolved_profile_id, "")).strip_edges()
	if selected_deck_id.is_empty() or replacement_bucket.has(selected_deck_id):
		_save()
		return
	if replacement_bucket.is_empty():
		last_selected.erase(resolved_profile_id)
	else:
		last_selected[resolved_profile_id] = str(replacement_bucket.keys()[0]).strip_edges()
	_data["last_selected_deck_by_profile"] = last_selected
	_save()

func _remap_synced_account_deck_ids_after_dedupe(
	profile_id: String,
	original_decks: Array[Dictionary],
	signature_to_retained_id: Dictionary
) -> void:
	var synced_by_profile := _get_synced_account_deck_ids_by_profile()
	var synced_bucket = synced_by_profile.get(profile_id, {})
	if not (synced_bucket is Dictionary):
		return
	var original_signature_by_id: Dictionary = {}
	for deck in original_decks:
		var deck_id := str(deck.get("deck_id", "")).strip_edges()
		if deck_id.is_empty():
			continue
		original_signature_by_id[deck_id] = DeckCatalogUtilsScript.semantic_signature(deck)
	var remapped_bucket: Dictionary = {}
	for raw_deck_id in (synced_bucket as Dictionary).keys():
		var deck_id := str(raw_deck_id).strip_edges()
		if deck_id.is_empty():
			continue
		if _dictionary_has_value(signature_to_retained_id, deck_id):
			remapped_bucket[deck_id] = true
			continue
		var signature := str(original_signature_by_id.get(deck_id, "")).strip_edges()
		if signature.is_empty():
			continue
		var retained_deck_id := str(signature_to_retained_id.get(signature, "")).strip_edges()
		if retained_deck_id.is_empty():
			continue
		remapped_bucket[retained_deck_id] = true
	if remapped_bucket.is_empty():
		synced_by_profile.erase(profile_id)
	else:
		synced_by_profile[profile_id] = remapped_bucket
	_data["synced_account_deck_ids_by_profile"] = synced_by_profile

func _dictionary_has_value(values: Dictionary, target_value: String) -> bool:
	var resolved_target := target_value.strip_edges()
	if resolved_target.is_empty():
		return false
	for raw_value in values.values():
		if str(raw_value).strip_edges() == resolved_target:
			return true
	return false

func _resolve_profile_id(profile_id: String) -> String:
	var resolved_profile_id := profile_id.strip_edges()
	if resolved_profile_id.is_empty():
		resolved_profile_id = get_current_profile_id()
	return resolved_profile_id

func _display_name_from_email(email: String) -> String:
	var normalized_email := email.strip_edges()
	var at_index := normalized_email.find("@")
	if at_index > 0:
		var local_part := normalized_email.substr(0, at_index).strip_edges()
		if not local_part.is_empty():
			return local_part
	return DEFAULT_PROFILE_NAME

func _import_legacy_deck_if_needed(profile_id: String) -> void:
	var resolved_profile_id := profile_id.strip_edges()
	if resolved_profile_id.is_empty():
		return
	if not list_decks(resolved_profile_id).is_empty():
		return
	if not FileAccess.file_exists(LEGACY_DECK_PATH):
		return
	var file := FileAccess.open(LEGACY_DECK_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if not (parsed is Dictionary):
		return
	var sanitized := _sanitize_cards(parsed as Dictionary)
	if sanitized.is_empty():
		return
	save_deck(resolved_profile_id, DEFAULT_DECK_NAME, sanitized)

func _generate_id(prefix: String, length: int) -> String:
	const CHARS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var output := prefix
	for _i in length:
		output += CHARS[_rng.randi_range(0, CHARS.length() - 1)]
	return output

func _sort_decks(a: Dictionary, b: Dictionary) -> bool:
	var a_updated := int(a.get("updated_unix", 0))
	var b_updated := int(b.get("updated_unix", 0))
	if a_updated != b_updated:
		return a_updated > b_updated
	return str(a.get("name", "")).to_lower() < str(b.get("name", "")).to_lower()
