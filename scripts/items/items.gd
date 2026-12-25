class_name Items
extends RefCounted
## Spis przedmiotów i miejsc na postaci. Model to nazwa części z tools/blender3d/people.py.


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
	"sword_wood": {"classes": ["knight"], "name": "Drewniany miecz", "slot": "weapon", "model": "sword", "model3d": "sword_wood", "rarity": 0,
		"colors": ["a87a4a", "7a5430", "4a3020"], "stats": {"damage": 9}},
	"knife_old": {"classes": ["traveler"], "name": "Stary nóż", "slot": "weapon", "model": "sword", "model3d": "knife", "rarity": 0,
		"colors": ["85807c", "5a3f2a", "4a3020"], "stats": {"damage": 10}},
	"stick": {"classes": ["mage"], "name": "Kawał patyka", "slot": "weapon", "model": "staff", "model3d": "stick", "rarity": 0,
		"colors": ["6b4a30", "8a6a48", "8fd8ff"], "stats": {"damage": 11, "mana": 20}},
	"bow_plain": {"classes": ["ranger"], "name": "Prosty łuk", "slot": "weapon", "model": "bow", "model3d": "bow_simple", "rarity": 0,
		"colors": ["7a5534", "6b4a30", "d8cdb0"], "stats": {"damage": 9}},
	"shield_plank": {"classes": ["traveler", "knight"], "name": "Tarcza z desek", "slot": "shield", "model": "shield_round", "model3d": "shield_wood", "rarity": 0,
		"colors": ["8a6238", "5e5a58", "4a3020"], "stats": {"armor": 6}},
	"sword_guard": {"classes": ["traveler", "knight"], "name": "Miecz strażnika", "slot": "weapon", "model": "sword", "rarity": 0,
		"colors": ["9a9ea8", "8a6a34", "4a3020"], "stats": {"damage": 12}},
	"sword_black": {"classes": ["traveler", "knight"], "name": "Ostrze Czarnej Straży", "slot": "weapon", "model": "sword", "rarity": 3,
		"colors": ["4b4553", "a3262a", "241a1e"], "stats": {"damage": 31, "life": 20}},
	"axe_headsman": {"classes": ["traveler", "knight"], "name": "Topór kata", "slot": "weapon", "model": "axe", "rarity": 2,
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
	"crown_ash": {"classes": ["mage"], "name": "Korona popiołów", "slot": "helm", "model": "helm_crown", "rarity": 3, "keeps_hair": true,
		"colors": ["b08a40", "b3232a", "4a3020"], "stats": {"armor": 9, "mana": 60}},
	"chest_leather": {"classes": ["traveler", "knight"], "name": "Skórzany kaftan", "slot": "chest", "model": "chest_leather", "rarity": 0,
		"colors": ["5c3c26", "8c8a88", "3c281c"], "stats": {"armor": 10}},
	"chest_plate": {"classes": ["knight"], "name": "Płyty strażnika", "slot": "chest", "model": "chest_plate", "rarity": 2,
		"colors": ["767a85", "a8843c", "3a3436"], "stats": {"armor": 28, "life": 25}},
	"dagger_steel": {"classes": ["traveler", "ranger"], "name": "Sztylet włóczęgi", "slot": "weapon", "model": "dagger", "rarity": 1,
		"colors": ["b4bac6", "a8843c", "5a3524"], "stats": {"damage": 16}},
	"staff_moon": {"classes": ["mage"], "name": "Księżycowy kostur", "slot": "weapon", "model": "staff", "rarity": 2,
		"colors": ["6a7488", "b9bfcc", "4a78c8"], "stats": {"damage": 25, "mana": 50}},
	"hat_witch": {"classes": ["mage"], "name": "Kapelusz ucznia", "slot": "helm", "model": "helm_hat", "rarity": 0, "keeps_hair": true,
		"colors": ["3c3f7a", "b08a40", "2c2440"], "stats": {"armor": 3, "mana": 15}},
	"hood_forest": {"classes": ["ranger"], "name": "Leśny kaptur", "slot": "helm", "model": "helm_hood", "rarity": 0,
		"colors": ["2f5a36", "8a6a34", "2a3a2c"], "stats": {"armor": 5}},
	"bandana_road": {"classes": ["traveler"], "name": "Chusta włóczęgi", "slot": "helm", "model": "helm_bandana", "rarity": 0, "keeps_hair": true,
		"colors": ["a83a2e", "8c8a88", "4a3020"], "stats": {"armor": 4, "life": 5}},
	"robe_apprentice": {"classes": ["mage"], "name": "Szata adepta", "slot": "chest", "model": "chest_robe", "rarity": 0,
		"colors": ["3f4f8c", "b08a40", "2a2a4a"], "stats": {"armor": 6, "mana": 20}},
	"robe_ember": {"classes": ["mage"], "name": "Szata żaru", "slot": "chest", "model": "chest_robe", "rarity": 2,
		"colors": ["7a2230", "c8963a", "3a1c28"], "stats": {"armor": 14, "mana": 55}},
	"chest_hunter": {"classes": ["ranger"], "name": "Kaftan tropiciela", "slot": "chest", "model": "chest_leather", "rarity": 1,
		"colors": ["3f5a34", "8a6a34", "5a3a24"], "stats": {"armor": 13, "damage": 3}},
	"gloves_silk": {"classes": ["mage"], "name": "Rękawiczki adepta", "slot": "gloves", "model": "gloves_leather", "rarity": 0,
		"colors": ["4a4f86", "b08a40", "c8963a"], "stats": {"armor": 2, "mana": 8}},
	"boots_mage": {"classes": ["mage"], "name": "Trzewiki adepta", "slot": "boots", "model": "boots_leather", "rarity": 0,
		"colors": ["3a3560", "b08a40", "a8843c"], "stats": {"armor": 3, "mana": 8}},
	"gloves_leather": {"classes": ["traveler", "knight", "ranger"], "name": "Skórzane rękawice", "slot": "gloves", "model": "gloves_leather", "rarity": 0,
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
	"amulet_firefly": {"name": "Świetliki lasu", "slot": "amulet", "model": "amulet", "rarity": 0, "classes": ["ranger"],
		"colors": ["7a5a34", "b6e83c", "4a3020"], "stats": {"mana": 10}},
	"amulet_blood": {"name": "Krwawa łza", "slot": "amulet", "model": "amulet", "rarity": 3,
		"colors": ["b08a40", "b3141e", "4a3020"], "stats": {"mana": 25, "life": 30}},
	"ring_copper": {"name": "Miedziany sygnet", "slot": "ring", "model": "ring_band", "rarity": 0,
		"colors": ["9a5c38", "4e7a5a", "4a3020"], "stats": {"mana": 5}},
	"ring_night": {"name": "Pierścień nocy", "slot": "ring", "model": "ring_band", "rarity": 1,
		"colors": ["6a6874", "6a3ab0", "4a3020"], "stats": {"mana": 30, "damage": 2}},
}

## Skromny zestaw początkowy każdej postaci z kreatora (klucze jak w CharacterAppearance.OUTFITS).
const STARTING := {
	"traveler": {"weapon": "knife_old", "belt": "belt_travel", "boots": "boots_leather"},
	"mage": {"weapon": "stick", "belt": "belt_travel", "boots": "boots_leather"},
	"knight": {"weapon": "sword_wood", "shield": "shield_plank", "belt": "belt_travel", "boots": "boots_leather"},
	"ranger": {"weapon": "bow_plain", "amulet": "amulet_firefly", "belt": "belt_travel", "boots": "boots_leather"},
}


## Czy ta postać może nosić przedmiot. Bez listy „classes” może każda.
static func usable(id: String, outfit: String) -> bool:
	var item := data(id)
	return not item.has("classes") or outfit in item["classes"]


## Nazwy losowych przedmiotów z łupów, według modelu.
const NOUNS := {
	"sword": "Miecz", "axe": "Topór", "staff": "Kostur", "bow": "Łuk", "shield_round": "Puklerz", "shield_kite": "Tarcza",
	"helm_iron": "Szyszak", "helm_horned": "Rogaty hełm", "helm_crown": "Korona", "chest_leather": "Kaftan", "chest_plate": "Zbroja",
	"gloves_leather": "Rękawice", "gloves_plate": "Pancerne rękawice", "boots_leather": "Buty", "boots_plate": "Nagolenniki",
	"belt_heavy": "Pas", "cloak_long": "Płaszcz", "cloak_fur": "Futro", "amulet": "Amulet", "ring_band": "Pierścień",
	"dagger": "Sztylet", "helm_hat": "Kapelusz", "helm_hood": "Kaptur", "helm_bandana": "Chusta", "chest_robe": "Szata",
}
const ENDS: Array[String] = ["kruka", "wilka", "popiołów", "głodu", "zimy", "burzy", "krwi", "cieni", "grobów", "żaru", "mgły", "wartownika"]
const LEGENDS: Array[String] = ["Zguba Królów", "Ostatni Świt", "Szept Otchłani", "Żelazna Przysięga", "Łza Nocy", "Gniew Zmierzchu",
	"Kościany Sen", "Serce Popiołu"]
## Udział miejsca na postaci w pancerzu zestawu.
const ARMOR_SHARE := {"chest": 1.0, "shield": 0.75, "helm": 0.5, "boots": 0.35, "gloves": 0.3, "cloak": 0.25, "belt": 0.2}

static var _rolled := {}


## Opis przedmiotu o takich polach jak w ALL. Losowy przedmiot ma id „wzór~poziom~rzadkość~ziarno”,
## z którego zawsze wychodzą te same statystyki, więc zapis gry trzyma tylko napis.
static func data(id: String) -> Dictionary:
	if ALL.has(id):
		return ALL[id]
	if not _rolled.has(id):
		_rolled[id] = _roll_from(id)
	return _rolled[id]


static func exists(id: String) -> bool:
	return ALL.has(id) or not data(id).is_empty()


## Proste rzeczy startowe nie wypadają z potworów, bo łup ma być lepszy od nich także z wyglądu.
const SIMPLE: Array[String] = ["knife_old", "stick", "sword_wood", "bow_plain", "shield_plank"]


## Nowy losowy przedmiot dla roli outfit, najlepiej na miejsce slot (pusty napis to dowolne). random: powtarzalne losowanie (kupcy).
static func roll(level: int, rarity: int, outfit: String, slot := "", random: RandomNumberGenerator = null) -> String:
	var bases := ALL.keys().filter(func(base: String) -> bool: return usable(base, outfit) and base not in SIMPLE)
	var fitting := bases.filter(func(base: String) -> bool: return ALL[base]["slot"] == slot)
	if not fitting.is_empty():
		bases = fitting
	var pick := random.randi() if random else randi()
	return "%s~%d~%d~%d" % [bases[pick % bases.size()], maxi(1, level), clampi(rarity, 0, 3), random.randi() if random else randi()]


## Ile złota jest wart przedmiot.
static func price(id: String) -> int:
	var item := data(id)
	return roundi((4.0 + 2.0 * int(item.get("level", 1))) * [1.0, 2.0, 4.0, 9.0][item["rarity"]])


static func _roll_from(id: String) -> Dictionary:
	var parts := id.split("~")
	if parts.size() != 4 or not ALL.has(parts[0]):
		return {}
	var level := maxi(1, int(parts[1]))
	var rarity := clampi(int(parts[2]), 0, 3)
	var random := RandomNumberGenerator.new()
	random.seed = hash(id)
	var result: Dictionary = ALL[parts[0]].duplicate()
	var slot: String = result["slot"]
	var better := (1.0 + 0.22 * rarity) * random.randf_range(0.9, 1.1)
	var stats := {}
	if slot == "weapon":
		stats["damage"] = roundi((9.0 + 2.6 * level) * better)
	elif ARMOR_SHARE.has(slot):
		stats["armor"] = maxi(1, roundi(ARMOR_SHARE[slot] * (8.0 + 2.2 * level) * better))
	else:
		stats["mana"] = roundi((8.0 + 1.6 * level) * better)
	# każdy stopień rzadkości dodaje jedną premię
	var bonus := {"damage": 1.5 + 0.5 * level, "armor": 2.0 + 0.8 * level, "life": 9.0 + 3.0 * level, "mana": 7.0 + 1.8 * level}
	for i in rarity:
		var stat: String = STATS[random.randi() % STATS.size()]
		stats[stat] = int(stats.get(stat, 0)) + roundi(bonus[stat] * random.randf_range(0.75, 1.25))
	var noun: String = NOUNS[result["model"]]
	if rarity == 3:
		result["name"] = "%s „%s”" % [noun, LEGENDS[random.randi() % LEGENDS.size()]]
	elif rarity > 0:
		result["name"] = "%s %s" % [noun, ENDS[random.randi() % ENDS.size()]]
	else:
		result["name"] = noun
	result["rarity"] = rarity
	result["stats"] = stats
	result["level"] = level
	return result


static func slot_of(id: String) -> String:
	return data(id)["slot"]


## Ikona to rysunek tej samej części, którą widać na postaci. Losowy łup bierze ikonę swojego wzoru.
static func icon(id: String) -> Texture2D:
	return load("res://assets/items/%s.png" % id.get_slice("~", 0))
