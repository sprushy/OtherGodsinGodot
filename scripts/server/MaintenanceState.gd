extends RefCounted
class_name MaintenanceState

## Shared maintenance-window state for the lobby, dedicated match servers, and
## the update script. The updater writes this file before stopping the lobby;
## match servers poll it to pause matches, and the lobby polls it to notify
## players. Clearing the file (or flipping `active` to false) resumes matches.
##
## The PowerShell updater writes the same schema directly, so keep every field
## JSON-primitive only.

const STATE_FILE_NAME := "maintenance_state.json"
## A maintenance file older than this is treated as inactive so a stale or
## orphaned file can never pause matches forever.
const MAX_ACTIVE_AGE_SECONDS := 2 * 60 * 60
## How long the ended tombstone stays readable before the lobby deletes it.
const ENDED_TOMBSTONE_SECONDS := 15 * 60

static func get_state_path() -> String:
	return ServerPaths.get_server_data_file_path(STATE_FILE_NAME)

static func load_state() -> Dictionary:
	return JsonStore.load_dictionary(get_state_path(), {}, "MaintenanceState", false)

static func is_active(state: Dictionary, now_unix: int = -1) -> bool:
	if not bool(state.get("active", false)):
		return false
	var resolved_now := now_unix if now_unix >= 0 else int(Time.get_unix_time_from_system())
	var began_unix := int(state.get("began_unix", 0))
	if began_unix <= 0 or resolved_now - began_unix > MAX_ACTIVE_AGE_SECONDS:
		return false
	return true

## True when a maintenance window is currently active or ended recently. Used
## to decide whether a freshly booted lobby should look for paused matches to
## adopt instead of starting with a blank slate.
static func was_recently_active(now_unix: int = -1) -> bool:
	var state := load_state()
	if state.is_empty():
		return false
	if is_active(state, now_unix):
		return true
	var ended_unix := int(state.get("ended_unix", 0))
	if ended_unix <= 0:
		return false
	var resolved_now := now_unix if now_unix >= 0 else int(Time.get_unix_time_from_system())
	return resolved_now - ended_unix <= ENDED_TOMBSTONE_SECONDS

static func save_active(reason: String, eta_seconds: int) -> Dictionary:
	var state := {
		"active": true,
		"reason": reason.strip_edges(),
		"began_unix": int(Time.get_unix_time_from_system()),
		"eta_seconds": maxi(0, eta_seconds),
	}
	JsonStore.save_json(get_state_path(), state, "MaintenanceState", true)
	return state

static func save_ended() -> void:
	var state := load_state()
	state["active"] = false
	state["ended_unix"] = int(Time.get_unix_time_from_system())
	JsonStore.save_json(get_state_path(), state, "MaintenanceState", true)

static func clear_state() -> void:
	var state_path := get_state_path()
	for suffix: String in ["", ".tmp", ".bak"]:
		var target := state_path + suffix
		if FileAccess.file_exists(target):
			DirAccess.remove_absolute(target)

## Delete the ended tombstone once it is too old to matter.
static func cleanup_stale_state() -> void:
	var state := load_state()
	if state.is_empty() or bool(state.get("active", false)):
		return
	var ended_unix := int(state.get("ended_unix", 0))
	if ended_unix > 0 and int(Time.get_unix_time_from_system()) - ended_unix > ENDED_TOMBSTONE_SECONDS:
		clear_state()

static func get_eta_seconds(state: Dictionary) -> int:
	return maxi(0, int(state.get("eta_seconds", 0)))

static func get_estimated_resume_unix(state: Dictionary) -> int:
	var began_unix := int(state.get("began_unix", 0))
	if began_unix <= 0:
		return 0
	return began_unix + get_eta_seconds(state)

static func to_notice_payload(state: Dictionary, active: bool = true) -> Dictionary:
	return {
		"active": active,
		"reason": str(state.get("reason", "")),
		"eta_seconds": get_eta_seconds(state),
		"estimated_resume_unix": get_estimated_resume_unix(state),
		"began_unix": int(state.get("began_unix", 0)),
	}

static func format_eta_text(eta_seconds: int) -> String:
	if eta_seconds <= 0:
		return ""
	if eta_seconds < 60:
		return "about %d seconds" % eta_seconds
	var minutes := int(round(float(eta_seconds) / 60.0))
	if minutes == 1:
		return "about 1 minute"
	return "about %d minutes" % minutes

static func format_player_message(state: Dictionary) -> String:
	var message := "The server is updating. Matches are paused and will resume automatically."
	var eta_text := format_eta_text(get_eta_seconds(state))
	if not eta_text.is_empty():
		message += " Estimated time: %s." % eta_text
	return message

static func format_ended_message() -> String:
	return "Server update complete. Matches are resuming."
