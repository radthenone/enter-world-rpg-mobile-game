class_name Monsters
extends RefCounted
## Spis potworów i klasy od F do SSS. „art” to model z assets/3d/models/monsters (rysuje go scripts/figures/monster_figure.gd).

## Klasa mówi, jak groźny jest potwór na swoim poziomie. Każdy rodzaj ma klasę podstawową („rank”), a trafiają się lepsze okazy.
const RANKS: Array[String] = ["F", "E", "D", "C", "B", "A", "S", "SS", "SSS"]
const RANK_COLORS: Array[Color] = [Color("b9b2a6"), Color("9ccf7a"), Color("6fd0c4"), Color("6fa8ff"), Color("b78bff"), Color("ffa04a"),
		Color("ff5a5a"), Color("ff5ac8"), Color("ffe06a")]
const RANK_LIFE: Array[float] = [1.0, 1.15, 1.35, 1.6, 2.0, 2.6, 3.6, 5.2, 8.0]
const RANK_DAMAGE: Array[float] = [1.0, 1.05, 1.12, 1.2, 1.3, 1.42, 1.6, 1.8, 2.1]
const RANK_XP: Array[float] = [1.0, 1.2, 1.5, 1.9, 2.6, 3.6, 5.5, 9.0, 16.0]
## Od tej klasy potwór ma cechę z TRAITS: B i A jedną, S dwie, SS i SSS trzy.
const FIRST_TRAIT := 4
## Cechy lepszych okazów: nazwa, mnożnik szybkości i pancerza oraz „edge”, czyli dodatek do każdego ciosu.
const TRAITS := {
	"szybki": {"name": "Szybki", "speed": 1.3},
	"pancerny": {"name": "Pancerny", "armor": 2.5},
	"ognisty": {"name": "Ognisty", "edge": {"burn": 0.3}},
	"mrozny": {"name": "Mroźny", "edge": {"slow": 1.5}},
	"krwiopijca": {"name": "Krwiopijca", "edge": {"steal": 0.6}},
	"silny": {"name": "Miażdżący", "edge": {"knock": 260}},
}
const MAX_LEVEL := 65

## Pola: nazwa, grafika, klasa podstawowa (numer w RANKS), tagi, mnożniki życia i obrażeń, szybkość, skille (pierwszy to
## podstawowy atak), promień na ziemi, wysokość środka ciała, mnożnik doświadczenia, odcień, size (powiększenie modelu).
## Ruch (move): brak = prosto na cel, circle = krąży wokół, czekając na cios, skirmish = uderza i odskakuje.
## Nawyki: weave (lata zygzakiem), coward (ranny ucieka), regen (część życia na sekundę).
## Śmierć: rise (szansa, że wstanie raz jeszcze), split ([rodzaj, liczba, szansa]), burst (skill odpalany przez ciało).
const ALL := {
	"wilk": {"name": "Wilk", "art": "wilk", "rank": 0, "tags": ["bestia"], "life": 0.8, "damage": 0.9, "speed": 165,
		"skills": ["mon_bite", "mon_leap", "mon_howl"], "radius": 15, "chest": 18, "xp": 0.9, "move": "circle"},
	"plugawiec": {"name": "Plugawiec", "art": "plugawiec", "rank": 0, "tags": ["bestia"], "life": 0.55, "damage": 0.75, "speed": 185,
		"skills": ["mon_bite", "mon_leap"], "radius": 12, "chest": 14, "xp": 0.7, "move": "skirmish"},
	"nietoperz": {"name": "Krwawy nietoperz", "art": "nietoperz", "rank": 0, "tags": ["bestia"], "life": 0.5, "damage": 0.8, "speed": 170,
		"skills": ["mon_drain", "mon_dive"], "radius": 13, "chest": 40, "xp": 0.8, "move": "skirmish", "weave": true},
	"goblin": {"name": "Goblin", "art": "goblin", "rank": 0, "tags": ["goblin"], "life": 0.7, "damage": 0.85, "speed": 145,
		"skills": ["mon_claw", "mon_stone"], "radius": 12, "chest": 24, "xp": 0.8, "move": "skirmish", "coward": true},
	"goblin_szaman": {"name": "Gobliński szaman", "art": "goblin", "rank": 1, "tags": ["goblin"], "life": 0.8, "damage": 0.9, "speed": 110,
		"skills": ["mon_hex", "mon_mend"], "radius": 12, "chest": 26, "xp": 1.3, "tint": "ff9ad8", "size": 1.12},
	"pajak": {"name": "Jadowity pająk", "art": "pajak", "rank": 0, "tags": ["bestia"], "life": 0.7, "damage": 0.8, "speed": 140,
		"skills": ["mon_venom", "mon_web"], "radius": 17, "chest": 14, "xp": 0.9, "split": ["pajak", 2, 0.35]},
	"dzik": {"name": "Odyniec", "art": "dzik", "rank": 1, "tags": ["bestia"], "life": 1.3, "damage": 1.0, "speed": 135,
		"skills": ["mon_bite", "mon_gore"], "radius": 17, "chest": 20, "xp": 1.2, "size": 1.1},
	"szkielet": {"name": "Szkielet", "art": "szkielet", "rank": 1, "tags": ["nieumarly"], "life": 1.0, "damage": 1.0, "speed": 105,
		"skills": ["mon_blade"], "radius": 13, "chest": 32, "xp": 1.0, "rise": 0.35},
	"szkielet_lucznik": {"name": "Szkielet łucznik", "art": "szkielet", "rank": 1, "tags": ["nieumarly"], "life": 0.7, "damage": 0.9,
		"speed": 95, "skills": ["mon_arrow"], "radius": 13, "chest": 32, "xp": 1.1, "tint": "c8d0b0"},
	"bandyta": {"name": "Bandyta", "art": "bandyta", "rank": 1, "tags": ["czlowiek"], "life": 1.1, "damage": 1.0, "speed": 125,
		"skills": ["mon_blade", "mon_dodge"], "radius": 13, "chest": 32, "xp": 1.1, "move": "circle"},
	"bandyta_lucznik": {"name": "Bandyta łucznik", "art": "bandyta", "rank": 1, "tags": ["czlowiek"], "life": 0.8, "damage": 1.0,
		"speed": 115, "skills": ["mon_arrow", "mon_dodge"], "radius": 13, "chest": 32, "xp": 1.1, "tint": "b8c8a0"},
	"ghul": {"name": "Ghul", "art": "ghul", "rank": 1, "tags": ["nieumarly"], "life": 1.3, "damage": 1.05, "speed": 130,
		"skills": ["mon_claw", "mon_leap"], "radius": 14, "chest": 26, "xp": 1.2, "burst": "mon_rot"},
	"chitynowiec": {"name": "Chitynowiec", "art": "chitynowiec", "rank": 2, "tags": ["bestia"], "life": 1.4, "damage": 1.1, "speed": 115,
		"skills": ["mon_claw", "mon_burrow"], "radius": 19, "chest": 18, "xp": 1.5, "size": 1.1},
	"skorpion": {"name": "Skorpion", "art": "skorpion", "rank": 2, "tags": ["bestia"], "life": 1.2, "damage": 1.1, "speed": 140,
		"skills": ["mon_sting", "mon_spit"], "radius": 19, "chest": 20, "xp": 1.5, "move": "circle", "size": 1.1},
	"upior": {"name": "Upiór", "art": "upior", "rank": 2, "tags": ["nieumarly", "duch"], "life": 0.8, "damage": 1.2, "speed": 90,
		"skills": ["mon_bolt", "mon_blink"], "radius": 14, "chest": 36, "xp": 1.3},
	"golem": {"name": "Golem", "art": "golem", "rank": 3, "tags": ["zywiol"], "life": 3.0, "damage": 1.6, "speed": 70,
		"skills": ["mon_smash", "mon_slam"], "radius": 26, "chest": 44, "xp": 2.6},
	"troll": {"name": "Troll", "art": "troll", "rank": 3, "tags": ["olbrzym"], "life": 2.6, "damage": 1.45, "speed": 110,
		"skills": ["mon_smash", "mon_rock", "mon_slam"], "radius": 26, "chest": 42, "xp": 2.6, "regen": 0.025},
	"drzewiec": {"name": "Drzewiec", "art": "drzewiec", "rank": 3, "tags": ["zywiol"], "life": 3.2, "damage": 1.4, "speed": 65,
		"skills": ["mon_smash", "mon_roots", "mon_slam"], "radius": 26, "chest": 46, "xp": 2.7, "size": 1.15},
	"lawowiec": {"name": "Lawowiec", "art": "lawowiec", "rank": 4, "tags": ["zywiol"], "life": 3.0, "damage": 1.6, "speed": 80,
		"skills": ["mon_smash", "mon_lava", "mon_slam"], "radius": 26, "chest": 46, "xp": 3.0, "size": 1.1, "burst": "mon_blast"},
	"demon": {"name": "Demon", "art": "demon", "rank": 4, "tags": ["demon"], "life": 2.0, "damage": 1.5, "speed": 125,
		"skills": ["mon_smash", "mon_volley", "mon_blink_in"], "radius": 22, "chest": 48, "xp": 2.2},
	"smok": {"name": "Smok", "art": "smok", "rank": 5, "tags": ["smok"], "life": 6.0, "damage": 1.8, "speed": 105,
		"skills": ["mon_smash", "mon_tail", "mon_breath", "mon_gore"], "radius": 34, "chest": 50, "xp": 7.0, "size": 1.45},
}


## Statystyki potwora na danym poziomie, przed mnożnikami z opcji. Klasa liczy się względem podstawowej klasy rodzaju.
static func stats(kind: String, level: int, options := {}) -> Dictionary:
	var data: Dictionary = ALL[kind]
	var boss: bool = options.get("boss", false)
	var life: float = 44.0 * (1.0 + 0.30 * (level - 1)) * data["life"] * (9.0 if boss else 1.0) * options.get("life", 1.0)
	var hit: float = 8.0 * (1.0 + 0.22 * (level - 1)) * data["damage"] * (1.35 if boss else 1.0) * options.get("damage", 1.0)
	return {"life": roundi(life * _by_rank(RANK_LIFE, kind, options)), "mana": 0, "damage": roundi(hit * _by_rank(RANK_DAMAGE, kind, options)),
			"armor": 2 + level * (3 if boss else 1)}


## Ile razy więcej doświadczenia daje ten okaz niż zwykły potwór bez mnożników.
static func worth(kind: String, options := {}) -> float:
	return ALL[kind]["xp"] * options.get("xp", 1.0) * (8.0 if options.get("boss", false) else 1.0) * _by_rank(RANK_XP, kind, options)


## Bossowie mają własne mnożniki, więc ich klasa tylko ostrzega.
static func _by_rank(table: Array[float], kind: String, options: Dictionary) -> float:
	if options.get("boss", false):
		return 1.0
	return table[options.get("rank", ALL[kind]["rank"])] / table[ALL[kind]["rank"]]


## Losuje klasę okazu. Na wyższych poziomach lepsze trafiają się częściej, a na pierwszych wcale.
static func roll_rank(kind: String, level: int, bonus := 0) -> int:
	var rank: int = ALL[kind]["rank"] + bonus
	var chance := clampf(0.05 * (level - 2), 0.0, 0.16) + level * 0.002
	while rank < RANKS.size() - 1 and randf() < chance:
		rank += 1
	return mini(rank, RANKS.size() - 1)


static func boss_rank(level: int) -> int:
	return 5 + int(level >= 12) + int(level >= 25) + int(level >= 40)


## Cechy okazu danej klasy.
static func roll_traits(rank: int) -> Array:
	if rank < FIRST_TRAIT:
		return []
	var pool := TRAITS.keys()
	pool.shuffle()
	return pool.slice(0, 1 if rank < 6 else (2 if rank == 6 else 3))


## Świat rośnie razem z bohaterem: słabe okolice doganiają jego poziom, a groźne zostają groźniejsze.
static func world_level(base: int, hero_level: int) -> int:
	return clampi(maxi(base, hero_level - 2 + base / 10), 1, MAX_LEVEL)


static func with_tag(tag: String) -> Array[String]:
	var result: Array[String] = []
	for kind: String in ALL:
		if tag in ALL[kind]["tags"]:
			result.append(kind)
	return result
