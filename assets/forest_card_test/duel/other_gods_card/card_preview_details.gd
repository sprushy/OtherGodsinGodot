extends Resource
## Printed Other Gods stats for the enlarged preview.

@export var display_name := ""
@export var card_type := ""
@export var card_types: PackedStringArray
@export var culture := ""
@export var level := 0
@export var level_symbol: Texture2D
@export var mana_cost := 0
@export var sacrifice_cost := 0
@export var discard_cost := 0
@export var speed := 0
@export var strength := 0
@export var resilience := 0
@export var type_runs: Array = []
@export var stat_previews: Dictionary = {}
var base_strength := 0
var base_resilience := 0
var show_stat_modifiers := false
var buff_badges: Array = []
var debuff_badges: Array = []
@export_multiline var ability_text := ""


# Broad classes and rules markers are programmatic, not printed types.
# Legendary and Token remain visible.
const HIDDEN_SUBTYPE_LABELS := [
	"active god", "charm", "creature", "equipment", "god", "hex",
	"magic", "magical", "permanent", "physical", "power", "spell", "structure",
	"targeting",
]


func get_display_types() -> PackedStringArray:
	var types := PackedStringArray()
	for label in [card_type] + Array(card_types):
		var text := str(label).strip_edges()
		if text.is_empty():
			continue
		var already_listed := false
		for existing in types:
			if existing.to_lower() == text.to_lower():
				already_listed = true
				break
		if not already_listed:
			types.append(text)
	return filter_display_types(types)


static func filter_display_types(types: PackedStringArray) -> PackedStringArray:
	var displayed := PackedStringArray()
	for type in types:
		var label := type.strip_edges()
		var lower := label.to_lower()
		if lower.is_empty() or lower == "card" or lower in HIDDEN_SUBTYPE_LABELS:
			continue
		displayed.append(label)
	return displayed
