# BaseCard.gd
extends Card
class_name BaseCard

const SACRIFICE_COST_ICON_PATH := "res://images/ui/cursors/BloodySacrificeCursor.png"
const DISCARD_COST_ICON_PATH := "res://images/ui/deck/card_back_painted.png"

# The dedicated-server export excludes UI textures, and gameplay scripts must
# not force them into the pack with a compile-time preload. The textures are
# loaded on first use by the client UI only; the server never renders them.
static var _sacrifice_cost_icon_texture: Texture2D = null
static var _discard_cost_icon_texture: Texture2D = null


static func get_sacrifice_cost_icon_texture() -> Texture2D:
	if _sacrifice_cost_icon_texture == null:
		_sacrifice_cost_icon_texture = load(SACRIFICE_COST_ICON_PATH) as Texture2D
	return _sacrifice_cost_icon_texture


static func get_discard_cost_icon_texture() -> Texture2D:
	if _discard_cost_icon_texture == null:
		_discard_cost_icon_texture = load(DISCARD_COST_ICON_PATH) as Texture2D
	return _discard_cost_icon_texture

var uid: String = ""

static var _uid_counter: int = 0

func _init() -> void:
	uid = _generate_uid()

func _generate_uid() -> String:
	_uid_counter += 1
	# In a real multiplayer game, the server should assign these or use a UUID.
	# For now, we'll use a prefix to distinguish local IDs.
	return "card_" + str(Time.get_ticks_msec()) + "_" + str(_uid_counter)

func assign_fresh_uid() -> void:
	uid = _generate_uid()

# Keyword definitions - displayed as hover tooltips in ability text.
const KEYWORD_TEXT_COLORS := {
	"Physical": "#555d65",
	"Magical": "#67449c",
	"Token": "#927017",
	"Immune": "#94651f",
	"Bind": "#67449c",
	"Allied": "#216d83",
	"Friendly": "#9a641d",
	"Poison": "#287344",
	"Sleep": "#405c9e",
	"Resurrect": "#23804e",
	"Prime": "#3158a0",
	"Scouts": "#367e96",
	"Reveal": "#c65342",
	"Void": "#8130b4",
	"Mute": "#626d7d",
	"Lock": "#94651f",
	"Unlock": "#94651f",
	"Equip": "#94651f",
	"Prepare": "#3158a0",
	"Half": "#666a31",
	"Relock": "#94651f",
	"Convert": "#a16b12",
	"Immortal": "#94651f",
	"Shelve": "#a05c36",
	"Harbor": "#20756d",
	"Enslave": "#8b2030",
	"Destroyed": "#555d65",
	"Perish": "#69717b",
	"Slain": "#a32932",
	"Reach": "#345f82",
	"Ranged": "#456630",
	"Dodge": "#345f82",
	"Frontlined": "#345f82",
	"Passive": "#666a31",
	"Upkeep": "#666a31",
	"Impact": "#b24d17",
	"Imbue": "#087c80",
	"Ascend": "#a16b12",
	"Wake": "#a25c20",
	"Leech": "#852e61",
	"Returns": "#456630",
	"Search": "#3158a0",
	"Acquire": "#3158a0",
	"Shuffle": "#3158a0",
	"Slay": "#a32932",
	"Engage": "#a32932",
	"Mill": "#555d65",
	"Shift": "#67449c",
	"Incorporeal": "#397d91",
	"Petrify": "#484b50",
	"Paralyze": "#927017",
	"Terror": "#792d35",
	"God Death": "#792d35",
}

const LOSS_TEXT_COLOR := "#b02028"
const GAIN_TEXT_COLOR := "#23753b"

const KEYWORD_HINTS = {
	"Patriarch Rule": "Your deck may only include cards of this God's culture or Neutral cards, except for Gods.",
	"Matriarch Rule": "Your deck may only include cards of this God's culture or Neutral cards, except for Gods.",
	"Physical": "Creatures, Structures and Equipment are Physical cards.",
	"Magical": "Spells, Hexes and Charms are Magical cards.",
	"Token": "A card created by an effect.",
	"Immune": "Unaffected by the specified effects.",
	"Bind": "Attach this card to the chosen card. It remains on the field while the bound card remains on the field.",
	"Status": "A change applied to a card, such as Sleep, Poison, Mute or a stat modifier. Removing Status clears applied changes. Continuous effects may apply again.",
	"Allied": "Other cards you control. The card with this ability is excluded.",
	"Friendly": "Cards you control, including the card with this ability if it qualifies.",
	"Void": "Send this card to the Abyss - removed from the game.",
	"Immortal": "This card cannot be destroyed.",
	"Sleep": "This creature cannot take any actions while asleep and is put into defensive stance.",
	"Mute": "Suppresses all abilities while applied. Muted Powers cannot be unlocked or activated. Mute can also cancel an activation on the stack, or apply to only certain abilities if specified.",
	"Shelve": "Send this card to the bottom of its owner's deck.",
	"Convert": "Move followers from the opponent to you - they switch sides.",
	"Enslave": "Take control of an opposing creature. It cannot use its abilities, but it can still attack and intercept. Removing this status (e.g. Exorcism) returns the creature to its owner.",
	"Mill": "Put a card from the top of a deck into the graveyard.",
	"Engage": "Enter combat with another card, usually by attacking it or intercepting its attack.",
	"Reach": "Can intercept regardless of position.",
	"Ranged": "Can attack creatures and structures from the Reserve line in Aggressive stance.",
	"Passive": "This effect is always active while this card remains in play.",
	"Impact": "This effect triggers when this card enters the field from your hand.",
	"Imbue": "Weapons equipped from your hand gain an added effect.",
	"Reveal": "This ability activates when this card becomes visible, such as when it exits stealth or is turned face-up.",
	"Destroyed": "This effect triggers when this creature is destroyed.",
	"Activate": "Use this card's activated ability.",
	"Ascend": "Raise a level 7 creature to replace your God.",
	"Lock": "Turn a face-up power face-down.",
	"Unlock": "Turn a face-down Power face-up by paying its unlock cost.",
	"Equip": "Attach this card to an eligible creature.",
	"Prepare": "Place an eligible card face-down on the field for later use.",
	"Half": "Divide by two, rounding down unless stated otherwise.",
	"Relock": "Turn a face-up power face-down again.",
	"Resurrect": "Return a destroyed card from the graveyard to the field.",
	"Wake": "Remove Sleep from a creature.",
	"Leech": "Steal the listed stats from each affected target, reducing them and increasing this card by the same amount.",
	"Returns": "This card enters the field from the Abyss.",
	"Search": "Look through your deck for a card, then shuffle.",
	"Acquire": "Add a card to your hand.",
	"Dodge": "This creature cannot be attacked by creatures with lower speed.",
	"Shuffle": "Randomize the specified deck. When shuffling a card, return it to its owner's deck, then randomize that deck.",
	"Prime": "Put a card on top of your deck.",
	"Scouts": "Look privately at the indicated number of cards from the top of a deck." ,
	"Perish": "This effect triggers when this card is sent from the field to the graveyard.",
	"Frontlined": "This effect applies while this card is in the frontline.",
	"Upkeep": "This effect happens during upkeep at the beginning of your turn.",
	"Harbor": "Place a qualifying card under this card. While Harbored, it counts as on the field for effects and requirements, keeps its passive abilities, and may use its activated abilities.",
	"Shift": "Minor Action, once per turn (unless stated otherwise): Switch this card between its listed forms.",
	"Incorporeal": "Can only engage and be engaged by Spirits or Mages. Immune to Sleep and Poison.",
	"Slay": "This effect triggers when this card destroys another creature in combat.",
	"Slain": "This card was destroyed in combat and sent to the graveyard.",
	"Champion's Call": "Summon this god's matching Active God. This counts as your normal summon for the turn. You may Shelve cards from your hand to pay 4 mana each toward its summon cost. Halve the Follower damage dealt by the Active God summoned this way.",
	"Brood Slots": "Instead of powers, each Brood Slot can hold different face-up Ancient Demons or Dragons with up to 6 total levels.",
	"Brood Slot": "Instead of powers, each Brood Slot can hold different face-up Ancient Demons or Dragons with up to 6 total levels.",
	"Stone Infant": "Token creature with 17 STR, 17 RES, 1 SPD, and the types Token, Human, Stone, and Golem.",
	"Stone Skin": "This creature cannot be sent to the graveyard by combat destruction.",
	"Terror": "When this card enters the field, return a lower-level opposing creature to its owner's hand.",
	"God Death": "If you have no face-up God, you gain 1 less upkeep mana and lose 7 followers at upkeep.",
	"Petrify": "Turn a creature into a Stone structure. It stops being a creature, loses all abilities, and its STR and SPD become 0 until the petrification ends.",
	"Paralyze": "This creature cannot move, switch stance, attack, or intercept.",
	"Poison": "This creature loses 5 Res at the start of each of its owner's turns. If this brings its Res to 0 or below, it dies.",	"Fractions": "When an ability asks for a fraction of a value, such as half, Other Gods rounds down unless the card specifically says otherwise.",
}

static var _fractional_terms_regex: RegEx
static var _relationship_terms_regex: RegEx
static var _classification_terms_regex: RegEx
static var _gain_loss_terms_regex: RegEx
static var _signed_stat_regex: RegEx
static var _convert_amount_regex: RegEx
static var _tactic_counter_regex: RegEx
static var _mana_cost_is_regex: RegEx
static var _labeled_mana_costs_regex: RegEx
static var _mana_shorthand_regex: RegEx
static var _pay_mana_phrases_regex: RegEx
static var _pay_variable_mana_phrases_regex: RegEx
static var _cost_number_regex: RegEx
static var _numeric_mana_phrases_regex: RegEx
static var _standalone_mana_regex: RegEx
static var _sacrifice_shorthand_regex: RegEx
static var _sacrifice_numeric_regex: RegEx
static var _sacrifice_article_regex: RegEx
static var _sacrifice_number_regex: RegEx
static var _discard_shorthand_regex: RegEx
static var _discard_numeric_regex: RegEx
static var _discard_qualifier_regex: RegEx
static var _discard_number_regex: RegEx

# Memoized rules-text decoration. The decorated result is a pure function of
# the input text (plus icon size), so a cached entry can never contain
# anything a caller did not already pass in. The cache is bounded so dynamic
# texts cannot grow it without limit; clearing just re-computes entries.
const DECORATED_TEXT_CACHE_LIMIT := 2048
static var _decorated_text_cache: Dictionary = {}

static func get_keyword_description_bbcode(keyword: String, icon_size: int = 16) -> String:
	var text := str(KEYWORD_HINTS.get(keyword, ""))
	if keyword == "God Death":
		# Hover payloads stay plain text; the rich tooltip renders the mana asset and Upkeep.
		text = text.replace("upkeep", "[b]Upkeep[/b]")
		return apply_keyword_hints(apply_cost_symbols(text, icon_size))
	return text

static func _escape_hint_text(text: String) -> String:
	return text.replace("\"", "&quot;")

static func ability_text_uses_fractions(text: String) -> bool:
	if _fractional_terms_regex == null:
		_fractional_terms_regex = RegEx.create_from_string("(?i)\\b(halve|halved|halves|half|divided by|fractions?|fractional)\\b")
	return _fractional_terms_regex.search(text) != null

static func mark_relationship_keywords(text: String) -> String:
	if _relationship_terms_regex == null:
		_relationship_terms_regex = RegEx.create_from_string("(?i)(?<!\\[b\\])\\b(?:allied|friendly)\\b")
	return _relationship_terms_regex.sub(text, "[b]$0[/b]", true)

static func mark_classification_keywords(text: String) -> String:
	if _classification_terms_regex == null:
		_classification_terms_regex = RegEx.create_from_string("(?i)(?<!\\[b\\])\\b(physical|magical|token|immune|sleep|poison|upkeep)\\b")
	var matches := _classification_terms_regex.search_all(text)
	var result := text
	for index in range(matches.size() - 1, -1, -1):
		var found := matches[index]
		var keyword := found.get_string().capitalize()
		result = result.substr(0, found.get_start()) + "[b]%s[/b]" % keyword + result.substr(found.get_end())
	return result

static func color_gain_loss_words(text: String) -> String:
	if _gain_loss_terms_regex == null:
		_gain_loss_terms_regex = RegEx.create_from_string("(?i)(?:\\[b\\](gains?|loses?)\\[/b\\]|\\b(gains?|loses?)\\b)(?:[ \\t]+([+−-]?(?:\\d+|X))\\b)?")
	# In a single gain/loss clause, the same colour extends to every listed stat amount.
	var list_regex := RegEx.create_from_string("(?i)\\b(gains?|loses?)\\s+\\d+\\s+(?:Str|Res|Spd|Lvl)\\b((?:\\s*(?:,\\s*(?:and\\s+)?|and\\s+)\\d+\\s+(?:Str|Res|Spd|Lvl)\\b)+)")
	var amounts_regex := RegEx.create_from_string("(?i)\\b(\\d+)\\s+(?=(?:Str|Res|Spd|Lvl)\\b)")
	var result := text
	var lists := list_regex.search_all(text)
	for index in range(lists.size() - 1, -1, -1):
		var listed := lists[index]
		var list_color := GAIN_TEXT_COLOR if listed.get_string(1).to_lower().begins_with("gain") else LOSS_TEXT_COLOR
		var rest := amounts_regex.sub(listed.get_string(2), "[color=%s][b]$1[/b][/color]\u00a0" % list_color, true)
		result = result.substr(0, listed.get_start(2)) + rest + result.substr(listed.get_end(2))
	var matches := _gain_loss_terms_regex.search_all(result)
	for index in range(matches.size() - 1, -1, -1):
		var found := matches[index]
		var word := found.get_string(1) if not found.get_string(1).is_empty() else found.get_string(2)
		var color := GAIN_TEXT_COLOR if word.to_lower().begins_with("gain") else LOSS_TEXT_COLOR
		var number := found.get_string(3)
		var phrase := word if number.is_empty() else word + "\u2060\u00a0\u2060" + number
		result = result.substr(0, found.get_start()) + "[color=%s][b]%s[/b][/color]" % [color, phrase] + result.substr(found.get_end())
	return result

static func color_signed_stat_numbers(text: String) -> String:
	if _signed_stat_regex == null:
		_signed_stat_regex = RegEx.create_from_string("(?i)(?<![\\w])[-+−]\\d+(?=\\s+(?:STR|RES|SPD|LVL)\\b)")
	var matches := _signed_stat_regex.search_all(text)
	var result := text
	for index in range(matches.size() - 1, -1, -1):
		var found := matches[index]
		var number := found.get_string()
		var color := GAIN_TEXT_COLOR if number.begins_with("+") else LOSS_TEXT_COLOR
		var suffix := result.substr(found.get_end())
		if suffix.begins_with(" "):
			suffix = "\u00a0" + suffix.substr(1)
		result = result.substr(0, found.get_start()) + "[color=%s][b]%s[/b][/color]" % [color, number] + suffix
	return result

static func color_convert_amounts(text: String) -> String:
	if _convert_amount_regex == null:
		_convert_amount_regex = RegEx.create_from_string("(?i)\\bConvert(?:\\[/b\\])?\\s+(\\d+)\\b")
	var matches := _convert_amount_regex.search_all(text)
	var result := text
	for index in range(matches.size() - 1, -1, -1):
		var found := matches[index]
		result = result.substr(0, found.get_start(1)) + "[color=%s][b]%s[/b][/color]" % [KEYWORD_TEXT_COLORS["Convert"], found.get_string(1)] + result.substr(found.get_end(1))
	return result

# Wraps bold keywords in [hint=...] BBCode so RichTextLabel shows tooltips.
static func mark_ability_names(text: String) -> String:
	var name_pattern := RegEx.create_from_string("(?m)^([A-Z][A-Za-z'’ -]*?)(?= [(]| [0-9]+ mana:|:)")
	var matches := name_pattern.search_all(text)
	var result := text
	for index in range(matches.size() - 1, -1, -1):
		var found := matches[index]
		result = result.substr(0, found.get_start(1)) + "[b]" + found.get_string(1) + "[/b]" + result.substr(found.get_end(1))
	return result

static func apply_keyword_hints(text: String) -> String:
	var cache_key := "k\u001f%s" % text
	if _decorated_text_cache.has(cache_key):
		return _decorated_text_cache[cache_key]
	var result := color_convert_amounts(color_signed_stat_numbers(color_gain_loss_words(mark_classification_keywords(mark_relationship_keywords(mark_ability_names(text))))))
	# Scout at the beginning of a costed ability line is its name, not a keyword.
	var scout_name := RegEx.create_from_string("(?m)^\\[b\\]Scout\\[/b\\](?= (?:[0-9]|\\[font=))")
	result = scout_name.sub(result, "[b]__SCOUT_ABILITY_NAME__[/b]", true)
	for keyword in KEYWORD_HINTS:
		var hint_text := _escape_hint_text(KEYWORD_HINTS[keyword])
		if KEYWORD_TEXT_COLORS.has(keyword):
			var keyword_color := KEYWORD_TEXT_COLORS[keyword] as String
			var colored_keyword := "[color=%s][hint=\"%s\"][b]%s[/b][/hint][/color]" % [keyword_color, hint_text, keyword]
			result = result.replace("[b]" + keyword + "[/b]", colored_keyword)
			if keyword in ["Allied", "Friendly"]:
				var lowercase: String = keyword.to_lower()
				result = result.replace("[b]" + lowercase + "[/b]", "[color=%s][hint=\"%s\"][b]%s[/b][/hint][/color]" % [keyword_color, hint_text, lowercase])
			var inflections := {"Prime": ["Primes", "Primed", "Priming"], "Shelve": ["Shelves", "Shelved", "Shelving"], "Scouts": ["Scout", "Scouted", "Scouting"], "Harbor": ["Harbored", "harbored", "Harboring"], "Relock": ["Relocked", "relocked"], "Unlock": ["Unlocked", "unlocked"], "Prepare": ["Prepared", "prepared"], "Half": ["half", "Halved", "halved", "Halve", "halve", "Halves", "halves"]}
			for form in inflections.get(keyword, []):
				var form_text := str(form)
				var root_length := form_text.length()
				if keyword in ["Harbor", "Relock", "Unlock", "Prepare", "Prime", "Shelve"]:
					root_length = mini(root_length, keyword.length())
					if form_text.ends_with("ing") and keyword in ["Prime", "Shelve"]:
						root_length -= 1
				elif keyword == "Half" and form_text.to_lower() in ["halved", "halves"]:
					root_length = 5
				var root := form_text.substr(0, root_length)
				var suffix := form_text.substr(root_length)
				result = result.replace("[b]" + form_text + "[/b]", "[color=%s][hint=\"%s\"][b]%s[/b][/hint][/color]%s" % [keyword_color, hint_text, root, suffix])
			if keyword == "Mute":
				for inflection in ["Muted", "Mutes", "Muting"]:
					var root: String = str(inflection).substr(0, 3 if inflection == "Muting" else 4)
					result = result.replace("[b]" + inflection + "[/b]", "[color=%s][hint=\"%s\"][b]%s[/b][/hint][/color]%s" % [keyword_color, hint_text, root, inflection.substr(root.length())])
			continue
		result = result.replace("[b]" + keyword + "[/b]",
			"[hint=\"" + hint_text + "\"][b]" + keyword + "[/b][/hint]")
		if keyword in ["Allied", "Friendly"]:
			var lowercase: String = keyword.to_lower()
			result = result.replace("[b]" + lowercase + "[/b]",
				"[hint=\"" + hint_text + "\"][b]" + lowercase + "[/b][/hint]")
	result = result.replace("__SCOUT_ABILITY_NAME__", "Scout")
	# Keep hyphenated qualifiers and numerical stat labels together.
	result = result.replace("non-machine", "non‑machine").replace("non-passive", "non‑passive")
	var stat_amount := RegEx.create_from_string("(?i)\\b(\\d+|X)((?:\\[/b\\]|\\[/color\\])*) (?=(?:Str|Res|Spd|Lvl)\\b)")
	result = stat_amount.sub(result, "$1$2\u2060\u00a0\u2060", true)
	var stat_label := RegEx.create_from_string("(?i)\\b(Spd|Lvl)((?:\\[/b\\]|\\[/color\\])*) (?=[0-9]+\\b)")
	result = stat_label.sub(result, "$1$2\u2060\u00a0\u2060", true)
	result = result.replace("X - 1", "X\u00a0-\u00a01")
	_store_decorated_text(cache_key, result)
	return result

# True when this card's printed abilities carry an Impact-style trigger marker
# ("(Impact)", bold tags and case ignored). Those
# triggers only resolve when the card enters the field face-up from the hand,
# so a stealth summon forfeits them outright.
func declares_impact_trigger() -> bool:
	var plain := ability_text.replace("[b]", "").replace("[/b]", "").to_lower()
	return "(impact)" in plain

func declares_reveal_trigger() -> bool:
	var plain := ability_text.replace("[b]", "").replace("[/b]", "").to_lower()
	return "(reveal)" in plain or plain.begins_with("reveal:")

static func apply_action_cost_symbols(text: String, card = null, icon_size: int = 14) -> String:
	if text.strip_edges() == "":
		return text
	var cost_decorated := _replace_tactic_counters(apply_cost_symbols(mark_ability_names(text), icon_size), icon_size)
	var lines := cost_decorated.split("\n", true)
	var decorated: Array[String] = []
	var action_icon_size := icon_size + 4
	for raw_line in lines:
		var line := str(raw_line)
		var cost_kind := _get_action_cost_kind_for_ability_line(line, card)
		if cost_kind != "" and not line.begins_with("[img="):
			line = _get_action_symbol_bbcode(cost_kind, action_icon_size) + line
		decorated.append(line)
	return "\n".join(decorated)

static func apply_cost_symbols(text: String, icon_size: int = 14) -> String:
	var cache_key := "c%d\u001f%s" % [icon_size, text]
	if _decorated_text_cache.has(cache_key):
		return _decorated_text_cache[cache_key]
	var decorated := apply_mana_cost_symbols(text, icon_size)
	decorated = _replace_sacrifice_costs(decorated, icon_size)
	decorated = _replace_discard_costs(decorated, icon_size)
	var cost_join := RegEx.create_from_string("([0-9]+|X) +(?=\\[img=)")
	decorated = cost_join.sub(decorated, "$1\u2060\u00a0\u2060", true)
	_store_decorated_text(cache_key, decorated)
	return decorated

static func apply_mana_cost_symbols(text: String, icon_size: int = 14) -> String:
	if text.strip_edges() == "":
		return text
	var cache_key := "m%d\u001f%s" % [icon_size, text]
	if _decorated_text_cache.has(cache_key):
		return _decorated_text_cache[cache_key]
	var decorated := _replace_mana_cost_is_phrases(text, icon_size)
	decorated = _replace_labeled_mana_costs(decorated, icon_size)
	decorated = _replace_mana_shorthand_symbols(decorated, icon_size)
	decorated = _replace_pay_mana_phrases(decorated, icon_size)
	decorated = _replace_pay_variable_mana_phrases(decorated, icon_size)
	decorated = _replace_cost_number_phrases(decorated, icon_size)
	decorated = _replace_numeric_mana_phrases(decorated, icon_size)
	decorated = _replace_standalone_mana_words(decorated, icon_size)
	# Keep every numeric or variable cost and its icon on the same line.
	var cost_join := RegEx.create_from_string("([0-9]+|X) *(?=\\[img=)")
	decorated = cost_join.sub(decorated, "$1\u2060\u00a0\u2060", true)
	_store_decorated_text(cache_key, decorated)
	return decorated

static func _store_decorated_text(cache_key: String, decorated: String) -> void:
	if _decorated_text_cache.size() >= DECORATED_TEXT_CACHE_LIMIT:
		_decorated_text_cache.clear()
	_decorated_text_cache[cache_key] = decorated

static func get_mana_symbol_bbcode(size: int = 14) -> String:
	return "[img=%dx%d]res://images/ui/ManaOrb.png[/img]" % [size, size]

static func get_tactic_symbol_bbcode(size: int = 14) -> String:
	var token_size := roundi(size * 1.4)
	return "[img=%dx%d]res://images/ability_badges/TacticTokens1.png[/img]" % [token_size, token_size]

static func _replace_tactic_counters(text: String, icon_size: int) -> String:
	if _tactic_counter_regex == null:
		_tactic_counter_regex = RegEx.create_from_string("(?i)\\b(\\d+|a)\\s+tactic counters?\\b")
	var matches := _tactic_counter_regex.search_all(text)
	var result := text
	for index in range(matches.size() - 1, -1, -1):
		var found := matches[index]
		var count := found.get_string(1)
		if count.to_lower() == "a":
			count = "1"
		var symbol := "[font=res://scripts/ui/CostDigitsFont.tres]" + count + "[/font]" + "\u2060\u00a0\u2060" + get_tactic_symbol_bbcode(icon_size)
		result = result.substr(0, found.get_start()) + symbol + result.substr(found.get_end())
	return result

static func get_sacrifice_symbol_bbcode(size: int = 14) -> String:
	var dagger_size := maxi(1, roundi(size * 1.5))
	return "[img=%dx%d]%s[/img]" % [dagger_size, dagger_size, SACRIFICE_COST_ICON_PATH]

static func get_discard_symbol_bbcode(size: int = 14) -> String:
	var icon_height := maxi(1, size)
	var icon_width := maxi(1, roundi(icon_height * 0.64))
	return "[img=%dx%d]%s[/img]" % [icon_width, icon_height, DISCARD_COST_ICON_PATH]

static func _replace_sacrifice_costs(text: String, icon_size: int) -> String:
	var result := text
	var sacrifice_icon := get_sacrifice_symbol_bbcode(icon_size)
	if _sacrifice_shorthand_regex == null:
		_sacrifice_shorthand_regex = RegEx.create_from_string("\\b([1-9][0-9]*|X)S\\b")
	result = _sacrifice_shorthand_regex.sub(result, "$1\u2060\u00a0\u2060" + sacrifice_icon, true)
	if _sacrifice_numeric_regex == null:
		_sacrifice_numeric_regex = RegEx.create_from_string("(?i)\\b(sacrifice\\s+)([0-9]+)\\s+creatures?\\b")
	result = _sacrifice_numeric_regex.sub(result, "$1$2 " + sacrifice_icon, true)
	if _sacrifice_article_regex == null:
		_sacrifice_article_regex = RegEx.create_from_string("(?i)\\b(sacrifice\\s+)an?\\s+")
	result = _sacrifice_article_regex.sub(result, "$1" + "1 " + sacrifice_icon + " ", true)
	if _sacrifice_number_regex == null:
		_sacrifice_number_regex = RegEx.create_from_string("(?i)\\b(sacrifice\\s+)([0-9]+)\\b(?!\\s*\\[img)")
	result = _sacrifice_number_regex.sub(result, "$1$2 " + sacrifice_icon, true)
	return result

static func _replace_discard_costs(text: String, icon_size: int) -> String:
	var result := text
	var discard_icon := get_discard_symbol_bbcode(icon_size)
	var creature_discard := RegEx.create_from_string("(?i)\\bdiscard(?=\\s+a creature\\b)")
	result = creature_discard.sub(result, discard_icon, true)
	if _discard_shorthand_regex == null:
		_discard_shorthand_regex = RegEx.create_from_string("\\b([1-9][0-9]*)D\\b")
	result = _discard_shorthand_regex.sub(result, "$1\u2060\u00a0\u2060" + discard_icon, true)
	if _discard_numeric_regex == null:
		_discard_numeric_regex = RegEx.create_from_string("(?i)\\b(discard\\s+)([0-9]+)\\s+cards?\\b")
	result = _discard_numeric_regex.sub(result, "$1$2 " + discard_icon, true)
	if _discard_qualifier_regex == null:
		_discard_qualifier_regex = RegEx.create_from_string("(?i)\\b(discard\\s+)(half|all)\\b(?!\\s+of\\b)")
	result = _discard_qualifier_regex.sub(result, "$1" + discard_icon + " $2", true)
	if _discard_number_regex == null:
		_discard_number_regex = RegEx.create_from_string("(?i)\\b(discard\\s+)([0-9]+)\\b(?!\\s*\\[img)")
	result = _discard_number_regex.sub(result, "$1$2 " + discard_icon, true)
	return result

static func _replace_mana_cost_is_phrases(text: String, icon_size: int) -> String:
	if _mana_cost_is_regex == null:
		_mana_cost_is_regex = RegEx.create_from_string("(?i)\\bmana\\s+cost\\s+is\\s+([0-9]+|X)\\b")
	var matches := _mana_cost_is_regex.search_all(text)
	if matches.is_empty():
		return text
	var result := ""
	var cursor := 0
	for match_result in matches:
		result += text.substr(cursor, match_result.get_start() - cursor)
		result += "cost is " + match_result.get_string(1) + " " + get_mana_symbol_bbcode(icon_size)
		cursor = match_result.get_end()
	result += text.substr(cursor)
	return result

static func _replace_mana_shorthand_symbols(text: String, icon_size: int) -> String:
	if _mana_shorthand_regex == null:
		var regex := RegEx.new()
		if regex.compile("(^|[^A-Za-z0-9])([0-9]+)M\\b") != OK:
			return text
		_mana_shorthand_regex = regex
	var matches := _mana_shorthand_regex.search_all(text)
	if matches.is_empty():
		return text
	var result := ""
	var cursor := 0
	for match_result in matches:
		result += text.substr(cursor, match_result.get_start() - cursor)
		var amount := int(match_result.get_string(2))
		if amount > 0:
			result += match_result.get_string(1) + match_result.get_string(2) + " " + get_mana_symbol_bbcode(icon_size)
		else:
			result += match_result.get_string(0)
		cursor = match_result.get_end()
	result += text.substr(cursor)
	return result

static func _replace_pay_mana_phrases(text: String, icon_size: int) -> String:
	if _pay_mana_phrases_regex == null:
		var regex := RegEx.new()
		if regex.compile("(?i)(\\bpay\\s+)([0-9]+|X)(\\s+(?:(?:additional|graveyard|less|more)\\s+)*)(mana\\b)") != OK:
			return text
		_pay_mana_phrases_regex = regex
	var matches := _pay_mana_phrases_regex.search_all(text)
	if matches.is_empty():
		return text
	var result := ""
	var cursor := 0
	for match_result in matches:
		result += text.substr(cursor, match_result.get_start() - cursor)
		result += match_result.get_string(1) \
			+ match_result.get_string(2) \
			+ match_result.get_string(3) \
			+ get_mana_symbol_bbcode(icon_size)
		cursor = match_result.get_end()
	result += text.substr(cursor)
	return result

static func _replace_pay_variable_mana_phrases(text: String, icon_size: int) -> String:
	if _pay_variable_mana_phrases_regex == null:
		var regex := RegEx.new()
		if regex.compile("(?i)(\\bpay\\s+)(mana\\b)") != OK:
			return text
		_pay_variable_mana_phrases_regex = regex
	var matches := _pay_variable_mana_phrases_regex.search_all(text)
	if matches.is_empty():
		return text
	var result := ""
	var cursor := 0
	for match_result in matches:
		result += text.substr(cursor, match_result.get_start() - cursor)
		result += match_result.get_string(1) + get_mana_symbol_bbcode(icon_size)
		cursor = match_result.get_end()
	result += text.substr(cursor)
	return result

static func _replace_labeled_mana_costs(text: String, icon_size: int) -> String:
	if _labeled_mana_costs_regex == null:
		var regex := RegEx.new()
		if regex.compile("(?i)(\\b(?:mana|activation cost|unlock cost):\\s*)([0-9]+)(?:M\\b|\\b)") != OK:
			return text
		_labeled_mana_costs_regex = regex
	var matches := _labeled_mana_costs_regex.search_all(text)
	if matches.is_empty():
		return text
	var result := ""
	var cursor := 0
	for match_result in matches:
		result += text.substr(cursor, match_result.get_start() - cursor)
		var amount := int(match_result.get_string(2))
		if amount > 0:
			result += match_result.get_string(1) + match_result.get_string(2) + " " + get_mana_symbol_bbcode(icon_size)
		else:
			result += match_result.get_string(0)
		cursor = match_result.get_end()
	result += text.substr(cursor)
	return result

static func _replace_cost_number_phrases(text: String, icon_size: int) -> String:
	if _cost_number_regex == null:
		_cost_number_regex = RegEx.create_from_string(
			"(?i)(\\bcosts?\\s+)([0-9]+|X)\\b(?!\\s+(?:(?:additional|graveyard|less|more)\\s+)*mana\\b)"
		)
	var matches := _cost_number_regex.search_all(text)
	if matches.is_empty():
		return text
	var result := ""
	var cursor := 0
	for match_result in matches:
		result += text.substr(cursor, match_result.get_start() - cursor)
		result += match_result.get_string(1) + match_result.get_string(2) + " " + get_mana_symbol_bbcode(icon_size)
		cursor = match_result.get_end()
	result += text.substr(cursor)
	return result

static func _replace_numeric_mana_phrases(text: String, icon_size: int) -> String:
	if _numeric_mana_phrases_regex == null:
		var regex := RegEx.new()
		if regex.compile("(?i)(\\b[0-9]+|\\bX)(\\s+(?:(?:additional|graveyard|less|more)\\s+)*)(mana\\b)") != OK:
			return text
		_numeric_mana_phrases_regex = regex
	var matches := _numeric_mana_phrases_regex.search_all(text)
	if matches.is_empty():
		return text
	var result := ""
	var cursor := 0
	for match_result in matches:
		result += text.substr(cursor, match_result.get_start() - cursor)
		result += match_result.get_string(1) \
			+ match_result.get_string(2) \
			+ get_mana_symbol_bbcode(icon_size)
		cursor = match_result.get_end()
	result += text.substr(cursor)
	return result

static func _replace_standalone_mana_words(text: String, icon_size: int) -> String:
	if _standalone_mana_regex == null:
		_standalone_mana_regex = RegEx.create_from_string("\\bmana\\b")
	return _standalone_mana_regex.sub(text, get_mana_symbol_bbcode(icon_size), true)

static func _get_action_cost_kind_for_ability_line(line: String, card = null) -> String:
	var lower_line := line.to_lower()
	if _line_declares_action_cost(lower_line, "minor"):
		if card != null and card.has_method("get_effective_minor_action_cost_kind"):
			return card.get_effective_minor_action_cost_kind()
		return "minor"
	if _line_declares_action_cost(lower_line, "major"):
		return "major"
	return ""

static func _line_declares_action_cost(lower_line: String, action_kind: String) -> bool:
	var action_text := action_kind + " action"
	if lower_line.contains("[b]" + action_text + "[/b]"):
		return true
	if lower_line.contains("(" + action_text) or lower_line.contains(", " + action_text):
		return true
	if action_kind == "major" and lower_line.contains("use this card's major action"):
		return true
	return false

static func _get_action_symbol_bbcode(action_cost_kind: String, size: int = 18) -> String:
	var path := ""
	match action_cost_kind:
		"minor":
			path = "res://images/ui/MinorActionSymbol.png"
		"major":
			path = "res://images/ui/MajorActionSymbol.png"
	if path == "":
		return ""
	return "[img=%dx%d]%s[/img] " % [size, size, path]

static func format_shapeshifter_form_summary(active_form_types: Array[String], inactive_form_types: Array[String]) -> String:
	return "[b]Shapeshifter[/b]: [color=#66ff66]%s[/color] / [color=#8a8a8a]%s[/color]" % [
		_format_shapeshifter_form_types(active_form_types),
		_format_shapeshifter_form_types(inactive_form_types)
	]

static func _format_shapeshifter_form_types(form_types: Array[String]) -> String:
	var visible_types: Array[String] = []
	for raw_type in form_types:
		var type_name := str(raw_type)
		if type_name == "" or type_name == "Shapeshifter" or type_name.ends_with(" Creature"):
			continue
		visible_types.append(type_name)
	return ", ".join(visible_types)

# Common hooks all cards can use
func on_play(_game_manager: GameManager, _target = null) -> void:
	pass

func can_be_played(_game_manager: GameManager, player: Player) -> bool:
	if _game_manager == null:
		return can_pay_costs(player)
	var mana_required := mana_cost
	var prepared := is_prepared and current_zone != null and current_zone.is_board_zone()
	if _game_manager.has_method("get_card_play_mana_cost"):
		mana_required = _game_manager.get_card_play_mana_cost(player, self, prepared)
	return can_pay_costs_with_mana_cost(player, mana_required)

func get_play_failure_reason(_game_manager: GameManager, player: Player) -> String:
	if player == null:
		return "No acting player was provided."
	if _game_manager == null:
		return "" if can_pay_costs(player) else get_cost_payment_failure_reason(player, mana_cost)
	var mana_required := mana_cost
	var prepared := is_prepared and current_zone != null and current_zone.is_board_zone()
	if _game_manager.has_method("get_card_play_mana_cost"):
		mana_required = _game_manager.get_card_play_mana_cost(player, self, prepared)
	if not can_pay_costs_with_mana_cost(player, mana_required):
		return get_cost_payment_failure_reason(player, mana_required)
	return ""

func on_enter_zone(_zone: Zone) -> void:
	pass

func on_leave_zone(_zone: Zone) -> void:
	pass

func should_trigger_impact_from_zone(from_zone: Zone) -> bool:
	return from_zone != null and from_zone.zone_type == Zone.ZoneType.HAND

# A read-only query also used before committing a combat destruction.
func get_self_graveyard_replacement_zone(
	_game_manager: GameManager,
	_combat_death: bool,
	_destruction: bool,
	_send_to_abyss: bool
) -> Zone:
	return null

# Print the shared typing once and keep each form's types in its own colour.
static func shapeshifter_type_runs(shared: Array[String], first: Array[String], second: Array[String]) -> Array[Dictionary]:
	var common: Array[String] = shared.duplicate()
	for type_name in first:
		if type_name in second and type_name not in common:
			common.append(type_name)
	first = first.filter(func(t: String) -> bool: return t not in common)
	second = second.filter(func(t: String) -> bool: return t not in common)
	var runs: Array[Dictionary] = []
	for type_name in common:
		if not runs.is_empty():
			runs.append({"text": " · "})
		runs.append({"text": type_name})
	for group_index in range(2):
		var group: Array[String] = first if group_index == 0 else second
		if group.is_empty():
			continue
		if not runs.is_empty():
			runs.append({"text": " | " if group_index == 0 else " / "})
		for index in range(group.size()):
			if index > 0:
				runs.append({"text": " · "})
			runs.append({"text": group[index], "color": "blue" if group_index == 0 else "orange"})
	return runs

static func color_shifter_stat_previews(previews: Dictionary, second_form_active: bool) -> Dictionary:
	for kind in previews:
		var entry: Dictionary = previews[kind]
		entry["current_color"] = "orange" if second_form_active else "blue"
		entry["target_color"] = "blue" if second_form_active else "orange"
		entry["show_forms"] = entry.get("current") != entry.get("target")
	return previews

static func unchanged_shifter_stats(card: Card, second_form_active: bool) -> Dictionary:
	var previews := {
		"spd": {"current": card.get_effective_speed(), "target": card.get_effective_speed()},
		"str": {"current": card.get_effective_strength(), "target": card.get_effective_strength()},
		"res": {"current": card.get_effective_resilience(), "target": card.get_effective_resilience()},
	}
	return color_shifter_stat_previews(previews, second_form_active)
