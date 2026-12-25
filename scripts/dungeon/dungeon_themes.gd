class_name DungeonThemes
extends RefCounted
## Wyglądy lochów (jeden na cały loch): grafika, światło, rekwizyty, mieszkańcy i nazwy.

## Pola: układ („halls” sale w prostokątach albo „caves” pieczary), kolor mroku, światło bohatera, drobiny w powietrzu,
## ciecz (głębia, powierzchnia, kożuch i brzeg, siła świecenia; puste: bez jezior), plamy na podłodze (kolor i ilość),
## kolumna, rzędy pod ścianami, środek sali i to, co wokół niego, ogień, drobiazgi, rzeczy w jeziorze,
## potwory i ich odcień, pierwszy człon nazwy.
const ALL := {
	"kosci": {"title": "Katakumby z kości", "layout": "halls", "dark": Color(0.66, 0.55, 0.54), "hero": Color(1.0, 0.8, 0.66),
		"motes": Color(0.8, 0.5, 0.42, 0.35), "liquid": [Color(0.17, 0.005, 0.005), Color(0.42, 0.03, 0.02), Color(0.24, 0.08, 0.05), 0.0],
		"stain": Color(0.30, 0.02, 0.015, 0.85), "column": "kolumna_kosci", "row": ["stos_czaszek", "trumna"], "center": "oltarz", "around": ["pal", "swiece"],
		"fire": "kosz_ognia", "props": ["kosci", "stos_czaszek", "pal", "kosci", "trumna"], "floats": ["kosci"],
		"monsters": ["szkielet", "szkielet", "szkielet_lucznik", "ghul", "nietoperz"], "tint": "e8d8c0", "names": ["Katakumby", "Ossuarium", "Jaskinia Szkieletów"]},
	"krypta": {"title": "Krypta", "layout": "halls", "dark": Color(0.59, 0.57, 0.70), "hero": Color(0.95, 0.86, 0.78),
		"motes": Color(0.8, 0.75, 0.9, 0.3), "liquid": [], "stain": Color(0.05, 0.05, 0.07, 0.4),
		"column": "kolumna", "row": ["sarkofag", "sarkofag", "trumna"], "center": "sarkofag", "around": ["swiece", "kolumna"],
		"fire": "kosz_ognia", "props": ["urny", "swiece", "zlamany_filar", "kosci"], "floats": [],
		"monsters": ["szkielet", "upior", "szkielet_lucznik", "ghul", "nietoperz"], "tint": "ffffff", "names": ["Krypta", "Grobowiec", "Nekropolia"]},
	"zatopione": {"title": "Zatopione kanały", "layout": "halls", "dark": Color(0.59, 0.66, 0.54), "hero": Color(0.92, 0.95, 0.76),
		"motes": Color(0.6, 0.8, 0.35, 0.35), "liquid": [Color(0.06, 0.08, 0.02), Color(0.20, 0.23, 0.07), Color(0.31, 0.29, 0.11), 0.0],
		"stain": Color(0.09, 0.12, 0.03, 0.6), "column": "kolumna_mech", "row": ["beczki", "zlamany_filar"], "center": "kolumna_mech", "around": ["grzyby", "kosci"],
		"fire": "kosz_ognia", "props": ["grzyby", "kosci", "urny", "zlamany_filar"], "floats": ["kosci"],
		"monsters": ["ghul", "plugawiec", "plugawiec", "chitynowiec", "upior"], "tint": "a8c8a0", "names": ["Zatopione Kanały", "Cysterna", "Ścieki"]},
	"otchlan": {"title": "Otchłań", "layout": "halls", "dark": Color(0.73, 0.52, 0.51), "hero": Color(1.0, 0.8, 0.66),
		"motes": Color(1.0, 0.45, 0.15, 0.7), "liquid": [Color(0.75, 0.13, 0.02), Color(0.95, 0.42, 0.06), Color(0.09, 0.035, 0.03), 1.0],
		"stain": Color(0.03, 0.015, 0.015, 0.5), "column": "kolumna_otchlan", "row": ["klatka", "obsydian"], "center": "oltarz", "around": ["klatka", "pal"],
		"fire": "kosz_ognia", "props": ["obsydian", "kosci", "pal", "klatka"], "floats": [],
		"monsters": ["demon", "szkielet", "szkielet_lucznik", "upior", "lawowiec"], "tint": "ffb09a", "names": ["Otchłań", "Piekielna Brama", "Czeluść"]},
	"jaskinia": {"title": "Pajęcza jaskinia", "layout": "caves", "dark": Color(0.66, 0.61, 0.59), "hero": Color(1.0, 0.86, 0.7),
		"motes": Color(0.8, 0.8, 0.75, 0.3), "liquid": [Color(0.09, 0.07, 0.04), Color(0.23, 0.18, 0.11), Color(0.27, 0.23, 0.14), 0.0],
		"stain": Color(0.06, 0.05, 0.035, 0.45), "column": "stalagmit", "row": ["stalagmit", "kokon"], "center": "kokon", "around": ["jaja", "jaja", "kokon"],
		"fire": "kosz_ognia", "props": ["stalagmit", "kokon", "jaja", "kosci", "grzyby"], "floats": ["kosci"],
		"monsters": ["pajak", "pajak", "skorpion", "chitynowiec"], "tint": "e0ccb4", "names": ["Pajęcza Jaskinia", "Gniazdo", "Legowisko"]},
	"lod": {"title": "Lodowa grota", "layout": "caves", "dark": Color(0.53, 0.62, 0.77), "hero": Color(0.92, 0.92, 0.95),
		"motes": Color(0.9, 0.96, 1.0, 0.6), "liquid": [Color(0.01, 0.025, 0.045), Color(0.05, 0.10, 0.15), Color(0.36, 0.46, 0.53), 0.0],
		"stain": Color(0.07, 0.11, 0.16, 0.35), "column": "krysztal", "row": ["zamarzniety", "krysztal"], "center": "zamarzniety", "around": ["krysztal"],
		"fire": "kosz_ognia", "props": ["krysztal", "zamarzniety", "kosci"], "floats": [],
		"monsters": ["wilk", "wilk", "upior", "golem", "troll"], "tint": "b4d8ff", "names": ["Lodowa Grota", "Zmarzlina", "Szczelina"]},
	"kopalnia": {"title": "Opuszczona kopalnia", "layout": "caves", "dark": Color(0.68, 0.63, 0.62), "hero": Color(1.0, 0.84, 0.62),
		"motes": Color(0.9, 0.8, 0.6, 0.35), "liquid": [Color(0.02, 0.018, 0.022), Color(0.10, 0.09, 0.11), Color(0.17, 0.14, 0.11), 0.0],
		"stain": Color(0.03, 0.026, 0.025, 0.45), "column": "belki", "row": ["belki", "beczki"], "center": "wozek", "around": ["lampa_gornicza", "belki", "skrzynie"],
		"fire": "lampa_gornicza", "props": ["wozek", "belki", "skrzynie", "beczki", "stalagmit"], "floats": [],
		"monsters": ["goblin", "goblin", "bandyta", "bandyta_lucznik", "nietoperz", "golem"], "tint": "e8d8b8", "names": ["Kopalnia", "Sztolnia", "Szyb"]},
}
const KINDS: Array[String] = ["kosci", "krypta", "zatopione", "otchlan", "jaskinia", "lod", "kopalnia"]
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
	{"kind": "smok", "tint": "ffffff", "summons": "nietoperz", "size": 1.35, "life": 0.45, "xp": 0.4, "skills": ["mon_smash", "mon_breath", "mon_tail", "mon_gore", "mon_rain"]},
	{"kind": "smok", "tint": "8a90b8", "summons": "nietoperz", "size": 1.35, "life": 0.45, "xp": 0.4, "skills": ["mon_smash", "mon_breath", "mon_nova", "mon_ring", "mon_tail"]},
	{"kind": "troll", "tint": "ffc0a0", "summons": "goblin", "skills": ["mon_smash", "mon_rock", "mon_slam", "mon_charge", "mon_summon"]},
	{"kind": "lawowiec", "tint": "ffffff", "summons": "demon", "skills": ["mon_smash", "mon_lava", "mon_rain", "mon_ring", "mon_slam"]},
	{"kind": "drzewiec", "tint": "b0a0c0", "summons": "plugawiec", "skills": ["mon_smash", "mon_roots", "mon_slam", "mon_summon", "mon_nova"]},
]


## Nazwa, wygląd i boss wynikają z ziarna, więc loch zawsze jest taki sam.
static func describe(site_seed: int) -> Dictionary:
	var random := RandomNumberGenerator.new()
	random.seed = site_seed
	var theme: String = _pick(random, KINDS)
	var title := "%s %s" % [_pick(random, ALL[theme]["names"]), _pick(random, NAME_ENDS)]
	var name_ := "%s, %s" % [_pick(random, BOSS_NAMES), _pick(random, BOSS_ENDS)]
	var pattern: Dictionary = _pick(random, BOSSES)
	# dwa stałe ataki i dwa wylosowane z reszty
	var skills: Array = pattern["skills"].duplicate()
	skills.remove_at(random.randi_range(2, skills.size() - 1))
	return {"title": title, "theme": theme, "boss": name_, "boss_kind": pattern["kind"],
		"boss_options": {"boss": true, "name": name_, "tint": pattern["tint"], "summons": pattern["summons"],
			"size": pattern.get("size", 1.7), "skills": skills, "aggro": 420.0,
			"life": pattern.get("life", 1.0), "xp": pattern.get("xp", 1.0)}}


static func _pick(random: RandomNumberGenerator, from: Array) -> Variant:
	return from[random.randi() % from.size()]
