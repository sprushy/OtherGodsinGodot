extends RefCounted

const Progression = preload("res://scripts/server/RankedProgression.gd")
const BotPool = preload("res://scripts/server/RankedBotDeckPool.gd")
const JsonStore = preload("res://scripts/server/JsonStore.gd")
const STORE_FILE := "ranked_season_2.json"
const LEGACY_ROSTER_DIRECTORY := "ranked_season_2_rosters"
const ROSTER_DIRECTORY := "ranked_season_2_rosters_v2"
const ROSTER_VERSION := 2
const TOP_PER_GOD := 4
const RATIO_MIN_GAMES := 20
const RATIO_QUALIFIER := 0
const BEST_RATIO_QUALIFIER := 1
const TOP_FOUR_QUALIFIER := 2
const FORMATS := ["1", "3"]
const LOCATIONS := ["lists", "challenger", "quarantined_lists", "pending", "inactive_lists"]

static func build(bo1: BotPool, bo3: BotPool, cutover_unix: float) -> Dictionary:
	var candidates := {"1": _index_candidates(bo1), "3": _index_candidates(bo3)}
	var selection := _select_qualifiers(candidates)
	var selected: Dictionary = selection["selected"]
	var decks: Dictionary = selection["decks"]
	var best_ranks: Dictionary = selection["best_ranks"]
	var ordered_keys := selected.keys()
	ordered_keys.sort_custom(func(a: String, b: String) -> bool:
		if selected[a] != selected[b]:
			return selected[a] > selected[b]
		if best_ranks.has(a) and best_ranks.has(b):
			return _higher_rank(best_ranks[a], best_ranks[b])
		return best_ranks.has(a) if best_ranks.has(a) != best_ranks.has(b) else a < b
	)
	var names := _assign_names(ordered_keys, decks)
	var rosters := {}
	for format in FORMATS:
		rosters[format] = _make_roster(
			bo3 if format == "3" else bo1, candidates[format], decks, ordered_keys, selected, names)
	return {"cutover_unix": cutover_unix, "rosters": rosters, "roster_version": ROSTER_VERSION}

static func _select_qualifiers(candidates: Dictionary) -> Dictionary:
	var selected := {}
	var best_ratios := {}
	var best_ranks := {}
	var decks := {}
	for format in FORMATS:
		var ranked_by_god := {}
		for key: String in candidates[format]:
			var candidate: Dictionary = candidates[format][key]
			var deck: Dictionary = candidate["deck"]
			decks.get_or_add(key, deck)
			var god := str(deck["god_name"])
			if key.begins_with("community|"):
				selected[key] = RATIO_QUALIFIER
				continue
			var best_rank: Dictionary = best_ranks.get(key, {})
			if best_rank.is_empty() or _higher_rank(candidate, best_rank):
				best_ranks[key] = candidate
			if candidate.get("ranked", false):
				(ranked_by_god.get_or_add(god, []) as Array).append(candidate)
			var wins := int(deck["wins"])
			var losses := int(deck["losses"])
			# Test undefeated decks against one loss for the 2.5:1 threshold.
			# A brief 1–0 or 2–0 record does not qualify on ratio alone.
			if 2 * wins >= 5 * maxi(1, losses):
				selected.get_or_add(key, RATIO_QUALIFIER)
			if wins + losses + int(deck["draws"]) > RATIO_MIN_GAMES:
				var previous: Dictionary = best_ratios.get(god, {})
				if previous.is_empty() or _better_ratio(candidate, previous):
					best_ratios[god] = candidate
		for god_candidates: Array in ranked_by_god.values():
			god_candidates.sort_custom(_higher_rank)
			for index in mini(god_candidates.size(), TOP_PER_GOD):
				selected[god_candidates[index]["key"]] = TOP_FOUR_QUALIFIER
	for best: Dictionary in best_ratios.values():
		var key: String = best["key"]
		selected[key] = maxi(int(selected.get(key, RATIO_QUALIFIER)), BEST_RATIO_QUALIFIER)
	return {"selected": selected, "decks": decks, "best_ranks": best_ranks}

static func requalify(rosters: Dictionary, bo1: BotPool, bo3: BotPool, cutover_unix: float) -> Dictionary:
	var selection := _select_qualifiers({"1": _index_candidates(bo1), "3": _index_candidates(bo3)})
	var selected: Dictionary = selection["selected"]
	var corrected := rosters.duplicate(true)
	for format in FORMATS:
		var opening_pool := BotPool.new()
		opening_pool._by_god = corrected[format]
		for candidate in opening_pool.get_season_candidates():
			if str(candidate["key"]).begins_with("community|") or selected.has(candidate["key"]):
				continue
			var deck: Dictionary = candidate["deck"]
			var location: String = candidate["location"]
			if location == "inactive_lists" or (location == "quarantined_lists" and not deck.get("season_qualified", false)):
				continue
			if not (selection["decks"] as Dictionary).has(candidate["key"]):
				return {}
			var god_pool: Dictionary = opening_pool._by_god[deck["god_name"]]
			match location:
				"quarantined_lists":
					deck.erase("season_qualified")
				"lists", "pending":
					god_pool[location].erase(deck)
					god_pool["inactive_lists"].append(deck)
				"challenger":
					god_pool["challenger"] = {}
					god_pool["quarantined_id"] = ""
					god_pool["inactive_lists"].append(deck)
		# Legacy opening rosters kept some qualified starters in the old queue.
		# They are part of the opening roster, so save them as regular entries.
		for god_pool: Dictionary in opening_pool._by_god.values():
			(god_pool["lists"] as Array).append_array(god_pool.get("pending", []))
			god_pool.erase("pending")
	return {"cutover_unix": cutover_unix, "rosters": corrected, "roster_version": ROSTER_VERSION}

static func save(path: String, season: Dictionary) -> bool:
	var index := {}
	for format in FORMATS:
		var roster: Dictionary = season["rosters"][format]
		index[format] = roster.keys()
		for god: String in roster:
			if not JsonStore.save_json(_roster_path(path, format, god, ROSTER_DIRECTORY), roster[god], "RankedSeasonRollover", true):
				return false
	# Commit only after every roster is on disk. A failed write leaves the
	# previous season running and the next startup can retry these shards.
	return JsonStore.save_json(path, {
		"cutover_unix": season["cutover_unix"], "roster_index": index, "roster_version": ROSTER_VERSION,
	}, "RankedSeasonRollover", true)

static func load_rosters(path: String, season: Dictionary) -> Dictionary:
	if season.has("rosters"):
		return season["rosters"]
	var index: Dictionary = season.get("roster_index", {})
	var directory := ROSTER_DIRECTORY if int(season.get("roster_version", 1)) >= ROSTER_VERSION else LEGACY_ROSTER_DIRECTORY
	var rosters := {}
	for format in FORMATS:
		if not index.has(format):
			return {}
		var roster := {}
		for god: String in index[format]:
			var data := JsonStore.load_dictionary(_roster_path(path, format, god, directory), {}, "RankedSeasonRollover")
			if data.is_empty():
				return {}
			roster[god] = data
		rosters[format] = roster
	return rosters

static func _roster_path(path: String, format: String, god: String, roster_directory: String) -> String:
	var directory := path.get_base_dir().path_join(roster_directory).path_join(format)
	return directory.path_join(god.sha256_text() + ".json")

static func _index_candidates(pool: BotPool) -> Dictionary:
	var indexed := {}
	for candidate in pool.get_season_candidates():
		var key: String = candidate["key"]
		var previous: Dictionary = indexed.get(key, {})
		if previous.is_empty() or LOCATIONS.find(candidate["location"]) < LOCATIONS.find(previous["location"]):
			indexed[key] = candidate
		elif candidate["location"] == previous["location"] and _higher_rank(candidate, previous):
			indexed[key] = candidate
	return indexed

static func _higher_rank(a: Dictionary, b: Dictionary) -> bool:
	var first: Dictionary = a["deck"]
	var second: Dictionary = b["deck"]
	if int(first["stars"]) != int(second["stars"]):
		return int(first["stars"]) > int(second["stars"])
	var difference := _ratio_difference(first, second)
	if difference != 0:
		return difference > 0
	var by_name := str(first["deck_name"]).nocasecmp_to(str(second["deck_name"]))
	if by_name != 0:
		return by_name < 0
	return str(a["key"]) < str(b["key"])

static func _ratio_difference(first: Dictionary, second: Dictionary) -> int:
	var first_wins := int(first["wins"])
	var second_wins := int(second["wins"])
	var first_losses := int(first["losses"])
	var second_losses := int(second["losses"])
	# Any positive undefeated record outranks a finite ratio. A record with
	# only draws has a zero ratio.
	if first_wins == 0:
		first_losses = maxi(1, first_losses)
	if second_wins == 0:
		second_losses = maxi(1, second_losses)
	return first_wins * second_losses - second_wins * first_losses

static func _better_ratio(a: Dictionary, b: Dictionary) -> bool:
	var difference := _ratio_difference(a["deck"], b["deck"])
	return difference > 0 if difference != 0 else _higher_rank(a, b)

static func _assign_names(keys: Array, decks: Dictionary) -> Dictionary:
	var names := {}
	var used := {}
	var reserved_by_god := {}
	var named_system_keys: Array[String] = []
	for key: String in keys:
		var deck: Dictionary = decks[key]
		if key.begins_with("community|"):
			var claim := str(deck["deck_name"])
			names[key] = claim
			used[claim.to_lower()] = true
			continue
		var god := BotPool.display_god_name(deck["god_name"])
		var count := int(reserved_by_god.get(god, 0))
		if count < (BotPool.NAME_POOLS.get(god, []) as Array).size():
			named_system_keys.append(key)
			reserved_by_god[god] = count + 1
	for key in named_system_keys:
		var deck: Dictionary = decks[key]
		var god := BotPool.display_god_name(deck["god_name"])
		var claim := str(deck["deck_name"])
		for epithet: String in BotPool.NAME_POOLS.get(god, []):
			var canonical := "%s: %s" % [god, epithet]
			if claim.nocasecmp_to(canonical) == 0 and not used.has(canonical.to_lower()):
				names[key] = canonical
				used[canonical.to_lower()] = true
				break
	for key in named_system_keys:
		if names.has(key):
			continue
		var god := BotPool.display_god_name(decks[key]["god_name"])
		for epithet: String in BotPool.NAME_POOLS.get(god, []):
			var canonical := "%s: %s" % [god, epithet]
			if not used.has(canonical.to_lower()):
				names[key] = canonical
				used[canonical.to_lower()] = true
				break
	for key: String in keys:
		if names.has(key):
			continue
		var god := BotPool.display_god_name(decks[key]["god_name"])
		var pool: Array = BotPool.NAME_POOLS.get(god, [])
		if not pool.is_empty():
			# More bots can qualify than there are names. Reuse an established
			# name while preserving each bot's separate deck and ladder ID.
			names[key] = "%s: %s" % [god, pool[posmod(key.hash(), pool.size())]]
	return names

static func _make_roster(
	pool: BotPool, candidates: Dictionary, decks: Dictionary, ordered_keys: Array, selected: Dictionary, names: Dictionary
) -> Dictionary:
	var roster := {}
	var holds := {}
	var used_ids := {}
	for candidate in pool.get_season_candidates():
		var source: Dictionary = candidate["deck"]
		var list_id := str(source["list_id"])
		used_ids[list_id] = true
		if candidate["location"] == "quarantined_lists" and not str(candidate["key"]).begins_with("community|"):
			holds[list_id] = _reset_deck(source, source)
			var god_pool: Dictionary = roster.get_or_add(source["god_name"], pool._new_god_pool())
			god_pool["quarantined_lists"].append(holds[list_id])
	var keys := ordered_keys.duplicate()
	for key: String in candidates:
		if not selected.has(key):
			keys.append(key)
	for key: String in keys:
		var candidate: Dictionary = candidates.get(key, {})
		var source: Dictionary = candidate.get("deck", decks[key])
		var deck := _reset_deck(source, candidate.get("deck", {}))
		var god_pool: Dictionary = roster.get_or_add(deck["god_name"], pool._new_god_pool())
		var list_id := str(deck["list_id"])
		if candidate.is_empty() and used_ids.has(list_id):
			list_id = "season2_" + key.sha256_text().substr(0, 24)
			deck["list_id"] = list_id
		used_ids[list_id] = true
		var held: Dictionary = holds.get(list_id, {})
		if selected.has(key):
			if not held.is_empty():
				if names.has(key):
					held["season_qualified"] = true
					held["deck_name"] = names[key]
			else:
				deck["deck_name"] = names.get(key, deck["deck_name"])
				god_pool["lists"].append(deck)
		elif held.is_empty():
			god_pool["inactive_lists"].append(deck)
	return roster

static func _reset_deck(deck: Dictionary, previous: Dictionary) -> Dictionary:
	var reset := deck.duplicate(true)
	var previous_points := int(previous.get("stars", 0))
	reset["season_1"] = Progression.season_record(previous_points, previous)
	reset["stars"] = Progression.season_starting_points(previous_points)
	for field in ["wins", "losses", "draws", "win_streak"]:
		reset[field] = 0
	return reset
