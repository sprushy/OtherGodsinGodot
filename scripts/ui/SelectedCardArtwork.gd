extends RefCounted
## Shared artwork selection for the comparison and live field.

const TITLE_CLEARANCE_DIRECTORY := "res://images/card_art/title_clearance_rectangular/round_2/"
const TITLE_CLEARANCE_ROUND_3_DIRECTORY := "res://images/card_art/title_clearance_rectangular/round_3/"
const TITLE_CLEARANCE_ROUND_4_DIRECTORY := "res://images/card_art/title_clearance_rectangular/round_4/"
const TITLE_CLEARANCE_ROUND_5_DIRECTORY := "res://images/card_art/title_clearance_rectangular/round_5/"
const ART_REVIEW_DIRECTORY := "res://images/card_art/title_clearance_rectangular/round_6/"
const ROUND7_ART_REVIEW_DIRECTORY := "res://images/card_art/title_clearance_rectangular/round_7/"
const ROUND7_ART_REVIEW := {
	"asagthedestroyer:0": "AsagTheDestroyer.png",
	"erlqueensnightingale:0": "ErlqueensNightingale.png",
	"freyja:0": "FreyjaActive.png",
	"freyjaactive:0": "FreyjaActive.png",
	"gallu:0": "Gallu.png",
	"humbabatheterrible:0": "HumbabaTheTerrible.png",
	"jiangziyafisherofkings:1": "JiangZiyaFisherOfKingsAlt.png",
	"baldr:0": "Baldr.png",
	"baldractive:0": "Baldr.png",
	"fifathemagicalarrow:0": "FifaTheMagicalArrow.png",
	"lightofmorningsdoors:0": "LightOfMorningsDoors.png",
	"thor:0": "@round6",
	"thoractive:0": "ThorActive.png",
	"wardingstone:0": "@state",
	"wardingstone:1": "@state",
	"wardingstone:2": "@state",
}
const LATEST_ART_REVIEW_DIRECTORY := "res://images/card_art/title_clearance_rectangular/round_8/"
const LATEST_ART_REVIEW := {
	"asagthedestroyer:0": "AsagTheDestroyer.png",
	"humbabatheterrible:0": "HumbabaTheTerrible.png",
	"erlqueensnightingale:0": "ErlqueensNightingale.png",
	"gallu:0": "Gallu.png",
	"jiangziyafisherofkings:1": "JiangZiyaFisherOfKingsAlt.png",
	"freyja:0": "FreyjaActive.png",
	"freyjaactive:0": "FreyjaActive.png",
	"lightofmorningsdoors:0": "LightOfMorningsDoors.png",
	"thor:0": "Thor.png",
	"wardingstone:0": "@state",
}
const ROUND10_ART_REVIEW_DIRECTORY := "res://images/card_art/title_clearance_rectangular/round_10/"
const ROUND10_ART_REVIEW := {
	"freyja:0": "FreyjaActive.png",
	"freyjaactive:0": "FreyjaActive.png",
	"lightofmorningsdoors:0": "LightOfMorningsDoors.png",
}
const ROUND11_ART_REVIEW_DIRECTORY := "res://images/card_art/title_clearance_rectangular/round_11/"
const ROUND11_ART_REVIEW := {
	"freyja:0": "FreyjaActive.png",
	"freyjaactive:0": "FreyjaActive.png",
	"lightofmorningsdoors:0": "LightOfMorningsDoors.png",
}
const ROUND12_ART_REVIEW_DIRECTORY := "res://images/card_art/title_clearance_rectangular/round_12/"
const ROUND12_ART_REVIEW := {
	"freyja:0": "FreyjaActive.png",
	"freyjaactive:0": "FreyjaActive.png",
}
const ROUND13_ART_REVIEW_DIRECTORY := "res://images/card_art/title_clearance_rectangular/round_13/"
const ROUND13_ART_REVIEW := {
	"freyja:0": "FreyjaActive.png",
	"freyjaactive:0": "FreyjaActive.png",
}
const ROUND14_ART_REVIEW_DIRECTORY := "res://images/card_art/title_clearance_rectangular/round_14/"
const ROUND14_ART_REVIEW := {
	"freyja:0": "FreyjaActive.png",
	"freyjaactive:0": "FreyjaActive.png",
}
const ROUND15_ART_REVIEW_DIRECTORY := "res://images/card_art/title_clearance_rectangular/round_15/"
const ROUND15_ART_REVIEW := {
	"freyja:0": "FreyjaActive.png",
	"freyjaactive:0": "FreyjaActive.png",
}
const ROUND16_ART_REVIEW_DIRECTORY := "res://images/card_art/title_clearance_rectangular/round_16/"
const ROUND16_ART_REVIEW := {
	"freyja:0": "FreyjaActive.png",
	"freyjaactive:0": "FreyjaActive.png",
}
const ROUND17_ART_REVIEW_DIRECTORY := "res://images/card_art/title_clearance_rectangular/round_17/"
const ROUND17_ART_REVIEW := {
	"freyja:0": "FreyjaActive.png",
	"freyjaactive:0": "FreyjaActive.png",
}
const ROUND18_ART_REVIEW_DIRECTORY := "res://images/card_art/title_clearance_rectangular/round_18/"
const ROUND18_ART_REVIEW := {
	"foolishoptimism:0": "FoolishOptimism.png",
	"nidhoggr:0": "Nidhoggr.png",
	"warriordragon:0": "WarriorDragon.png",
}
# Most recent review batch: Freyja and her active form share one artwork,
# so show it once in the latest-only comparison. Keep older review mappings.
const LATEST_REVISION_FILTER := ["freyja:0", "lightofmorningsdoors:0", "foolishoptimism:0", "nidhoggr:0", "warriordragon:0"]
const WARDING_STONE_STATES := [
	{"label": "Blue - active", "original": "res://images/card_art/structures/warding stone ai edit.png", "rect": LATEST_ART_REVIEW_DIRECTORY + "WardingStone_Blue.png"},
	{"label": "Orange - one turn remaining", "original": "res://images/card_art/structures/warding_stone_one_turn_expired.png", "rect": "res://images/card_art/norse_rectangular/revisions/WardingStone_OneTurn.png"},
	{"label": "Expired", "original": "res://images/card_art/structures/wardstone.jpeg", "rect": "res://images/card_art/norse_rectangular/revisions/WardingStone_Exhausted.png"},
]
const ART_REVIEW := {
	"absence:0": "Absence.png",
	"apotheosis:0": "Apotheosis.png",
	"erlqueensnightingale:0": "ErlqueensNightingale.png",
	"fourthsageenmegalamma:0": "FourthSageEnmegalamma.png",
	"gorgonsgaze:0": "GorgonsGaze.png",
	"thor:0": "Thor.png",
	"thoractive:0": "ThorActive.png",
	"asakku:0": "Asakku.png",
	"telchineapprentice:0": "TelchineApprentice.png",
	"againwalker:0": "AgainWalker.png",
	"foolishoptimism:0": "FoolishOptimism.png",
	"gallu:0": "Gallu.png",
	"soldieroftheblackemperor:0": "SoldierOfTheBlackEmperor.png",
	"asagthedestroyer:0": "AsagTheDestroyer.png",
	"freyja:0": "FreyjaActive.png",
	"freyjaactive:0": "FreyjaActive.png",
	"humbabatheterrible:0": "HumbabaTheTerrible.png",
	"lightofmorningsdoors:0": "LightOfMorningsDoors.png",
	"nergallion:0": "NergalLion.png",
	"thechainedghostofathens:0": "TheChainedGhostOfAthens.png",
	"warriordragon:0": "WarriorDragon.png",
	"gleipnir:0": "Gleipnir.png",
	"valkyriewarrior:0": "ValkyrieWarrior.png",
	"aurboda:0": "Aurboda.png",
	"baldr:0": "Baldr.png",
	"baldractive:0": "Baldr.png",
	"enheduanna:0": "EnHeduAnna.png",
	"fifathemagicalarrow:0": "FifaTheMagicalArrow.png",
	"sevenheadedserpent:0": "SevenHeadedSerpent.png",
	"draugrevenant:0": "DraugRevenant.png",
	"fenrir:0": "Fenrir.png",
	"garm:0": "Garm.png",
	"gawain:0": "Gawain.png",
	"drought:0": "@original",
	"jiangziyafisherofkings:0": "@original",
	"obsidianreflection:0": "@original",
	"tiamattheprimordial:0": "@original",
	"tiamatactive:0": "@original",
	"wildmagic:0": "@original",
	"sharurtheflyingmace:0": "SharurTheFlyingMace.png",
	"voidshield:0": "VoidShield.png",
	"wardingstone:0": "@states",
	"fenrir:1": "FenrirAlt.png",
	"jiangziyafisherofkings:1": "JiangZiyaFisherOfKingsAlt.png",
}
const TITLE_CLEARANCE_REVIEW := [
	"circleofrebirth", "clayeaters", "blotsacrifice"
]
const TITLE_CLEARANCE := {
	"aphroditeskotia": "AphroditeSkotia_middle",
	"aphroditeactive": "AphroditeActive",
	"snowball": "Snowball",
	"storysnowball": "Snowball",
	"cernunnosactive": "CernunnosActive",
	"circleofrebirth": "CircleofRebirth",
	"clayeaters": "ClayEaters",
	"doorwaytothevoid": "DoorwayToTheVoid",
	"erisbattlecry": "ErisBattleCry_refined",
	"masmassupriest": "MasmassuPriest",
	"minotaurfootsoldier": "MinotaurFootsoldier",
	"pictishbeast": "PictishBeast_refined",
	"sevenleagueboots": "SevenLeagueBoots_refined",
	"seventhsageutuabzu": "SeventhSageUtuabzu_refined",
	"sulaktheunclean": "SulakTheUnclean",
	"hrimgrimmnir": "Hrimgrimmnir",
	"thewhiteserpent": "TheWhiteSerpent",
	"thoractive": "ThorActive_refined",
	"blotsacrifice": "BlotSacrifice",
}

static var art_index: Dictionary = {}
static var source_map: Dictionary = {}
static var _selected_paths: Dictionary = {}

static func _key(value: String) -> String:
	var result := ""
	for c in value.to_lower():
		if (c >= "a" and c <= "z") or (c >= "0" and c <= "9"):
			result += c
	return result

static func _rectangular_path(card: Card, original: String, variant: int) -> String:
	if source_map.has(original):
		return str(source_map[original])
	var original_key := _key(original.get_file().get_basename())
	var script_key := _key(card.get_script().resource_path.get_file().get_basename())
	var candidates: Array[String] = []
	if variant > 0:
		candidates.append(script_key + "alt")
		# An alternate can share the script's basename with the primary
		# rectangular image. Keep the actual alternate in that case.
		if original_key != script_key:
			candidates.append(original_key)
	else:
		candidates.append(script_key)
		candidates.append(_key(card.card_name))
		candidates.append(original_key)
	for candidate in candidates:
		if art_index.has(candidate):
			return art_index[candidate]
	return ""

static func _review_key(entry: Dictionary) -> String:
	var card: Card = entry.card
	return _key(card.get_script().resource_path.get_file().get_basename()) + ":" + str(entry.variant)

static func _title_clearance_path(entry: Dictionary) -> String:
	var edge_repair := str(ROUND18_ART_REVIEW.get(_review_key(entry), ""))
	if not edge_repair.is_empty():
		return ROUND18_ART_REVIEW_DIRECTORY + edge_repair
	return _round17_path(entry)

static func _round17_path(entry: Dictionary) -> String:
	var final_frame := str(ROUND17_ART_REVIEW.get(_review_key(entry), ""))
	if not final_frame.is_empty():
		return ROUND17_ART_REVIEW_DIRECTORY + final_frame
	return _round16_path(entry)

static func _round16_path(entry: Dictionary) -> String:
	var recentered_frame := str(ROUND16_ART_REVIEW.get(_review_key(entry), ""))
	if not recentered_frame.is_empty():
		return ROUND16_ART_REVIEW_DIRECTORY + recentered_frame
	return _round15_path(entry)

static func _round15_path(entry: Dictionary) -> String:
	var adjusted_frame := str(ROUND15_ART_REVIEW.get(_review_key(entry), ""))
	if not adjusted_frame.is_empty():
		return ROUND15_ART_REVIEW_DIRECTORY + adjusted_frame
	return _round14_path(entry)

static func _round14_path(entry: Dictionary) -> String:
	var tight_frame := str(ROUND14_ART_REVIEW.get(_review_key(entry), ""))
	if not tight_frame.is_empty():
		return ROUND14_ART_REVIEW_DIRECTORY + tight_frame
	return _round13_path(entry)

static func _round13_path(entry: Dictionary) -> String:
	var exact_frame := str(ROUND13_ART_REVIEW.get(_review_key(entry), ""))
	if not exact_frame.is_empty():
		return ROUND13_ART_REVIEW_DIRECTORY + exact_frame
	return _round12_path(entry)

static func _round12_path(entry: Dictionary) -> String:
	var repair := str(ROUND12_ART_REVIEW.get(_review_key(entry), ""))
	if not repair.is_empty():
		return ROUND12_ART_REVIEW_DIRECTORY + repair
	return _round11_path(entry)

static func _round11_path(entry: Dictionary) -> String:
	var newest := str(ROUND11_ART_REVIEW.get(_review_key(entry), ""))
	if not newest.is_empty():
		return ROUND11_ART_REVIEW_DIRECTORY + newest
	return _round10_path(entry)

static func _round10_path(entry: Dictionary) -> String:
	var newest := str(ROUND10_ART_REVIEW.get(_review_key(entry), ""))
	if not newest.is_empty():
		return ROUND10_ART_REVIEW_DIRECTORY + newest
	return _round8_path(entry)

static func _round8_path(entry: Dictionary) -> String:
	var latest := str(LATEST_ART_REVIEW.get(_review_key(entry), ""))
	if not latest.is_empty() and not latest.begins_with("@"):
		return LATEST_ART_REVIEW_DIRECTORY + latest
	return _round7_path(entry)

static func _round7_path(entry: Dictionary) -> String:
	var review := str(ROUND7_ART_REVIEW.get(_review_key(entry), ""))
	if not review.is_empty() and not review.begins_with("@"):
		return ROUND7_ART_REVIEW_DIRECTORY + review
	return _round6_path(entry)

static func _round6_path(entry: Dictionary) -> String:
	var review: String = str(ART_REVIEW.get(_review_key(entry), ""))
	if review == "@original":
		return str(entry.original)
	if not review.is_empty() and review != "@states":
		return ART_REVIEW_DIRECTORY + review
	return _legacy_title_clearance_path(entry)

static func _legacy_title_clearance_path(entry: Dictionary) -> String:
	if int(entry.variant) != 0:
		return ""
	var card: Card = entry.card
	var script_key := _key(card.get_script().resource_path.get_file().get_basename())
	if not TITLE_CLEARANCE.has(script_key):
		return ""
	var filename := str(TITLE_CLEARANCE[script_key]) + ".png"
	var round_5_path := TITLE_CLEARANCE_ROUND_5_DIRECTORY + filename
	if FileAccess.file_exists(round_5_path) or ResourceLoader.exists(round_5_path, "Texture2D"):
		return round_5_path
	var round_4_path := TITLE_CLEARANCE_ROUND_4_DIRECTORY + filename
	if FileAccess.file_exists(round_4_path) or ResourceLoader.exists(round_4_path, "Texture2D"):
		return round_4_path
	var round_3_path := TITLE_CLEARANCE_ROUND_3_DIRECTORY + filename
	if FileAccess.file_exists(round_3_path) or ResourceLoader.exists(round_3_path, "Texture2D"):
		return round_3_path
	return TITLE_CLEARANCE_DIRECTORY + filename


static func selected_path(card: Card, original: String, variant: int) -> String:
	var cache_key := "%s|%s|%d" % [card.get_script().resource_path, original, variant]
	if _selected_paths.has(cache_key):
		return str(_selected_paths[cache_key])
	if card is WardingStone:
		for state: Dictionary in WARDING_STONE_STATES:
			if str(state.original) == original:
				if ResourceLoader.exists(str(state.rect), "Texture2D") or FileAccess.file_exists(str(state.rect)):
					_selected_paths[cache_key] = str(state.rect)
					return str(state.rect)
				return original
	if art_index.is_empty():
		var map_file := FileAccess.open("res://scripts/ui/card_art_comparison_norse.json", FileAccess.READ)
		if map_file != null:
			var parsed: Variant = JSON.parse_string(map_file.get_as_text())
			if parsed is Dictionary:
				source_map = parsed
		for folder: String in ["res://images/card_art/remaining_rectangular", "res://images/card_art/norse_rectangular", "res://images/card_art/ancient_rectangular"]:
			var dir := DirAccess.open(folder)
			if dir == null:
				continue
			for filename in dir.get_files():
				if filename.get_extension().to_lower() == "png":
					var key := _key(filename.get_basename())
					if not art_index.has(key):
						art_index[key] = folder + "/" + filename
	var entry := {"card": card, "original": original, "variant": variant}
	for path: String in [_title_clearance_path(entry), _rectangular_path(card, original, variant), original]:
		if not path.is_empty() and (ResourceLoader.exists(path, "Texture2D") or FileAccess.file_exists(path)):
			_selected_paths[cache_key] = path
			return path
	return ""

## Preserve temporary state artwork such as petrification and exhaustion.
static func display_path(card: Card) -> String:
	if card == null:
		return ""
	var display := card.get_display_art_path()
	if display != card.art_path:
		return display
	var variants := card.get_art_variant_paths()
	var variant := variants.find(card.art_path)
	if variant < 0:
		return display
	var selected := selected_path(card, variants[variant], variant)
	return selected if not selected.is_empty() else display
