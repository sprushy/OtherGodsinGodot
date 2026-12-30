extends CreatureCard
class_name NidhoggrCorpseToken

const TOKEN_ART_PATHS := [
	"res://images/card_art/creatures/nidhoggr_corpse_token_1.png",
	"res://images/card_art/creatures/nidhoggr_corpse_token_2.png",
	"res://images/card_art/creatures/nidhoggr_corpse_token_3.png",
	"res://images/card_art/creatures/nidhoggr_corpse_token_4.png",
	"res://images/card_art/creatures/nidhoggr_corpse_token_5.png",
	"res://images/card_art/creatures/nidhoggr_corpse_token_6.png"
]

static var _next_art_index: int = 0

func _init() -> void:
	super._init()
	card_name = "Corpse"
	card_types = ["Token", "Corpse"]
	is_token = true
	level = 1
	mana_cost = 0
	sacrifice_cost = 0
	speed = 0
	resilience = 1
	strength = 0
	ability_text = ""
	flavor_text = ""
	art_path = _get_next_token_art_path()
	culture = "Norse"
	artist = ""

static func _get_next_token_art_path() -> String:
	if TOKEN_ART_PATHS.is_empty():
		return ""
	var token_art_path: String = TOKEN_ART_PATHS[_next_art_index % TOKEN_ART_PATHS.size()]
	_next_art_index += 1
	return token_art_path
