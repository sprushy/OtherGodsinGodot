extends RefCounted
class_name TournamentStore

## JSON-backed persistence for admin-run tournaments. Tournament files live in
## server_data/tournaments and are small enough to rewrite on every transition.

const TournamentScript = preload("res://scripts/server/Tournament.gd")
const JsonStoreScript = preload("res://scripts/server/JsonStore.gd")
const ServerPathsScript = preload("res://scripts/server/ServerPaths.gd")

const TOURNAMENTS_DIR_NAME := "tournaments"
const STORE_LABEL := "TournamentStore"

var _cache: Dictionary = {}


func _init() -> void:
	var dir_path := get_tournaments_dir()
	if not DirAccess.dir_exists_absolute(dir_path):
		DirAccess.make_dir_recursive_absolute(dir_path)


static func get_tournaments_dir() -> String:
	return ServerPathsScript.get_server_data_file_path(TOURNAMENTS_DIR_NAME)


static func path_for_tournament(tournament_id: String) -> String:
	return get_tournaments_dir().path_join("%s.json" % tournament_id.strip_edges())


func save_tournament(tournament) -> bool:
	if tournament == null or not (tournament is Tournament):
		return false
	var entry := tournament as Tournament
	if entry.id.is_empty():
		return false
	_cache[entry.id] = entry
	return JsonStoreScript.save_json(path_for_tournament(entry.id), entry.to_dict(), STORE_LABEL)


func load_tournament(tournament_id: String) -> Tournament:
	var resolved := tournament_id.strip_edges()
	if resolved.is_empty():
		return null
	if _cache.has(resolved) and _cache[resolved] is Tournament:
		return _cache[resolved] as Tournament
	var path := path_for_tournament(resolved)
	if not FileAccess.file_exists(path):
		return null
	var data := JsonStoreScript.load_dictionary(path, {}, STORE_LABEL)
	if data.is_empty():
		return null
	var entry := TournamentScript.from_dict(data) as Tournament
	if entry == null:
		return null
	if entry.id.is_empty():
		entry.id = resolved
	_cache[resolved] = entry
	return entry


func list_tournaments() -> Array[Tournament]:
	var result: Array[Tournament] = []
	var dir := DirAccess.open(get_tournaments_dir())
	if dir == null:
		return result
	for file_name in dir.get_files():
		if not str(file_name).ends_with(".json"):
			continue
		var entry := load_tournament(str(file_name).get_basename())
		if entry != null:
			result.append(entry)
	result.sort_custom(_compare_newest_first)
	return result


func delete_tournament(tournament_id: String) -> bool:
	var resolved := tournament_id.strip_edges()
	if resolved.is_empty():
		return false
	_cache.erase(resolved)
	var path := path_for_tournament(resolved)
	if not FileAccess.file_exists(path):
		return true
	return DirAccess.remove_absolute(path) == OK


func clear_cache() -> void:
	_cache.clear()


static func _compare_newest_first(a: Tournament, b: Tournament) -> bool:
	return int(a.created_unix) > int(b.created_unix)
