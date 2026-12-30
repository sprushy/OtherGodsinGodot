extends RefCounted

const RankedProgressionScript = preload("res://scripts/server/RankedProgression.gd")
const ServerPathsScript = preload("res://scripts/server/ServerPaths.gd")
const JsonStoreScript = preload("res://scripts/server/JsonStore.gd")
const LISTS_PER_GOD := 10
const INCUMBENT_MIN_GAMES := 8
# A quarantined bot can leave weak matchmaking once it has recovered to a
# 60% win rate over at least three matches. Draws count as matches, not wins.
const QUARANTINE_RELEASE_MIN_GAMES := 3
const QUARANTINE_RULES_VERSION := 3
const QUARANTINE_RELEASE_WIN_RATE_NUMERATOR := 3
const QUARANTINE_RELEASE_WIN_RATE_DENOMINATOR := 5
# Self-play pairings spend 25% of matches on exploration instead of always
# using the rating-weighted pair.
const EXPLORATION_CHANCE := 0.25
const EXPLORATION_CHANCE_UNTIL_FULL := 0.05
const DECK_NAME_KEY_PREFIX := "D|"
const ASSIGNED_NAMES_VERSION := 3
# Bumped when the star math changes so saved per-format pools full-replay
# instead of resuming from records computed under the old rules.
const STAR_RULES_VERSION := 3
# How many of the worst bots per god are kept as quarantined bad bots for
# forced matchmaking (Iron III and post-loss Iron/Bronze pairing).
const QUARANTINED_PER_GOD := 7
# Opponents are drawn from the target league and the leagues directly above and
# below it (e.g. Iron, Bronze, or Silver for a Bronze player). When the band has
# no candidates, pairing falls back to the closest available league.
const MATCHMAKING_LEAGUE_TIER_WINDOW := 1
const NAME_POOLS := {
	"Thor": [
		"Bloodaxe", "Moon", "Stormbreaker", "Thunderhead",
		"Iron Ram", "Cloudsplitter", "Red Hammer", "Mjolnir's Wake",
		"Goatstorm", "Oakbreaker", "Thunder Road", "Giant's Bane",
		"Copper Lightning", "Mountainfall", "Storm Belt", "Ashen Hammer",
		"Sky Anvil", "Fjord Thunder", "Battering Rain", "Midgard's Ward",
	],
	"Odin": [
		"Ravenwatch", "Runeweaver", "Grey Wanderer", "Gallows Tree",
		"Spear of Oaths", "Winter King", "Last Wisdom", "Hanged One",
		"One-Eyed Guest", "Well of Memory", "Raven's Counsel", "Spear Cast",
		"Nine Nights", "Ashen Gallows", "Wolf Throne", "Gungnir's Mark",
		"Eight Hooves", "The Hooded King", "Mead of Runes", "Valhalla's Call",
	],
	"Baldr": [
		"Daystar", "Goldbranch", "White Flame", "Dream of Dawn",
		"Summer Shield", "Bright Oath", "Sunwake", "Mistletoe Oath",
		"Ivory Gleam", "Fair Radiance", "Hall of Light", "Unbroken Vow",
		"Sunlit Ashes", "Bright Funeral", "Quiet Gleam", "Golden Pyre",
		"Light of Breidablik", "White Garland", "Softest Arrow", "Light Returned",
	],
	"Freyja": [
		"Amber Tears", "Falcon Mantle", "Goldweaver", "Battlefield Rose",
		"Witchlight", "Boar's Charge", "Hall of the Slain", "Brisingamen",
		"Falconflight", "Seer's Gold", "Amber Chariot", "Boar of Battle",
		"Golden Tresses", "Field of the Fallen", "Seidr's Call", "Cat's Grace",
		"Battle Honey", "Gold on the Snow", "Falcon's Descent", "Half the Slain",
	],
	"Dellingr": [
		"First Light", "Sunrise Gate", "Crimson Sky", "Dawn Watch",
		"Horizon", "Daybreak", "Eastern Flame", "Morning Star",
		"Rosy Threshold", "Edge of Morning", "Night's End", "Copper Dawn",
		"Sunrise Herald", "Early Ember", "Break of Gold", "Eastern Gleam",
		"Dewfire", "Waking Sky", "Morning's Promise", "Dawnward",
	],
	"Cernunnos": [
		"Black Stag", "Briar Crown", "Green Hunt", "Antler Throne",
		"Hollow Oak", "Wildwood", "Winter Herd", "Horned Guardian",
		"Moss Crown", "Horn and Torc", "Hart of the Glade", "Fernhide",
		"Rootbound", "Oakshadow", "Silver Antler", "Bramble Hart",
		"Deep Grove", "Serpent's Torc", "Green Hollow", "Forest's Tithe",
	],
	"Guan Yu": [
		"Jade Dragon", "Red Hare", "Green Crescent", "Iron Oath",
		"Peach Garden", "Long March", "Banner of Shu", "Five Passes",
		"Jade General", "Oath of Brotherhood", "Crescent Blade", "Peach Blossom Banner",
		"Swift Red Hooves", "Night Watch of Shu", "Green Robe", "Passbreaker",
		"Warrior's Seal", "Han Loyalist", "Blade Across the Pass", "Three Brothers",
	],
	"Aphrodite Areia": [
		"Rose of War", "Crimson Kiss", "Seafoam", "Gilded Spear",
		"Thorn Crown", "Velvet Blade", "Bronze Mirror", "Spartan Grace",
		"Foam and Steel", "Rosepoint", "Myrtle Shield", "Bronze Embrace",
		"Spear of Desire", "Crimson Myrtle", "Spartan Rose", "War Bride",
		"Thorn Kiss", "Beauty in Bronze", "Silken Aegis", "Rose Standard",
	],
	"Aphrodite Skotia": [
		"Veil of Night", "Midnight Myrtle", "Rose of Erebus", "Moonless Kiss",
		"Nocturne", "Shrouded Thorn", "Black Pearl", "Silent Embrace",
		"Eclipse of Cythera", "Perfume of Shadows", "Obsidian Mirror", "Duskwoven Silk",
		"Moon Behind the Veil", "Myrtle in Mourning", "Kiss of Asphodel", "Starlit Ambush",
		"The Unseen Bride", "Rose Under Stone", "Hidden Garland", "The Dark Beloved",
	],
	"Hermes": [
		"Winged Sandal", "Crossroads", "Golden Road", "Quickstep",
		"Night Courier", "Herald", "Thief's Star", "Caduceus Run",
		"Silver Tongue", "Fleetfoot", "The Crooked Mile", "Dawn Dispatch",
		"Swift Coin", "Wayfarer's Luck", "Stolen Herd", "Hidden Milestone",
		"Border Runner", "Winged Cap", "The Kindly Guide", "Lyre of Shell",
	],
	"Hermes Psychopompos": [
		"The Last Passage", "Shepherd of Shades", "The Golden Threshold", "Beyond the Styx",
		"The Souls' Crossing", "Warden of the Veil", "The Final Escort", "Whispers of Asphodel",
		"The Road to Hades", "The Psychopomp's Procession", "Between Two Worlds", "The Wand of Slumber",
		"The Unseen Path", "The Herald of Hades", "Where Shadows Wander", "The Ferryman's Herald",
		"The Gates of No Return", "The Golden Caduceus", "The Gathering of Ghosts", "The Road Beyond Death",
	],
	"Manannán mac Lir": [
		"Sea Mist", "Silver Bough", "Wave Rider", "Tidewalker",
		"Hidden Isle", "White Sail", "Deepwater", "Land of Youth",
		"Wave Sweeper", "Mist Cloak", "Sea Chariot", "Foam Horse",
		"The Far Strand", "Silver Apples", "Isle Behind the Mist", "Grey Current",
		"Orchard Beyond the Sea", "Oarless Voyage", "Keeper of the Veil", "Tide of Silver",
	],
	"Nusku": [
		"Emberguard", "Night Lantern", "Red Hearth", "Kindling",
		"Cinder Crown", "Watchfire", "Dawn Torch", "Everflame",
		"Night Warden", "Temple Lamp", "Ashen Wick", "Sacred Brazier",
		"Firekeeper", "Lantern of Ur", "Ember at the Gate", "Flame of the Vigil",
		"Hearthward", "Cinder Lantern", "Red Wick", "Smoke of Incense",
	],
	"Mummu": [
		"First Whisper", "Black Water", "Still Depths", "Entropy",
		"Sunken Word", "Deep Counsel", "Silent Tide", "Apsu's Dream",
		"Whisper Below", "Abyssal Scribe", "Oldest Counsel", "Veiled Design",
		"Voice in the Deep", "Drowned Thought", "The Unshaped", "Hidden Advisor",
		"Murmur Under Stone", "Thought Before Light", "Depths Awoken", "The Quiet Plot",
	],
	"Tezcatlipoca": [
		"Obsidian", "Night Jaguar", "Smoking Glass", "Black Wind",
		"Starless Sky", "Shadow Step", "Broken Reflection", "Tezcatl's Mirror",
		"Jaguar's Prowl", "Mirror of Night", "Obsidian Claw", "Midnight Pelt",
		"Jaguar Throne", "Smoke Without Flame", "Mirror in Shadow", "The Unseen Wind",
		"Obsidian Eclipse", "The Hidden Footstep", "Smoke and Fangs", "Lord of Near and Far",
	],
	"Tiamat": [
		"Salt Tide", "Deep Coil", "First Sea", "Abyssal Crown",
		"Chaos Brood", "Black Current", "World Serpent", "Primordial Surge",
		"Mother of Monsters", "Saltwater Maw", "Coil Beneath Creation", "Bitter Deep",
		"Broodmother's Wake", "The Sea Unbound", "Salt and Scales", "Mother of the First Waters",
		"Dragon's Undertow", "Teeth of the Deep", "Abyssal Spawn", "Sea Before the Sky",
	],
}
const DEFAULT_NAMES := ["Bloodaxe", "Moon", "Iron Crown", "Ember", "Oathkeeper", "Nightfall", "Stormcall", "Northwind"]
const NAME_EPITHETS := [
	"of iron",
]

var _by_god: Dictionary = {}
var _replayed_match_count := -1
var _last_replayed_id := ""
var _deck_auditor: Callable
var _eliminated_bot_match_ids: Dictionary = {}
# Set whenever persisted state (by_god, eliminated ids, assigned names) actually
# changes; cleared by a successful save_state. Callers use needs_save() to skip
# rewriting the state file for refreshes that changed nothing.
var _state_changed := true
# League (bot tournament) state. While league_mode is active, seeded bot lists
# are exempt from early retirement so they can finish their round-robin.
var _league_mode: bool = false
var _league_list_ids: Array = []
var _assigned_names_by_deck: Dictionary = {}
var _community_bots_by_id: Dictionary = {}
var _season_start: Dictionary = {}
var _fixed_season_roster := false
var _best_of: int
# Older matches may keep the submission ID after losing the community flag.
var _community_bot_id_pattern := RegEx.create_from_string("^[0-9a-f]{12}_[A-HJ-NP-Z2-9]{12}$")

func _init(best_of: int = 1) -> void:
	_best_of = best_of

func set_deck_auditor(auditor: Callable) -> void:
	_deck_auditor = auditor

func refresh(results: Array[Dictionary]) -> void:
	var last_result_id := str(results.back()["match_id"]) if not results.is_empty() else ""
	if _replayed_match_count == results.size() and _last_replayed_id == last_result_id:
		if not _fixed_season_roster:
			_ensure_unique_deck_names()
		return
	var start := _replayed_match_count
	# A saved cursor that points past the current stream (stale state, compaction,
	# or an older counting scheme) must not force a full replay: everything we
	# still have has already been applied.
	if start > results.size():
		start = results.size()
	if start < 0:
		start = 0
	# Validate the saved boundary. On a mismatch, try to resume from the last
	# known result instead of replaying the whole stream.
	if start > 0 and start <= results.size() \
			and str(results[start - 1].get("match_id", "")) != _last_replayed_id:
		var found_index := -1
		for index in range(results.size()):
			if str(results[index].get("match_id", "")) == _last_replayed_id:
				found_index = index
		if found_index >= 0:
			start = found_index + 1
		else:
			start = 0
			_by_god = _season_start.duplicate(true)
			_eliminated_bot_match_ids.clear()
			sync_community_bots(_community_bots_by_id)
			_state_changed = true
	# First run or a forced full replay (negative cursor / star-rules bump).
	if start <= 0 and _replayed_match_count <= 0:
		start = 0
		_by_god = _season_start.duplicate(true)
		_eliminated_bot_match_ids.clear()
		sync_community_bots(_community_bots_by_id)
		_state_changed = true
	var affected_gods := {}
	for index in range(start, results.size()):
		var result := results[index]
		_apply_god_result(result)
		var god_name: String = result["god_name"]
		affected_gods[god_name] = int(result.get("best_of", _best_of))
		# Apply both sides of self-play before comparing records from that match.
		var match_id := str(result.get("parent_match_id", ""))
		if not match_id.is_empty() and index + 1 < results.size() \
				and match_id == results[index + 1].get("parent_match_id", ""):
			continue
		for affected_god: String in affected_gods:
			if _by_god.has(affected_god):
				_rebalance_god_pool(_by_god[affected_god], affected_gods[affected_god])
		affected_gods.clear()
	if not _fixed_season_roster:
		_ensure_unique_deck_names()
	_replayed_match_count = results.size()
	_last_replayed_id = last_result_id

## Whether persisted pool state has changed since the last successful save.
func needs_save() -> bool:
	return _state_changed

func get_eliminated_bot_match_ids() -> Dictionary:
	return _eliminated_bot_match_ids.duplicate()

func start_ranked_season(roster: Dictionary) -> void:
	_fixed_season_roster = true
	_by_god = roster.duplicate(true)
	for pool: Dictionary in _by_god.values():
		# Older rollover snapshots staged some qualifiers as trial entrants.
		# Put all qualifying Season 1 decks on the starting ladder.
		if not pool["challenger"].is_empty():
			pool["lists"].append(pool["challenger"])
			pool["challenger"] = {}
			pool["quarantined_id"] = ""
		pool["lists"].append_array(pool.get("pending", []))
		pool.erase("pending")
		_restore_legacy_holds(pool)
		for list: Dictionary in pool["lists"]:
			var god := display_god_name(list["god_name"])
			var canonical: Array = NAME_POOLS.get(god, [])
			if not bool(list.get("is_community_bot", false)) and list["deck_name"].trim_prefix(god + ": ") not in canonical:
				_ensure_season_name(pool, list)
		for held: Dictionary in pool["quarantined_lists"]:
			if bool(held.get("season_qualified", false)) and not bool(held.get("is_community_bot", false)) \
					and _is_generic_bot_name(str(held.get("deck_name", ""))):
				_ensure_season_name(pool, held)
	_season_start = _by_god.duplicate(true)
	_replayed_match_count = 0
	_last_replayed_id = ""
	_state_changed = true
	_rebalance_ladder()

func get_season_candidates() -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	var recorded_community_ids := {}
	for side: Dictionary in _collect_identity_sides(self):
		var entry: Dictionary = side["entry"]
		var list_id := str(entry["list_id"])
		var location := str(side["location"])
		var pool: Dictionary = _by_god[side["god_name"]]
		if bool(entry.get("is_community_bot", false)) or _community_bots_by_id.has(list_id):
			candidates.append({"key": "community|" + list_id, "deck": entry, "location": location})
			recorded_community_ids[list_id] = true
			continue
		candidates.append({
			"key": "%s|%s" % [side["god_name"], side["fingerprint"]],
			"deck": entry, "location": location,
			"ranked": location in ["lists", "challenger"] and not _is_quarantined_list(pool, list_id),
		})
	for list_id: String in _community_bots_by_id:
		if not recorded_community_ids.has(list_id):
			var list := _new_community_list(list_id, _community_bots_by_id[list_id])
			if not str(list["god_name"]).is_empty():
				candidates.append({"key": "community|" + list_id, "deck": list, "location": "lists"})
	return candidates

func _new_community_list(list_id: String, submission: Dictionary) -> Dictionary:
	return {
		"list_id": list_id, "god_name": str(submission.get("god_name", "")),
		"deck_name": str(submission["deck_name"]),
		"owner_name": str(submission.get("owner_name", submission.get("account_id", ""))).strip_edges(),
		"is_community_bot": true, "excluded_from_matchmaking": bool(submission.get("quarantined", false)),
		"cards": submission.get("cards", {}).duplicate(true),
		"reinforcements": submission.get("reinforcements", {}).duplicate(true),
		"special_setup": submission.get("special_setup", {}).duplicate(true),
		"wins": 0, "losses": 0, "draws": 0, "stars": 0, "win_streak": 0,
	}

func _add_community_bots() -> void:
	for list_id: String in _community_bots_by_id:
		var submission: Dictionary = _community_bots_by_id[list_id]
		var god_name := str(submission.get("god_name", ""))
		if god_name.is_empty():
			continue
		var pool: Dictionary = _by_god.get_or_add(god_name, _new_god_pool())
		if not _find_list_by_id(pool, list_id).is_empty():
			continue
		_admit_list(pool, _new_community_list(list_id, submission))
		_state_changed = true

func _ensure_season_name(pool: Dictionary, deck: Dictionary) -> void:
	var god := display_god_name(deck["god_name"])
	var used := {}
	for other: Dictionary in pool["lists"]:
		if other["list_id"] != deck["list_id"]:
			used[str(other["deck_name"]).to_lower()] = true
	for held: Dictionary in pool["quarantined_lists"]:
		if bool(held.get("season_qualified", false)):
			used[str(held["deck_name"]).to_lower()] = true
	var available: Array[String] = []
	for epithet: String in NAME_POOLS.get(god, []):
		var canonical := "%s: %s" % [god, epithet]
		if used.has(canonical.to_lower()):
			continue
		if deck["deck_name"] == canonical:
			return
		available.append(canonical)
	if not available.is_empty():
		deck["deck_name"] = available.front()
	else:
		var pool_names: Array = NAME_POOLS.get(god, [])
		if not pool_names.is_empty():
			deck["deck_name"] = "%s: %s" % [god, pool_names[posmod(str(deck["list_id"]).hash(), pool_names.size())]]

func _ensure_unique_deck_names() -> void:
	var decks: Array[Dictionary] = []
	for god_name in _by_god:
		var pool: Dictionary = _by_god[god_name]
		for list: Dictionary in pool["lists"]:
			decks.append({"god_name": str(god_name), "deck": list, "name_key": _deck_name_key(list)})
		var challenger: Dictionary = pool["challenger"]
		if not challenger.is_empty():
			decks.append({"god_name": str(god_name), "deck": challenger, "name_key": _deck_name_key(challenger)})

	var used_names := {}
	var needs_name: Array[Dictionary] = []

	# Reserve community display names without changing submission IDs or records.
	for entry: Dictionary in decks:
		var deck: Dictionary = entry["deck"]
		if bool(deck.get("is_community_bot", false)):
			used_names[str(deck["deck_name"]).to_lower()] = true

	# Pass 2: Previously assigned names for the same deck
	for entry: Dictionary in decks:
		var deck: Dictionary = entry["deck"]
		if bool(deck.get("is_community_bot", false)):
			continue
		var name_key: String = entry["name_key"]
		if not name_key.is_empty() and _assigned_names_by_deck.has(name_key):
			var assigned := str(_assigned_names_by_deck[name_key]).strip_edges()
			if not _is_generic_bot_name(assigned) and not used_names.has(assigned.to_lower()):
				if str(deck.get("deck_name", "")) != assigned:
					_state_changed = true
				deck["deck_name"] = assigned
				used_names[assigned.to_lower()] = true

	# Pass 3: Established bots with non-generic names that don't collide
	var non_community: Array[Dictionary] = []
	for entry: Dictionary in decks:
		var deck: Dictionary = entry["deck"]
		var name_key: String = entry["name_key"]
		if str(deck.get("owner_name", "")).strip_edges().is_empty() and not _assigned_names_by_deck.has(name_key):
			non_community.append(entry)

	non_community.sort_custom(func(first: Dictionary, second: Dictionary) -> bool:
		var first_deck: Dictionary = first["deck"]
		var second_deck: Dictionary = second["deck"]
		if str(first["god_name"]) != str(second["god_name"]):
			return str(first["god_name"]) < str(second["god_name"])
		var first_priority := _bot_name_priority(first_deck)
		var second_priority := _bot_name_priority(second_deck)
		if first_priority != second_priority:
			return first_priority > second_priority
		var first_id := str(first_deck.get("list_id", first_deck.get("fingerprint", "")))
		var second_id := str(second_deck.get("list_id", second_deck.get("fingerprint", "")))
		if first_id != second_id:
			return first_id < second_id
		return str(first_deck.get("fingerprint", "")) < str(second_deck.get("fingerprint", ""))
	)

	for entry: Dictionary in non_community:
		var deck: Dictionary = entry["deck"]
		var name_key: String = entry["name_key"]
		var base_name := str(deck.get("deck_name", "")).strip_edges()
		if _is_generic_bot_name(base_name) or used_names.has(base_name.to_lower()):
			needs_name.append(entry)
			continue
		used_names[base_name.to_lower()] = true
		if not name_key.is_empty() and str(_assigned_names_by_deck.get(name_key, "")) != base_name:
			_assigned_names_by_deck[name_key] = base_name
			_state_changed = true

	# Replace saved numeric fallback names after reserving established names.
	for entry: Dictionary in decks:
		var deck: Dictionary = entry["deck"]
		if not str(deck.get("owner_name", "")).strip_edges().is_empty():
			continue
		var god := display_god_name(str(entry["god_name"]))
		var name := str(deck.get("deck_name", "")).strip_edges()
		if _is_numbered_fallback_name(name, god) and entry not in needs_name:
			needs_name.append(entry)

	# Pass 4: Assign unique names to the bots that need one.
	for entry: Dictionary in needs_name:
		var deck: Dictionary = entry["deck"]
		var name_key: String = entry["name_key"]
		var deck_god := display_god_name(str(entry["god_name"]))
		var base_name := _make_unique_bot_name(deck_god, deck, used_names)
		deck["deck_name"] = base_name
		used_names[base_name.to_lower()] = true
		if not name_key.is_empty():
			_assigned_names_by_deck[name_key] = base_name
		_state_changed = true

func _bot_name_priority(deck: Dictionary) -> int:
	if str(deck.get("owner_name", "")).strip_edges() != "":
		return 1000000
	return _get_played_match_count(deck) * 1000

func _is_generic_bot_name(name: String) -> bool:
	var normalized := name.strip_edges().to_lower()
	return normalized.is_empty() or normalized.contains("challenger") or normalized.contains("autofill") or normalized.contains("autofill bot")

func _is_numbered_fallback_name(name: String, god_name: String) -> bool:
	var prefix := "%s: " % god_name
	if not name.begins_with(prefix):
		return false
	var separator := name.rfind(" ")
	if separator < prefix.length():
		return false
	var suffix := name.substr(separator + 1)
	if not suffix.is_valid_int():
		return false
	var number := suffix.to_int()
	if number < 2 or number >= 100 or suffix != str(number):
		return false
	var names: Array = NAME_POOLS.get(god_name, DEFAULT_NAMES)
	return name.substr(prefix.length(), separator - prefix.length()) in names

func _make_unique_bot_name(god_name: String, deck: Dictionary, used_names: Dictionary) -> String:
	var names: Array = NAME_POOLS.get(god_name, DEFAULT_NAMES)
	var candidate := ""
	for name_part in names:
		candidate = "%s: %s" % [god_name, str(name_part)]
		if not used_names.has(candidate.to_lower()):
			return candidate
	for name_part in names:
		for epithet in NAME_EPITHETS:
			candidate = "%s: %s %s" % [god_name, str(name_part), str(epithet)]
			if not used_names.has(candidate.to_lower()):
				return candidate
	var identity := str(deck.get("list_id", deck.get("fingerprint", "bot"))).sha256_text().substr(0, 8)
	candidate = "%s: %s · %s" % [god_name, str(names[0]) if not names.is_empty() else "Wanderer", identity]
	var suffix := 1
	while used_names.has(candidate.to_lower()):
		candidate = "%s: %s · %s-%d" % [god_name, str(names[0]) if not names.is_empty() else "Wanderer", identity, suffix]
		suffix += 1
	return candidate

func get_ladder_summary() -> Dictionary:
	var gods: Array[Dictionary] = []
	var god_names := _by_god.keys()
	god_names.sort()
	for god_name in god_names:
		var pool: Dictionary = _by_god[god_name]
		var lists: Array[Dictionary] = []
		for list: Dictionary in pool["lists"]:
			var summary := _summarize_list(list)
			summary["quarantined"] = _is_quarantined_list(pool, list["list_id"])
			lists.append(summary)
		if _qualified_incumbents(pool).size() < LISTS_PER_GOD:
			for list: Dictionary in pool.get("quarantined_lists", []):
				if bool(list.get("season_qualified", false)):
					lists.append(_summarize_list(list))
		if lists.is_empty():
			continue
		var challenger: Dictionary = pool["challenger"]
		var trial := {}
		if not challenger.is_empty():
			trial = _summarize_list(challenger)
			trial["matches_played"] = _get_played_match_count(challenger)
			trial["trial_length"] = int(challenger["trial_target_games"])
		gods.append({"god_name": god_name, "lists": lists, "challenger": trial})
	return {"gods": gods, "list_capacity": LISTS_PER_GOD}

func get_quarantined_ladder_summary() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for god_name in _by_god:
		var pool: Dictionary = _by_god[god_name]
		var held_by_id := {}
		for list: Dictionary in pool.get("quarantined_lists", []):
			held_by_id[list["list_id"]] = list
		var lists_by_id := held_by_id.duplicate()
		for list: Dictionary in pool["lists"]:
			if _is_quarantined_list(pool, list["list_id"]):
				lists_by_id[list["list_id"]] = list
		for list_id in lists_by_id:
			var entry := _summarize_list(lists_by_id[list_id])
			entry["god_name"] = god_name
			entry["quarantine_status"] = "Matchmaking pool"
			entries.append(entry)
		for list: Dictionary in pool.get("inactive_lists", []):
			if not bool(list.get("trial_eliminated", false)):
				continue
			var entry := _summarize_list(list)
			entry["god_name"] = god_name
			entry["quarantine_status"] = "Trial elimination"
			entries.append(entry)
	return entries

func set_league_mode(enabled: bool) -> void:
	_league_mode = bool(enabled)
	if not _league_mode:
		_league_list_ids.clear()

func _league_next_index(god_name: String) -> int:
	var count := 0
	for key in _by_god.keys():
		if str(key) != str(god_name):
			continue
		for list: Dictionary in _by_god[key].get("lists", []):
			if bool(list.get("league_list", false)):
				count += 1
	return count

# Registers a pre-built tournament bot list under a stable id. Match results are
# matched to these lists by fingerprint during pool replay, so their records
# accumulate here instead of spawning throwaway challengers. Exempt from early
# retirement so the round-robin can complete.
# If `explicit_list_id` is provided, that id is used instead of generating one —
# used by rebuild_league_records to preserve ids that match history references.
func register_league_list(god_name: String, deck: Dictionary, explicit_list_id: String = "") -> String:
	if deck.is_empty() or deck.get("cards", {}).is_empty():
		return ""
	var list_id := explicit_list_id
	if list_id.is_empty():
		list_id = "league_%s_%03d" % [str(god_name), _league_next_index(str(god_name))]
	var pool: Dictionary = _by_god.get_or_add(str(god_name), _new_god_pool())
	for existing: Dictionary in pool.get("lists", []):
		if existing.get("list_id", "") == list_id:
			return list_id
	var new_list := {
		"list_id": list_id,
		"fingerprint": _fingerprint(deck),
		"god_name": str(god_name),
		"deck_name": str(deck.get("deck_name", "%s Bot" % str(god_name))),
		"cards": deck.get("cards", {}).duplicate(true),
		"reinforcements": deck.get("reinforcements", {}).duplicate(true),
		"special_setup": deck.get("special_setup", {}).duplicate(true),
		"wins": 0,
		"losses": 0,
		"draws": 0,
		"stars": 0,
		"win_streak": 0,
		"self_play_name": "",
		"owner_name": "",
		"league_list": true,
	}
	pool.get("lists", []).append(new_list)
	_league_list_ids.append(list_id)
	_league_mode = true
	_assigned_names_by_deck[_deck_name_key(new_list)] = new_list["deck_name"]
	_state_changed = true
	_ensure_unique_deck_names()
	return list_id

func sync_community_bots(community_bots_by_id: Dictionary) -> void:
	_community_bots_by_id = community_bots_by_id
	var removed_ids := {}
	var keep := func(list: Dictionary) -> bool:
		var list_id := str(list["list_id"])
		if _is_inactive_community_bot(list, list_id):
			removed_ids[list_id] = true
			_assigned_names_by_deck.erase(_deck_name_key(list))
			return false
		var submission: Dictionary = _community_bots_by_id.get(list_id, {})
		if not submission.is_empty():
			_apply_community_metadata(list, submission)
		return true
	for god_name in _by_god.keys():
		var pool: Dictionary = _by_god[god_name]
		for key in ["lists", "quarantined_lists", "inactive_lists"]:
			pool[key] = (pool.get(key, []) as Array).filter(keep)
		var challenger: Dictionary = pool["challenger"]
		var incumbent_id := str(pool.get("quarantined_id", ""))
		if not challenger.is_empty() and not keep.call(challenger):
			_clear_trial(pool)
		elif removed_ids.has(incumbent_id) or _is_inactive_community_bot({}, incumbent_id):
			pool["quarantined_id"] = ""
		pool["quarantined_ids"] = (pool.get("quarantined_ids", []) as Array).filter(
			func(id: String) -> bool: return not removed_ids.has(id) and not _is_inactive_community_bot({}, id)
		)
		_restore_community_lists(pool)
	# Community sync can remove bots, promote challengers, or refresh metadata;
	# persist those changes instead of only saving on result-driven replays.
	if not removed_ids.is_empty():
		_state_changed = true
	_add_community_bots()
	_rebalance_ladder()

func _restore_community_lists(pool: Dictionary) -> void:
	var active_ids := {}
	for list: Dictionary in pool["lists"]:
		active_ids[list["list_id"]] = true
	var challenger: Dictionary = pool["challenger"]
	if bool(challenger.get("is_community_bot", false)):
		_clear_trial(pool)
		if not active_ids.has(challenger["list_id"]):
			pool["lists"].append(challenger)
			active_ids[challenger["list_id"]] = true
	# Keep the roster copy first. A legacy hold can duplicate an active record.
	for location in ["quarantined_lists", "inactive_lists"]:
		var entries: Array = pool[location]
		for list: Dictionary in entries.duplicate():
			if not bool(list.get("is_community_bot", false)):
				continue
			list.erase("trial_eliminated")
			var list_id: String = list["list_id"]
			if not active_ids.has(list_id):
				pool["lists"].append(list)
				active_ids[list_id] = true
			entries.erase(list)
			_state_changed = true
	var quarantine_ids: Array = pool["quarantined_ids"]
	for list_id: String in quarantine_ids.duplicate():
		if _community_bots_by_id.has(list_id):
			quarantine_ids.erase(list_id)
			_state_changed = true
	if _community_bots_by_id.has(pool["quarantined_id"]):
		pool["quarantined_id"] = ""
		_state_changed = true

func _is_inactive_community_bot(deck: Dictionary, list_id: String) -> bool:
	return not _community_bots_by_id.has(list_id) and (
		bool(deck.get("is_community_bot", false)) or _community_bot_id_pattern.search(list_id) != null
	)

func _apply_community_metadata(deck: Dictionary, submission: Dictionary) -> void:
	var owner_name := str(submission.get("owner_name", submission.get("account_id", ""))).strip_edges()
	var deck_name := str(submission["deck_name"])
	var excluded := bool(submission.get("quarantined", false))
	if deck.get("is_community_bot") != true \
			or str(deck.get("owner_name", "")) != owner_name \
			or str(deck.get("deck_name", "")) != deck_name \
			or bool(deck.get("excluded_from_matchmaking", false)) != excluded:
		_state_changed = true
	deck["is_community_bot"] = true
	deck["owner_name"] = owner_name
	deck["deck_name"] = deck_name
	# A submitter can quarantine their own bot. Unlike the system's weak-bot
	# quarantine, this bot must never be paired — not even in forced matchmaking.
	deck["excluded_from_matchmaking"] = excluded
	_assigned_names_by_deck[_deck_name_key(deck)] = deck["deck_name"]

func finalize_league(god_names: Array[String]) -> Dictionary:
	# Return seeded bots to the regular ladder rules after the tournament.
	_state_changed = true
	var summary: Dictionary = {}
	for god_name in god_names:
		var pool: Dictionary = _by_god.get(str(god_name), {})
		if pool.is_empty():
			continue
		var all_lists: Array = pool.get("lists", []) as Array
		if all_lists.is_empty():
			continue
		var league_lists: Array = []
		for list: Dictionary in all_lists:
			if bool(list.get("league_list", false)):
				league_lists.append(list)
		if league_lists.is_empty():
			continue
		league_lists.sort_custom(func(first: Dictionary, second: Dictionary) -> bool:
			return _is_stronger_record(second, first)
		)
		var best: Dictionary = league_lists[0]
		var best_list_id := str(best.get("list_id", ""))
		for list: Dictionary in league_lists:
			list.erase("league_list")
			_league_list_ids.erase(str(list.get("list_id", "")))
		if _league_list_ids.is_empty():
			_league_mode = false
		summary[str(god_name)] = {
			"kept": str(best.get("deck_name", "")),
			"kept_list_id": best_list_id,
			"kept_wins": int(best.get("wins", 0)),
			"kept_losses": int(best.get("losses", 0)),
			"kept_stars": int(best.get("stars", 0)),
			"seeded_count": league_lists.size(),
			"total_lists": all_lists.size(),
		}
	_rebalance_ladder()
	return summary

# Removes all seeded league bots (identified by list_id starting with "league_").
# Used to clear out 0-0-0 bots left over from an accidental or premature finalize.
func clear_league_bots() -> Dictionary:
	var removed_by_god: Dictionary = {}
	var total_removed := 0
	for god_name in _by_god.keys():
		var pool: Dictionary = _by_god[god_name]
		if pool.is_empty():
			continue
		var inactive: Array = pool.get("inactive_lists", [])
		inactive.assign(inactive.filter(func(list: Dictionary) -> bool:
			return not str(list["list_id"]).begins_with("league_")
		))
		var lists: Array = pool.get("lists", []) as Array
		var surviving: Array = []
		for list: Dictionary in lists:
			var list_id := str(list.get("list_id", ""))
			if list_id.begins_with("league_"):
				if str(pool.get("quarantined_id", "")) == list_id:
					pool["quarantined_id"] = ""
				if list_id in pool.get("quarantined_ids", []):
					var qids: Array = pool.get("quarantined_ids", []) as Array
					qids.erase(list_id)
					pool["quarantined_ids"] = qids
				var qlists: Array = pool.get("quarantined_lists", []) as Array
				var q_found := -1
				for i in range(qlists.size()):
					if str(qlists[i].get("list_id", "")) == list_id:
						q_found = i
						break
				if q_found >= 0:
					qlists.remove_at(q_found)
					pool["quarantined_lists"] = qlists
				total_removed += 1
				var removed_list: Array = removed_by_god.get(god_name, [])
				if not (removed_list is Array):
					removed_list = []
				removed_list.append(str(list.get("deck_name", "")))
				removed_by_god[god_name] = removed_list
			else:
				surviving.append(list)
		pool["lists"] = surviving
		var challenger: Dictionary = pool.get("challenger", {})
		if not challenger.is_empty() and str(challenger.get("list_id", "")).begins_with("league_"):
			_clear_trial(pool)
	# Clear any remaining league list ids that pointed to removed bots.
	var cleaned_ids: Array = []
	for id in _league_list_ids:
		var id_str := str(id)
		var still_exists := false
		for pool: Dictionary in _by_god.values():
			for list: Dictionary in pool.get("lists", []):
				if str(list.get("list_id", "")) == id_str:
					still_exists = true
					break
			if still_exists:
				break
		if still_exists:
			cleaned_ids.append(id)
	_league_list_ids = cleaned_ids
	_rebalance_ladder()
	return {"success": true, "removed": total_removed, "removed_by_god": removed_by_god}

# Dumps the current pool state (all gods, lists, records) to a JSON file for
# offline inspection. Path: server_data/league_pool_dump.json
func dump_pool_state() -> Dictionary:
	var out: Dictionary = {}
	for god_name in _by_god.keys():
		var pool: Dictionary = _by_god[god_name]
		var lists_out: Array = []
		for list in pool.get("lists", []):
			lists_out.append({
				"list_id": str(list.get("list_id", "")),
				"deck_name": str(list.get("deck_name", "")),
				"god_name": str(list.get("god_name", "")),
				"wins": int(list.get("wins", 0)),
				"losses": int(list.get("losses", 0)),
				"draws": int(list.get("draws", 0)),
				"stars": int(list.get("stars", 0)),
				"league_list": bool(list.get("league_list", false)),
			})
		out[str(god_name)] = lists_out
	var path := ServerPathsScript.get_server_data_file_path("league_pool_dump.json")
	var ok := JsonStoreScript.save_json(path, out, "RankedBotDeckPool")
	print("[Bot League Debug] pool state dumped to %s (ok=%s)" % [path, str(ok)])
	return {"success": ok, "path": path, "god_count": out.size()}

# Dumps all bot deck results from match history for debugging. Shows list_ids,
# gods, and outcomes so you can verify results are being stored.
func dump_bot_deck_results(results: Array[Dictionary]) -> Dictionary:
	var league_count := 0
	var non_league_count := 0
	for result in results:
		var list_id := str(result.get("list_id", ""))
		if _is_league_bot_list_id(list_id):
			league_count += 1
			print("[Bot League Debug] RESULT: %s | %s | %s | %s" % [
				list_id, str(result.get("god_name", "")), str(result.get("result", "")), str(result.get("bot_name", ""))])
		else:
			non_league_count += 1
	print("[Bot League Debug] dump: %d total results, %d league, %d non-league" % [results.size(), league_count, non_league_count])
	return {"success": true, "total": results.size(), "league_count": league_count, "non_league_count": non_league_count}

# Replays all bot match results into league bots, re-registering any league
# bots that were culled (e.g. by a premature destructive finalize) but still
# have results in match history. Returns how many were re-registered and how
# many results were replayed.
#
# Clears _by_god and rebuilds from scratch (like refresh()), but re-registers
# league bots with their original league_ list_ids before replaying results.
# _apply_result then finds them by list_id and updates their records. This is
# idempotent: calling it multiple times produces the same ladder state.
# _apply_result finds existing bots by list_id or fingerprint and updates them,
# or creates new entries as needed. This preserves league_ list_ids.
func rebuild_league_records(results: Array[Dictionary]) -> Dictionary:
	_by_god.clear()
	_eliminated_bot_match_ids.clear()
	_add_community_bots()
	# Group results by list_id for the re-registration pass.
	var results_by_list: Dictionary = {}
	for result in results:
		var list_id := str(result.get("list_id", ""))
		if not list_id.is_empty():
			var bucket: Array = results_by_list.get(list_id, [])
			bucket.append(result)
			results_by_list[list_id] = bucket
	# Count league results.
	var league_result_count := 0
	for list_id in results_by_list.keys():
		if _is_league_bot_list_id(list_id):
			league_result_count += results_by_list[list_id].size()
	print("[Bot League Debug] rebuild_league_records: %d total results, %d with league list_ids" % [results.size(), league_result_count])
	# Single pass: apply all results via _apply_result. Historical list ids are
	# preserved by _apply_result's adopted_list_id logic, so league and normal
	# bots compete for ladder slots in chronological order.
	var re_registered := 0
	var applied := 0
	for result: Dictionary in results:
		_apply_result(result)
		applied += 1
	# Diagnostic: show what each league bot looks like after applying results.
	for pool: Dictionary in _by_god.values():
		for list: Dictionary in pool.get("lists", []):
			var lid := str(list.get("list_id", ""))
			if _is_league_bot_list_id(lid):
				print("[Bot League Debug] after rebuild: %s (%s) - %d-%d-%d, %d ★" % [
					str(list.get("deck_name", "")), lid,
					int(list.get("wins", 0)), int(list.get("losses", 0)), int(list.get("draws", 0)),
					int(list.get("stars", 0))])
	return {"success": true, "re_registered": re_registered, "replayed": applied, "league_result_count": league_result_count}

func _is_league_bot_list_id(list_id: String) -> bool:
	return str(list_id).begins_with("league_")

static func _played_matches(list: Dictionary) -> int:
	return int(list.get("wins", 0)) + int(list.get("losses", 0)) + int(list.get("draws", 0))

func _league_bot_summary(list: Dictionary) -> Dictionary:
	return {
		"deck_name": str(list.get("deck_name", "")),
		"list_id": str(list.get("list_id", "")),
		"wins": int(list.get("wins", 0)),
		"losses": int(list.get("losses", 0)),
		"draws": int(list.get("draws", 0)),
		"stars": int(list.get("stars", 0)),
		"matches": _played_matches(list),
	}

func get_league_status() -> Dictionary:
	# Reports only seeded league bots (list ids starting with "league_") and how
	# many matches each has played. Pre-existing ranked bots are not reported.
	var gods: Array = []
	var total_bots := 0
	var total_matches := 0
	print("[Bot League Debug] get_league_status: _by_god has %d gods" % _by_god.size())
	for god_name in _by_god.keys():
		var pool: Dictionary = _by_god[god_name]
		var all_lists = pool.get("lists", [])
		var all_ids_text := ""
		var first := true
		for list in all_lists:
			if not first:
				all_ids_text += ", "
			all_ids_text += str(list.get("list_id", ""))
			first = false
		print("[Bot League Debug]   %s: %d lists (%s)" % [god_name, all_lists.size(), all_ids_text])
		var league_bots: Array = []
		for list: Dictionary in pool.get("lists", []):
			if _is_league_bot_list_id(str(list.get("list_id", ""))):
				league_bots.append(_league_bot_summary(list))
		for list: Dictionary in pool.get("quarantined_lists", []):
			if _is_league_bot_list_id(str(list.get("list_id", ""))):
				league_bots.append(_league_bot_summary(list))
		league_bots.sort_custom(func(left, right): return _is_stronger_record(right, left))
		var god_matches := 0
		for bot in league_bots:
			god_matches += int(bot["matches"])
		total_bots += league_bots.size()
		total_matches += god_matches
		var best := {}
		if not league_bots.is_empty():
			best = league_bots[0]
		gods.append({
			"god_name": str(god_name),
			"league_bots": league_bots,
			"bot_count": league_bots.size(),
			"matches_played": god_matches,
			"best": best,
		})
	return {"league_mode": _league_mode, "gods": gods, "total_bots": total_bots, "total_matches": total_matches}

static func _is_stronger_record(first: Dictionary, second: Dictionary) -> bool:
	if int(first.get("stars", 0)) != int(second.get("stars", 0)):
		return int(first.get("stars", 0)) > int(second.get("stars", 0))
	var first_wins := maxi(0, int(first.get("wins", 0)))
	var second_wins := maxi(0, int(second.get("wins", 0)))
	var first_games := maxi(1, first_wins + maxi(0, int(first.get("losses", 0))))
	var second_games := maxi(1, second_wins + maxi(0, int(second.get("losses", 0))))
	var first_score := first_wins * second_games
	var second_score := second_wins * first_games
	if first_score != second_score:
		return first_score > second_score
	return str(first.get("deck_name", "")).nocasecmp_to(str(second.get("deck_name", ""))) < 0

func _summarize_list(list: Dictionary) -> Dictionary:
	return {
		"list_id": list["list_id"],
		"name": list["deck_name"],
		"owner_name": str(list.get("owner_name", "")),
		"is_community_bot": bool(list.get("is_community_bot", false)),
		"stars": list["stars"],
		"wins": list["wins"],
		"losses": list["losses"],
		"draws": list["draws"],
		"matchmaking_excluded": bool(list.get("excluded_from_matchmaking", false)),
		"season_1": list.get("season_1", {}).duplicate(),
	}

func get_deck_details(list_id: String, quarantined_only: bool = false) -> Dictionary:
	if list_id.is_empty():
		return {}
	for pool: Dictionary in _by_god.values():
		var challenger: Dictionary = pool["challenger"]
		if not quarantined_only and challenger.get("list_id", "") == list_id:
			return _deck_details(challenger)
		for list: Dictionary in pool["lists"]:
			if list["list_id"] == list_id and (not quarantined_only or _is_quarantined_list(pool, list_id)):
				return _deck_details(list)
		for list: Dictionary in pool.get("quarantined_lists", []):
			if list["list_id"] == list_id and (quarantined_only or bool(list.get("season_qualified", false))):
				return _deck_details(list)
		if quarantined_only:
			for list: Dictionary in pool.get("inactive_lists", []):
				if list["list_id"] == list_id and (_fixed_season_roster or bool(list.get("trial_eliminated", false))):
					return _deck_details(list)
	return {}

func _deck_details(list: Dictionary) -> Dictionary:
	return {
		"list_id": list["list_id"],
		"name": list["deck_name"],
		"deck_name": list["deck_name"],
		"owner_name": str(list.get("owner_name", "")),
		"god_name": list["god_name"],
		"wins": int(list.get("wins", 0)),
		"losses": int(list.get("losses", 0)),
		"draws": int(list.get("draws", 0)),
		"stars": int(list.get("stars", 0)),
		"win_streak": int(list.get("win_streak", 0)),
		"season_1": list.get("season_1", {}).duplicate(),
		"cards": list["cards"].duplicate(),
		"reinforcements": list["reinforcements"].duplicate(),
		"special_setup": list["special_setup"].duplicate(true),
	}

func select_deck(busy_list_ids: Dictionary, rng: RandomNumberGenerator, target_stars: int, force_quarantined: bool = false) -> Dictionary:
	var target_rank := RankedProgressionScript.summarize_bot_stars(target_stars)
	var target_league := int(target_rank["league"])
	if force_quarantined:
		# Pair against a quarantined bad bot only, preferring the target's
		# league band so the match is winnable but not trivial.
		return _select_quarantined_deck(busy_list_ids, rng, target_league)
	var available: Array = []
	for pool: Dictionary in _by_god.values():
		var challenger: Dictionary = pool["challenger"]
		var lists: Array = pool["lists"].duplicate()
		if not challenger.is_empty():
			lists.append(challenger)
		for list: Dictionary in lists:
			if not _is_available_for_matchmaking(pool, list) or busy_list_ids.has(list["list_id"]):
				continue
			available.append(list)
	return select_from_candidates(available, target_stars, rng)

## Shared league-band matchmaking rule for both the lobby matchmaker and a
## client choosing from its cached bot pack: opponents come from the target
## league and the leagues directly above and below it, falling back to the
## closest available league. Every candidate in the band is an equally likely
## pick, regardless of league. `target_stars` is a point total on the ladder
## and each candidate carries its own point total under "stars".
static func select_from_candidates(candidates: Array, target_stars: int, rng: RandomNumberGenerator) -> Dictionary:
	return _select_from_candidates_in_league(candidates, _league_for_stars(target_stars), rng)


static func _select_from_candidates_in_league(candidates: Array, target_league: int, rng: RandomNumberGenerator) -> Dictionary:
	var band_candidates: Array = []
	var candidates_by_gap: Dictionary = {}
	for candidate in candidates:
		if not candidate is Dictionary:
			continue
		var gap := absi(_league_for_stars(int((candidate as Dictionary).get("stars", 0))) - target_league)
		if gap <= MATCHMAKING_LEAGUE_TIER_WINDOW:
			band_candidates.append(candidate)
			continue
		var bucket: Array = candidates_by_gap.get(gap, [])
		bucket.append(candidate)
		candidates_by_gap[gap] = bucket
	var selected: Array = band_candidates
	if selected.is_empty() and not candidates_by_gap.is_empty():
		selected = candidates_by_gap[_closest_gap(candidates_by_gap)]
	if selected.is_empty():
		return {}
	return (selected[rng.randi_range(0, selected.size() - 1)] as Dictionary).duplicate(true)

## Every bot a human could be matched against right now: ladder lists that are
## neither quarantined, excluded, nor paused for a trial, plus the trial
## challenger. Summaries only; callers resolve a deck with get_deck_details().
func get_matchmaking_candidates() -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	for god_name in _by_god.keys():
		var pool: Dictionary = _by_god[god_name]
		var challenger: Dictionary = pool["challenger"]
		var lists: Array = pool["lists"].duplicate()
		if not challenger.is_empty():
			lists.append(challenger)
		for list: Dictionary in lists:
			if _is_available_for_matchmaking(pool, list):
				candidates.append(_summarize_list(list))
	return candidates

func _select_quarantined_deck(busy_list_ids: Dictionary, rng: RandomNumberGenerator, target_league: int) -> Dictionary:
	var available: Array = []
	for pool: Dictionary in _by_god.values():
		for list: Dictionary in pool.get("quarantined_lists", []):
			var list_id := str(list.get("list_id", ""))
			if bool(list.get("is_community_bot", false)) or bool(list.get("excluded_from_matchmaking", false)) \
					or busy_list_ids.has(list_id):
				continue
			available.append(list)
	return _select_from_candidates_in_league(available, target_league, rng)

func _is_quarantined_list(pool: Dictionary, list_id: String) -> bool:
	return list_id in pool.get("quarantined_ids", [])

func _is_available_for_matchmaking(pool: Dictionary, list: Dictionary) -> bool:
	var list_id: String = list["list_id"]
	# Saved pools use quarantined_id for the incumbent paused during a trial.
	var trial_incumbent: bool = not pool["challenger"].is_empty() and list_id == pool["quarantined_id"]
	return not trial_incumbent and not _is_quarantined_list(pool, list_id) \
		and not bool(list.get("excluded_from_matchmaking", false))

func _quarantine_release_due(list: Dictionary) -> bool:
	var games_played := _get_played_match_count(list)
	if games_played < QUARANTINE_RELEASE_MIN_GAMES:
		return false
	return QUARANTINE_RELEASE_WIN_RATE_DENOMINATOR * int(list["wins"]) \
		>= QUARANTINE_RELEASE_WIN_RATE_NUMERATOR * games_played

# A recovered bot can reclaim a free ladder slot. If the ladder is full,
# keep its record outside matchmaking.
func _maybe_release_quarantined(pool: Dictionary, list: Dictionary) -> void:
	var list_id := str(list.get("list_id", ""))
	if list_id.is_empty() or not _quarantine_release_due(list):
		return
	if not pool["challenger"].is_empty() and str(pool.get("quarantined_id", "")) == list_id:
		return
	_release_weak_matchmaking_list(pool, list)

func _release_weak_matchmaking_list(pool: Dictionary, list: Dictionary) -> void:
	var list_id := str(list["list_id"])
	var lists: Array = pool["lists"]
	_clear_quarantine_flags(pool, list_id)
	list.erase("trial_eliminated")
	for active: Dictionary in lists:
		if active["list_id"] == list_id:
			return
	if not list.get("excluded_from_matchmaking", false) and _eligible_incumbents(pool).size() < LISTS_PER_GOD:
		_audit_active_list(list)
		lists.append(list)
	else:
		_archive_list(pool, list)

func _clear_quarantine_flags(pool: Dictionary, list_id: String) -> void:
	var qids: Array = pool.get("quarantined_ids", [])
	qids.erase(list_id)
	pool["quarantined_ids"] = qids
	if str(pool.get("quarantined_id", "")) == list_id:
		pool["quarantined_id"] = ""
	var qlists: Array = pool.get("quarantined_lists", [])
	for index in range(qlists.size()):
		if str(qlists[index].get("list_id", "")) == list_id:
			qlists.remove_at(index)
			break
	pool["quarantined_lists"] = qlists
	_state_changed = true

func _find_list_by_id(pool: Dictionary, list_id: String) -> Dictionary:
	var challenger: Dictionary = pool.get("challenger", {})
	if not challenger.is_empty() and challenger.get("list_id", "") == list_id:
		return challenger
	for list: Dictionary in pool.get("lists", []):
		if list.get("list_id", "") == list_id:
			return list
	for list: Dictionary in pool.get("inactive_lists", []):
		if list.get("list_id", "") == list_id:
			return list
	return {}

## With a first-bot restriction, a single returned deck can face a fresh zero-star opponent.
## `allowed_list_ids`, when non-empty, restricts both bots in the pair.
func select_self_play_pair(
	busy_list_ids: Dictionary,
	rng: RandomNumberGenerator,
	first_list_ids: Dictionary = {},
	allowed_list_ids: Dictionary = {},
	require_pair: bool = false,
	ranked_god_names: Array[String] = []
) -> Array[Dictionary]:
	var available: Array[Dictionary] = []
	var eligible_first: Array[Dictionary] = []
	for pool: Dictionary in _by_god.values():
		var lists: Array = pool["lists"].duplicate()
		if not pool["challenger"].is_empty():
			lists.append(pool["challenger"])
		for list: Dictionary in lists:
			var list_id := str(list["list_id"])
			if _is_available_for_matchmaking(pool, list) \
					and not busy_list_ids.has(list_id) \
					and (allowed_list_ids.is_empty() or allowed_list_ids.has(list_id)):
				available.append(list)
				if first_list_ids.has(list_id):
					eligible_first.append(list)
	var restrict_first := not first_list_ids.is_empty()
	if restrict_first and eligible_first.is_empty():
		return []
	var pairs_by_gap: Dictionary = {}
	for i in available.size():
		var first := available[i]
		var first_id := str(first["list_id"])
		var first_eligible := first_list_ids.has(first_id)
		for j in range(i + 1, available.size()):
			var second := available[j]
			var second_id := str(second["list_id"])
			if not first_id.is_empty() and first_id == second_id:
				continue
			if restrict_first and not first_eligible and not first_list_ids.has(second_id):
				continue
			var gap := absi(_league_for_stars(int(first["stars"])) - _league_for_stars(int(second["stars"])))
			var pair := [first, second]
			_append_to_gap_bucket(pairs_by_gap, gap, pair)
	# Prefer pairs inside the league band, then the closest available gap.
	var selected_gaps: Array = []
	for gap in range(0, MATCHMAKING_LEAGUE_TIER_WINDOW + 1):
		if pairs_by_gap.has(gap):
			selected_gaps.append(gap)
	if selected_gaps.is_empty() and not pairs_by_gap.is_empty():
		selected_gaps.append(_closest_gap(pairs_by_gap))
	var candidates: Array = []
	for gap in selected_gaps:
		candidates.append_array(pairs_by_gap[gap])
	if candidates.is_empty():
		return []
	if rng.randf() < get_exploration_chance(ranked_god_names) and not require_pair \
			and (ranked_god_names.is_empty() or ranked_god_names.any(func(god: String) -> bool:
				return _can_admit_system_list(_by_god.get(god, {})))):
		if not restrict_first:
			return []
		var fresh_opponent_candidates := eligible_first.filter(func(list: Dictionary) -> bool:
			return can_self_play_pair(list, {})
		)
		if not fresh_opponent_candidates.is_empty():
			return [fresh_opponent_candidates[rng.randi_range(0, fresh_opponent_candidates.size() - 1)].duplicate(true)]
	var total_weight := 0.0
	var pair_weights: Array[float] = []
	for pair in candidates:
		var first_games := _get_played_match_count(pair[0])
		var second_games := _get_played_match_count(pair[1])
		var weight := 1.0 / sqrt(float((first_games + 1) * (second_games + 1)))
		pair_weights.append(weight)
		total_weight += weight
	var selection := rng.randf() * total_weight
	var selected_pair: Array = candidates.back()
	for index in range(candidates.size()):
		selection -= pair_weights[index]
		if selection <= 0.0:
			selected_pair = candidates[index]
			break
	var selected: Array[Dictionary] = []
	selected.assign(selected_pair.duplicate(true))
	if restrict_first and not first_list_ids.has(selected[0]["list_id"]):
		selected.reverse()
	elif (not restrict_first or first_list_ids.has(selected[1]["list_id"])) and rng.randi_range(0, 1) == 1:
		selected.reverse()
	return selected

func _append_to_gap_bucket(buckets: Dictionary, gap: int, pair: Array) -> void:
	var bucket: Array = buckets.get(gap, [])
	bucket.append(pair)
	buckets[gap] = bucket

static func _closest_gap(buckets: Dictionary) -> int:
	var closest_gap := -1
	for raw_gap in buckets.keys():
		var gap := int(raw_gap)
		if closest_gap < 0 or gap < closest_gap:
			closest_gap = gap
	return closest_gap

static func _league_for_stars(stars: int) -> int:
	return int(RankedProgressionScript.summarize_bot_stars(stars)["league"])

func _get_played_match_count(list: Dictionary) -> int:
	return int(list.get("wins", 0)) + int(list.get("losses", 0)) + int(list.get("draws", 0))

func get_exploration_chance(ranked_god_names: Array[String]) -> float:
	if ranked_god_names.is_empty():
		return EXPLORATION_CHANCE_UNTIL_FULL
	for god_name: String in ranked_god_names:
		if _eligible_incumbents(_by_god.get(god_name, {})).size() < LISTS_PER_GOD:
			return EXPLORATION_CHANCE_UNTIL_FULL
	return EXPLORATION_CHANCE

func rank_underrepresented_gods(god_names: Array[String], rng: RandomNumberGenerator, reserved: Dictionary = {}, include_open_trials: bool = false) -> Array[String]:
	var candidates: Array[Dictionary] = []
	for god_name in god_names:
		var pool: Dictionary = _by_god.get(god_name, {})
		var count := _eligible_incumbents(pool).size() + int(reserved.get(god_name, 0))
		if count >= LISTS_PER_GOD and (not include_open_trials or int(reserved.get(god_name, 0)) > 0 or not _can_start_trial(pool)):
			continue
		candidates.append({"name": god_name, "count": count, "tie": rng.randf()})
	candidates.sort_custom(func(first: Dictionary, second: Dictionary) -> bool:
		if int(first["count"]) != int(second["count"]):
			return int(first["count"]) < int(second["count"])
		return float(first["tie"]) < float(second["tie"])
	)
	var ranked: Array[String] = []
	for candidate in candidates:
		ranked.append(str(candidate["name"]))
	return ranked

static func can_self_play_pair(first: Dictionary, second: Dictionary) -> bool:
	if absi(_league_for_stars(int(first.get("stars", 0))) - _league_for_stars(int(second.get("stars", 0)))) > MATCHMAKING_LEAGUE_TIER_WINDOW:
		return false
	var first_id := str(first.get("list_id", ""))
	return first_id.is_empty() or first_id != str(second.get("list_id", ""))

static func display_god_name(god_name: String) -> String:
	return god_name.get_slice(",", 0)

func save_state(path: String, result_count: int = 0) -> bool:
	var data := {
		"by_god": _by_god,
		"eliminated": _eliminated_bot_match_ids,
		"replayed_match_count": _replayed_match_count,
		"last_replayed_id": _last_replayed_id,
		"result_count": result_count,
		"assigned_names_version": ASSIGNED_NAMES_VERSION,
		"star_rules_version": STAR_RULES_VERSION,
		"quarantine_rules_version": QUARANTINE_RULES_VERSION,
		"assigned_names": _assigned_names_by_deck,
	}
	# Machine-only state file: compact JSON roughly halves its size versus the
	# tab-indented default.
	var saved := JsonStoreScript.save_json(path, data, "RankedBotDeckPool", true)
	if saved:
		# The saved state and the replay cursor are written atomically together,
		# so a restart resumes from exactly the stars the file contains. Keep
		# them in one file if this ever changes format.
		_state_changed = false
	return saved

func load_state(path: String) -> bool:
	var loaded := JsonStoreScript.load_dictionary(path, {}, "RankedBotDeckPool")
	if loaded.is_empty() or not loaded.has("by_god"):
		return false
	_by_god = (loaded.get("by_god", {}) as Dictionary).duplicate(true)
	_eliminated_bot_match_ids = (loaded.get("eliminated", {}) as Dictionary).duplicate(true)
	_replayed_match_count = int(loaded.get("replayed_match_count", -1))
	_last_replayed_id = str(loaded.get("last_replayed_id", ""))
	_assigned_names_by_deck = (loaded.get("assigned_names", {}) as Dictionary).duplicate(true)
	# The loaded state matches the file on disk; only genuine repairs below
	# (or later refreshes/syncs) should mark state as needing a save.
	_state_changed = false
	for pool: Dictionary in _by_god.values():
		# Older checkpoints kept every surplus generated deck. Drop that queue
		# while keeping the checkpoint cursor and any registered community bots.
		for list: Dictionary in pool.get("pending", []):
			if bool(list.get("is_community_bot", false)) and _find_list_by_id(pool, list["list_id"]).is_empty():
				pool["lists"].append(list)
		if pool.erase("pending"):
			_state_changed = true
		_restore_legacy_holds(pool)
	if _fixed_season_roster:
		_rebalance_ladder()
		_repair_season_placeholder_names()
		return true
	if int(loaded.get("star_rules_version", 1)) < STAR_RULES_VERSION:
		# Records saved under older star math are replayed from the full
		# result history so the new rule applies retroactively.
		_replayed_match_count = -1
		_last_replayed_id = ""
	if int(loaded.get("assigned_names_version", 1)) < ASSIGNED_NAMES_VERSION:
		_migrate_saved_deck_names()
	_audit_active_lists()
	_trim_quarantined_lists()
	_rebalance_ladder()
	return true

# Season checkpoints predate some roster naming repairs. Restore the opening
# roster's name for a placeholder without replaying matches or changing IDs.
# This runs only when a checkpoint is loaded, not on each ladder refresh.
func _repair_season_placeholder_names() -> void:
	for god_name: String in _by_god:
		var pool: Dictionary = _by_god[god_name]
		var opening: Dictionary = _season_start.get(god_name, {})
		var entries: Array = (pool["lists"] as Array).duplicate()
		if not pool["challenger"].is_empty():
			entries.append(pool["challenger"])
		for held: Dictionary in pool["quarantined_lists"]:
			if bool(held.get("season_qualified", false)):
				entries.append(held)
		for deck: Dictionary in entries:
			if bool(deck.get("is_community_bot", false)) or not str(deck.get("owner_name", "")).strip_edges().is_empty() \
					or not _is_generic_bot_name(str(deck.get("deck_name", ""))):
				continue
			var original := _find_list_by_id(opening, str(deck["list_id"]))
			if original.is_empty():
				for held: Dictionary in opening.get("quarantined_lists", []):
					if held["list_id"] == deck["list_id"]:
						original = held
						break
			var original_name := str(original.get("deck_name", ""))
			var god := display_god_name(god_name)
			if original_name.trim_prefix(god + ": ") in NAME_POOLS.get(god, []):
				deck["deck_name"] = original_name
			else:
				_ensure_season_name(pool, deck)
			if not _is_generic_bot_name(str(deck["deck_name"])):
				_state_changed = true

# Restore holds created before quarantine was limited to trial eliminations.
func _restore_legacy_holds(pool: Dictionary) -> void:
	for held: Dictionary in (pool.get("quarantined_lists", []) as Array).duplicate():
		if bool(held.get("trial_eliminated", false)):
			continue
		var list_id: String = held["list_id"]
		_clear_quarantine_flags(pool, list_id)
		if not _find_list_by_id(pool, list_id).is_empty():
			continue
		if _fixed_season_roster and held.has("season_1") and not bool(held.get("season_qualified", false)):
			_archive_list(pool, held)
		elif not _admit_list(pool, held):
			_archive_list(pool, held)

# Older maps stored a single claim per list ID. The local deck snapshots
# still identify which deck carried each name, even if the shared claim differed.
func _migrate_saved_deck_names() -> void:
	_assigned_names_by_deck.clear()
	for side: Dictionary in _collect_identity_sides(self):
		var entry: Dictionary = side["entry"]
		var name_key := _name_key_for_fingerprint(str(entry.get("list_id", "")).strip_edges(), side["fingerprint"])
		var deck_name := str(entry.get("deck_name", "")).strip_edges()
		if not name_key.is_empty() and not _is_generic_bot_name(deck_name):
			_assigned_names_by_deck.get_or_add(name_key, deck_name)
	_state_changed = true

# Repairs ladder lists restored from saved state, which may have been written
# under older deck rules. Lists created during replay are audited at creation
# in _apply_result, so no refresh-path pass is needed. Quarantined bad bots and
# community submissions are intentionally left untouched.
func _audit_active_lists() -> void:
	if not _deck_auditor.is_valid():
		return
	for god_name in _by_god:
		var pool: Dictionary = _by_god[god_name]
		var active_lists: Array = (pool.get("lists", []) as Array).duplicate()
		var challenger: Dictionary = pool.get("challenger", {})
		if not challenger.is_empty():
			active_lists.append(challenger)
		for list in active_lists:
			_audit_active_list(list)

func _trim_quarantined_lists() -> void:
	for god_name in _by_god:
		var pool: Dictionary = _by_god[god_name]
		var qlists: Array = (pool.get("quarantined_lists", []) as Array).duplicate()
		if qlists.size() <= QUARANTINED_PER_GOD:
			continue
		var kept_ids := {}
		var kept: Array = []
		for i in range(mini(qlists.size(), QUARANTINED_PER_GOD)):
			kept.append(qlists[i])
			kept_ids[str(qlists[i].get("list_id", ""))] = true
		pool["quarantined_lists"] = kept
		var qids: Array = []
		for id in pool.get("quarantined_ids", []):
			if kept_ids.has(str(id)):
				qids.append(id)
		pool["quarantined_ids"] = qids
		if pool["challenger"].is_empty() and not kept_ids.has(str(pool.get("quarantined_id", ""))):
			pool["quarantined_id"] = ""
		_state_changed = true

func _audit_active_list(list: Dictionary) -> void:
	if not _deck_auditor.is_valid() or list.is_empty() or bool(list.get("is_community_bot", false)):
		return
	if not str(list.get("owner_name", "")).strip_edges().is_empty():
		return
	var audited: Dictionary = _deck_auditor.call({
		"list_id": str(list.get("list_id", "")),
		"deck_name": str(list.get("deck_name", "")),
		"god_name": str(list.get("god_name", "")),
		"cards": list.get("cards", {}).duplicate(true),
		"reinforcements": list.get("reinforcements", {}).duplicate(true),
		"special_setup": list.get("special_setup", {}).duplicate(true),
	})
	if audited.is_empty():
		return
	var previous_name_key := _deck_name_key(list)
	list["cards"] = (audited.get("cards", {}) as Dictionary).duplicate(true)
	list["reinforcements"] = (audited.get("reinforcements", {}) as Dictionary).duplicate(true)
	list["special_setup"] = (audited.get("special_setup", {}) as Dictionary).duplicate(true)
	list["fingerprint"] = _fingerprint(list)
	var name_key := _deck_name_key(list)
	if name_key != previous_name_key and _assigned_names_by_deck.has(previous_name_key):
		_assigned_names_by_deck.get_or_add(name_key, _assigned_names_by_deck[previous_name_key])
	_state_changed = true

func can_play_list(god_name: String, list_id: String) -> bool:
	if list_id.is_empty():
		return true
	var pool: Dictionary = _by_god.get(god_name, {})
	if pool.is_empty():
		return false
	var list := _find_list_by_id(pool, list_id)
	return not list.is_empty() and (list == pool["challenger"] or list in pool["lists"]) \
		and _is_available_for_matchmaking(pool, list)

func _apply_result(result: Dictionary) -> void:
	_apply_god_result(result)
	var pool: Dictionary = _by_god.get(result["god_name"], {})
	if not pool.is_empty():
		_rebalance_god_pool(pool, int(result.get("best_of", _best_of)))

func _apply_god_result(result: Dictionary) -> void:
	var god_name: String = result["god_name"]
	var list_id := str(result["list_id"]).strip_edges()
	if _is_inactive_community_bot(result, list_id):
		return
	var submission: Dictionary = _community_bots_by_id.get(list_id, {})
	var outcome: String = result["result"]
	var best_of := int(result.get("best_of", _best_of))
	# Losses to human players do not count toward bot evaluation: only self-play
	# results and wins against players shape records, stars, retirement, and
	# trials. Records are rebuilt by replaying history, so this applies
	# retroactively on the next full replay.
	if outcome == "loss" and not bool(result.get("is_self_play", false)):
		return
	var pool: Dictionary = _by_god.get_or_add(god_name, _new_god_pool())
	var lists: Array = pool["lists"]
	var challenger: Dictionary = pool["challenger"]
	if not list_id.is_empty():
		if not challenger.is_empty() and list_id == challenger["list_id"]:
			_update_record(challenger, outcome, best_of)
			return
		for list: Dictionary in lists:
			if list["list_id"] == list_id:
				# A bot is identified by its list_id, not its deck. If the deck
				# changed, update the fingerprint so future results still match.
				var new_fingerprint := _fingerprint(result)
				if list.get("fingerprint", "") != new_fingerprint:
					list["fingerprint"] = new_fingerprint
				_update_record(list, outcome, best_of)
				if list_id == pool["quarantined_id"] and not challenger.is_empty():
					return
				if _is_quarantined_list(pool, list_id):
					_maybe_release_quarantined(pool, list)
				return
		for held: Dictionary in pool.get("quarantined_lists", []):
			if held["list_id"] == list_id:
				# Retired bots keep playing quarantine matchmaking, so their
				# results still count toward earning a release.
				var held_fingerprint := _fingerprint(result)
				if held.get("fingerprint", "") != held_fingerprint:
					held["fingerprint"] = held_fingerprint
				_update_record(held, outcome, best_of)
				_maybe_release_quarantined(pool, held)
				return
		var inactive: Array = pool.get("inactive_lists", [])
		for archived: Dictionary in inactive:
			if archived["list_id"] == list_id:
				_update_record(archived, outcome, best_of)
				if not _fixed_season_roster and outcome == "win" and not archived.get("excluded_from_matchmaking", false) \
						and _eligible_incumbents(pool).size() < LISTS_PER_GOD and _quarantine_release_due(archived):
					_audit_active_list(archived)
					lists.append(archived)
					inactive.erase(archived)
				return
		if _fixed_season_roster:
			return
		if submission.is_empty() and _eliminated_bot_match_ids.has(str(result.get("match_id", ""))):
			# A match already in flight can finish after its list was retired.
			return
		# A community bot's first ladder result adopts its submitting bot id, so
		# later results and recent-match lookups resolve the same ladder entry.
	elif outcome != "win" and not bool(result.get("is_self_play", false)):
		return

	var audited_result := result.duplicate(true)
	if _deck_auditor.is_valid():
		var audited_deck: Dictionary = _deck_auditor.call({
			"list_id": str(result.get("match_id", "")),
			"deck_name": str(result.get("bot_name", "")),
			"god_name": god_name,
			"cards": result.get("cards", {}).duplicate(true),
			"reinforcements": result.get("reinforcements", {}).duplicate(true),
			"special_setup": result.get("special_setup", {}).duplicate(true),
		})
		if audited_deck.is_empty():
			return
		audited_result["cards"] = audited_deck.get("cards", {}).duplicate(true)
		audited_result["reinforcements"] = audited_deck.get("reinforcements", {}).duplicate(true)
		audited_result["special_setup"] = audited_deck.get("special_setup", {}).duplicate(true)
	var bot_name := str(result.get("bot_name", "")).strip_edges()
	var fingerprint := _fingerprint(audited_result)
	# Only anonymous generated decks can be identified by composition.
	if list_id.is_empty():
		for list: Dictionary in lists:
			if not bool(list.get("is_community_bot", false)) and list.get("fingerprint", "") == fingerprint:
				_update_record(list, outcome, best_of)
				return
		if not bool(challenger.get("is_community_bot", false)) and challenger.get("fingerprint", "") == fingerprint:
			_update_record(challenger, outcome, best_of)
			return
		for location in ["quarantined_lists", "inactive_lists"]:
			for entry: Dictionary in pool.get(location, []):
				if _is_anonymous_entry(entry) and entry.get("fingerprint", "") == fingerprint:
					_update_record(entry, outcome, best_of)
					if location == "quarantined_lists":
						_maybe_release_quarantined(pool, entry)
					return

	if submission.is_empty() and not _can_admit_system_list(pool):
		return
	var self_play_name := ""
	# Self-play results and historical ladder results carry the bot's original
	# display name; preserve it instead of replacing it with an autofill name.
	if (bool(result.get("is_self_play", false)) or not list_id.is_empty()) and not bot_name.is_empty():
		self_play_name = bot_name
		if not self_play_name.begins_with("%s: " % display_god_name(god_name)):
			self_play_name = "%s: %s" % [display_god_name(god_name), self_play_name]
	var adopted_list_id := str(result["match_id"])
	if not list_id.is_empty():
		# Preserve the bot's original ladder id (e.g. volunteer/league list ids)
		# so later results resolve to the same entry instead of creating a new bot.
		adopted_list_id = list_id
	var initial_deck_name := "%s: Challenger" % display_god_name(god_name)
	var name_key := _name_key_for_fingerprint(adopted_list_id, _deck_name_fingerprint(audited_result))
	if _assigned_names_by_deck.has(name_key):
		initial_deck_name = str(_assigned_names_by_deck[name_key])
	elif not _is_generic_bot_name(self_play_name):
		initial_deck_name = self_play_name
	elif not _is_generic_bot_name(bot_name):
		initial_deck_name = "%s: %s" % [display_god_name(god_name), bot_name] if not bot_name.begins_with("%s: " % display_god_name(god_name)) else bot_name

	var new_list := {
		"list_id": adopted_list_id,
		"fingerprint": fingerprint,
		"god_name": god_name,
		"deck_name": initial_deck_name,
		"cards": audited_result["cards"],
		"reinforcements": audited_result["reinforcements"],
		"special_setup": audited_result["special_setup"],
		"wins": 0,
		"losses": 0,
		"draws": 0,
		"stars": 0,
		"win_streak": 0,
		"self_play_name": self_play_name,
		"owner_name": "",
	}
	if not submission.is_empty():
		_apply_community_metadata(new_list, submission)
	elif not _is_generic_bot_name(initial_deck_name) and not name_key.is_empty():
		_assigned_names_by_deck[name_key] = initial_deck_name
	_update_record(new_list, outcome, best_of)
	_admit_list(pool, new_list)

func _admit_list(pool: Dictionary, list: Dictionary) -> bool:
	if not bool(list.get("is_community_bot", false)) and _eligible_incumbents(pool).size() >= LISTS_PER_GOD:
		if bool(list.get("excluded_from_matchmaking", false)) or not _can_start_trial(pool):
			return false
		_name_list(list, pool["lists"])
		pool["challenger"] = list
	else:
		_name_list(list, pool["lists"])
		pool["lists"].append(list)
	return true

func _can_start_trial(pool: Dictionary) -> bool:
	return not _league_mode and (pool.get("challenger", {}) as Dictionary).is_empty() \
		and not (pool.get("lists", []) as Array).any(func(list: Dictionary) -> bool: return bool(list.get("league_list", false))) \
		and _qualified_incumbents(pool).size() >= LISTS_PER_GOD

func _can_admit_system_list(pool: Dictionary) -> bool:
	return _eligible_incumbents(pool).size() < LISTS_PER_GOD or _can_start_trial(pool)

func _eligible_incumbents(pool: Dictionary) -> Array:
	return (pool.get("lists", []) as Array).filter(func(list: Dictionary) -> bool:
		return not bool(list.get("is_community_bot", false)) \
			and not bool(list.get("excluded_from_matchmaking", false)) \
			and not _is_quarantined_list(pool, list["list_id"])
	)

func _qualified_incumbents(pool: Dictionary) -> Array:
	return _eligible_incumbents(pool).filter(func(list: Dictionary) -> bool:
		return _get_played_match_count(list) >= INCUMBENT_MIN_GAMES
	)

func _rebalance_ladder() -> void:
	for pool: Dictionary in _by_god.values():
		_rebalance_god_pool(pool, _best_of)

func _rebalance_god_pool(pool: Dictionary, best_of: int) -> void:
	var lists: Array = pool["lists"]
	if _league_mode or lists.any(func(list: Dictionary) -> bool: return bool(list.get("league_list", false))):
		return
	var challenger: Dictionary = pool["challenger"]
	var qualified := _qualified_incumbents(pool)
	if qualified.size() < LISTS_PER_GOD:
		if not challenger.is_empty():
			_clear_trial(pool)
			if not _admit_list(pool, challenger):
				_archive_list(pool, challenger)
		return

	var system_list_count := lists.filter(func(list: Dictionary) -> bool:
		return not bool(list.get("is_community_bot", false))
	).size()
	if system_list_count == LISTS_PER_GOD and challenger.is_empty():
		return
	qualified.sort_custom(_is_higher_ranked)
	var incumbents := qualified.slice(0, LISTS_PER_GOD)
	for list: Dictionary in lists.duplicate():
		if bool(list.get("is_community_bot", false)) or list in incumbents:
			continue
		lists.erase(list)
		# Weak matchmaking can already have its own copy of this record.
		if list["list_id"] not in pool["quarantined_ids"]:
			_archive_list(pool, list)
		_state_changed = true
	if challenger.is_empty():
		return
	if bool(challenger.get("excluded_from_matchmaking", false)):
		_clear_trial(pool)
		_archive_list(pool, challenger)
		return
	var weakest: Dictionary = incumbents.back()
	var target := _get_played_match_count(weakest)
	if pool["quarantined_id"] != weakest["list_id"] or int(challenger.get("trial_target_games", 0)) != target:
		pool["quarantined_id"] = weakest["list_id"]
		challenger["trial_target_games"] = target
		_state_changed = true
	var remaining := target - _get_played_match_count(challenger)
	if remaining > 0 and _can_reach_incumbent(challenger, weakest, remaining, best_of):
		return
	if remaining <= 0 and _compare_trial_records(challenger, weakest) > 0:
		_retire_list(pool, weakest)
		lists.append(challenger)
	else:
		_hold_retired_list(pool, challenger)
	_clear_trial(pool)

func _clear_trial(pool: Dictionary) -> void:
	pool["challenger"].erase("trial_target_games")
	pool["challenger"] = {}
	pool["quarantined_id"] = ""
	_state_changed = true

func _can_reach_incumbent(challenger: Dictionary, incumbent: Dictionary, remaining: int, best_of: int) -> bool:
	# Both records would cover the same number of games. Draws count as half a win.
	var best_score := 2 * (int(challenger["wins"]) + remaining) + int(challenger["draws"])
	var target_score := 2 * int(incumbent["wins"]) + int(incumbent["draws"])
	if best_score != target_score:
		return best_score > target_score
	var best_record := challenger.duplicate()
	for game in range(remaining):
		_update_record(best_record, "win", best_of)
	return int(best_record["stars"]) >= int(incumbent["stars"])

func _update_record(list: Dictionary, outcome: String, best_of: int = 1) -> void:
	# Records are rebuilt by replaying the full stored result history in finish
	# order, so rule changes here apply retroactively on the next full replay.
	RankedProgressionScript.apply_bot_result(
		list, outcome, RankedProgressionScript.star_multiplier_for_format(best_of))

## Bots eliminated by a trial can earn their way back through weak matchmaking.
func _hold_retired_list(pool: Dictionary, list: Dictionary) -> void:
	var list_id := str(list.get("list_id", ""))
	if list_id.is_empty():
		return
	list["trial_eliminated"] = true
	var qlists: Array = pool.get("quarantined_lists", []).duplicate()
	# Keep only the configured number of quarantined bots per god; archive the
	# rest instead of holding them in weak matchmaking.
	if qlists.size() >= QUARANTINED_PER_GOD and not qlists.any(func(held): return str(held.get("list_id", "")) == list_id):
		_archive_list(pool, list)
		return
	var qids: Array = pool.get("quarantined_ids", []).duplicate()
	if not (list_id in qids):
		qids.append(list_id)
		pool["quarantined_ids"] = qids
	var already_held := false
	for held in qlists:
		if str(held.get("list_id", "")) == list_id:
			already_held = true
			break
	if not already_held:
		var held := list.duplicate(true)
		held.erase("trial_target_games")
		qlists.append(held)
		pool["quarantined_lists"] = qlists

func _archive_list(pool: Dictionary, list: Dictionary) -> void:
	var inactive: Array = pool.get_or_add("inactive_lists", [])
	inactive.append(list)

func _retire_list(pool: Dictionary, list: Dictionary) -> void:
	_hold_retired_list(pool, list)
	pool["lists"].erase(list)

func _is_higher_ranked(first: Dictionary, second: Dictionary) -> bool:
	if int(first["stars"]) != int(second["stars"]):
		return int(first["stars"]) > int(second["stars"])
	var first_wins := maxi(0, int(first["wins"]))
	var second_wins := maxi(0, int(second["wins"]))
	var first_games := maxi(1, first_wins + maxi(0, int(first["losses"])))
	var second_games := maxi(1, second_wins + maxi(0, int(second["losses"])))
	var first_record_score := first_wins * second_games
	var second_record_score := second_wins * first_games
	if first_record_score != second_record_score:
		return first_record_score > second_record_score
	return str(first["deck_name"]).nocasecmp_to(str(second["deck_name"])) < 0

func _compare_trial_records(first: Dictionary, second: Dictionary) -> int:
	var first_played := maxi(1, _get_played_match_count(first))
	var second_played := maxi(1, _get_played_match_count(second))
	var first_score := (2 * maxi(0, int(first["wins"])) + maxi(0, int(first["draws"]))) * second_played
	var second_score := (2 * maxi(0, int(second["wins"])) + maxi(0, int(second["draws"]))) * first_played
	if first_score != second_score:
		return signi(first_score - second_score)
	return signi(int(first["stars"]) - int(second["stars"]))

func _fingerprint(deck: Dictionary) -> String:
	return JSON.stringify([deck["cards"], deck["reinforcements"], deck["special_setup"]]).sha256_text()

func _name_list(list: Dictionary, other_lists: Array) -> void:
	if bool(list.get("is_community_bot", false)):
		return
	if _fixed_season_roster:
		_ensure_season_name(_by_god[list["god_name"]], list)
		return
	var name_key := _deck_name_key(list)
	if not name_key.is_empty() and _assigned_names_by_deck.has(name_key):
		var assigned := str(_assigned_names_by_deck[name_key]).strip_edges()
		if not _is_generic_bot_name(assigned):
			list["deck_name"] = assigned
			return

	var used_names := {}
	for name_val in _assigned_names_by_deck.values():
		var n_str := str(name_val).strip_edges().to_lower()
		if not n_str.is_empty():
			used_names[n_str] = true
	for other: Dictionary in other_lists:
		var other_name := str(other.get("deck_name", "")).strip_edges().to_lower()
		if not other_name.is_empty():
			used_names[other_name] = true

	var current_name := str(list.get("deck_name", "")).strip_edges()
	var self_play_name := str(list.get("self_play_name", "")).strip_edges()
	var owner_name := str(list.get("owner_name", "")).strip_edges()

	# Community bots keep their author name unconditionally
	if not owner_name.is_empty():
		var author_name := current_name if not _is_generic_bot_name(current_name) else self_play_name
		if not _is_generic_bot_name(author_name):
			list["deck_name"] = author_name
			if not name_key.is_empty():
				_assigned_names_by_deck[name_key] = author_name
			return

	# Established non-generic name that doesn't collide
	if not _is_generic_bot_name(current_name) and not used_names.has(current_name.to_lower()):
		if not name_key.is_empty():
			_assigned_names_by_deck[name_key] = current_name
		return

	# Non-generic self_play_name that doesn't collide
	if not _is_generic_bot_name(self_play_name) and not used_names.has(self_play_name.to_lower()):
		list["deck_name"] = self_play_name
		if not name_key.is_empty():
			_assigned_names_by_deck[name_key] = self_play_name
		return

	# Transition from Challenger to a new permanent unique name
	var god := display_god_name(str(list.get("god_name", "")))
	var chosen_name := _make_unique_bot_name(god, list, used_names)
	list["deck_name"] = chosen_name
	if not name_key.is_empty():
		_assigned_names_by_deck[name_key] = chosen_name

## Cross-format bot identity reconciliation. Bo1 and Bo3 replay separate result
## streams, so left alone each ladder mints its own identities and one display
## name can mean two different decks across formats. Reconciling with the other
## format's pool makes one bot identity (deck content plus display name) mean
## the same thing on both ladders:
## - Entries are matched by list id and deck fingerprint. Anonymous generated
##   decks can also match by fingerprint across different list ids.
## - Each identity resolves one display name; when two identities claim the
##   same name, the secondary-format origin is renamed, never the primary one.
## - An identity that exists on only one ladder is mirrored onto the other
##   with a zeroed record, subject to the receiving format's roster capacity.
## Records, stars, quarantine, challenger trials, and retirement stay fully
## per-format: matching never copies or resets them, and mirrors start empty.
func sync_shared_identities(other, self_is_primary: bool) -> Dictionary:
	if other == null or other == self:
		return {}
	var primary = self if self_is_primary else other
	var secondary = other if self_is_primary else self
	var sides: Array = []
	sides.append_array(_collect_identity_sides(primary))
	sides.append_array(_collect_identity_sides(secondary))
	if sides.is_empty():
		return {}
	# Phase 1: bucket every entry by its identity key.
	var buckets := {}
	for side: Dictionary in sides:
		var key := _name_key_for_fingerprint(str(side["entry"].get("list_id", "")).strip_edges(), side["fingerprint"], true)
		if not buckets.has(key):
			buckets[key] = []
		(buckets[key] as Array).append(side)
	# Phase 2: merge anonymous buckets that share a fingerprint across pools,
	# so the same deck minted under two format-local ids becomes one identity.
	# Same-pool twins stay separate: they are distinct roster entries there.
	var anonymous_keys_by_pool := {primary: {}, secondary: {}}
	for key in buckets:
		var group: Array = buckets[key]
		var anchor: Dictionary = group[0]
		if group.back()["pool"] == anchor["pool"] and _is_anonymous_entry(anchor["entry"]):
			var keys: Array = anonymous_keys_by_pool[anchor["pool"]].get_or_add(anchor["fingerprint"], [])
			keys.append(key)
	var identities: Array = []
	var merged_keys := {}
	for raw_key in buckets.keys():
		var key := str(raw_key)
		if merged_keys.has(key):
			continue
		merged_keys[key] = true
		var group: Array = buckets[key]
		var anchor: Dictionary = group[0]
		var anchor_entry: Dictionary = anchor["entry"]
		var anchor_fp := str(anchor["fingerprint"])
		if group.back()["pool"] == anchor["pool"] and _is_anonymous_entry(anchor_entry):
			var other_pool = secondary if anchor["pool"] == primary else primary
			# The index retains bucket insertion order, including for twins.
			for other_key: String in anonymous_keys_by_pool[other_pool].get(anchor_fp, []):
				if merged_keys.has(other_key):
					continue
				group.append_array(buckets[other_key])
				merged_keys[other_key] = true
				break
		var identity := {"god_name": str(anchor["god_name"]), "entries": group, "name_keys": {}, "has_owner": false}
		for side: Dictionary in group:
			var entry: Dictionary = side["entry"]
			var name_key := _name_key_for_fingerprint(str(entry.get("list_id", "")).strip_edges(), side["fingerprint"])
			if not name_key.is_empty():
				identity["name_keys"][name_key] = true
			if not str(entry.get("owner_name", "")).strip_edges().is_empty():
				identity["has_owner"] = true
		identities.append(identity)
	# Phase 3: resolve one display name per identity, primary claims first.
	var resolved_names: Array = []
	var name_origins: Array = []
	var placeholders_to_name: Array[int] = []
	for identity in identities:
		var resolved := ""
		var origin := ""
		if bool(identity["has_owner"]):
			# Community submissions keep their author-chosen name verbatim.
			var owner_entry: Dictionary = _first_entry_on_side(identity, primary)
			if owner_entry.is_empty():
				owner_entry = _first_entry_on_side(identity, secondary)
			resolved = str(owner_entry.get("deck_name", ""))
			origin = "owner"
		else:
			for side_info in [["primary", primary], ["secondary", secondary]]:
				var claim := _identity_side_name_claim(identity, side_info[1])
				if not claim.is_empty():
					resolved = claim
					origin = str(side_info[0])
					break
		if origin.is_empty():
			# A placeholder is not a permanent name. Defer naming active bots
			# until both formats' established names have been reserved. Archived
			# anonymous decks need no new name until they return to the ladder.
			var fallback: Dictionary = _first_entry_on_side(identity, primary)
			if fallback.is_empty():
				fallback = _first_entry_on_side(identity, secondary)
			resolved = str(fallback.get("deck_name", ""))
			origin = "primary"
			if _is_generic_bot_name(resolved) and (identity["entries"] as Array).any(
					func(side: Dictionary) -> bool: return side["location"] in ["lists", "challenger"]):
				placeholders_to_name.append(resolved_names.size())
				resolved = ""
		resolved_names.append(resolved)
		name_origins.append(origin)
	# Phase 4: settle name collisions. Owner submissions are never renamed;
	# every other conflict yields to the primary-format identity.
	var by_name := {}
	for index in range(identities.size()):
		var name_key := str(resolved_names[index]).strip_edges().to_lower()
		if name_key.is_empty():
			continue
		if not by_name.has(name_key):
			by_name[name_key] = []
		(by_name[name_key] as Array).append(index)
	var used_names := {}
	for index in range(identities.size()):
		var used_key := str(resolved_names[index]).strip_edges().to_lower()
		if not used_key.is_empty():
			used_names[used_key] = true
	var renamed := 0
	for raw_name_key in by_name.keys():
		var colliding: Array = by_name[raw_name_key]
		if colliding.size() < 2:
			continue
		colliding.sort_custom(func(first, second) -> bool:
			var first_priority := _identity_conflict_priority(identities[first], str(name_origins[first]))
			var second_priority := _identity_conflict_priority(identities[second], str(name_origins[second]))
			if first_priority != second_priority:
				return first_priority > second_priority
			return int(first) < int(second))
		for rank in range(1, colliding.size()):
			var index: int = colliding[rank]
			if str(name_origins[index]) == "owner" or bool(identities[index]["has_owner"]):
				continue
			var god := display_god_name(str(identities[index]["god_name"]))
			var renamed_value := _make_unique_bot_name(god, _first_entry_of(identities[index]), used_names)
			resolved_names[index] = renamed_value
			used_names[renamed_value.to_lower()] = true
			renamed += 1
	for index in placeholders_to_name:
		var identity: Dictionary = identities[index]
		var god := display_god_name(str(identity["god_name"]))
		var name := _make_unique_bot_name(god, _first_entry_of(identity), used_names)
		resolved_names[index] = name
		used_names[name.to_lower()] = true
		renamed += 1
	# Phase 5: write the resolved names into both pools' entries and assigned
	# name maps. One shared map keeps future replays, naming passes, and the
	# two ladders in agreement about which name belongs to which identity.
	for index in range(identities.size()):
		var identity: Dictionary = identities[index]
		var resolved := str(resolved_names[index]).strip_edges()
		if resolved.is_empty():
			continue
		for side: Dictionary in identity["entries"]:
			var entry: Dictionary = side["entry"]
			if str(entry.get("deck_name", "")) != resolved:
				entry["deck_name"] = resolved
				side["pool"]._state_changed = true
		for name_key: String in identity["name_keys"]:
			for pool in [self, other]:
				if str(pool._assigned_names_by_deck.get(name_key, "")) != resolved:
					pool._assigned_names_by_deck[name_key] = resolved
					pool._state_changed = true
	# Phase 6: mirror ladder identities the other format has never seen, with a
	# zeroed record. Quarantined holds and active trials
	# are not mirrored: those states belong to each format's own lifecycle.
	var mirrored := 0
	for index in range(identities.size()):
		var identity: Dictionary = identities[index]
		var resolved := str(resolved_names[index]).strip_edges()
		var primary_ladder: Dictionary = _first_ladder_entry_on_side(identity, primary)
		if not primary_ladder.is_empty() and _side_has_no_entries(identity, secondary) \
				and _mirror_ladder_entry(secondary, primary_ladder, resolved):
			mirrored += 1
		var secondary_ladder: Dictionary = _first_ladder_entry_on_side(identity, secondary)
		if not secondary_ladder.is_empty() and _side_has_no_entries(identity, primary) \
				and _mirror_ladder_entry(primary, secondary_ladder, resolved):
			mirrored += 1
	return {"mirrored": mirrored, "renamed": renamed}

func _collect_identity_sides(pool) -> Array:
	var sides: Array = []
	for god_name in pool._by_god.keys():
		var god_pool: Dictionary = pool._by_god[god_name]
		for location in ["lists", "pending", "quarantined_lists", "inactive_lists"]:
			for entry: Dictionary in god_pool.get(location, []):
				sides.append({"pool": pool, "god_name": str(god_name), "location": location, "entry": entry, "fingerprint": _deck_name_fingerprint(entry)})
		var challenger: Dictionary = god_pool.get("challenger", {})
		if not challenger.is_empty():
			sides.append({"pool": pool, "god_name": str(god_name), "location": "challenger", "entry": challenger, "fingerprint": _deck_name_fingerprint(challenger)})
	return sides

# Match results can update a list's stored fingerprint independently of its
# cards. Name claims always follow the deck contents held by the pool.
func _deck_name_key(entry: Dictionary) -> String:
	return _name_key_for_fingerprint(str(entry.get("list_id", "")).strip_edges(), _deck_name_fingerprint(entry))

func _deck_name_fingerprint(deck: Dictionary) -> String:
	# JSON loads card counts as floats, while deck validation produces ints.
	var cards := {}
	var reinforcements := {}
	for card_name in deck["cards"]:
		cards[card_name] = int(deck["cards"][card_name])
	for card_name in deck["reinforcements"]:
		reinforcements[card_name] = int(deck["reinforcements"][card_name])
	return JSON.stringify([cards, reinforcements, deck["special_setup"]]).sha256_text()

func _name_key_for_fingerprint(list_id: String, fingerprint: String, include_anonymous: bool = false) -> String:
	if list_id.is_empty() and not include_anonymous:
		return ""
	return "%s%s|%s" % [DECK_NAME_KEY_PREFIX, list_id, fingerprint]

func _is_league_entry(entry: Dictionary) -> bool:
	return bool(entry.get("league_list", false)) or str(entry.get("list_id", "")).begins_with("league_")

func _is_anonymous_entry(entry: Dictionary) -> bool:
	return not _is_league_entry(entry) \
			and str(entry.get("owner_name", "")).strip_edges().is_empty() \
			and not bool(entry.get("is_community_bot", false))

func _identity_side_name_claim(identity: Dictionary, pool) -> String:
	var name_keys: Array = (identity["name_keys"] as Dictionary).keys()
	name_keys.sort()
	for name_key: String in name_keys:
		var candidate := str(pool._assigned_names_by_deck.get(name_key, "")).strip_edges()
		if _is_valid_name_claim(candidate, str(identity["god_name"])):
			return candidate
	var entry: Dictionary = _first_entry_on_side(identity, pool)
	if not entry.is_empty():
		var candidate := str(entry.get("deck_name", "")).strip_edges()
		if _is_valid_name_claim(candidate, str(identity["god_name"])):
			return candidate
	return ""

func _is_valid_name_claim(name: String, god_name: String) -> bool:
	if name.is_empty() or _is_generic_bot_name(name):
		return false
	return not _is_numbered_fallback_name(name, display_god_name(god_name))

func _identity_conflict_priority(identity: Dictionary, origin: String) -> int:
	if origin == "owner" or bool(identity.get("has_owner", false)):
		return 2
	return 1 if origin == "primary" else 0

func _first_entry_of(identity: Dictionary) -> Dictionary:
	var entries: Array = identity["entries"]
	if entries.is_empty():
		return {}
	return entries[0]["entry"]

func _first_entry_on_side(identity: Dictionary, pool) -> Dictionary:
	var location_rank := {"lists": 0, "challenger": 1, "pending": 2, "quarantined_lists": 3, "inactive_lists": 4}
	var best: Dictionary = {}
	var best_rank := 99
	for side: Dictionary in identity["entries"]:
		if side["pool"] != pool:
			continue
		var rank := int(location_rank.get(str(side["location"]), 9))
		if rank < best_rank:
			best_rank = rank
			best = side["entry"]
	return best

func _first_ladder_entry_on_side(identity: Dictionary, pool) -> Dictionary:
	for side: Dictionary in identity["entries"]:
		if side["pool"] == pool and str(side["location"]) == "lists":
			return side["entry"]
	return {}

func _side_has_no_entries(identity: Dictionary, pool) -> bool:
	for side: Dictionary in identity["entries"]:
		if side["pool"] == pool:
			return false
	return true

func _new_god_pool() -> Dictionary:
	return {"lists": [], "challenger": {}, "quarantined_id": "", "quarantined_ids": [], "quarantined_lists": [], "inactive_lists": []}

func _mirror_ladder_entry(target, source_entry: Dictionary, deck_name: String) -> bool:
	var list_id := str(source_entry.get("list_id", "")).strip_edges()
	if list_id.is_empty():
		return false
	var god_name := str(source_entry.get("god_name", "")).strip_edges()
	if god_name.is_empty():
		return false
	# Deck lookup is format-wide, so an ID already in use cannot be mirrored,
	# even if the other deck belongs to a different god.
	for god_pool: Dictionary in target._by_god.values():
		if not _find_list_by_id(god_pool, list_id).is_empty():
			return false
		for held: Dictionary in god_pool.get("quarantined_lists", []):
			if str(held.get("list_id", "")) == list_id:
				return false
	var target_pool: Dictionary = target._by_god.get_or_add(god_name, _new_god_pool())
	if not bool(source_entry.get("is_community_bot", false)) and target._eligible_incumbents(target_pool).size() >= LISTS_PER_GOD:
		return false
	if _is_anonymous_entry(source_entry):
		var fingerprint := _deck_name_fingerprint(source_entry)
		for location in ["lists", "quarantined_lists", "inactive_lists"]:
			for held: Dictionary in target_pool.get(location, []):
				if _is_anonymous_entry(held) and _deck_name_fingerprint(held) == fingerprint:
					return false
	var mirrored := {
		"list_id": list_id,
		"fingerprint": _fingerprint(source_entry),
		"god_name": god_name,
		"deck_name": deck_name,
		"cards": (source_entry.get("cards", {}) as Dictionary).duplicate(true),
		"reinforcements": (source_entry.get("reinforcements", {}) as Dictionary).duplicate(true),
		"special_setup": (source_entry.get("special_setup", {}) as Dictionary).duplicate(true),
		"wins": 0,
		"losses": 0,
		"draws": 0,
		"stars": 0,
		"win_streak": 0,
		"self_play_name": str(source_entry.get("self_play_name", "")),
		"owner_name": str(source_entry.get("owner_name", "")).strip_edges(),
	}
	if bool(source_entry.get("is_community_bot", false)):
		mirrored["is_community_bot"] = true
	if bool(source_entry.get("excluded_from_matchmaking", false)):
		mirrored["excluded_from_matchmaking"] = true
	target._admit_list(target_pool, mirrored)
	target._rebalance_god_pool(target_pool, target._best_of)
	target._state_changed = true
	return true
