class_name Classes
extends RefCounted
## Role postaci. Klucze są takie jak stroje w CharacterAppearance.OUTFITS.

## Poziomy, na których odblokowują się kolejne skille. Pierwszy to podstawowy atak.
const UNLOCKS: Array[int] = [1, 1, 3, 5, 7, 10, 13, 16]

## Statystyki na 1. poziomie i przyrost (_up) na każdy następny.
const ALL := {
	"knight": {
		"name": "Rycerz", "about": "Dużo życia i pancerza. Miecz i tarcza tuż przy wrogu.",
		"life": 130, "life_up": 19, "mana": 40, "mana_up": 4, "damage": 8, "damage_up": 2.0, "armor": 8, "armor_up": 2.0,
		"skills": ["k_slash", "k_bash", "k_whirl", "k_charge", "k_guard", "k_quake", "k_shout", "k_verdict"],
	},
	"mage": {
		"name": "Mag", "about": "Mało życia, ale razi z daleka ogniem, mrozem i błyskawicą.",
		"life": 80, "life_up": 11, "mana": 90, "mana_up": 11, "damage": 10, "damage_up": 2.9, "armor": 2, "armor_up": 0.8,
		"skills": ["m_spark", "m_fireball", "m_frost", "m_blink", "m_chain", "m_barrier", "m_meteor", "m_storm"],
	},
	"ranger": {
		"name": "Łowca", "about": "Strzela z łuku, zastawia sidła i trzyma wrogów na dystans.",
		"life": 95, "life_up": 13, "mana": 60, "mana_up": 6, "damage": 10, "damage_up": 2.5, "armor": 4, "armor_up": 1.2,
		"skills": ["r_shot", "r_triple", "r_poison", "r_leap", "r_pierce", "r_trap", "r_eye", "r_rain"],
	},
	"traveler": {
		"name": "Łotrzyk", "about": "Szybkość i spryt. Trucizny, noże i ciosy z cienia.",
		"life": 100, "life_up": 14, "mana": 55, "mana_up": 6, "damage": 9, "damage_up": 2.4, "armor": 5, "armor_up": 1.3,
		"skills": ["t_stab", "t_knives", "t_shadow", "t_venom", "t_smoke", "t_flurry", "t_execute", "t_dance"],
	},
}


## Statystyki klasy na danym poziomie: life, mana, damage, armor. Bez ekwipunku.
static func stats(class_id: String, level: int) -> Dictionary:
	var data: Dictionary = ALL[class_id]
	var result := {}
	for stat: String in ["life", "mana", "damage", "armor"]:
		result[stat] = roundi(data[stat] + data[stat + "_up"] * (level - 1))
	return result


static func skills(class_id: String) -> Array:
	return ALL[class_id]["skills"]


## Podstawowy atak klasy: bez many, zawsze dostępny.
static func basic(class_id: String) -> String:
	return ALL[class_id]["skills"][0]


## Skille dostępne na danym poziomie, w kolejności odblokowania.
static func unlocked(class_id: String, level: int) -> Array:
	var result := []
	for i in UNLOCKS.size():
		if level >= UNLOCKS[i]:
			result.append(ALL[class_id]["skills"][i])
	return result
