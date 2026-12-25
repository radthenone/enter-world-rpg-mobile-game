class_name NoticeBoard
extends RefCounted
## Ogłoszenia na tablicy gildii. Nie są nigdzie zapisane: każde miejsce na tablicy losuje kartkę z nazwy miasta i czasu,
## a co LIFE sekund zmienia ją na nową. Miejsca zmieniają się po kolei, więc tablica odnawia się stopniowo.

## Miejsca na tablicy. Z zapasem na kartki, które gracz właśnie zdjął, żeby zawsze wisiało od 20 do 30.
const FEWEST := 26
const MOST := 30
const LIFE := 1200
## Po zdjęciu kartki tyle sekund czeka się na nową w tym miejscu.
const REFILL := 120

const CLIENTS: Array[String] = [
	"Młynarz", "Cech garbarzy", "Wdowa po drwalu", "Rada miejska", "Stary rybak", "Zielarka", "Kapitan straży", "Karczmarz", "Kupiec sukienny",
	"Bractwo grabarzy", "Kowal", "Zatroskana matka", "Przeor katedry", "Podróżny skryba", "Sołtys", "Łowczy zamkowy", "Mistrz gildii", "Ktoś, kto woli milczeć",
]
const WORDS := {
	"poczta": ["Byle szybko i bez otwierania pieczęci.", "Kurier nie wrócił. Szukam kogoś, kto wróci.", "Zapłata z góry nie wchodzi w grę, już raz się nacięliśmy."],
	"prowiant": ["Spiżarnia świeci pustkami, a zima nie czeka.", "Jakość dowolna, byle nie uciekało z worka.", "Bierzemy wszystko, co da się włożyć do garnka."],
	"potwory": ["Ludzie boją się wychodzić z domów. Pomóżcie.", "Trzech już próbowało. Dwóch jeszcze kuleje.", "Dowody zostawić w okienku, nie na moim progu.",
			"Noc w noc to samo. Dość tego.", "Kto się podejmie, ma u mnie piwo do końca życia."],
	"loch": ["Mapy nie mam. Odwagi też nie, dlatego wieszam kartkę.", "Kto zejdzie i wróci, niech opowie, co widział.", "Zabierzcie światło i kogoś, kto szybko biega."],
	"legenda": ["Tylko dla tych, o których śpiewa się pieśni.", "Rodzinę proszę pożegnać przed wyruszeniem.", "Gildia nie odpowiada za straty w ekwipunku i w ludziach."],
}


## Ogłoszenia wiszące teraz w gildii tego miasta.
static func notices(town: String) -> Array[Dictionary]:
	var now := int(Time.get_unix_time_from_system())
	var state := Adventure.current()
	var mine := Missions.my_grade()
	var targets := Routes.towns_with_host().filter(func(name_: String) -> bool: return name_ != town)
	var result: Array[Dictionary] = []
	for i in slots(town):
		var turn := (now + absi(hash("%s/%d" % [town, i])) % LIFE) / LIFE
		var id := "%s/%d/%d" % [town, i, turn]
		while state.taken.has(id):
			if now - int(state.taken[id]) < REFILL:
				id = ""
				break
			id += "+"
		if id != "":
			result.append(_write(id, i, town, mine, targets))
	return result


static func slots(town: String) -> int:
	return FEWEST + absi(hash(town)) % (MOST - FEWEST + 1)


static func client(job: Dictionary) -> String:
	return CLIENTS[int(job["client"]) % CLIENTS.size()]


static func words(job: Dictionary) -> String:
	var about: Dictionary = Missions.KINDS[job["kind"]]
	var theme := "poczta"
	if int(job["grade"]) >= 5:
		theme = "legenda"
	elif about.has("food"):
		theme = "prowiant"
	elif about.has("zone") or about.has("monster"):
		theme = "potwory"
	elif job["kind"] in ["loch", "boss"]:
		theme = "loch"
	return WORDS[theme][int(job["words"]) % WORDS[theme].size()]


static func _write(id: String, slot: int, town: String, mine: int, targets: Array) -> Dictionary:
	var random := RandomNumberGenerator.new()
	random.seed = hash(id)
	var grade := _grade(slot, mine, random)
	# rodzaje idą po kolei przez miejsca na tablicy, żeby obok siebie nie wisiały same podobne kartki
	var kinds := Missions.KINDS.keys().filter(func(kind: String) -> bool:
		var span: Array = Missions.KINDS[kind]["grades"]
		return grade >= int(span[0]) and grade <= int(span[1]) and (not targets.is_empty() or kind not in ["list", "straz", "wiesci"]))
	var at := slot + absi(hash(town)) % 97 + int(id.get_slice("/", 2)) * 7 + id.count("+")
	return make(kinds[at % kinds.size()], grade, town, random, targets, id)


## Dwa pierwsze miejsca kuszą trudnymi zleceniami, reszta trzyma się kategorii gracza.
static func _grade(slot: int, mine: int, random: RandomNumberGenerator) -> int:
	var top := Missions.GRADES.size() - 1
	if slot == 0:
		return top
	if slot == 1:
		return random.randi_range(mini(mine + 1, top), top)
	var roll := random.randf()
	if roll < 0.5:
		return mine
	if roll < 0.88:
		return maxi(mine - random.randi_range(1, 2), 0)
	return mini(mine + 1, top)


static func make(kind: String, grade: int, town: String, random: RandomNumberGenerator, targets: Array, id := "") -> Dictionary:
	var about: Dictionary = Missions.KINDS[kind]
	var pay: float = Missions.PAY[grade] * about["pay"] * random.randf_range(0.85, 1.2)
	var job := {"id": id, "kind": kind, "grade": grade, "to": town, "from": town, "need": int(about.get("need", 1)), "min": 1,
			"pay": 0, "progress": 0, "signed": false, "place": "", "client": random.randi() % CLIENTS.size(), "words": random.randi() % 60}
	if kind in ["list", "straz", "wiesci"]:
		job["to"] = targets[random.randi() % targets.size()]
		pay += Routes.distance(town, job["to"]) * 0.2
	elif kind == "loch":
		job["need"] = Missions.DEPTHS[grade]
	elif kind == "boss":
		job["need"] = maxi(1, grade - 3)
		pay *= 1.0 + 0.4 * (job["need"] - 1)
	else:
		job["need"] = roundi(job["need"] * (1.0 + 0.25 * grade)) + random.randi_range(0, 2)
	if about.has("zone") or about.has("monster"):
		job["min"] = Missions.MONSTER_LEVELS[grade]
	if about.get("zone") in ["pole", "cmentarz"]:
		job["place"] = _nearest(town, about["zone"], job["min"])
	job["pay"] = roundi(pay * (1.0 + 0.1 * Adventure.current().rank()))
	return job


## Najbliższe pole albo cmentarz z potworami na odpowiednim poziomie.
static func _nearest(town: String, zone: String, level: int) -> String:
	var home := Routes.town_named(town)
	var result := ""
	var closest := INF
	for wild: Array in WorldMap.WILDS:
		var middle: Vector2 = (wild[1] as Rect2).get_center()
		if wild[2] != zone or Wilds.level_at(middle) < level:
			continue
		var away := 0.0 if home.is_empty() else middle.distance_to((home[1] as Rect2).get_center())
		if away < closest:
			closest = away
			result = wild[0]
	return result
