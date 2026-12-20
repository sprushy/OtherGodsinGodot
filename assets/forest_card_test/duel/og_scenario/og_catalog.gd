extends RefCounted
## Real vanilla Other Gods creature definitions used by the Forest compact
## scenario. No God, Power, or token cards are included.

const DETAILS := preload("res://assets/forest_card_test/duel/other_gods_card/card_preview_details.gd")
const LEVEL_SYMBOL := preload("res://images/ui/AncientLevelSymbol.jpg")
const STEALTH_FACE := preload("res://images/ui/living_stealth/stealth_face_open.png")

const CULTURE_COLORS := {
	"Norse": Color(0.44, 0.70, 0.96),
	"Ancient": Color(0.90, 0.69, 0.36),
	"Nahuatl": Color(0.40, 0.82, 0.64),
	"Atlanitan": Color(0.66, 0.76, 0.88),
	"Tian": Color(0.88, 0.50, 0.42),
}

const CARD_DEFS := {
	"brown_bear": {
		"name": "Brown Bear",
		"types": ["Animal", "Ursine"],
		"level": 3, "mana_cost": 0, "speed": 2, "strength": 18, "resilience": 23,
		"culture": "Norse", "artist": "Lorinda Tomko",
		"flavor": "\"Growl\"",
		"art": "res://images/card_art/creatures/BrownBearEdit2.png",
	},
	"harii_warrior": {
		"name": "Harii Warrior",
		"types": ["Human", "Warrior"],
		"level": 3, "mana_cost": 0, "speed": 2, "strength": 22, "resilience": 9,
		"culture": "Norse", "artist": "Ricardo Zoppello",
		"flavor": "",
		"art": "res://images/card_art/creatures/HariiWarriorEdit.png",
	},
	"hrimgrimmnir": {
		"name": "Hrimgrimmnir",
		"types": ["Giant", "Ice"],
		"level": 2, "mana_cost": 0, "speed": 1, "strength": 20, "resilience": 20,
		"culture": "Norse", "artist": "Azedar Raptahalion",
		"flavor": "His three heads all think up their own torments for interlopers.",
		"art": "res://images/card_art/creatures/HrimgrimmnirEdit.png",
	},
	"valkyrie_warrior": {
		"name": "Valkyrie Warrior",
		"types": ["Aerial", "Warrior", "Valkyrie"],
		"level": 4, "mana_cost": 2, "speed": 3, "strength": 26, "resilience": 21,
		"culture": "Norse", "artist": "Unknown",
		"flavor": "",
		"art": "res://images/card_art/creatures/ValkyrieWarrior.png",
	},
	"an_the_bowbender": {
		"name": "Án the Bowbender",
		"types": ["Human", "Warrior", "Archer"],
		"level": 3, "mana_cost": 0, "speed": 2, "strength": 21, "resilience": 5,
		"culture": "Norse", "artist": "Ricardo Zoppello",
		"flavor": "\"Án is a dangerous reminder that not all Norse heroes lie within the bounds of law\"\n~Thórir",
		"art": "res://images/card_art/creatures/an_the_bowbender.jpg",
	},
	"anzu": {
		"name": "Anzû",
		"types": ["Divine Manifestation", "Demon", "Animal", "Avian", "Aerial"],
		"level": 4, "mana_cost": 2, "speed": 3, "strength": 24, "resilience": 13,
		"culture": "Ancient", "artist": "Lorinda Tomko",
		"flavor": "The Divine Bird Anzû is master of thunderstorms and the southern wind; he breathes both fire and water.",
		"art": "res://images/card_art/creatures/anzu ai.png",
	},
	"enkidu": {
		"name": "Enkidu",
		"types": ["Human", "Warrior"],
		"level": 4, "mana_cost": 2, "speed": 2, "strength": 27, "resilience": 18,
		"culture": "Ancient", "artist": "Ricarrdo Zoppello",
		"flavor": "Gilgamesh's companion; he had to be lured into civilization incrementally.",
		"art": "res://images/card_art/creatures/Enkidu(print).jpg",
	},
	"lesser_mushussu": {
		"name": "Lesser Mushussu",
		"types": ["Dragon", "Animal"],
		"level": 2, "mana_cost": 0, "speed": 1, "strength": 19, "resilience": 15,
		"culture": "Ancient", "artist": "Ricardo Zoppello",
		"flavor": "Some kings of old thought to keep Mushussu as pets, but these inclinations always vanished when they saw the size and ferocity of the matured beast.",
		"art": "res://images/card_art/creatures/Lesser Mushussu(print).jpg",
	},
	"gallu": {
		"name": "Gallu",
		"types": ["Demon"],
		"level": 3, "mana_cost": 0, "speed": 1, "strength": 22, "resilience": 7,
		"culture": "Ancient", "artist": "Ricardo Zoppello",
		"flavor": "Dangerous and implacable, Gallu demons haul their victims to the underworld.",
		"art": "res://images/card_art/creatures/gallu.jpg",
	},
	"scorpion_man_archer": {
		"name": "Scorpion-Man Archer",
		"types": ["Monster", "Animal", "Insect", "Warrior", "Archer"],
		"level": 3, "mana_cost": 0, "speed": 2, "strength": 21, "resilience": 13,
		"culture": "Ancient", "artist": "Ricardo Zoppello",
		"flavor": "Guardian of the end of the world",
		"art": "res://images/card_art/creatures/scorpion_man_archer.jpg",
	},
	"scorpion_man_warrior": {
		"name": "Scorpion-Man Warrior",
		"types": ["Monster", "Animal", "Insect", "Warrior"],
		"level": 3, "mana_cost": 0, "speed": 1, "strength": 20, "resilience": 22,
		"culture": "Ancient", "artist": "Ricardo Zoppello",
		"flavor": "Guardian of the end of the world",
		"art": "res://images/card_art/creatures/scorpion_man_warrior.jpg",
	},
	"warrior_dragon": {
		"name": "Warrior Dragon",
		"types": ["Dragon", "Warrior", "Aerial"],
		"level": 3, "mana_cost": 0, "speed": 1, "strength": 21, "resilience": 22,
		"culture": "Ancient", "artist": "Ricardo Zoppello",
		"flavor": "Cunning and wary, this dragon is among the last of its kind in its Sumerian homeland.",
		"art": "res://images/card_art/creatures/WarriorDragonEdit.png",
	},
	"malinalxochitl_thrall": {
		"name": "Malinalxochitl Thrall",
		"types": ["Thrall", "Human", "Monster", "Animal", "Insect", "Warrior"],
		"level": 3, "mana_cost": 0, "speed": 1, "strength": 22, "resilience": 17,
		"culture": "Nahuatl", "artist": "Unknown",
		"flavor": "Imbued with the tail of a scorpion and equipped with conjured moonstone axe and bindings; Malinalxochitl's thralls are barely recognizable as men.",
		"art": "res://images/card_art/creatures/MalinalxochitlThrall.png",
	},
	"devastator_mech": {
		"name": "Devastator Mech",
		"types": ["Machine", "Mech"],
		"level": 3, "mana_cost": 0, "speed": 1, "strength": 23, "resilience": 2,
		"culture": "Atlanitan", "artist": "Stanley Vay",
		"flavor": "Devastators can punch holes in even the thickest armour.",
		"art": "res://images/card_art/creatures/Glasscannon_Mech.jpg",
	},
	"titanic_mech": {
		"name": "Titanic Mech",
		"types": ["Machine", "Mech"],
		"level": 5, "mana_cost": 7, "speed": 1, "strength": 37, "resilience": 35,
		"culture": "Atlanitan", "artist": "Stanley Vay",
		"flavor": "Titan class mechs are heavily armoured moving fortresses, capable of sustaining a garrison for years at a time if necessary.",
		"art": "res://images/card_art/creatures/Titanic_Mech.jpg",
	},
	"soldier_of_the_black_emperor": {
		"name": "Soldier of the Black Emperor",
		"types": ["Dragon", "Long", "Aerial"],
		"level": 5, "mana_cost": 6, "speed": 2, "strength": 35, "resilience": 32,
		"culture": "Tian", "artist": "Riccardo Zoppello",
		"flavor": "In the falling days of Shang, the Black Emperor and his kin were called upon to lead the twelve heavenly legions into battle against the demon king.",
		"art": "res://images/card_art/creatures/Heidi, the black dragon(print).jpg",
	},
}

const DECK_A := [
	["brown_bear", 3], ["harii_warrior", 3], ["hrimgrimmnir", 3],
	["valkyrie_warrior", 2], ["an_the_bowbender", 3], ["anzu", 3],
	["enkidu", 3], ["lesser_mushussu", 2], ["gallu", 3],
	["scorpion_man_archer", 3], ["warrior_dragon", 3],
	["malinalxochitl_thrall", 3], ["devastator_mech", 3], ["titanic_mech", 3],
]

const DECK_B := [
	["brown_bear", 2], ["harii_warrior", 3], ["hrimgrimmnir", 2],
	["valkyrie_warrior", 3], ["an_the_bowbender", 2], ["anzu", 2],
	["enkidu", 3], ["lesser_mushussu", 3], ["gallu", 2],
	["scorpion_man_archer", 3], ["scorpion_man_warrior", 3],
	["warrior_dragon", 2], ["malinalxochitl_thrall", 3],
	["devastator_mech", 3], ["titanic_mech", 2],
	["soldier_of_the_black_emperor", 2],
]

static var _textures: Dictionary = {}


static func has_card(id: String) -> bool:
	return CARD_DEFS.has(id)


static func get_def(id: String) -> Dictionary:
	return CARD_DEFS.get(id, {})


static func deck_list(side: int) -> Array:
	var result: Array = []
	for entry: Array in (DECK_A if side == 0 else DECK_B):
		for count in range(int(entry[1])):
			result.append(str(entry[0]))
	return result


static func get_texture(id: String) -> Texture2D:
	if _textures.has(id):
		return _textures[id] as Texture2D
	var def := get_def(id)
	if def.is_empty():
		return null
	var texture := load(str(def.get("art", ""))) as Texture2D
	_textures[id] = texture
	return texture


static func accent_color(id: String, stealth: bool = false) -> Color:
	if stealth:
		return Color(0.36, 0.78, 0.70)
	var def := get_def(id)
	var culture := str(def.get("culture", ""))
	return CULTURE_COLORS.get(culture, Color(0.42, 0.70, 0.98)) as Color


static func type_line(id: String) -> String:
	var def := get_def(id)
	var types: Array = def.get("types", [])
	return "CREATURE  ·  " + "  ·  ".join(PackedStringArray(types))


static func face_config(id: String, stealth: bool = false) -> Dictionary:
	if stealth:
		var hidden_size := STEALTH_FACE.get_size()
		return {
			"card_name": "STEALTH CREATURE",
			"type_line": "CREATURE  ·  HIDDEN",
			"art_texture": STEALTH_FACE,
			"art_region": Rect2(Vector2.ZERO, hidden_size),
			"art_only": false,
			"accent": accent_color(id, true),
			"ink": Color(0.025, 0.050, 0.055),
			"level": 0,
			"attack": 0,
			"defense": 0,
		}
	var def := get_def(id)
	var texture := get_texture(id)
	var region := Rect2(0.0, 0.0, 1.0, 1.0)
	if texture != null:
		region = Rect2(Vector2.ZERO, texture.get_size())
	return {
		"card_name": str(def.get("name", "")),
		"type_line": type_line(id),
		"art_texture": texture,
		"art_region": region,
		"art_only": false,
		"accent": accent_color(id),
		"ink": Color(0.045, 0.060, 0.085),
		"level": int(def.get("level", 0)),
		"attack": int(def.get("strength", 0)),
		"defense": int(def.get("resilience", 0)),
	}


static func make_details(id: String) -> Resource:
	var def := get_def(id)
	var details := DETAILS.new()
	details.display_name = str(def.get("name", ""))
	details.card_type = "Creature"
	details.card_types = PackedStringArray(def.get("types", []))
	details.culture = str(def.get("culture", ""))
	details.level = int(def.get("level", 0))
	details.level_symbol = LEVEL_SYMBOL
	details.mana_cost = int(def.get("mana_cost", 0))
	details.speed = int(def.get("speed", 0))
	details.strength = int(def.get("strength", 0))
	details.resilience = int(def.get("resilience", 0))
	var flavor := str(def.get("flavor", ""))
	details.ability_text = flavor if not flavor.is_empty() else "No ability text."
	return details


static func make_stealth_details() -> Resource:
	var details := DETAILS.new()
	details.display_name = "Stealth Creature"
	details.card_type = "Creature"
	details.card_types = PackedStringArray(["Hidden"])
	details.culture = "Unknown"
	details.level = 0
	details.level_symbol = LEVEL_SYMBOL
	details.mana_cost = 0
	details.speed = 0
	details.strength = 0
	details.resilience = 0
	details.ability_text = "Hidden in Stealth. Its identity stays concealed until it is revealed."
	return details
