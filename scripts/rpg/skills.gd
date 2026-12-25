class_name Skills
extends RefCounted
## Spis skilli i ich działanie. Nowy skill to zwykle tylko nowy wpis w ALL.
##
## Rodzaje (kind):
##   melee   cios przed sobą: range, arc (stopnie), hits
##   shot    pociski: count, spread, speed, range, pierce, blast (promień wybuchu)
##   nova    krąg wokół siebie: radius
##   blast   uderzenie w miejsce: radius, range, delay (na tyle wcześniej widać ostrzeżenie)
##   rain    seria uderzeń w miejsce: radius, range, time, every; follow = krąg idzie za postacią
##   dash    zryw: range; power > 0 rani po drodze; back = w tył; blink = znika i pojawia się dalej
##   chain   błyskawica przeskakująca: range, jumps
##   buff    efekt na sobie i (radius) na drużynie: time, traits, heal, shield
##   summon  przywołanie: monster, count
##   pool    kałuża, która rani, kto w niej stoi: radius, range, time, every
##   breath  seria pocisków w jedną stronę: jak shot, a do tego time i every
##   burrow  znika pod ziemią i wyskakuje pod celem: radius, range, delay
## Potwory używają skilla dopiero z odległości least i najwyżej z most (gdy podane).
## Wspólne: power (mnożnik obrażeń), cooldown, mana, busy (czas ciosu), stun, slow, burn, knock, steal (leczy o część obrażeń), color.

const ALL := {
	# --- Rycerz
	"k_slash": {"name": "Cięcie", "about": "Szybki cios mieczem.", "kind": "melee", "power": 1.0, "cooldown": 0.45,
		"range": 62, "arc": 120, "busy": 0.3, "knock": 60, "color": "ffe2b0"},
	"k_bash": {"name": "Uderzenie tarczą", "about": "Ogłusza wrogów przed Tobą.", "kind": "melee", "power": 1.4, "cooldown": 6.0,
		"mana": 8, "range": 62, "arc": 140, "busy": 0.35, "stun": 1.6, "knock": 220, "color": "ffcf5a"},
	"k_whirl": {"name": "Młynek", "about": "Rani wszystkich dookoła.", "kind": "nova", "power": 1.7, "cooldown": 5.0,
		"mana": 10, "radius": 92, "busy": 0.4, "color": "ffd9a0"},
	"k_charge": {"name": "Szarża", "about": "Rozpędzasz się i taranujesz wrogów.", "kind": "dash", "power": 1.5, "cooldown": 8.0,
		"mana": 10, "range": 230, "stun": 1.0, "knock": 160, "color": "ffb060"},
	"k_guard": {"name": "Niezłomność", "about": "Przez 6 s otrzymujesz połowę obrażeń.", "kind": "buff", "cooldown": 18.0,
		"mana": 12, "time": 6.0, "traits": {"guard": 0.5}, "color": "9fc0ff"},
	"k_quake": {"name": "Trzęsienie ziemi", "about": "Rozbija ziemię, rani i spowalnia.", "kind": "nova", "power": 2.6, "cooldown": 12.0,
		"mana": 18, "radius": 165, "busy": 0.5, "slow": 3.0, "knock": 180, "color": "d99a55"},
	"k_shout": {"name": "Okrzyk bojowy", "about": "Ty i drużyna: +35% obrażeń na 10 s.", "kind": "buff", "cooldown": 25.0,
		"mana": 15, "time": 10.0, "radius": 400, "traits": {"damage": 1.35}, "heal": 0.15, "color": "ff7a4a"},
	"k_verdict": {"name": "Wyrok", "about": "Potężny cios z nieba.", "kind": "blast", "power": 5.5, "cooldown": 22.0,
		"mana": 25, "radius": 95, "range": 180, "delay": 0.45, "busy": 0.5, "stun": 1.2, "color": "fff0a8"},
	# --- Mag
	"m_spark": {"name": "Iskra", "about": "Magiczny pocisk.", "kind": "shot", "power": 1.0, "cooldown": 0.5,
		"range": 330, "speed": 520, "busy": 0.25, "color": "b48cff"},
	"m_fireball": {"name": "Kula ognia", "about": "Wybucha i podpala wrogów.", "kind": "shot", "power": 1.8, "cooldown": 3.5,
		"mana": 12, "range": 360, "speed": 400, "blast": 72, "burn": 0.35, "size": 1.8, "busy": 0.35, "color": "ff7a2c"},
	"m_frost": {"name": "Lodowy krąg", "about": "Mrozi i spowalnia dookoła.", "kind": "nova", "power": 1.4, "cooldown": 7.0,
		"mana": 14, "radius": 130, "slow": 3.5, "busy": 0.35, "color": "8fd8ff"},
	"m_blink": {"name": "Mgnienie", "about": "Znikasz i pojawiasz się dalej.", "kind": "dash", "power": 0.0, "cooldown": 6.0,
		"mana": 10, "range": 200, "blink": true, "color": "a88cff"},
	"m_chain": {"name": "Łańcuch błyskawic", "about": "Przeskakuje na pięciu wrogów.", "kind": "chain", "power": 1.9, "cooldown": 7.0,
		"mana": 18, "range": 330, "jumps": 5, "busy": 0.35, "color": "9ad0ff"},
	"m_barrier": {"name": "Tarcza many", "about": "Pochłania obrażenia przez 10 s.", "kind": "buff", "cooldown": 20.0,
		"mana": 20, "time": 10.0, "shield": 0.45, "color": "7f9cff"},
	"m_meteor": {"name": "Meteor", "about": "Spada z nieba i podpala okolicę.", "kind": "blast", "power": 4.8, "cooldown": 14.0,
		"mana": 30, "radius": 115, "range": 300, "delay": 0.8, "burn": 0.5, "busy": 0.45, "color": "ff6a24"},
	"m_storm": {"name": "Burza ognia", "about": "Deszcz ognia przez 4 s.", "kind": "rain", "power": 1.2, "cooldown": 24.0,
		"mana": 42, "radius": 150, "range": 280, "time": 4.0, "every": 0.35, "busy": 0.5, "color": "ff8a34"},
	# --- Łowca
	"r_shot": {"name": "Strzał", "about": "Celny strzał z łuku.", "kind": "shot", "power": 1.0, "cooldown": 0.5,
		"range": 370, "speed": 720, "arrow": true, "busy": 0.28, "color": "f2e2b8"},
	"r_triple": {"name": "Potrójny strzał", "about": "Trzy strzały wachlarzem.", "kind": "shot", "power": 0.95, "cooldown": 4.0,
		"mana": 8, "range": 350, "speed": 700, "count": 3, "spread": 26, "arrow": true, "busy": 0.32, "color": "ffd27a"},
	"r_poison": {"name": "Zatruta strzała", "about": "Trucizna działa przez 3 s.", "kind": "shot", "power": 1.1, "cooldown": 5.0,
		"mana": 9, "range": 370, "speed": 700, "burn": 0.75, "arrow": true, "busy": 0.3, "color": "9be04a"},
	"r_leap": {"name": "Odskok", "about": "Uskakujesz w tył.", "kind": "dash", "power": 0.0, "cooldown": 5.0,
		"mana": 6, "range": 170, "back": true, "color": "cfe0b0"},
	"r_pierce": {"name": "Strzała przebijająca", "about": "Przelatuje przez wszystkich.", "kind": "shot", "power": 2.4, "cooldown": 7.0,
		"mana": 14, "range": 460, "speed": 860, "pierce": true, "arrow": true, "size": 1.5, "busy": 0.4, "color": "ffefc0"},
	"r_trap": {"name": "Sidła", "about": "Unieruchamiają wrogów na 2,5 s.", "kind": "blast", "power": 1.6, "cooldown": 11.0,
		"mana": 14, "radius": 85, "range": 260, "delay": 0.35, "stun": 2.5, "busy": 0.3, "color": "c8b070"},
	"r_eye": {"name": "Sokole oko", "about": "Przez 8 s strzelasz szybciej i celniej.", "kind": "buff", "cooldown": 22.0,
		"mana": 14, "time": 8.0, "traits": {"haste": 1.5, "crit": 3.5}, "color": "ffe07a"},
	"r_rain": {"name": "Deszcz strzał", "about": "Zasypuje okolicę strzałami.", "kind": "rain", "power": 1.05, "cooldown": 20.0,
		"mana": 32, "radius": 140, "range": 320, "time": 3.5, "every": 0.3, "busy": 0.45, "color": "f0d890"},
	# --- Łotrzyk
	"t_stab": {"name": "Pchnięcie", "about": "Bardzo szybki cios.", "kind": "melee", "power": 0.85, "cooldown": 0.34,
		"range": 58, "arc": 90, "busy": 0.22, "crit": 0.08, "color": "e8f0ff"},
	"t_knives": {"name": "Wachlarz noży", "about": "Pięć noży naraz.", "kind": "shot", "power": 0.8, "cooldown": 4.5,
		"mana": 9, "range": 230, "speed": 620, "count": 5, "spread": 56, "arrow": true, "busy": 0.3, "color": "d8e4ff"},
	"t_shadow": {"name": "Krok cienia", "about": "Przemykasz przez wrogów i tniesz ich.", "kind": "dash", "power": 1.6, "cooldown": 6.0,
		"mana": 9, "range": 210, "color": "9a7cff"},
	"t_venom": {"name": "Zatrute ostrze", "about": "Przez 8 s Twoje ciosy zatruwają.", "kind": "buff", "cooldown": 16.0,
		"mana": 12, "time": 8.0, "name_of_effect": "venom", "traits": {}, "color": "8fd14a"},
	"t_smoke": {"name": "Zasłona dymna", "about": "Ogłusza wrogów wokół Ciebie.", "kind": "nova", "power": 0.4, "cooldown": 13.0,
		"mana": 14, "radius": 120, "stun": 2.2, "busy": 0.25, "color": "a8a4b8"},
	"t_flurry": {"name": "Nawałnica ciosów", "about": "Pięć błyskawicznych cięć.", "kind": "melee", "power": 0.8, "cooldown": 8.0,
		"mana": 16, "range": 70, "arc": 130, "hits": 5, "busy": 0.6, "color": "ffd0d8"},
	"t_execute": {"name": "Egzekucja", "about": "Trzy razy mocniejsza na rannych.", "kind": "melee", "power": 2.2, "cooldown": 10.0,
		"mana": 18, "range": 66, "arc": 80, "busy": 0.4, "execute": 3.0, "color": "ff4a4a"},
	"t_dance": {"name": "Taniec ostrzy", "about": "Wir ostrzy krąży z Tobą przez 4 s.", "kind": "rain", "power": 0.95, "cooldown": 22.0,
		"mana": 30, "radius": 105, "range": 0, "time": 4.0, "every": 0.3, "follow": true, "busy": 0.2, "color": "c8b4ff"},
	# --- Potwory. Ataki z delay najpierw pokazują na ziemi, gdzie uderzą.
	"mon_bite": {"name": "Ugryzienie", "kind": "melee", "power": 1.0, "cooldown": 1.3, "range": 44, "arc": 110, "busy": 0.5,
		"wind": 0.28, "color": "ffb0a0"},
	"mon_claw": {"name": "Pazury", "kind": "melee", "power": 1.1, "cooldown": 1.5, "range": 50, "arc": 130, "busy": 0.55,
		"wind": 0.3, "color": "ffb0a0"},
	"mon_blade": {"name": "Cios", "kind": "melee", "power": 1.2, "cooldown": 1.7, "range": 54, "arc": 120, "busy": 0.6,
		"wind": 0.34, "color": "e8dcc8"},
	"mon_smash": {"name": "Potężny cios", "kind": "melee", "power": 1.6, "cooldown": 2.2, "range": 74, "arc": 140, "busy": 0.8,
		"wind": 0.45, "knock": 260, "color": "ffc080"},
	"mon_arrow": {"name": "Strzał", "kind": "shot", "power": 0.9, "cooldown": 2.4, "range": 300, "speed": 380, "arrow": true,
		"busy": 0.6, "wind": 0.35, "color": "d8c8a0"},
	"mon_bolt": {"name": "Zimny pocisk", "kind": "shot", "power": 1.0, "cooldown": 2.6, "range": 290, "speed": 260, "busy": 0.6,
		"wind": 0.35, "slow": 1.2, "color": "7fe0d0"},
	"mon_web": {"name": "Sieć", "kind": "shot", "power": 0.4, "cooldown": 6.0, "range": 240, "speed": 300, "busy": 0.5,
		"wind": 0.3, "slow": 3.0, "color": "e0e0e8"},
	"mon_leap": {"name": "Skok", "kind": "dash", "power": 1.2, "cooldown": 6.0, "range": 170, "wind": 0.35, "color": "ffb0a0"},
	"mon_slam": {"name": "Uderzenie w ziemię", "kind": "blast", "power": 2.4, "cooldown": 6.5, "radius": 105, "range": 200,
		"delay": 0.95, "busy": 1.0, "knock": 260, "color": "ff7a3c"},
	"mon_charge": {"name": "Szarża", "kind": "dash", "power": 2.0, "cooldown": 9.0, "range": 330, "wind": 0.8, "knock": 380,
		"stun": 0.5, "color": "ff5a3c"},
	"mon_volley": {"name": "Wachlarz pocisków", "kind": "shot", "power": 1.0, "cooldown": 5.5, "range": 380, "speed": 250,
		"count": 7, "spread": 80, "busy": 0.8, "wind": 0.5, "color": "ff8a50"},
	"mon_ring": {"name": "Krąg pocisków", "kind": "shot", "power": 1.0, "cooldown": 8.0, "range": 380, "speed": 190,
		"count": 16, "spread": 360, "busy": 0.9, "wind": 0.6, "color": "d070ff"},
	"mon_summon": {"name": "Przywołanie", "kind": "summon", "cooldown": 16.0, "count": 3, "monster": "", "busy": 1.0,
		"wind": 0.6, "color": "a0ff90"},
	"mon_venom": {"name": "Jad", "kind": "melee", "power": 0.8, "cooldown": 1.4, "range": 44, "arc": 110, "busy": 0.5,
		"wind": 0.28, "burn": 0.2, "color": "9be04a"},
	"mon_drain": {"name": "Wysysanie", "kind": "melee", "power": 0.9, "cooldown": 1.5, "range": 46, "arc": 130, "busy": 0.4,
		"wind": 0.22, "steal": 1.0, "color": "ff5a70"},
	"mon_dive": {"name": "Pikowanie", "kind": "dash", "power": 1.1, "cooldown": 5.0, "range": 230, "least": 90, "wind": 0.4, "steal": 0.6,
		"color": "ff5a70"},
	"mon_howl": {"name": "Wycie", "kind": "buff", "cooldown": 18.0, "time": 6.0, "radius": 260, "traits": {"speed": 1.3, "damage": 1.2},
		"busy": 0.8, "color": "ffb060"},
	"mon_stone": {"name": "Rzut kamieniem", "kind": "shot", "power": 0.7, "cooldown": 4.5, "range": 260, "least": 100, "speed": 340, "busy": 0.5,
		"wind": 0.3, "color": "c8b8a0"},
	"mon_hex": {"name": "Urok", "kind": "shot", "power": 0.9, "cooldown": 2.4, "range": 290, "speed": 240, "busy": 0.6, "wind": 0.35,
		"slow": 1.0, "color": "ff7ad0"},
	"mon_mend": {"name": "Leczenie stada", "kind": "buff", "cooldown": 9.0, "time": 3.0, "radius": 240, "heal": 0.22, "busy": 0.9,
		"color": "8fe07a"},
	"mon_gore": {"name": "Taranowanie", "kind": "dash", "power": 1.8, "cooldown": 6.5, "range": 300, "least": 110, "wind": 0.7, "knock": 340,
		"stun": 0.4, "color": "ff8a4a"},
	"mon_dodge": {"name": "Odskok", "kind": "dash", "power": 0.0, "cooldown": 7.0, "range": 130, "most": 70, "back": true, "color": "d8d0c0"},
	"mon_blink": {"name": "Zniknięcie", "kind": "dash", "power": 0.0, "cooldown": 6.0, "range": 210, "most": 120, "back": true, "blink": true,
		"color": "7fe0d0"},
	"mon_blink_in": {"name": "Skok przez cień", "kind": "dash", "power": 0.0, "cooldown": 8.0, "range": 150, "least": 170, "blink": true,
		"color": "ff7a50"},
	"mon_sting": {"name": "Żądło", "kind": "melee", "power": 1.1, "cooldown": 1.8, "range": 70, "arc": 80, "busy": 0.6, "wind": 0.4,
		"burn": 0.35, "color": "c8e04a"},
	"mon_spit": {"name": "Kałuża jadu", "kind": "pool", "power": 0.35, "cooldown": 8.0, "radius": 62, "range": 260, "delay": 0.7, "time": 4.0,
		"every": 0.5, "busy": 0.6, "color": "9be04a"},
	"mon_burrow": {"name": "Atak spod ziemi", "kind": "burrow", "power": 1.9, "cooldown": 9.0, "radius": 75, "range": 340, "least": 60,
		"delay": 0.8, "busy": 1.7, "knock": 220, "color": "b08a58"},
	"mon_rock": {"name": "Rzut głazem", "kind": "blast", "power": 1.8, "cooldown": 6.0, "radius": 70, "range": 340, "least": 130, "delay": 0.9,
		"busy": 0.9, "knock": 180, "color": "b8a890"},
	"mon_roots": {"name": "Korzenie", "kind": "rain", "power": 0.9, "cooldown": 10.0, "radius": 130, "range": 330, "time": 2.4, "every": 0.35,
		"slow": 1.6, "busy": 1.0, "color": "7fae4a"},
	"mon_lava": {"name": "Kałuża lawy", "kind": "pool", "power": 0.5, "cooldown": 7.0, "radius": 80, "range": 280, "delay": 0.8, "time": 5.0,
		"every": 0.5, "busy": 0.8, "color": "ff7a2c"},
	"mon_breath": {"name": "Zionięcie ogniem", "kind": "breath", "power": 0.55, "cooldown": 8.0, "range": 300, "speed": 420, "count": 3,
		"spread": 34, "size": 1.7, "time": 1.4, "every": 0.14, "busy": 2.1, "wind": 0.6, "burn": 0.15, "color": "ff7a2c"},
	"mon_tail": {"name": "Zamach ogonem", "kind": "nova", "power": 1.5, "cooldown": 7.0, "radius": 150, "delay": 0.7, "busy": 1.0, "knock": 320,
		"color": "e0b080"},
	# to, co zostaje po śmierci potwora
	"mon_rot": {"name": "Trujące opary", "kind": "pool", "power": 0.3, "cooldown": 0.0, "radius": 58, "range": 0, "delay": 0.6, "time": 3.5,
		"every": 0.5, "color": "a8d050"},
	"mon_blast": {"name": "Wybuch lawy", "kind": "blast", "power": 1.8, "cooldown": 0.0, "radius": 110, "range": 0, "delay": 1.0, "knock": 260,
		"color": "ff7a2c"},
	"mon_nova": {"name": "Fala mroku", "kind": "nova", "power": 2.0, "cooldown": 10.0, "radius": 170, "delay": 1.1, "busy": 1.2,
		"slow": 2.0, "color": "b060ff"},
	"mon_rain": {"name": "Deszcz ognia", "kind": "rain", "power": 1.3, "cooldown": 14.0, "radius": 210, "range": 360, "time": 4.0,
		"every": 0.4, "busy": 0.9, "color": "ff6a30"},
}


## Ikona skilla gracza.
static func icon(id: String) -> Texture2D:
	return load("res://assets/ui/skills/%s.png" % id)


## Uruchamia skill. Koszt i odnowienie sprawdza wcześniej Fighter.use().
static func cast(id: String, from: Fighter, aim: Vector2, target: Fighter) -> void:
	var skill: Dictionary = ALL[id]
	var wind: float = skill.get("wind", 0.0)
	if wind > 0.0:
		if skill["kind"] == "dash":
			Fx.arrow(from.body, from.body.global_position, aim, skill["range"], wind, Color("ff4030"))
		await _wait(from, wind)
		if not _ready_to_hit(from):
			return
	match skill["kind"]:
		"melee": _melee(skill, from, aim)
		"shot": _shot(skill, from, aim, target)
		"nova": _nova(skill, from)
		"blast": _blast(skill, from, _spot(skill, from, aim, target))
		"rain": _rain(skill, from, _spot(skill, from, aim, target))
		"dash": _dash(skill, from, aim)
		"chain": _chain(skill, from, aim, target)
		"buff": _buff(id, skill, from)
		"summon": _summon(skill, from)
		"pool": _pool(skill, from, _spot(skill, from, aim, target))
		"breath": _breath(skill, from, aim)
		"burrow": _burrow(skill, from, target)


## Skill ciała pokonanego potwora: nie sprawdza, czy ktoś jeszcze żyje.
static func last_breath(id: String, from: Fighter) -> void:
	var skill: Dictionary = ALL[id]
	var at := from.body.global_position
	if skill["kind"] == "pool":
		_pool(skill, from, at)
		return
	Fx.warning(from.body, at, skill["radius"], skill["delay"])
	await _wait(from, skill["delay"])
	if is_instance_valid(from) and from.is_inside_tree():
		_burst(skill, from, at)


## Zasięg, z którego potwór albo towarzysz powinien używać skilla.
static func reach(id: String) -> float:
	var skill: Dictionary = ALL[id]
	match skill["kind"]:
		"nova": return float(skill["radius"]) * 0.8
		"buff", "summon": return 400.0
		"rain": return maxf(float(skill["range"]), float(skill["radius"]) * 0.7)
	return float(skill["range"]) * (0.9 if skill["kind"] != "melee" else 0.8)


static func _wait(from: Fighter, time: float) -> Signal:
	# licznik stoi razem z grą, gdy otwarty jest ekran ekwipunku
	return from.get_tree().create_timer(time, false).timeout


static func _ready_to_hit(from: Variant) -> bool:
	return is_instance_valid(from) and from.is_inside_tree() and from.is_alive() and not from.is_stunned()


## Miejsce uderzenia: wskazany wróg w zasięgu albo punkt w kierunku celowania.
static func _spot(skill: Dictionary, from: Fighter, aim: Vector2, target: Fighter) -> Vector2:
	var at := from.body.global_position
	var far := float(skill["range"])
	if is_instance_valid(target) and target.is_alive():
		var way := target.body.global_position - at
		return at + way * minf(1.0, far / maxf(1.0, Combat.ground(way).length()))
	return at + aim * far * 0.6


static func _melee(skill: Dictionary, from: Fighter, aim: Vector2) -> void:
	var hits: int = skill.get("hits", 1)
	var color := Color(skill["color"])
	for i in hits:
		var turned := aim.rotated(randf_range(-0.3, 0.3)) if hits > 1 else aim
		Fx.slash(from.body, from.centre(), turned, skill["range"], deg_to_rad(skill["arc"]), color, i % 2 == 1)
		for enemy in Fighter.in_circle(from.enemy_team(), from.body.global_position, skill["range"]):
			var way := Combat.ground(enemy.body.global_position - from.body.global_position)
			# kto stoi niemal w tym samym miejscu, obrywa zawsze
			if way.length() < from.radius + enemy.radius or absf(way.angle_to(Combat.ground(aim))) <= deg_to_rad(skill["arc"]) / 2.0:
				from.strike(enemy, skill["power"], skill)
		if i + 1 < hits:
			await _wait(from, 0.11)
			if not _ready_to_hit(from):
				return


static func _shot(skill: Dictionary, from: Fighter, aim: Vector2, target: Fighter) -> void:
	if is_instance_valid(target) and target.is_alive():
		aim = (target.body.global_position - from.body.global_position).normalized()
	var count: int = skill.get("count", 1)
	var spread := deg_to_rad(skill.get("spread", 0.0))
	for i in count:
		var angle := 0.0
		if count > 1:
			angle = -spread / 2.0 + spread * i / (float(count) if spread > 6.0 else count - 1.0)
		Projectile.launch(from, aim.rotated(angle), skill)


static func _nova(skill: Dictionary, from: Fighter) -> void:
	var delay: float = skill.get("delay", 0.0)
	if delay > 0.0:
		Fx.warning(from.body, from.body.global_position, skill["radius"], delay)
		await _wait(from, delay)
		if not _ready_to_hit(from):
			return
	_burst(skill, from, from.body.global_position)


static func _blast(skill: Dictionary, from: Fighter, at: Vector2) -> void:
	var delay: float = skill.get("delay", 0.0)
	if from.team == Fighter.MONSTERS:
		Fx.warning(from.body, at, skill["radius"], delay)
	else:
		Fx.falling(from.body, at, skill["radius"], delay, Color(skill["color"]))
	await _wait(from, delay)
	if _ready_to_hit(from):
		_burst(skill, from, at)


static func _burst(skill: Dictionary, from: Fighter, at: Vector2) -> void:
	Fx.ring(from.body, at, skill["radius"], Color(skill["color"]))
	for enemy in Fighter.in_circle(from.enemy_team(), at, skill["radius"]):
		from.strike(enemy, skill["power"], skill)


static func _rain(skill: Dictionary, from: Fighter, at: Vector2) -> void:
	var left: float = skill["time"]
	var hostile := from.team == Fighter.MONSTERS
	var small: float = skill["radius"] * (0.32 if hostile else 0.42)
	while left > 0.0:
		left -= skill["every"]
		if not is_instance_valid(from) or not from.is_inside_tree() or not from.is_alive():
			return
		if skill.get("follow", false):
			at = from.body.global_position
			Fx.slash(from.body, from.centre(), Vector2.from_angle(randf() * TAU), skill["radius"], TAU * 0.7, Color(skill["color"]))
			for enemy in Fighter.in_circle(from.enemy_team(), at, skill["radius"]):
				from.strike(enemy, skill["power"], skill)
		else:
			var spot := at + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * float(skill["radius"]) * Vector2(1.0, 1.0 / Combat.FLATTEN)
			var drop := skill.duplicate()
			drop["radius"] = small
			drop["delay"] = 0.8 if hostile else 0.25
			_blast(drop, from, spot)
		await _wait(from, skill["every"])


static func _pool(skill: Dictionary, from: Fighter, at: Vector2) -> void:
	var tree := from.get_tree()
	var scene := tree.current_scene
	Fx.warning(from.body, at, skill["radius"], skill["delay"])
	await tree.create_timer(skill["delay"], false).timeout
	var left: float = skill["time"]
	# kałuża zostaje, nawet gdy potwór już zniknie
	var team := from.enemy_team() if is_instance_valid(from) else Fighter.HEROES
	var power: float = from.damage * float(skill["power"]) if is_instance_valid(from) else 0.0
	if tree.current_scene == scene and scene != null:
		Fx.pool(scene, at, skill["radius"], left, Color(skill["color"]))
	while left > 0.0 and power > 0.0:
		if tree.current_scene != scene or scene == null:
			return
		for enemy in Fighter.in_circle(team, at, skill["radius"]):
			enemy.take(power, from if is_instance_valid(from) else null, false, Color(skill["color"]))
		left -= skill["every"]
		await tree.create_timer(skill["every"], false).timeout


static func _breath(skill: Dictionary, from: Fighter, aim: Vector2) -> void:
	var left: float = skill["time"]
	while left > 0.0:
		_shot(skill, from, aim.rotated(randf_range(-0.12, 0.12)), null)
		left -= skill["every"]
		await _wait(from, skill["every"])
		if not _ready_to_hit(from):
			return


static func _burrow(skill: Dictionary, from: Fighter, target: Fighter) -> void:
	var body := from.body
	Fx.ring(body, body.global_position, 50, Color(skill["color"]))
	body.visible = false
	from.untouchable = true
	await _wait(from, 0.8)
	if not is_instance_valid(from) or not from.is_inside_tree():
		return
	var at := body.global_position
	if is_instance_valid(target) and target.is_alive() and Combat.clear_line(body, at, target.body.global_position):
		at = target.body.global_position
	Fx.warning(body, at, skill["radius"], skill["delay"])
	await _wait(from, skill["delay"])
	if not is_instance_valid(from) or not from.is_inside_tree():
		return
	body.global_position = at
	body.reset_physics_interpolation()
	body.visible = true
	from.untouchable = false
	_burst(skill, from, at)


static func _dash(skill: Dictionary, from: Fighter, aim: Vector2) -> void:
	var color := Color(skill["color"])
	var way := aim * (-1.0 if skill.get("back", false) else 1.0) / Combat.ground(aim).length() * float(skill["range"])
	if skill.get("blink", false):
		Fx.ring(from.body, from.body.global_position, 40, color)
		var body := from.body as CharacterBody2D
		if body:
			body.move_and_collide(way)
			body.reset_physics_interpolation()
		Fx.ring(from.body, from.body.global_position, 55, color)
		return
	var time := 0.22 if from.team == Fighter.HEROES else 0.4
	from.rush(way / time, time)
	var struck := {}
	var left := time
	while left > 0.0:
		Fx.trail(from.body, from.centre(), color)
		if float(skill["power"]) > 0.0:
			for enemy in Fighter.in_circle(from.enemy_team(), from.body.global_position, 34.0 + from.radius):
				if not struck.has(enemy):
					struck[enemy] = true
					from.strike(enemy, skill["power"], skill)
		await _wait(from, 0.04)
		left -= 0.04
		if not is_instance_valid(from) or not from.is_inside_tree() or not from.is_alive():
			return


static func _chain(skill: Dictionary, from: Fighter, aim: Vector2, target: Fighter) -> void:
	var current := target if is_instance_valid(target) and target.is_alive() \
			else Fighter.nearest(from.enemy_team(), from.body.global_position, skill["range"])
	var start := from.centre()
	if current == null:
		Fx.bolt(from.body, start, start + aim * 120.0, Color(skill["color"]))
		return
	var struck: Array[Fighter] = []
	for i in int(skill["jumps"]):
		Fx.bolt(from.body, start, current.centre(), Color(skill["color"]))
		struck.append(current)
		start = current.centre()
		var ground_at := current.body.global_position
		from.strike(current, float(skill["power"]) * pow(0.88, i), skill)
		var next: Fighter = null
		var best := 190.0
		for enemy in Fighter.in_circle(from.enemy_team(), ground_at, best):
			var away := Combat.distance(ground_at, enemy.body.global_position)
			if not enemy in struck and away < best:
				next = enemy
				best = away
		if next == null:
			return
		current = next


static func _buff(id: String, skill: Dictionary, from: Fighter) -> void:
	var friends: Array[Fighter] = [from]
	if skill.has("radius"):
		friends = Fighter.in_circle(from.team, from.body.global_position, skill["radius"])
	for friend in friends:
		friend.add_effect(skill.get("name_of_effect", id), skill["time"], skill.get("traits", {}))
		if skill.has("shield"):
			friend.add_effect("shield", skill["time"], {"amount": friend.max_life * float(skill["shield"])})
		if skill.has("heal"):
			friend.heal(friend.max_life * float(skill["heal"]))
		Fx.aura(friend.body, Color(skill["color"]))


static func _summon(skill: Dictionary, from: Fighter) -> void:
	var boss := from.body as Monster
	if boss == null:
		return
	var helpers := boss.helpers.filter(func(node: Variant) -> bool: return is_instance_valid(node) and node.fighter.is_alive())
	for i in int(skill["count"]):
		if helpers.size() >= 6:
			break
		var at := from.body.global_position + Vector2.from_angle(TAU * i / float(skill["count"])) * Vector2(80, 50)
		if not Combat.clear_line(from.body, from.body.global_position, at):
			at = from.body.global_position
		var kind: String = boss.options.get("summons", "szkielet")
		var helper := Monster.spawn(boss.get_parent(), kind, maxi(1, from.level - 2), boss.get_parent().to_local(at), {"xp": 0.25, "zone": boss.zone, "rank": Monsters.ALL[kind]["rank"]})
		Fx.ring(from.body, at, 45, Color(skill["color"]))
		helper.alert(boss.target)
		helpers.append(helper)
	boss.helpers = helpers
