class_name Items
extends RefCounted
## Spis przedmiotów i miejsc na postaci. Model to nazwa grafiki w assets/equipment.

const ART := "res://assets/equipment/"

const SLOTS: Array[String] = ["helm", "amulet", "cloak", "chest", "belt", "weapon", "shield", "gloves", "ring", "boots"]
const SLOT_NAMES := {
	"helm": "Hełm", "amulet": "Amulet", "cloak": "Płaszcz", "chest": "Pancerz", "belt": "Pas",
	"weapon": "Broń", "shield": "Tarcza", "gloves": "Rękawice", "ring": "Pierścień", "boots": "Buty",
}

const RARITY_NAMES: Array[String] = ["zwykła", "magiczna", "rzadka", "legendarna"]
const RARITY_COLORS: Array[Color] = [Color("a59c8c"), Color("5f86d8"), Color("dcb93f"), Color("e0762f")]

const STATS: Array[String] = ["damage", "armor", "life", "mana"]
const STAT_NAMES := {"damage": "Obrażenia", "armor": "Pancerz", "life": "Życie", "mana": "Mana"}

## Pola: nazwa, miejsce, model, rzadkość, kolory (główny, ozdoby, stały), statystyki.
const ALL := {
	"sword_guard": {"classes": ["traveler", "knight"], "name": "Miecz strażnika", "slot": "weapon", "model": "sword", "rarity": 0,
		"colors": ["9a9ea8", "8a6a34", "4a3020"], "stats": {"damage": 12}},
	"sword_black": {"classes": ["traveler", "knight"], "name": "Ostrze Czarnej Straży", "slot": "weapon", "model": "sword", "rarity": 3,
		"colors": ["4b4553", "a3262a", "241a1e"], "stats": {"damage": 31, "life": 20}},
	"axe_headsman": {"classes": ["traveler", "knight", "ranger"], "name": "Topór kata", "slot": "weapon", "model": "axe", "rarity": 2,
		"colors": ["7d8088", "6e2a26", "4a3222"], "stats": {"damage": 24}},
	"staff_ash": {"classes": ["mage"], "name": "Kostur popiołów", "slot": "weapon", "model": "staff", "rarity": 1,
		"colors": ["4a382c", "a8843c", "e8641e"], "stats": {"damage": 15, "mana": 40}},
	"bow_hunter": {"classes": ["ranger"], "name": "Łuk łowcy", "slot": "weapon", "model": "bow", "rarity": 0,
		"colors": ["6a4527", "8c8a88", "c9bda0"], "stats": {"damage": 11}},
	"bow_raven": {"classes": ["ranger"], "name": "Kruczy łuk", "slot": "weapon", "model": "bow", "rarity": 2,
		"colors": ["2c2730", "8e2a2a", "a8a0a8"], "stats": {"damage": 26, "life": 10}},
	"shield_wood": {"classes": ["traveler", "knight"], "name": "Dębowa tarcza", "slot": "shield", "model": "shield_round", "rarity": 0,
		"colors": ["6a4527", "77757a", "4a3020"], "stats": {"armor": 8}},
	"shield_order": {"classes": ["knight"], "name": "Tarcza zakonu", "slot": "shield", "model": "shield_kite", "rarity": 2,
		"colors": ["561a22", "b08a40", "c9b27a"], "stats": {"armor": 19, "life": 15}},
	"helm_iron": {"classes": ["traveler", "knight"], "name": "Żelazny szyszak", "slot": "helm", "model": "helm_iron", "rarity": 0,
		"colors": ["85878f", "7a5f34", "4a3020"], "stats": {"armor": 6}},
	"helm_horned": {"classes": ["knight"], "name": "Hełm rogatego", "slot": "helm", "model": "helm_horned", "rarity": 2,
		"colors": ["55525c", "8a6a34", "b5a27e"], "stats": {"armor": 14, "damage": 4}},
	"crown_ash": {"classes": ["mage", "knight"], "name": "Korona popiołów", "slot": "helm", "model": "helm_crown", "rarity": 3, "keeps_hair": true,
		"colors": ["b08a40", "b3232a", "4a3020"], "stats": {"armor": 9, "mana": 60}},
	"chest_leather": {"classes": ["traveler", "knight", "ranger"], "name": "Skórzany kaftan", "slot": "chest", "model": "chest_leather", "rarity": 0,
		"colors": ["5c3c26", "8c8a88", "3c281c"], "stats": {"armor": 10}},
	"chest_plate": {"classes": ["knight"], "name": "Płyty strażnika", "slot": "chest", "model": "chest_plate", "rarity": 2,
		"colors": ["767a85", "a8843c", "3a3436"], "stats": {"armor": 28, "life": 25}},
	"gloves_leather": {"name": "Skórzane rękawice", "slot": "gloves", "model": "gloves_leather", "rarity": 0,
		"colors": ["4c3222", "8c8a88", "3c281c"], "stats": {"armor": 3}},
	"gloves_plate": {"classes": ["knight"], "name": "Stalowe pięści", "slot": "gloves", "model": "gloves_plate", "rarity": 1,
		"colors": ["767a85", "a8843c", "3a3436"], "stats": {"armor": 7, "damage": 3}},
	"boots_leather": {"name": "Buty wędrowca", "slot": "boots", "model": "boots_leather", "rarity": 0,
		"colors": ["4c3222", "8c8a88", "3c281c"], "stats": {"armor": 4}},
	"boots_plate": {"classes": ["knight"], "name": "Stalowe nagolenniki", "slot": "boots", "model": "boots_plate", "rarity": 1,
		"colors": ["767a85", "a8843c", "3a3436"], "stats": {"armor": 9, "life": 10}},
	"belt_travel": {"name": "Pas podróżny", "slot": "belt", "model": "belt_heavy", "rarity": 0,
		"colors": ["4a2f1e", "8c8a88", "6a4a2e"], "stats": {"life": 10}},
	"belt_blood": {"name": "Pas krwi", "slot": "belt", "model": "belt_heavy", "rarity": 2,
		"colors": ["4e161c", "b08a40", "2c1a1c"], "stats": {"life": 35}},
	"cloak_wool": {"name": "Wełniany płaszcz", "slot": "cloak", "model": "cloak_long", "rarity": 0,
		"colors": ["3b3a42", "8c8a88", "4a3020"], "stats": {"armor": 2, "life": 5}},
	"cloak_wolf": {"name": "Wilcze futro", "slot": "cloak", "model": "cloak_fur", "rarity": 1,
		"colors": ["561a22", "a8843c", "6e6259"], "stats": {"armor": 6, "life": 15}},
	"amulet_silver": {"name": "Srebrny amulet", "slot": "amulet", "model": "amulet", "rarity": 0,
		"colors": ["a9acb5", "4a78a8", "4a3020"], "stats": {"mana": 10}},
	"amulet_blood": {"name": "Krwawa łza", "slot": "amulet", "model": "amulet", "rarity": 3,
		"colors": ["b08a40", "b3141e", "4a3020"], "stats": {"mana": 25, "life": 30}},
	"ring_copper": {"name": "Miedziany sygnet", "slot": "ring", "model": "ring_band", "rarity": 0,
		"colors": ["9a5c38", "4e7a5a", "4a3020"], "stats": {"mana": 5}},
	"ring_night": {"name": "Pierścień nocy", "slot": "ring", "model": "ring_band", "rarity": 1,
		"colors": ["6a6874", "6a3ab0", "4a3020"], "stats": {"mana": 30, "damage": 2}},
}

## Zestaw początkowy każdej postaci z kreatora (klucze jak w CharacterAppearance.OUTFITS).
const STARTING := {
	"traveler": {"weapon": "sword_guard", "chest": "chest_leather", "belt": "belt_travel", "boots": "boots_leather"},
	"mage": {"weapon": "staff_ash", "amulet": "amulet_silver", "cloak": "cloak_wool", "belt": "belt_travel"},
	"knight": {"weapon": "sword_guard", "shield": "shield_order", "chest": "chest_plate", "gloves": "gloves_plate",
		"boots": "boots_plate"},
	"ranger": {"weapon": "bow_hunter", "gloves": "gloves_leather", "belt": "belt_travel", "boots": "boots_leather"},
}


## Czy ta postać może nosić przedmiot. Bez listy „classes” może każda.
static func usable(id: String, outfit: String) -> bool:
	return not ALL[id].has("classes") or outfit in ALL[id]["classes"]


static func slot_of(id: String) -> String:
	return ALL[id]["slot"]


static func icon(id: String) -> Texture2D:
	return load(ART + "icons/%s.png" % ALL[id]["model"])


## Barwi grafikę przedmiotu jego kolorami. Działa dla ikon i warstw postaci.
static func tint(material: ShaderMaterial, id: String) -> void:
	var colors: Array = ALL[id]["colors"]
	material.set_shader_parameter("color_1", Color(colors[0]))
	material.set_shader_parameter("color_2", Color(colors[1]))
	material.set_shader_parameter("color_fixed", Color(colors[2]))
