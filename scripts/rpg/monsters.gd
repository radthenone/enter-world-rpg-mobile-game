class_name Monsters
extends RefCounted
## Spis potworów. Grafika to assets/monsters/<art>.png (układ klatek opisuje Monster).

const ART := "res://assets/monsters/%s.png"

## Pola: nazwa, grafika, tagi, mnożniki życia i obrażeń, szybkość, skille (pierwszy to podstawowy atak),
## promień na ziemi, wysokość środka ciała, mnożnik doświadczenia, odcień,
## gęstość arkusza (piksele arkusza na piksel świata, gdy inna niż Monster.DENSITY).
const ALL := {
	"wilk": {"name": "Wilk", "art": "wilk", "tags": ["bestia"], "life": 0.8, "damage": 0.9, "speed": 165,
		"skills": ["mon_bite", "mon_leap"], "radius": 15, "chest": 18, "xp": 0.9},
	"pajak": {"name": "Jadowity pająk", "art": "pajak", "tags": ["bestia"], "life": 0.7, "damage": 0.8, "speed": 140,
		"skills": ["mon_bite", "mon_web"], "radius": 17, "chest": 14, "xp": 0.9},
	"szkielet": {"name": "Szkielet", "art": "szkielet", "tags": ["nieumarly"], "life": 1.0, "damage": 1.0, "speed": 105,
		"skills": ["mon_blade"], "radius": 13, "chest": 32, "xp": 1.0},
	"szkielet_lucznik": {"name": "Szkielet łucznik", "art": "szkielet", "tags": ["nieumarly"], "life": 0.7, "damage": 0.9,
		"speed": 95, "skills": ["mon_arrow"], "radius": 13, "chest": 32, "xp": 1.1, "tint": "c8d0b0"},
	"ghul": {"name": "Ghul", "art": "ghul", "tags": ["nieumarly"], "life": 1.3, "damage": 1.05, "speed": 130,
		"skills": ["mon_claw", "mon_leap"], "radius": 14, "chest": 26, "xp": 1.2},
	"upior": {"name": "Upiór", "art": "upior", "tags": ["nieumarly", "duch"], "life": 0.8, "damage": 1.2, "speed": 90,
		"skills": ["mon_bolt"], "radius": 14, "chest": 36, "xp": 1.3},
	"bandyta": {"name": "Bandyta", "art": "bandyta", "tags": ["czlowiek"], "life": 1.1, "damage": 1.0, "speed": 125,
		"skills": ["mon_blade"], "radius": 13, "chest": 32, "xp": 1.1},
	"bandyta_lucznik": {"name": "Bandyta łucznik", "art": "bandyta", "tags": ["czlowiek"], "life": 0.8, "damage": 1.0,
		"speed": 115, "skills": ["mon_arrow"], "radius": 13, "chest": 32, "xp": 1.1, "tint": "b8c8a0"},
	"golem": {"name": "Golem", "art": "golem", "tags": ["zywiol"], "life": 3.0, "damage": 1.6, "speed": 70,
		"skills": ["mon_smash", "mon_slam"], "radius": 26, "chest": 44, "xp": 2.6, "density": 1.4},
	"demon": {"name": "Demon", "art": "demon", "tags": ["demon"], "life": 2.0, "damage": 1.5, "speed": 125,
		"skills": ["mon_smash", "mon_volley"], "radius": 22, "chest": 48, "xp": 2.2, "density": 1.25},
}


## Statystyki zwykłego potwora na danym poziomie, przed mnożnikami rodzaju.
static func stats(kind: String, level: int, options := {}) -> Dictionary:
	var data: Dictionary = ALL[kind]
	var boss: bool = options.get("boss", false)
	var life: float = 44.0 * (1.0 + 0.30 * (level - 1)) * data["life"] * (9.0 if boss else 1.0) * options.get("life", 1.0)
	var hit: float = 8.0 * (1.0 + 0.22 * (level - 1)) * data["damage"] * (1.35 if boss else 1.0) * options.get("damage", 1.0)
	return {"life": roundi(life), "mana": 0, "damage": roundi(hit), "armor": 2 + level * (3 if boss else 1)}


static func with_tag(tag: String) -> Array[String]:
	var result: Array[String] = []
	for kind: String in ALL:
		if tag in ALL[kind]["tags"]:
			result.append(kind)
	return result
