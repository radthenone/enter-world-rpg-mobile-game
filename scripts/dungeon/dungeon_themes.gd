class_name DungeonThemes
extends RefCounted
## Wyglądy lochów: grafika, światło, rekwizyty, mieszkańcy i nazwy.

## Pola: układ poziomu („rooms” albo „cave”), kolor mroku, światło bohatera, drobiny w powietrzu,
## ciecz (kolory głęboki i jasny, siła świecenia), rekwizyty, potwory i ich odcień, pierwszy człon nazwy.
const ALL := {
	"krypta": {"title": "Krypta", "layout": "rooms", "dark": Color(0.4, 0.38, 0.5), "hero": Color(0.95, 0.86, 0.78),
		"motes": Color(0.8, 0.75, 0.9, 0.3), "liquid": [], "props": ["kosci", "kosci", "sarkofag", "urny", "zlamany_filar"],
		"monsters": ["szkielet", "szkielet", "szkielet_lucznik", "ghul", "upior"], "tint": "ffffff", "names": ["Krypta", "Grobowiec", "Nekropolia"]},
	"zatopione": {"title": "Zatopione ruiny", "layout": "rooms", "dark": Color(0.32, 0.44, 0.44), "hero": Color(0.8, 0.95, 0.88),
		"motes": Color(0.5, 0.95, 0.75, 0.35), "liquid": [Color(0.03, 0.12, 0.13), Color(0.14, 0.4, 0.38), 0.0],
		"props": ["zlamany_filar", "urny", "kosci", "grzyby"], "monsters": ["ghul", "ghul", "upior", "pajak"],
		"tint": "a8d8c0", "names": ["Zatopiona Świątynia", "Cysterna", "Podziemia"]},
	"otchlan": {"title": "Otchłań", "layout": "rooms", "dark": Color(0.5, 0.32, 0.32), "hero": Color(1.0, 0.8, 0.66),
		"motes": Color(1.0, 0.45, 0.15, 0.7), "liquid": [Color(0.55, 0.08, 0.02), Color(1.0, 0.62, 0.12), 1.0],
		"props": ["obsydian", "obsydian", "kosci", "zlamany_filar"], "monsters": ["demon", "szkielet", "szkielet_lucznik", "upior", "golem"],
		"tint": "ffb09a", "names": ["Otchłań", "Piekielna Brama", "Czeluść"]},
	"jaskinia": {"title": "Jaskinia", "layout": "cave", "dark": Color(0.42, 0.38, 0.4), "hero": Color(1.0, 0.86, 0.7),
		"motes": Color(0.6, 0.9, 0.85, 0.3), "liquid": [Color(0.03, 0.08, 0.12), Color(0.12, 0.3, 0.36), 0.0],
		"props": ["stalagmit", "stalagmit", "grzyby", "grzyby", "kosci"], "monsters": ["pajak", "pajak", "wilk", "ghul"],
		"tint": "f0dcc4", "names": ["Jaskinia", "Pieczara", "Legowisko"]},
	"lod": {"title": "Lodowa grota", "layout": "cave", "dark": Color(0.4, 0.48, 0.66), "hero": Color(0.86, 0.93, 1.0),
		"motes": Color(0.9, 0.96, 1.0, 0.6), "liquid": [Color(0.05, 0.16, 0.28), Color(0.3, 0.55, 0.72), 0.0],
		"props": ["krysztal", "krysztal", "kosci"], "monsters": ["wilk", "wilk", "szkielet", "upior", "golem"],
		"tint": "b4d8ff", "names": ["Lodowa Grota", "Zmarzlina", "Szczelina"]},
	"kopalnia": {"title": "Opuszczona kopalnia", "layout": "cave", "dark": Color(0.4, 0.36, 0.38), "hero": Color(1.0, 0.84, 0.62),
		"motes": Color(0.9, 0.8, 0.6, 0.35), "liquid": [], "props": ["wozek", "stalagmit", "skrzynie", "beczki", "kosci"],
		"monsters": ["bandyta", "bandyta_lucznik", "pajak", "golem"], "tint": "e8d8b8", "names": ["Kopalnia", "Sztolnia", "Szyb"]},
}
## Głębsza połowa lochu (poziomy 7–11) ma drugi, groźniejszy wygląd.
const LOWER := {
	"krypta": ["otchlan", "zatopione"], "zatopione": ["krypta", "otchlan"], "otchlan": ["krypta"],
	"jaskinia": ["zatopione", "otchlan", "lod"], "lod": ["krypta", "zatopione"], "kopalnia": ["jaskinia", "otchlan"],
}
const UPPER: Array[String] = ["krypta", "zatopione", "jaskinia", "lod", "kopalnia", "otchlan"]
const NAME_ENDS: Array[String] = ["Zapomnianych", "Szeptów", "Czarnego Słońca", "Utopionych", "Krwawej Zorzy", "Starych Królów",
	"Głodnych Cieni", "Popiołów", "Siedmiu Przysiąg", "Milczących Mnichów", "Złamanej Korony", "Kruczej Wiedźmy", "Ostatniego Świtu",
	"Kościanego Tronu", "Żelaznych Łez", "Ślepego Boga", "Pogrzebanych Imion", "Wiecznej Nocy"]

const BOSS_NAMES: Array[String] = ["Morgrath", "Vexira", "Uldrakh", "Szarogost", "Neferis", "Balgor", "Istvara", "Krwawnik",
	"Ozymar", "Zhul", "Mortana", "Grimvald", "Azgaroth", "Czarnobor", "Selvethra", "Urgo"]
const BOSS_ENDS: Array[String] = ["Zguba Królów", "Cień Otchłani", "Paszcza Głodu", "Kat Umarłych", "Żelazna Wola", "Serce Zarazy",
	"Strażnik Pieczęci", "Głos z Głębin", "Ostatni Płomień", "Pan Kości", "Bicz Zmierzchu", "Mróz Wieczności"]

## Bossowie: rodzaj potwora, odcień, pomocnicy i ataki do losowania (dwa pierwsze ma zawsze).
const BOSSES: Array[Dictionary] = [
	{"kind": "demon", "tint": "ff9a7a", "summons": "ghul", "skills": ["mon_smash", "mon_slam", "mon_charge", "mon_volley", "mon_rain"]},
	{"kind": "golem", "tint": "9fc4e8", "summons": "wilk", "skills": ["mon_smash", "mon_slam", "mon_ring", "mon_charge", "mon_summon"]},
	{"kind": "golem", "tint": "ff8a50", "summons": "szkielet", "skills": ["mon_smash", "mon_slam", "mon_rain", "mon_volley", "mon_nova"]},
	{"kind": "szkielet", "tint": "d8c8ff", "summons": "szkielet", "size": 2.3, "skills": ["mon_smash", "mon_summon", "mon_ring", "mon_nova", "mon_charge"]},
	{"kind": "upior", "tint": "a0ffd0", "summons": "upior", "size": 2.2, "skills": ["mon_bolt", "mon_ring", "mon_nova", "mon_summon", "mon_volley"]},
	{"kind": "pajak", "tint": "c890ff", "summons": "pajak", "size": 2.8, "skills": ["mon_bite", "mon_summon", "mon_web", "mon_leap", "mon_volley"]},
	{"kind": "ghul", "tint": "b0e080", "summons": "ghul", "size": 2.4, "skills": ["mon_claw", "mon_leap", "mon_summon", "mon_slam", "mon_nova"]},
]


## Nazwa, wyglądy i boss wynikają z ziarna, więc loch zawsze jest taki sam.
static func describe(site_seed: int) -> Dictionary:
	var random := RandomNumberGenerator.new()
	random.seed = site_seed
	var upper := UPPER[random.randi() % UPPER.size()]
	var lower: String = _pick(random, LOWER[upper])
	var title := "%s %s" % [_pick(random, ALL[upper]["names"]), _pick(random, NAME_ENDS)]
	var name_ := "%s, %s" % [_pick(random, BOSS_NAMES), _pick(random, BOSS_ENDS)]
	var pattern: Dictionary = _pick(random, BOSSES)
	# dwa stałe ataki i dwa wylosowane z reszty
	var skills: Array = pattern["skills"].duplicate()
	skills.remove_at(random.randi_range(2, skills.size() - 1))
	return {"title": title, "upper": upper, "lower": lower, "boss": name_, "boss_kind": pattern["kind"],
		"boss_options": {"boss": true, "name": name_, "tint": pattern["tint"], "summons": pattern["summons"],
			"size": pattern.get("size", 1.7), "skills": skills, "aggro": 420.0}}


static func _pick(random: RandomNumberGenerator, from: Array) -> Variant:
	return from[random.randi() % from.size()]
