extends RefCounted

const LEAGUES := ["Iron", "Bronze", "Silver", "Gold", "Diamond", "Ascendant", "Divine"]
const STARS_PER_DIVISION := 3
const DIVISIONS := ["V", "IV", "III", "II", "I"]
const IRON_DIVISIONS := ["III", "II", "I"]
const FIRST_LEAGUE_WITH_STAR_LOSS := 2
const FIRST_LEAGUE_WITHOUT_STREAK_BONUS := 4
const WIN_STREAK_BONUS_THRESHOLD := 3
const BO3_STAR_MULTIPLIER := 2
const DIVINE := 6
const FIRST_SEASON := 1
const SECOND_SEASON := 2

static func season_for_time(unix_time: float) -> int:
	var date := Time.get_datetime_dict_from_unix_time(int(unix_time))
	return int(date["year"]) * 12 + int(date["month"]) - 1

static func season_starting_points(previous_points: int) -> int:
	return _league_start(2) if previous_points >= _league_start(3) else 0

static func season_record(points: int, record: Dictionary) -> Dictionary:
	var rank := _rank_at(points)
	return {
		"rank_name": rank["name"], "league": rank["league"], "points": points,
		"wins": int(record.get("wins", 0)), "losses": int(record.get("losses", 0)),
		"draws": int(record.get("draws", 0)),
	}

static func advance_to_season(progress: Dictionary, season: int) -> void:
	if progress.is_empty():
		progress.merge({
			"season": season,
			"points": 0,
			"peak_points": 0,
			"win_streak": 0,
			"matches": 0,
			"last_delta": 0,
		}, true)
		return
	if int(progress["season"]) == FIRST_SEASON and season == SECOND_SEASON:
		var points := int(progress["points"])
		var previous := season_record(points, progress)
		var starting_points := season_starting_points(points)
		progress.merge({
			"season_1": previous, "points": starting_points, "peak_points": starting_points,
			"wins": 0, "losses": 0, "draws": 0, "win_streak": 0, "matches": 0, "last_delta": 0,
		}, true)
	progress["season"] = season

static func apply_result(progress: Dictionary, result: String, season: int, star_multiplier: int = 1) -> void:
	advance_to_season(progress, season)
	var previous_points: int = progress["points"]
	var current_rank := _rank_at(previous_points)
	var points := previous_points
	var streak: int = progress["win_streak"]
	var multiplier := maxi(1, star_multiplier)
	match result:
		"win":
			progress["wins"] = int(progress.get("wins", 0)) + 1
			streak += 1
			points += win_bonus_stars(streak, previous_points) * multiplier
		"loss":
			progress["losses"] = int(progress.get("losses", 0)) + 1
			streak = 0
			points = maxi(points - multiplier, int(current_rank["floor_points"]))
		"draw":
			progress["draws"] = int(progress.get("draws", 0)) + 1
			streak = 0
		_:
			return
	progress["points"] = points
	progress["peak_points"] = maxi(points, int(progress["peak_points"]))
	progress["win_streak"] = streak
	progress["matches"] = int(progress["matches"]) + 1
	progress["last_delta"] = points - previous_points

# Stars earned by a win whose streak (including this win) is `streak_including_win`,
# scored at the pre-win point total. Shared by the human ladder and bot records.
static func win_bonus_stars(streak_including_win: int, current_points: int) -> int:
	var bonus := 1
	if streak_including_win >= WIN_STREAK_BONUS_THRESHOLD \
			and int(_rank_at(current_points)["league"]) < FIRST_LEAGUE_WITHOUT_STREAK_BONUS:
		bonus = 2
	return bonus

# Bo3 rated matches move stars at double the Bo1 rate in both directions.
static func star_multiplier_for_format(best_of: int) -> int:
	return BO3_STAR_MULTIPLIER if best_of == 3 else 1

## Applies one rated outcome to a raw progress dict (the replayed shape
## MatchHistoryStore keeps, not a summarize() view) and returns the per-match
## result the result screen shows. A client previews a result it has not
## delivered yet with exactly the server's math.
static func apply_result_summary(progress: Dictionary, result: String, best_of: int) -> Dictionary:
	var format := 3 if int(best_of) == 3 else 1
	var season := int(progress.get("season", FIRST_SEASON))
	var before := summarize(progress.duplicate(true), season)
	apply_result(progress, result, season, star_multiplier_for_format(format))
	var after := summarize(progress, season)
	return {
		"best_of": format,
		"previous_points": int(before["points"]),
		"previous_rank_name": before["rank_name"],
		"previous_stars": before["stars"],
		"previous_stars_required": before["stars_required"],
		"rank_name": after["rank_name"],
		"points": int(after["points"]),
		"stars": after["stars"],
		"stars_required": after["stars_required"],
		"star_delta": after["last_delta"],
		"loss_protected": result == "loss" and int(after["last_delta"]) == 0,
	}

## A JSON round trip turns every number into a float, and the ladder math
## above divides and compares these as ints. Returns a normalized copy.
static func normalize_progress(progress: Dictionary) -> Dictionary:
	var normalized := progress.duplicate(true)
	for key in ["season", "points", "peak_points", "win_streak", "matches", "wins", "losses", "draws", "last_delta", "league"]:
		if normalized.has(key) and (normalized[key] is int or normalized[key] is float):
			normalized[key] = int(normalized[key])
	if normalized.get("season_1") is Dictionary:
		normalized["season_1"] = normalize_progress(normalized["season_1"] as Dictionary)
	return normalized

# Applies a rated outcome to a bot ladder record ("wins"/"losses"/"draws",
# "stars", and "win_streak") using the same ladder rules as players. Bots never
# store season progress, so the streak lives directly on the record that
# RankedBotDeckPool replays from history.
static func apply_bot_result(record: Dictionary, outcome: String, star_multiplier: int = 1) -> void:
	var multiplier := maxi(1, star_multiplier)
	match outcome:
		"win":
			record["wins"] = int(record.get("wins", 0)) + 1
			var streak := int(record.get("win_streak", 0)) + 1
			record["win_streak"] = streak
			var stars := int(record.get("stars", 0))
			record["stars"] = stars + win_bonus_stars(streak, stars) * multiplier
		"loss":
			record["losses"] = int(record.get("losses", 0)) + 1
			record["win_streak"] = 0
			var stars := int(record.get("stars", 0))
			record["stars"] = maxi(int(_rank_at(stars)["floor_points"]), stars - multiplier)
		"draw":
			record["draws"] = int(record.get("draws", 0)) + 1
			record["win_streak"] = 0

static func summarize(progress: Dictionary, season: int) -> Dictionary:
	advance_to_season(progress, season)
	var points: int = progress["points"]
	var rank := _rank_at(points)
	var peak := _rank_at(int(progress["peak_points"]))
	var active_season: int = progress["season"]
	@warning_ignore("integer_division")
	var year := active_season / 12
	return {
		"season": str(active_season) if active_season in [FIRST_SEASON, SECOND_SEASON] else "%04d-%02d" % [year, active_season % 12 + 1],
		"season_1": progress.get("season_1", {}).duplicate(),
		"rank_name": rank["name"],
		"points": points,
		"stars": rank["stars"],
		"stars_required": rank["stars_required"],
		"at_floor": points == int(rank["floor_points"]),
		"peak_rank_name": peak["name"],
		"peak_stars": peak["stars"],
		"win_streak": progress["win_streak"],
		"matches": progress["matches"],
		"last_delta": progress["last_delta"],
	}

static func summarize_bot_stars(total_stars: int) -> Dictionary:
	return _rank_at(maxi(0, total_stars))

static func divisions_for_league(league: int) -> Array:
	return IRON_DIVISIONS if league == 0 else DIVISIONS

static func _rank_at(points: int) -> Dictionary:
	var bronze_start := _league_start(1)
	var league := 0
	if points >= bronze_start:
		@warning_ignore("integer_division")
		league = mini(1 + (points - bronze_start) / _stars_per_standard_league(), DIVINE)
	var league_start := _league_start(league)
	if league < DIVINE:
		var stars_in_league := points - league_start
		@warning_ignore("integer_division")
		var division := stars_in_league / STARS_PER_DIVISION
		var floor_points := league_start + (2 * STARS_PER_DIVISION if division >= 2 else 0)
		if league < FIRST_LEAGUE_WITH_STAR_LOSS:
			floor_points = points
		return {
			"name": "%s %s" % [LEAGUES[league], divisions_for_league(league)[division]],
			"league": league,
			"stars": stars_in_league % STARS_PER_DIVISION,
			"stars_required": STARS_PER_DIVISION,
			"floor_points": floor_points,
		}
	return {
		"name": LEAGUES[DIVINE],
		"league": DIVINE,
		"stars": points - league_start,
		"stars_required": 0,
		"floor_points": league_start,
	}

static func _stars_per_standard_league() -> int:
	return DIVISIONS.size() * STARS_PER_DIVISION

static func _league_start(league: int) -> int:
	if league == 0:
		return 0
	return IRON_DIVISIONS.size() * STARS_PER_DIVISION + (league - 1) * _stars_per_standard_league()
