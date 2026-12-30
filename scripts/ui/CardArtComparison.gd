extends Control

const SELECTED_ART := preload("res://scripts/ui/SelectedCardArtwork.gd")

const CARD_FACE := preload("res://assets/forest_card_test/duel/other_gods_card/other_gods_card.gd")
const DETAILS := preload("res://assets/forest_card_test/duel/other_gods_card/card_preview_details.gd")
const OVERLAY := preload("res://assets/forest_card_test/duel/card_preview_overlay.gd")
const PREVIEW_SHADER := preload("res://assets/forest_card_test/duel/card_preview.gdshader")
const SPEED_LEVEL_STRIP_SHADER := preload("res://assets/forest_card_test/duel/other_gods_card/preview/speed_level_strip.gdshader")
const SPEED_INDICATOR := preload("res://assets/forest_card_test/duel/other_gods_card/other_gods_speed_indicator.gd")
const SPEED_COMPARISON_SCENE := "res://scenes/card_art_comparison.tscn"
const DIRECTORIES := ["res://images/card_art/remaining_rectangular", "res://images/card_art/norse_rectangular", "res://images/card_art/ancient_rectangular"]
const PETRIFIED_ART_DIRECTORY := "res://images/card_art/petrified_rectangular"

var entries: Array[Dictionary] = []
var all_entries: Array[Dictionary] = []
var discussed_only := false
var filter_button: Button
var title_clearance_only := false
var title_clearance_button: Button
var art_only := false
var art_only_button: Button
var art_only_image: TextureRect
var single_preview := false
var single_preview_button: Button
var single_panel: Control
var single_holder: Control
var single_notes_panel: VBoxContainer
var notes_heading: Label
var notes_text_edit: TextEdit
var notes_copy_button: Button
var notes_status: Label
var notes_by_key: Dictionary = {}
var note_order: Array[String] = []
var note_titles: Dictionary = {}
var current_note_titles: Dictionary = {}
var current_note_key := ""
var loading_note := false
var content_row: HBoxContainer
var single_resize_pending := false
var speed_preview := false
var speed_preview_button: Button
var speed_rank_select: OptionButton
var speed_preview_view: SubViewport
var speed_style_controls: HBoxContainer
var speed_style_select: OptionButton
var speed_bloom_toggle: CheckButton
var speed_panels_toggle: CheckButton
var renderer_switch_button: Button
@export var standalone_speed_comparison := false
var speed_zoom_controls: HBoxContainer
var speed_zoom_reset: Button
var speed_zoom := 1.0
var speed_pan := Vector2.ZERO
var speed_base_camera_size := 1.0
var speed_base_camera_position := Vector3.ZERO
var speed_dragging := false
const SPEED_ZOOM_MAX := 6.0
const SINGLE_CARD_SIZE := Vector2(525, 849)
const SPEED_PANEL_TOP_MARGIN := 32.0
const SPEED_LEVEL_STRIP_INSET := 24.0
const NOTES_PATH := "user://card_art_comparison_notes.json"
const NOTES_PANEL_MIN_WIDTH := 350.0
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
const DISCUSSED := [
	"againwalker", "beyla", "blotsacrifice", "callofthevalkyrie",
	"runicspellbreaker", "runicstonebreaker", "hrimgrimmnir",
	"erlqueensnightingale", "erlqueensnightengale", "fenrir",
	"thewhiteserpent", "thoractive", "valkyriewarrior", "voidshield"
]
var index := 0
var title: Label
var page_number: SpinBox
var status: Label
var columns: Array[Control] = []
var column_panels: Array[Control] = []
var column_labels: Array[Label] = []
var art_index: Dictionary = {}
var petrified_index: Dictionary = {}
var source_map: Dictionary = {}

func _ready() -> void:
	name = "CardArtComparison"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 3000
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_art_index()
	_build_entries()
	all_entries = entries.duplicate()
	_refresh_current_note_titles()
	_build_ui()
	_load_notes()
	get_window().size_changed.connect(_on_window_size_changed)
	if standalone_speed_comparison:
		_restore_speed_comparison()
	else:
		_show_entry()

func _key(value: String) -> String:
	var result := ""
	for c in value.to_lower():
		if (c >= "a" and c <= "z") or (c >= "0" and c <= "9"):
			result += c
	return result

func _build_art_index() -> void:
	var map_file := FileAccess.open("res://scripts/ui/card_art_comparison_norse.json", FileAccess.READ)
	if map_file != null:
		var parsed: Variant = JSON.parse_string(map_file.get_as_text())
		if parsed is Dictionary:
			source_map = parsed
	for folder in DIRECTORIES:
		var dir := DirAccess.open(folder)
		if dir == null:
			continue
		for filename in dir.get_files():
			if filename.get_extension().to_lower() != "png":
				continue
			var key := _key(filename.get_basename())
			if not art_index.has(key):
				art_index[key] = folder + "/" + filename
	var petrified_dir := DirAccess.open(PETRIFIED_ART_DIRECTORY)
	if petrified_dir != null:
		for filename in petrified_dir.get_files():
			if filename.get_extension().to_lower() != "png":
				continue
			var petrified_key := _key(filename.get_basename())
			if not petrified_index.has(petrified_key):
				petrified_index[petrified_key] = PETRIFIED_ART_DIRECTORY + "/" + filename

func _build_entries() -> void:
	for card in CardCatalog.get_cached_card_templates():
		if card is WardingStone:
			for i in WARDING_STONE_STATES.size():
				var stone: Dictionary = WARDING_STONE_STATES[i]
				entries.append({"card": card, "original": stone.original, "variant": i, "stone": stone})
			continue
		var paths: Array[String] = card.get_art_variant_paths()
		if paths.is_empty():
			paths.append("")
		for i in paths.size():
			entries.append({"card": card, "original": paths[i], "variant": i})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var order := str(a.card.card_name).naturalnocasecmp_to(str(b.card.card_name))
		if order == 0:
			return int(a.variant) < int(b.variant)
		return order < 0
	)

func _rectangular_path(card: Card, original: String, variant: int) -> String:
	if source_map.has(original):
		return str(source_map[original])
	var original_key := _key(original.get_file().get_basename())
	var script_key := _key(card.get_script().resource_path.get_file().get_basename())
	var candidates: Array[String] = []
	if variant > 0:
		candidates.append(script_key + "alt")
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

func _petrified_path(card: Card, original: String, variant: int) -> String:
	var script_key := _key(card.get_script().resource_path.get_file().get_basename())
	if script_key.is_empty():
		return ""
	var original_key := _key(original.get_file().get_basename())
	var wants_alt := variant > 0 or original.get_file().to_lower().contains("_alt") or original_key.ends_with("alt")
	var alt_key := script_key + "alt"
	if wants_alt and petrified_index.has(alt_key):
		return str(petrified_index[alt_key])
	if petrified_index.has(script_key):
		return str(petrified_index[script_key])
	if petrified_index.has(alt_key):
		return str(petrified_index[alt_key])
	return ""

func _review_key(entry: Dictionary) -> String:
	var card: Card = entry.card
	return _key(card.get_script().resource_path.get_file().get_basename()) + ":" + str(entry.variant)

func _title_clearance_path(entry: Dictionary) -> String:
	var edge_repair := str(ROUND18_ART_REVIEW.get(_review_key(entry), ""))
	if not edge_repair.is_empty():
		return ROUND18_ART_REVIEW_DIRECTORY + edge_repair
	return _round17_path(entry)

func _round17_path(entry: Dictionary) -> String:
	var final_frame := str(ROUND17_ART_REVIEW.get(_review_key(entry), ""))
	if not final_frame.is_empty():
		return ROUND17_ART_REVIEW_DIRECTORY + final_frame
	return _round16_path(entry)

func _round16_path(entry: Dictionary) -> String:
	var recentered_frame := str(ROUND16_ART_REVIEW.get(_review_key(entry), ""))
	if not recentered_frame.is_empty():
		return ROUND16_ART_REVIEW_DIRECTORY + recentered_frame
	return _round15_path(entry)

func _round15_path(entry: Dictionary) -> String:
	var adjusted_frame := str(ROUND15_ART_REVIEW.get(_review_key(entry), ""))
	if not adjusted_frame.is_empty():
		return ROUND15_ART_REVIEW_DIRECTORY + adjusted_frame
	return _round14_path(entry)

func _round14_path(entry: Dictionary) -> String:
	var tight_frame := str(ROUND14_ART_REVIEW.get(_review_key(entry), ""))
	if not tight_frame.is_empty():
		return ROUND14_ART_REVIEW_DIRECTORY + tight_frame
	return _round13_path(entry)

func _round13_path(entry: Dictionary) -> String:
	var exact_frame := str(ROUND13_ART_REVIEW.get(_review_key(entry), ""))
	if not exact_frame.is_empty():
		return ROUND13_ART_REVIEW_DIRECTORY + exact_frame
	return _round12_path(entry)

func _round12_path(entry: Dictionary) -> String:
	var repair := str(ROUND12_ART_REVIEW.get(_review_key(entry), ""))
	if not repair.is_empty():
		return ROUND12_ART_REVIEW_DIRECTORY + repair
	return _round11_path(entry)

func _round11_path(entry: Dictionary) -> String:
	var newest := str(ROUND11_ART_REVIEW.get(_review_key(entry), ""))
	if not newest.is_empty():
		return ROUND11_ART_REVIEW_DIRECTORY + newest
	return _round10_path(entry)

func _round10_path(entry: Dictionary) -> String:
	var newest := str(ROUND10_ART_REVIEW.get(_review_key(entry), ""))
	if not newest.is_empty():
		return ROUND10_ART_REVIEW_DIRECTORY + newest
	return _round8_path(entry)

func _round8_path(entry: Dictionary) -> String:
	var latest := str(LATEST_ART_REVIEW.get(_review_key(entry), ""))
	if not latest.is_empty() and not latest.begins_with("@"):
		return LATEST_ART_REVIEW_DIRECTORY + latest
	return _round7_path(entry)

func _round7_path(entry: Dictionary) -> String:
	var review := str(ROUND7_ART_REVIEW.get(_review_key(entry), ""))
	if not review.is_empty() and not review.begins_with("@"):
		return ROUND7_ART_REVIEW_DIRECTORY + review
	return _round6_path(entry)

func _round6_path(entry: Dictionary) -> String:
	var review: String = str(ART_REVIEW.get(_review_key(entry), ""))
	if review == "@original":
		return str(entry.original)
	if not review.is_empty() and review != "@states":
		return ART_REVIEW_DIRECTORY + review
	return _legacy_title_clearance_path(entry)

func _legacy_title_clearance_path(entry: Dictionary) -> String:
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

func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = Color(0.035, 0.035, 0.05, 0.98)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var layout := VBoxContainer.new()
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.add_theme_constant_override("separation", 8)
	add_child(layout)
	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_child(bar)
	var previous := Button.new()
	previous.text = "◀"
	previous.pressed.connect(func() -> void: _change(-1))
	bar.add_child(previous)
	title = Label.new()
	title.custom_minimum_size.x = 450
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(title)
	var next := Button.new()
	next.text = "▶"
	next.pressed.connect(func() -> void: _change(1))
	bar.add_child(next)
	page_number = SpinBox.new()
	page_number.min_value = 1
	page_number.max_value = 1
	page_number.step = 1
	page_number.allow_greater = false
	page_number.allow_lesser = false
	page_number.custom_minimum_size.x = 90
	page_number.tooltip_text = "Enter a card number to jump to it"
	page_number.value_changed.connect(_jump_to_number)
	bar.add_child(page_number)
	var close := Button.new()
	close.text = "Close"
	close.pressed.connect(_close_viewer)
	bar.add_child(close)
	status = Label.new()
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(status)
	var row := HBoxContainer.new()
	content_row = row
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 24)
	layout.add_child(row)
	art_only_image = TextureRect.new()
	art_only_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art_only_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art_only_image.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	art_only_image.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art_only_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_only_image.gui_input.connect(_speed_preview_input)
	art_only_image.hide()
	row.add_child(art_only_image)
	for label_text in ["Current art", "Rectangular art", "Petrified art", "Title-bar revision"]:
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.add_child(column)
		column_panels.append(column)
		var label := Label.new()
		label.text = label_text
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)
		column_labels.append(label)
		var center := CenterContainer.new()
		center.size_flags_vertical = Control.SIZE_EXPAND_FILL
		column.add_child(center)
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(350, 566)
		center.add_child(holder)
		columns.append(holder)
	column_panels[2].hide()
	column_panels[3].hide()
	single_panel = HBoxContainer.new()
	single_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	single_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	single_panel.alignment = BoxContainer.ALIGNMENT_CENTER
	single_panel.add_theme_constant_override("separation", 24)
	single_panel.hide()
	row.add_child(single_panel)
	var single_card_center := CenterContainer.new()
	single_card_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	single_card_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	single_panel.add_child(single_card_center)
	single_holder = Control.new()
	single_holder.custom_minimum_size = SINGLE_CARD_SIZE
	single_card_center.add_child(single_holder)
	single_notes_panel = VBoxContainer.new()
	single_notes_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	single_notes_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	single_notes_panel.custom_minimum_size = Vector2(NOTES_PANEL_MIN_WIDTH, 0)
	single_notes_panel.add_theme_constant_override("separation", 8)
	single_panel.add_child(single_notes_panel)
	notes_heading = Label.new()
	notes_heading.text = "Card notes"
	notes_heading.tooltip_text = "All card notes share this document. Alt+Left/Right switches cards while typing."
	single_notes_panel.add_child(notes_heading)
	notes_text_edit = TextEdit.new()
	notes_text_edit.placeholder_text = "Card notes appear here..."
	notes_text_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	notes_text_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes_text_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	notes_text_edit.text_changed.connect(_on_notes_text_changed)
	single_notes_panel.add_child(notes_text_edit)
	var notes_actions := HBoxContainer.new()
	notes_actions.alignment = BoxContainer.ALIGNMENT_END
	single_notes_panel.add_child(notes_actions)
	notes_status = Label.new()
	notes_status.text = "Autosaved"
	notes_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes_status.tooltip_text = ProjectSettings.globalize_path(NOTES_PATH)
	notes_actions.add_child(notes_status)
	notes_copy_button = Button.new()
	notes_copy_button.text = "Copy all notes"
	notes_copy_button.tooltip_text = "Copy the complete notes text to the clipboard"
	notes_copy_button.pressed.connect(_copy_all_notes)
	notes_actions.add_child(notes_copy_button)
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	layout.add_child(footer)
	filter_button = Button.new()
	filter_button.text = "Discussed only"
	filter_button.toggle_mode = true
	filter_button.toggled.connect(_set_discussed_only)
	footer.add_child(filter_button)
	title_clearance_button = Button.new()
	title_clearance_button.text = "Latest revisions only"
	title_clearance_button.toggle_mode = true
	title_clearance_button.toggled.connect(_set_title_clearance_only)
	footer.add_child(title_clearance_button)
	art_only_button = Button.new()
	art_only_button.text = "Art only"
	art_only_button.toggle_mode = true
	art_only_button.toggled.connect(_set_art_only)
	footer.add_child(art_only_button)
	single_preview_button = Button.new()
	single_preview_button.name = "SingleCardButton"
	single_preview_button.text = "Single card"
	single_preview_button.tooltip_text = "Show one larger card, centered, using the rightmost available version"
	single_preview_button.toggle_mode = true
	single_preview_button.toggled.connect(_set_single_preview)
	footer.add_child(single_preview_button)
	speed_preview_button = Button.new()
	speed_preview_button.text = "Speed preview"
	speed_preview_button.toggle_mode = true
	speed_preview_button.toggled.connect(_set_speed_preview)
	footer.add_child(speed_preview_button)
	speed_rank_select = OptionButton.new()
	speed_rank_select.add_item("Card speed", -1)
	for rank in range(1, 8):
		speed_rank_select.add_item("Speed %d" % rank, rank)
	speed_rank_select.item_selected.connect(func(_selected: int) -> void: _show_entry())
	footer.add_child(speed_rank_select)
	speed_zoom_controls = HBoxContainer.new()
	footer.add_child(speed_zoom_controls)
	var zoom_out := Button.new()
	zoom_out.text = "−"
	zoom_out.tooltip_text = "Zoom out"
	zoom_out.pressed.connect(func() -> void: _set_speed_zoom(speed_zoom / 1.25, Vector2(-0.3, 0.0)))
	speed_zoom_controls.add_child(zoom_out)
	speed_zoom_reset = Button.new()
	speed_zoom_reset.text = "100%"
	speed_zoom_reset.tooltip_text = "Reset zoom and pan"
	speed_zoom_reset.pressed.connect(_reset_speed_zoom)
	speed_zoom_controls.add_child(speed_zoom_reset)
	var zoom_in := Button.new()
	zoom_in.text = "+"
	zoom_in.tooltip_text = "Zoom in toward the speed lights (mouse wheel also works)"
	zoom_in.pressed.connect(func() -> void: _set_speed_zoom(speed_zoom * 1.25, Vector2(-0.3, 0.0)))
	speed_zoom_controls.add_child(zoom_in)
	speed_zoom_controls.hide()
	# Separate row so the comparison options do not increase the existing footer width.
	speed_style_controls = HBoxContainer.new()
	speed_style_controls.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_child(speed_style_controls)
	var style_label := Label.new()
	style_label.text = "Light style"
	speed_style_controls.add_child(style_label)
	speed_style_select = OptionButton.new()
	speed_style_select.add_item("A — Original", SPEED_INDICATOR.LightStyle.CURRENT)
	speed_style_select.add_item("B — Additive glow", SPEED_INDICATOR.LightStyle.ADDITIVE)
	speed_style_select.add_item("C — Integrated fixture (default)", SPEED_INDICATOR.LightStyle.INTEGRATED)
	speed_style_select.select(speed_style_select.get_item_index(SPEED_INDICATOR.DEFAULT_STYLE))
	speed_style_select.item_selected.connect(func(_selected: int) -> void: _show_entry())
	speed_style_controls.add_child(speed_style_select)
	speed_bloom_toggle = CheckButton.new()
	speed_bloom_toggle.text = "Native bloom"
	speed_bloom_toggle.tooltip_text = "Enable Godot's environment glow independently of the light style"
	speed_bloom_toggle.toggled.connect(func(_enabled: bool) -> void: _show_entry())
	speed_style_controls.add_child(speed_bloom_toggle)
	speed_panels_toggle = CheckButton.new()
	speed_panels_toggle.text = "Card panels"
	speed_panels_toggle.tooltip_text = "Show the normal card details with the speed lights at the current zoom and angle"
	speed_panels_toggle.toggled.connect(func(_enabled: bool) -> void: _show_entry())
	speed_style_controls.add_child(speed_panels_toggle)
	var renderer_label := Label.new()
	var forward_plus := RenderingServer.get_current_rendering_method() == "forward_plus"
	renderer_label.text = "Renderer: Forward+" if forward_plus else "Renderer: Compatibility"
	speed_style_controls.add_child(renderer_label)
	renderer_switch_button = Button.new()
	renderer_switch_button.text = "Switch to Compatibility" if forward_plus else "Switch to Forward+"
	renderer_switch_button.tooltip_text = "Open the same comparison with the other renderer in a standalone window. The game's default renderer stays unchanged."
	renderer_switch_button.pressed.connect(_switch_speed_renderer)
	renderer_switch_button.disabled = not OS.has_feature("pc")
	speed_style_controls.add_child(renderer_switch_button)
	speed_style_controls.hide()


func _close_viewer() -> void:
	if standalone_speed_comparison:
		get_tree().quit()
	else:
		queue_free()


func _restore_speed_comparison() -> void:
	var args: Dictionary = {}
	for raw_arg in OS.get_cmdline_user_args():
		var parts := raw_arg.split("=", false, 1)
		if parts.size() == 2:
			args[parts[0]] = parts[1]
	index = clampi(int(args.get("speed_compare_entry", 0)), 0, maxi(0, entries.size() - 1))
	speed_rank_select.select(clampi(int(args.get("speed_compare_rank", 0)), 0, 7))
	speed_style_select.select(clampi(int(args.get("speed_compare_style", SPEED_INDICATOR.DEFAULT_STYLE)), 0, 2))
	speed_bloom_toggle.set_pressed_no_signal(str(args.get("speed_compare_bloom", "0")) == "1")
	speed_panels_toggle.set_pressed_no_signal(str(args.get("speed_compare_panels", "0")) == "1")
	speed_zoom = clampf(float(args.get("speed_compare_zoom", 1.0)), 1.0, SPEED_ZOOM_MAX)
	speed_pan = Vector2(float(args.get("speed_compare_pan_x", 0.0)), float(args.get("speed_compare_pan_y", 0.0)))
	speed_preview_button.set_pressed_no_signal(true)
	_set_speed_preview(true)
	# This process is for renderer comparison only. Avoid simultaneous editing of card notes.
	speed_preview_button.disabled = true
	art_only_button.disabled = true
	single_preview_button.disabled = true


func _switch_speed_renderer() -> void:
	if entries.is_empty():
		return
	var target := "gl_compatibility" if RenderingServer.get_current_rendering_method() == "forward_plus" else "forward_plus"
	var args := PackedStringArray()
	if not OS.has_feature("template"):
		args.append_array(["--path", ProjectSettings.globalize_path("res://")])
	args.append_array(["--rendering-method", target])
	if target == "gl_compatibility":
		args.append_array(["--rendering-driver", "opengl3"])
	elif OS.get_name() == "Windows":
		args.append_array(["--rendering-driver", str(ProjectSettings.get_setting("rendering/rendering_device/driver.windows", "d3d12"))])
	var window_size := Vector2i(1600, 900).min(DisplayServer.screen_get_usable_rect(get_window().current_screen).size - Vector2i(40, 70))
	args.append_array(["--windowed", "--resolution", "%dx%d" % [window_size.x, window_size.y], "--scene", SPEED_COMPARISON_SCENE, "--"])
	args.append_array([
		"speed_compare_entry=%d" % all_entries.find(entries[index]),
		"speed_compare_rank=%d" % speed_rank_select.selected,
		"speed_compare_style=%d" % speed_style_select.selected,
		"speed_compare_bloom=%d" % int(speed_bloom_toggle.button_pressed),
		"speed_compare_panels=%d" % int(speed_panels_toggle.button_pressed),
		"speed_compare_zoom=%f" % speed_zoom,
		"speed_compare_pan_x=%f" % speed_pan.x,
		"speed_compare_pan_y=%f" % speed_pan.y,
	])
	var pid := OS.create_process(OS.get_executable_path(), args)
	if pid <= 0:
		status.text = "Could not launch the alternate renderer."
		return
	if standalone_speed_comparison:
		get_tree().quit()
	else:
		status.text = "Opened a separate comparison window."

func _set_art_only(enabled: bool) -> void:
	art_only = enabled
	if enabled:
		_release_notes_focus()
		single_preview = false
		single_preview_button.set_pressed_no_signal(false)
		speed_preview = false
		speed_preview_button.set_pressed_no_signal(false)
		speed_rank_select.hide()
		speed_zoom_controls.hide()
		speed_style_controls.hide()
		speed_dragging = false
		art_only_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	filter_button.disabled = enabled
	title_clearance_button.disabled = enabled
	if enabled:
		discussed_only = false
		title_clearance_only = false
		filter_button.set_pressed_no_signal(false)
		title_clearance_button.set_pressed_no_signal(false)
		_apply_filter()
	else:
		speed_rank_select.show()
		_show_entry()

func _set_single_preview(enabled: bool) -> void:
	single_preview = enabled
	if not enabled:
		_release_notes_focus()
	if enabled:
		art_only = false
		art_only_button.set_pressed_no_signal(false)
		speed_preview = false
		speed_preview_button.set_pressed_no_signal(false)
		speed_zoom_controls.hide()
		speed_style_controls.hide()
		speed_dragging = false
		art_only_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		filter_button.disabled = false
		title_clearance_button.disabled = false
		speed_rank_select.show()
	_show_entry()

func _set_speed_preview(enabled: bool) -> void:
	speed_preview = enabled
	speed_rank_select.visible = true
	speed_zoom_controls.visible = enabled
	speed_style_controls.visible = enabled
	speed_dragging = false
	art_only_image.mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE
	if enabled:
		_release_notes_focus()
		art_only = false
		art_only_button.set_pressed_no_signal(false)
		single_preview = false
		single_preview_button.set_pressed_no_signal(false)
		filter_button.disabled = false
		title_clearance_button.disabled = false
	_show_entry()

func _reset_speed_zoom() -> void:
	speed_zoom = 1.0
	speed_pan = Vector2.ZERO
	_apply_speed_camera()

func _set_speed_zoom(value: float, anchor: Vector2 = Vector2.ZERO) -> void:
	if not is_instance_valid(speed_preview_view):
		return
	var next_zoom := clampf(value, 1.0, SPEED_ZOOM_MAX)
	# Anchor is in units of the unzoomed viewport's height. Move the
	# camera centre so the point under the cursor stays fixed on screen.
	speed_pan += anchor * (1.0 / speed_zoom - 1.0 / next_zoom)
	speed_zoom = next_zoom
	_apply_speed_camera()

func _apply_speed_camera() -> void:
	speed_zoom_reset.text = "%d%%" % roundi(speed_zoom * 100.0)
	if not is_instance_valid(speed_preview_view):
		return
	var camera := speed_preview_view.get_camera_3d()
	if camera == null:
		return
	var aspect := float(speed_preview_view.size.x) / float(speed_preview_view.size.y)
	var limit := Vector2(aspect, 1.0) * (0.5 * (1.0 - 1.0 / speed_zoom))
	speed_pan = speed_pan.clamp(-limit, limit)
	camera.size = speed_base_camera_size / speed_zoom
	camera.position = speed_base_camera_position + (camera.basis.x * speed_pan.x + camera.basis.y * speed_pan.y) * speed_base_camera_size
	speed_preview_view.render_target_update_mode = SubViewport.UPDATE_ONCE

func _speed_preview_content_size() -> Vector2:
	var viewport_size := Vector2(speed_preview_view.size)
	var fit := minf(art_only_image.size.x / viewport_size.x, art_only_image.size.y / viewport_size.y)
	return viewport_size * fit

func _speed_preview_input(event: InputEvent) -> void:
	if not speed_preview or not is_instance_valid(speed_preview_view):
		return
	var content_size := _speed_preview_content_size()
	if content_size.y <= 0.0:
		return
	if event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var anchor: Vector2 = (event.position - art_only_image.size * 0.5) / content_size.y
			anchor.y = -anchor.y
			var multiplier := 1.25 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 0.8
			_set_speed_zoom(speed_zoom * multiplier, anchor)
			art_only_image.accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			speed_dragging = event.pressed and speed_zoom > 1.0
			art_only_image.accept_event()
	elif event is InputEventMouseMotion and speed_dragging:
		if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			speed_dragging = false
			return
		var delta: Vector2 = event.relative / (content_size.y * speed_zoom)
		speed_pan += Vector2(-delta.x, delta.y)
		_apply_speed_camera()
		art_only_image.accept_event()

func _set_discussed_only(enabled: bool) -> void:
	discussed_only = enabled
	if enabled:
		title_clearance_only = false
		title_clearance_button.set_pressed_no_signal(false)
	_apply_filter()

func _set_title_clearance_only(enabled: bool) -> void:
	title_clearance_only = enabled
	if enabled:
		discussed_only = false
		filter_button.set_pressed_no_signal(false)
	_apply_filter()

func _apply_filter() -> void:
	var current: Dictionary = entries[index] if not entries.is_empty() else {}
	entries = []
	for entry in all_entries:
		var card: Card = entry.card
		var script_key := _key(card.get_script().resource_path.get_file().get_basename())
		var name_key := _key(card.card_name)
		if title_clearance_only:
			if _review_key(entry) in LATEST_REVISION_FILTER:
				entries.append(entry)
		elif not discussed_only or script_key in DISCUSSED or name_key in DISCUSSED:
			entries.append(entry)
	index = 0
	for i in entries.size():
		if entries[i] == current:
			index = i
			break
	filter_button.text = "All cards" if discussed_only else "Discussed only"
	title_clearance_button.text = "All cards" if title_clearance_only else "Latest revisions only"
	_show_entry()

func _jump_to_number(value: float) -> void:
	if entries.is_empty():
		return
	var next_index := clampi(roundi(value) - 1, 0, entries.size() - 1)
	if next_index != index:
		index = next_index
		_show_entry()

func _change(delta: int) -> void:
	if entries.is_empty():
		return
	index = posmod(index + delta, entries.size())
	_show_entry()

func _input(event: InputEvent) -> void:
	if not single_preview or notes_text_edit == null or not notes_text_edit.has_focus():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.alt_pressed:
		if event.keycode == KEY_LEFT or event.keycode == KEY_RIGHT:
			_change(-1 if event.keycode == KEY_LEFT else 1)
			get_viewport().set_input_as_handled()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_LEFT:
			_change(-1)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_RIGHT:
			_change(1)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE:
			_close_viewer()
			get_viewport().set_input_as_handled()

func _show_entry() -> void:
	if is_instance_valid(page_number):
		page_number.max_value = maxi(1, entries.size())
		page_number.set_value_no_signal(index + 1)
		page_number.editable = not entries.is_empty()
	if is_instance_valid(speed_preview_view):
		art_only_image.texture = null
		speed_preview_view.queue_free()
		speed_preview_view = null
	if art_only or speed_preview:
		for panel in column_panels:
			panel.hide()
		single_panel.hide()
		art_only_image.show()
		art_only_image.texture = null
		if entries.is_empty():
			title.text = "No cards found"
			status.text = ""
			return
		var entry: Dictionary = entries[index]
		var card: Card = entry.card
		var paths := [_title_clearance_path(entry), _rectangular_path(card, entry.original, entry.variant), str(entry.original)]
		for path: String in paths:
			if path.is_empty():
				continue
			if ResourceLoader.exists(path, "Texture2D"):
				art_only_image.texture = UITextureCache.get_texture(path)
			elif FileAccess.file_exists(path):
				var image := Image.new()
				if image.load(ProjectSettings.globalize_path(path)) == OK:
					art_only_image.texture = ImageTexture.create_from_image(image)
			if art_only_image.texture != null:
				break
		title.text = "%s  %d / %d%s" % [card.card_name, index + 1, entries.size(), " (alternate)" if entry.variant > 0 else ""]
		status.text = "" if art_only_image.texture != null else "Artwork unavailable"
		if speed_preview and art_only_image.texture != null:
			_render_speed_preview(card, art_only_image.texture)
		return
	art_only_image.hide()
	art_only_image.texture = null
	if single_preview:
		for panel in column_panels:
			panel.hide()
		single_panel.show()
		_show_single_preview()
		return
	single_panel.hide()
	column_panels[0].show()
	column_panels[1].show()
	_show_comparison()

func _render_speed_preview(card: Card, artwork: Texture2D) -> void:
	var face := CARD_FACE.new()
	CARD_FACE.configure_from_face(face, {
		"card_name": card.get_display_name_for_control(),
		"art_texture": artwork,
		"art_region": Rect2(Vector2.ZERO, artwork.get_size()),
		"art_only": true,
		"level": card.get_effective_level(),
	})
	var details := _preview_details_for_card(card)
	face.preview_details = details
	face.show_speed_indicator = true
	face.speed_light_style = speed_style_select.get_selected_id()
	face.set_face_mode(CARD_FACE.FaceMode.LIT_BEVEL)
	# Use the in-game HUD card camera, with room beside both edges for the
	# wrapped sockets. Do not privilege either side with an inspection tilt.
	speed_preview_view = CARD_FACE.create_hud_viewport(face, Vector2i(850, 1132))
	# Additive scattering needs an opaque background in the same 3D render pass.
	# Use it for every style so the comparison has identical surroundings.
	speed_preview_view.transparent_bg = false
	var world_env := speed_preview_view.get_child(0) as WorldEnvironment
	world_env.environment.background_mode = Environment.BG_COLOR
	world_env.environment.background_color = Color(0.035, 0.035, 0.05)
	world_env.environment.glow_enabled = speed_bloom_toggle.button_pressed
	world_env.environment.glow_intensity = 0.85
	world_env.environment.glow_bloom = 0.0
	world_env.environment.glow_hdr_threshold = 1.0
	art_only_image.add_child(speed_preview_view)
	var camera := speed_preview_view.get_camera_3d()
	camera.size *= 1.06
	speed_base_camera_size = camera.size
	speed_base_camera_position = camera.position
	_apply_speed_camera()
	art_only_image.texture = speed_preview_view.get_texture()
	if speed_panels_toggle.button_pressed:
		_add_speed_preview_panels(face, details, speed_preview_view)
	CARD_FACE.refresh_hud_view(speed_preview_view)

func _add_speed_preview_panels(face: CARD_FACE, details: DETAILS, viewport: SubViewport) -> void:
	# Render the same detail overlay used by single-card comparison at double
	# resolution, using its normal logical card size. Composite it into the
	# 3D face before the light halo so the optics retain their actual blending.
	var panels := SubViewport.new()
	panels.name = "SpeedPanelTexture"
	# Level tiles straddle the top edge of the card. Include their entire
	# overhang in the texture rather than clipping the negative Y coordinates.
	var panel_size := SINGLE_CARD_SIZE + Vector2(0.0, SPEED_PANEL_TOP_MARGIN)
	panels.size = Vector2i(panel_size * 2.0)
	panels.size_2d_override = Vector2i(panel_size)
	panels.size_2d_override_stretch = true
	panels.transparent_bg = true
	panels.disable_3d = true
	panels.gui_disable_input = true
	panels.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.add_child(panels)
	var holder := Control.new()
	panels.add_child(holder)
	holder.position = Vector2(0.0, SPEED_PANEL_TOP_MARGIN)
	holder.size = SINGLE_CARD_SIZE
	var overlay := OVERLAY.new()
	overlay.compact_type_padding = true
	overlay.reserve_speed_indicator_space = true
	holder.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.show_details(details)
	overlay.set_preview_controls_visible(false)
	# The card panel is a static reference surface for the lighting experiment.
	overlay.set_process(false)
	overlay.set_process_input(false)
	var material := face.get_face_material()
	material.set_shader_parameter("speed_preview_panel_texture", panels.get_texture())
	material.set_shader_parameter("speed_preview_panel_uv_rect", Vector4(0.0, SPEED_PANEL_TOP_MARGIN / panel_size.y, 1.0, SINGLE_CARD_SIZE.y / panel_size.y))
	if details.level > 0 and details.level_symbol != null:
		material.set_shader_parameter("speed_preview_panel_level_height", SPEED_LEVEL_STRIP_INSET / SINGLE_CARD_SIZE.y)
		_add_speed_level_strip(face, panels.get_texture(), panel_size.y)
	material.set_shader_parameter("speed_preview_panels_enabled", true)
	_refresh_speed_panel_texture(viewport, panels)


func _add_speed_level_strip(face: CARD_FACE, panel_texture: ViewportTexture, panel_height: float) -> void:
	# The entire level row sits on a thin plane that crosses the card's top
	# edge. The face material skips the corresponding band to avoid doubling it.
	var strip_height := SPEED_PANEL_TOP_MARGIN + SPEED_LEVEL_STRIP_INSET
	var mesh := QuadMesh.new()
	mesh.size = Vector2(face.width, face.height * strip_height / SINGLE_CARD_SIZE.y)
	var strip := MeshInstance3D.new()
	strip.name = "SpeedPreviewLevelStrip"
	strip.mesh = mesh
	strip.position = Vector3(0.0, face.height * (0.5 + (SPEED_PANEL_TOP_MARGIN - SPEED_LEVEL_STRIP_INSET) / (2.0 * SINGLE_CARD_SIZE.y)), face.get_thickness() * 0.5 + face.width * 0.0005)
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = SPEED_LEVEL_STRIP_SHADER
	material.set_shader_parameter("panel_texture", panel_texture)
	material.set_shader_parameter("strip_uv_height", strip_height / panel_height)
	strip.material_override = material
	face.get_node("CardBody").add_child(strip)


func _refresh_speed_panel_texture(viewport: SubViewport, panels: SubViewport) -> void:
	# Give the deferred footer layout and nested cost-icon render targets time
	# to settle before freezing the panel texture for zoom and pan.
	for _frame in range(5):
		await RenderingServer.frame_post_draw
		if not is_instance_valid(viewport) or not is_instance_valid(panels) or viewport != speed_preview_view:
			return
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	panels.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _on_window_size_changed() -> void:
	if single_resize_pending:
		return
	single_resize_pending = true
	await get_tree().process_frame
	if not is_inside_tree():
		return
	single_resize_pending = false
	if single_preview:
		_update_single_card_size()

func _current_canvas_scale() -> float:
	var window := get_window()
	if window == null:
		return 1.0
	var logical_width := get_viewport().get_visible_rect().size.x
	if logical_width <= 0.0 or window.size.x <= 0:
		return 1.0
	return float(window.size.x) / logical_width

func _nominal_canvas_scale() -> float:
	var window := get_window()
	if window == null:
		return 1.0
	var base_size := Vector2(window.content_scale_size)
	if base_size.x <= 0.0 or base_size.y <= 0.0:
		base_size = Vector2(
			ProjectSettings.get_setting("display/window/size/viewport_width", 1920),
			ProjectSettings.get_setting("display/window/size/viewport_height", 1080)
		)
	var screen_size := Vector2(DisplayServer.screen_get_size(window.current_screen))
	if screen_size.x <= 0.0 or screen_size.y <= 0.0:
		return 1.0
	return minf(screen_size.x / base_size.x, screen_size.y / base_size.y)

func _desired_single_card_size() -> Vector2:
	# Keep the card at its full-screen physical size when the window is
	# resized, then shrink it only if it and the notes panel would no longer
	# fit side by side in the row.
	var scale_factor := _nominal_canvas_scale() / maxf(_current_canvas_scale(), 0.001)
	var target := SINGLE_CARD_SIZE * scale_factor
	if content_row != null and content_row.size.x > 0.0 and content_row.size.y > 0.0:
		var notes_reserve := NOTES_PANEL_MIN_WIDTH * scale_factor + 24.0 * scale_factor + 16.0
		var available := Vector2(
			maxf(content_row.size.x - notes_reserve, 1.0),
			maxf(content_row.size.y - 16.0, 1.0)
		)
		var fit := minf(available.x / target.x, available.y / target.y)
		if fit < 1.0:
			target *= fit
	var width := floorf(target.x)
	return Vector2(width, floorf(width * SINGLE_CARD_SIZE.y / SINGLE_CARD_SIZE.x))

func _update_single_card_size() -> void:
	if single_holder == null:
		return
	var base_scale_factor := _nominal_canvas_scale() / maxf(_current_canvas_scale(), 0.001)
	var desired := _desired_single_card_size()
	var fit_ratio := desired.x / maxf(SINGLE_CARD_SIZE.x * base_scale_factor, 0.001)
	var notes_scale := base_scale_factor * minf(fit_ratio, 1.0)
	if not single_holder.custom_minimum_size.is_equal_approx(desired):
		single_holder.custom_minimum_size = desired
		var optics := single_holder.get_node_or_null("SpeedOptics") as Control
		if optics != null:
			var margin := desired.x * (756.0 - 700.0) / (2.0 * 700.0)
			optics.offset_left = -margin
			optics.offset_right = margin
	if single_notes_panel != null:
		single_notes_panel.custom_minimum_size = Vector2(
			maxf(180.0, NOTES_PANEL_MIN_WIDTH * notes_scale),
			0.0
		)
		single_notes_panel.add_theme_constant_override("separation", maxi(4, roundi(8.0 * notes_scale)))
	if single_panel != null:
		single_panel.add_theme_constant_override("separation", maxi(8, roundi(24.0 * notes_scale)))
	if notes_heading != null:
		notes_heading.add_theme_font_size_override("font_size", maxi(12, roundi(19.0 * notes_scale)))
	if notes_text_edit != null:
		notes_text_edit.add_theme_font_size_override("font_size", maxi(11, roundi(17.0 * notes_scale)))
	if notes_status != null:
		notes_status.add_theme_font_size_override("font_size", maxi(10, roundi(13.0 * notes_scale)))
	if notes_copy_button != null:
		notes_copy_button.add_theme_font_size_override("font_size", maxi(10, roundi(14.0 * notes_scale)))

func _show_single_preview() -> void:
	_update_single_card_size()
	if entries.is_empty():
		title.text = "No cards found"
		status.text = ""
		_render(single_holder, null, "")
		if notes_text_edit != null:
			current_note_key = ""
			notes_text_edit.editable = false
			_display_notes_document("")
		return
	var entry: Dictionary = entries[index]
	var card: Card = entry.card
	if entry.has("stone"):
		var stone: Dictionary = entry.stone
		title.text = "%s - %s  %d / %d" % [card.card_name, stone.label, index + 1, entries.size()]
	else:
		title.text = "%s  %d / %d%s" % [card.card_name, index + 1, entries.size(), " (alternate)" if entry.variant > 0 else ""]
	var path := _rightmost_comparison_path(entry)
	status.text = "" if not path.is_empty() else "Artwork unavailable"
	_render(single_holder, card, path)
	_show_notes_for_entry(entry)
	_update_single_card_size.call_deferred()

func _release_notes_focus() -> void:
	if notes_text_edit != null and notes_text_edit.has_focus():
		notes_text_edit.release_focus()

func _note_base_title(entry: Dictionary) -> String:
	var card: Card = entry.card
	var display_title := card.get_display_name_for_control().strip_edges()
	if display_title == "":
		display_title = str(card.card_name).strip_edges()
	if entry.has("stone"):
		return "%s - %s" % [display_title, str(entry.stone.label)]
	if int(entry.variant) > 0:
		return "%s (alternate)" % display_title
	return display_title

func _refresh_current_note_titles() -> void:
	current_note_titles.clear()
	var entry_by_key: Dictionary = {}
	var title_counts: Dictionary = {}
	for entry in all_entries:
		var key := _review_key(entry)
		if entry_by_key.has(key):
			continue
		entry_by_key[key] = entry
		var base_title := _note_base_title(entry)
		title_counts[base_title] = int(title_counts.get(base_title, 0)) + 1
	var used_titles: Dictionary = {}
	for entry in all_entries:
		var key := _review_key(entry)
		if current_note_titles.has(key):
			continue
		var note_title := _note_base_title(entry)
		if int(title_counts.get(note_title, 0)) > 1:
			var card: Card = entry.card
			var type_label := str(Card.CardType.keys()[card.card_type]).capitalize()
			note_title = "%s (%s)" % [note_title, type_label]
		if used_titles.has(note_title):
			var card: Card = entry.card
			note_title = "%s (%s)" % [
				note_title,
				_key(card.get_script().resource_path.get_file().get_basename())
			]
		var unique_title := note_title
		var suffix := 2
		while used_titles.has(unique_title):
			unique_title = "%s #%d" % [note_title, suffix]
			suffix += 1
		used_titles[unique_title] = true
		current_note_titles[key] = unique_title

func _title_for_note_key(key: String) -> String:
	if current_note_titles.has(key):
		return str(current_note_titles[key])
	if note_titles.has(key) and str(note_titles[key]) != "":
		return str(note_titles[key])
	return key

func _known_note_title_map() -> Dictionary:
	var titles_by_key: Dictionary = {}
	for key in current_note_titles:
		titles_by_key[str(current_note_titles[key])] = str(key)
	for key in note_titles:
		var note_title := str(note_titles[key])
		if note_title != "" and not titles_by_key.has(note_title):
			titles_by_key[note_title] = str(key)
	return titles_by_key

func _ensure_note_entry(entry: Dictionary) -> String:
	var key := _review_key(entry)
	if not note_titles.has(key):
		note_titles[key] = _title_for_note_key(key)
	if not notes_by_key.has(key):
		notes_by_key[key] = ""
	if key not in note_order:
		note_order.append(key)
		_save_notes()
	return key

func _build_notes_document() -> String:
	var sections := PackedStringArray()
	for key in note_order:
		var section_title := _title_for_note_key(key)
		var note := str(notes_by_key.get(key, ""))
		sections.append(section_title + ": " + note)
	return "\n\n".join(sections)

func _note_end_offset(caret_key: String) -> int:
	var offset := 0
	for note_index in note_order.size():
		if note_index > 0:
			offset += 2
		var key := note_order[note_index]
		var section_title := _title_for_note_key(key)
		var note := str(notes_by_key.get(key, ""))
		offset += section_title.length() + 2 + note.length()
		if key == caret_key:
			return offset
	return -1

func _display_notes_document(caret_key: String) -> void:
	if notes_text_edit == null:
		return
	loading_note = true
	notes_text_edit.text = _build_notes_document()
	if caret_key != "":
		var offset := _note_end_offset(caret_key)
		if offset >= 0:
			var before := notes_text_edit.text.substr(0, offset)
			var line := before.count("\n")
			var last_newline := before.rfind("\n")
			var column := before.length() if last_newline < 0 else before.length() - last_newline - 1
			notes_text_edit.set_caret_line(line, true, false)
			notes_text_edit.set_caret_column(column, true)
	loading_note = false
	_update_notes_controls()

func _show_notes_for_entry(entry: Dictionary) -> void:
	if notes_text_edit == null:
		return
	current_note_key = _ensure_note_entry(entry)
	notes_text_edit.editable = true
	_display_notes_document(current_note_key)
	_set_notes_status("Autosaved")

func _parse_notes_document(text: String) -> Dictionary:
	var known_titles := _known_note_title_map()
	var titles: Array = known_titles.keys()
	titles.sort_custom(func(a: Variant, b: Variant) -> bool:
		return str(a).length() > str(b).length()
	)
	var parsed_order: Array[String] = []
	var parsed_notes: Dictionary = {}
	var current_key := ""
	var current_lines := PackedStringArray()
	for raw_line in text.split("\n", true):
		var line := str(raw_line)
		var matched_key := ""
		var matched_rest := ""
		for title_value in titles:
			var candidate_title := str(title_value)
			var prefix := candidate_title + ":"
			if line.begins_with(prefix):
				matched_key = str(known_titles[title_value])
				matched_rest = line.substr(prefix.length())
				if matched_rest.begins_with(" "):
					matched_rest = matched_rest.substr(1)
				break
		if matched_key != "":
			if current_key != "":
				_commit_parsed_note_section(current_key, current_lines, parsed_order, parsed_notes)
			current_key = matched_key
			current_lines = PackedStringArray([matched_rest])
		elif current_key != "":
			current_lines.append(line)
	if current_key != "":
		_commit_parsed_note_section(current_key, current_lines, parsed_order, parsed_notes)
	return {"order": parsed_order, "notes": parsed_notes}

func _commit_parsed_note_section(
	key: String,
	lines: PackedStringArray,
	parsed_order: Array[String],
	parsed_notes: Dictionary
) -> void:
	var end := lines.size()
	while end > 0 and str(lines[end - 1]) == "":
		end -= 1
	var kept := PackedStringArray()
	for line_index in end:
		kept.append(str(lines[line_index]))
	var note := "\n".join(kept)
	if parsed_notes.has(key):
		var existing := str(parsed_notes[key])
		parsed_notes[key] = note if existing == "" else existing + "\n\n" + note
		if existing == "" and note != "":
			parsed_notes[key] = note
		return
	parsed_order.append(key)
	parsed_notes[key] = note

func _on_notes_text_changed() -> void:
	if loading_note or notes_text_edit == null:
		return
	var parsed := _parse_notes_document(notes_text_edit.text)
	note_order.clear()
	for raw_key in parsed.order:
		note_order.append(str(raw_key))
	notes_by_key = parsed.notes
	_set_notes_status("Autosaved" if _save_notes() else "Save failed")
	_update_notes_controls()

func _save_notes() -> bool:
	for key in note_order:
		note_titles[key] = _title_for_note_key(key)
	var payload := {
		"version": 1,
		"order": note_order,
		"titles": note_titles,
		"notes": notes_by_key,
	}
	var file := FileAccess.open(NOTES_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	return true

func _load_notes() -> void:
	note_order.clear()
	note_titles.clear()
	notes_by_key.clear()
	if not FileAccess.file_exists(NOTES_PATH):
		return
	var file := FileAccess.open(NOTES_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not (parsed is Dictionary):
		return
	var data := parsed as Dictionary
	var raw_order: Variant = data.get("order", [])
	if raw_order is Array:
		for raw_key in raw_order:
			var key := str(raw_key)
			if key != "" and key not in note_order:
				note_order.append(key)
	var raw_titles: Variant = data.get("titles", {})
	if raw_titles is Dictionary:
		for raw_key in raw_titles:
			note_titles[str(raw_key)] = str(raw_titles[raw_key])
	var raw_notes: Variant = data.get("notes", {})
	if raw_notes is Dictionary:
		for raw_key in raw_notes:
			var key := str(raw_key)
			notes_by_key[key] = str(raw_notes[raw_key])
			if key not in note_order:
				note_order.append(key)
	for key in note_order:
		if not notes_by_key.has(key):
			notes_by_key[key] = ""
		if not note_titles.has(key):
			note_titles[key] = _title_for_note_key(key)

func _copy_all_notes() -> void:
	if notes_text_edit == null:
		return
	var text := notes_text_edit.text
	if text.is_empty():
		_set_notes_status("Nothing to copy")
		return
	DisplayServer.clipboard_set(text)
	_set_notes_status("All notes copied")
	get_tree().create_timer(1.8).timeout.connect(_restore_notes_status)

func _restore_notes_status() -> void:
	if is_instance_valid(notes_status) and notes_status.text == "All notes copied":
		_set_notes_status("Autosaved")

func _set_notes_status(text: String) -> void:
	if notes_status != null:
		notes_status.text = text

func _update_notes_controls() -> void:
	if notes_copy_button != null and notes_text_edit != null:
		notes_copy_button.disabled = notes_text_edit.text.is_empty()

func _rightmost_comparison_path(entry: Dictionary) -> String:
	if entry.has("stone"):
		var stone: Dictionary = entry.stone
		for path: String in [str(stone.rect), str(stone.original)]:
			if _art_path_available(path):
				return path
		return ""
	return SELECTED_ART.selected_path(entry.card, str(entry.original), int(entry.variant))

func _art_path_available(path: String) -> bool:
	return not path.is_empty() and (ResourceLoader.exists(path, "Texture2D") or FileAccess.file_exists(path))

func _comparison_paths(entry: Dictionary) -> Dictionary:
	var card: Card = entry.card
	var rect_path := _rectangular_path(card, entry.original, entry.variant)
	var revision_path := _title_clearance_path(entry)
	var edge_repair := str(ROUND18_ART_REVIEW.get(_review_key(entry), ""))
	var final_frame := str(ROUND17_ART_REVIEW.get(_review_key(entry), ""))
	var recentered_frame := str(ROUND16_ART_REVIEW.get(_review_key(entry), ""))
	var adjusted_frame := str(ROUND15_ART_REVIEW.get(_review_key(entry), ""))
	var tight_frame := str(ROUND14_ART_REVIEW.get(_review_key(entry), ""))
	var exact_frame := str(ROUND13_ART_REVIEW.get(_review_key(entry), ""))
	var repair := str(ROUND12_ART_REVIEW.get(_review_key(entry), ""))
	var newest := str(ROUND11_ART_REVIEW.get(_review_key(entry), ""))
	var latest := str(LATEST_ART_REVIEW.get(_review_key(entry), ""))
	var round7 := str(ROUND7_ART_REVIEW.get(_review_key(entry), ""))
	var review := str(ART_REVIEW.get(_review_key(entry), ""))
	if not review.is_empty():
		var legacy_path := _legacy_title_clearance_path(entry)
		if not legacy_path.is_empty() and FileAccess.file_exists(legacy_path):
			rect_path = legacy_path
	if not round7.is_empty() and round7 != "@round6":
		var previous_path := _round6_path(entry)
		if not previous_path.is_empty() and previous_path != revision_path and FileAccess.file_exists(previous_path):
			rect_path = previous_path
	if not latest.is_empty():
		var previous_path := _round7_path(entry)
		# Compare the two requested small adjustments directly against their
		# round-6 baseline, not the overly wide round-7 attempt.
		if _review_key(entry) in ["asagthedestroyer:0", "humbabatheterrible:0"]:
			previous_path = _round6_path(entry)
		if not previous_path.is_empty() and previous_path != revision_path and FileAccess.file_exists(previous_path):
			rect_path = previous_path
	if not newest.is_empty():
		var previous_path := _round10_path(entry)
		if not previous_path.is_empty() and previous_path != revision_path and FileAccess.file_exists(previous_path):
			rect_path = previous_path
	if not repair.is_empty():
		var previous_path := _round11_path(entry)
		if not previous_path.is_empty() and previous_path != revision_path and FileAccess.file_exists(previous_path):
			rect_path = previous_path
	if not exact_frame.is_empty():
		var previous_path := _round12_path(entry)
		if not previous_path.is_empty() and previous_path != revision_path and FileAccess.file_exists(previous_path):
			rect_path = previous_path
	if not tight_frame.is_empty():
		var previous_path := _round13_path(entry)
		if not previous_path.is_empty() and previous_path != revision_path and FileAccess.file_exists(previous_path):
			rect_path = previous_path
	if not adjusted_frame.is_empty():
		var previous_path := _round14_path(entry)
		if not previous_path.is_empty() and previous_path != revision_path and FileAccess.file_exists(previous_path):
			rect_path = previous_path
	if not recentered_frame.is_empty():
		var previous_path := _round15_path(entry)
		if not previous_path.is_empty() and previous_path != revision_path and FileAccess.file_exists(previous_path):
			rect_path = previous_path
	if not final_frame.is_empty():
		var previous_path := _round16_path(entry)
		if not previous_path.is_empty() and previous_path != revision_path and FileAccess.file_exists(previous_path):
			rect_path = previous_path
	if not edge_repair.is_empty():
		var previous_path := _round17_path(entry)
		if not previous_path.is_empty() and previous_path != revision_path and FileAccess.file_exists(previous_path):
			rect_path = previous_path
	return {
		"rect": rect_path,
		"revision": revision_path,
		"petrified": _petrified_path(card, str(entry.original), int(entry.variant)),
		"original": str(entry.original),
		"edge_repair": edge_repair,
		"final_frame": final_frame,
		"recentered_frame": recentered_frame,
		"adjusted_frame": adjusted_frame,
		"tight_frame": tight_frame,
		"exact_frame": exact_frame,
		"repair": repair,
		"newest": newest,
		"latest": latest,
		"round7": round7,
		"review": review,
	}

func _show_comparison() -> void:
	if entries.is_empty():
		title.text = "No cards found"
		status.text = ""
		column_panels[2].hide()
		column_panels[3].hide()
		for holder in columns:
			_render(holder, null, "")
		return
	var entry := entries[index]
	var card: Card = entry.card
	if entry.has("stone"):
		var stone: Dictionary = entry.stone
		title.text = "%s - %s  %d / %d" % [card.card_name, stone.label, index + 1, entries.size()]
		status.text = ""
		column_labels[0].text = "Current art (square crop)"
		column_labels[1].text = "Rectangular art"
		column_panels[2].hide()
		column_panels[3].hide()
		_render(columns[0], card, stone.original)
		_render(columns[1], card, stone.rect)
		_render(columns[2], card, "")
		_render(columns[3], card, "")
		return
	var paths := _comparison_paths(entry)
	var rect_path: String = paths.rect
	var revision_path: String = paths.revision
	var petrified_path: String = paths.petrified
	var edge_repair: String = paths.edge_repair
	var final_frame: String = paths.final_frame
	var recentered_frame: String = paths.recentered_frame
	var adjusted_frame: String = paths.adjusted_frame
	var tight_frame: String = paths.tight_frame
	var exact_frame: String = paths.exact_frame
	var newest: String = paths.newest
	var latest: String = paths.latest
	var round7: String = paths.round7
	var review: String = paths.review
	column_labels[0].text = "Current art"
	column_labels[2].text = "Petrified art"
	column_labels[3].text = "Revised artwork" if not edge_repair.is_empty() or not final_frame.is_empty() or not recentered_frame.is_empty() or not adjusted_frame.is_empty() or not tight_frame.is_empty() or not exact_frame.is_empty() or not newest.is_empty() or not latest.is_empty() or not round7.is_empty() or not review.is_empty() else "Title-bar revision"
	var has_revision := not revision_path.is_empty()
	var has_petrified := _art_path_available(petrified_path)
	title.text = "%s  %d / %d%s" % [card.card_name, index + 1, entries.size(), " (alternate)" if entry.variant > 0 else ""]
	status.text = "Rectangular artwork unavailable" if rect_path.is_empty() else ""
	if rect_path.get_file().get_basename().ends_with("Review"):
		status.text = "Replacement artwork for review"
	column_labels[1].text = "Previous rectangular" if has_revision else "Rectangular art"
	column_panels[2].visible = has_petrified
	column_panels[3].visible = has_revision
	if review == "@original" and latest.is_empty() and round7.is_empty():
		status.text = "Reverted to the exact original artwork"
	elif has_revision and not FileAccess.file_exists(revision_path):
		status.text = "Revision not yet available"
	_render(columns[0], card, entry.original)
	_render(columns[1], card, rect_path)
	_render(columns[2], card, petrified_path)
	_render(columns[3], card, revision_path)

func _preview_details_for_card(card: Card) -> DETAILS:
	var details := DETAILS.new()
	details.display_name = card.get_display_name_for_control()
	details.card_type = str(Card.CardType.keys()[card.card_type]).capitalize()
	details.card_types = PackedStringArray(CardSubtypes.visible_subtypes(card.get_subtypes()))
	if card.has_method("get_face_type_runs"):
		details.type_runs = card.call("get_face_type_runs")
	if card.has_method("get_face_stat_previews"):
		details.stat_previews = card.call("get_face_stat_previews")
	details.culture = card.culture
	details.level = card.get_effective_level()
	details.level_symbol = LevelSymbolRow.get_symbol_texture_for_card(card)
	details.mana_cost = card.mana_cost
	details.sacrifice_cost = card.sacrifice_cost
	details.discard_cost = card.discard_cost
	details.speed = card.get_effective_speed() if speed_rank_select.selected == 0 else speed_rank_select.selected
	details.strength = card.get_effective_strength()
	details.resilience = card.get_effective_resilience()
	details.ability_text = card.get_display_ability_text()
	return details


func _render(holder: Control, card: Card, path: String) -> void:
	for child in holder.get_children():
		holder.remove_child(child)
		child.queue_free()
	if path.is_empty():
		return
	# Freshly generated PNGs may not have been imported by the editor yet.
	var texture: Texture2D = null
	if ResourceLoader.exists(path, "Texture2D"):
		texture = UITextureCache.get_texture(path)
	if texture == null and FileAccess.file_exists(path):
		var image := Image.new()
		if image.load(ProjectSettings.globalize_path(path)) == OK:
			texture = ImageTexture.create_from_image(image)
	if texture == null:
		return
	var config := {
		"card_name": card.get_display_name_for_control(),
		"art_texture": texture,
		"art_region": Rect2(Vector2.ZERO, texture.get_size()),
		"art_only": true,
		"level": card.get_effective_level(),
		"attack": card.get_effective_strength(),
		"defense": card.get_effective_resilience(),
	}
	if card.has_method("get_face_type_runs"):
		config["type_runs"] = card.call("get_face_type_runs")
	if card.has_method("get_face_stat_previews"):
		config["stat_previews"] = card.call("get_face_stat_previews")
	var face := CARD_FACE.new()
	CARD_FACE.configure_from_face(face, config)
	face.set_face_mode(CARD_FACE.FaceMode.LIT_BEVEL)
	var details := _preview_details_for_card(card)
	face.preview_details = details
	# Speed is shown by the side lights: creatures and non-god cards that
	# have a meaningful response speed.
	face.show_speed_indicator = card.card_type != Card.CardType.GOD and (card.card_type == Card.CardType.CREATURE or details.speed > 1)
	var viewport := CARD_FACE.create_hud_viewport(face, Vector2i(700, 1132))
	holder.add_child(viewport)
	var art := TextureRect.new()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.texture = viewport.get_texture()
	var preview_material := ShaderMaterial.new()
	preview_material.shader = PREVIEW_SHADER
	art.material = preview_material
	holder.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var overlay := OVERLAY.new()
	overlay.compact_type_padding = true
	overlay.reserve_speed_indicator_space = face.show_speed_indicator
	overlay.enable_keyword_hovers = true
	art.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.show_details(details)
	overlay.set_preview_controls_visible(false)
	if face.show_speed_indicator and details.speed >= 0:
		_add_comparison_optics(holder, viewport)
	CARD_FACE.refresh_hud_view(viewport)


func _add_comparison_optics(holder: Control, art_viewport: SubViewport) -> void:
	# Same camera geometry and same 3D world, but an optical-only pass.
	# This avoids the parchment and stat panels covering the ends of the
	# lights. The slightly wider viewport preserves glow beyond the edge
	# without changing the existing card or panel dimensions.
	var source_camera := art_viewport.get_camera_3d()
	if source_camera == null:
		return
	source_camera.cull_mask &= ~(SPEED_INDICATOR.LIGHT_LAYER | SPEED_INDICATOR.OPTICS_LAYER)
	var optics_viewport := SubViewport.new()
	optics_viewport.name = "SpeedOpticsView"
	optics_viewport.size = Vector2i(756, 1132)
	optics_viewport.transparent_bg = true
	optics_viewport.gui_disable_input = true
	optics_viewport.msaa_3d = Viewport.MSAA_2X
	optics_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	optics_viewport.world_3d = art_viewport.find_world_3d()
	holder.add_child(optics_viewport)
	var camera := Camera3D.new()
	camera.projection = source_camera.projection
	camera.keep_aspect = source_camera.keep_aspect
	camera.size = source_camera.size
	camera.position = source_camera.position
	camera.rotation = source_camera.rotation
	camera.near = source_camera.near
	camera.far = source_camera.far
	camera.cull_mask = SPEED_INDICATOR.OPTICS_LAYER
	camera.current = true
	optics_viewport.add_child(camera)
	var optics := TextureRect.new()
	optics.name = "SpeedOptics"
	optics.mouse_filter = Control.MOUSE_FILTER_IGNORE
	optics.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	optics.stretch_mode = TextureRect.STRETCH_SCALE
	optics.texture = optics_viewport.get_texture()
	var optics_material := ShaderMaterial.new()
	optics_material.shader = PREVIEW_SHADER
	optics_material.set_shader_parameter("cutout", true)
	optics.material = optics_material
	holder.add_child(optics)
	optics.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := holder.custom_minimum_size.x * (756.0 - 700.0) / (2.0 * 700.0)
	optics.offset_left = -margin
	optics.offset_right = margin
	CARD_FACE.refresh_hud_view(optics_viewport)
