class_name Missions
extends RefCounted
## Zlecenia gildii: rodzaje, kategorie od F do S i postęp. Ogłoszenia na tablicę układa NoticeBoard.
##
## Zlecenie to słownik: id, kind, grade (0 = F), to, from, need, min (najniższy poziom potworów), pay, progress,
## signed (czy zgłoszone w okienku), place (najbliższe pasujące pole albo cmentarz), client i words (numery tekstów).
## Wzięte zlecenia siedzą w Adventure.jobs.

const GRADES: Array[String] = ["F", "E", "D", "C", "B", "A", "S"]
## Od którego poziomu postaci wolno brać zlecenia danej kategorii.
const GRADE_LEVELS: Array[int] = [1, 5, 10, 16, 23, 31, 40]
const GRADE_COLORS: Array[Color] = [Color("7d7468"), Color("5f8a4a"), Color("3f7f8c"), Color("3d5fa8"), Color("7a4a9e"), Color("b5642a"), Color("a3222c")]
## Najniższy poziom potworów, które liczą się do zlecenia. Takie potwory każdego rodzaju są na mapie (tools/check_notices.gd).
const MONSTER_LEVELS: Array[int] = [1, 3, 6, 8, 10, 12, 14]
const PAY: Array[int] = [20, 34, 55, 85, 130, 190, 280]
const DEPTHS: Array[int] = [2, 3, 4, 5, 7, 9, 11]
## Tyle doświadczenia za każdą sztukę złota zapłaty.
const XP_PER_GOLD := 1.5

## Rodzaj: title, goal (cel, po nim liczba), grades (od, do), need (cel podstawowy), pay (mnożnik), icon i opcjonalnie:
## monster (rodzaj potwora), zone (teren), food (prowiant), where (gdzie szukać).
const KINDS := {
	"list": {"title": "Pilny list", "grades": [0, 3], "pay": 0.7, "icon": "list"},
	"straz": {"title": "Rozkaz dla straży", "grades": [0, 3], "pay": 0.6, "icon": "tarcza"},
	"wiesci": {"title": "Wieści z ulic", "grades": [0, 3], "need": 3, "pay": 0.8, "icon": "dymek"},
	"mieso": {"title": "Mięso dla garnizonu", "goal": "Suszone mięso do oddania w okienku", "food": "mieso", "where": "bestie z lasów i pól albo karczmarz", "grades": [0, 3], "need": 4, "pay": 1.3, "icon": "worek"},
	"ziola": {"title": "Zioła dla szpitala", "goal": "Warzywa i zioła do oddania w okienku", "food": "warzywa", "where": "potwory w lasach i na polach albo karczmarz", "grades": [0, 3], "need": 5, "pay": 1.1, "icon": "worek"},
	"las": {"title": "Wyprawa do lasu", "goal": "Potwory w lasach", "zone": "las", "grades": [0, 6], "need": 6, "pay": 1.3, "icon": "drzewo"},
	"pole": {"title": "Bezpieczne pola", "goal": "Potwory na polach", "zone": "pole", "grades": [0, 6], "need": 5, "pay": 1.2, "icon": "klos"},
	"cmentarz": {"title": "Oczyszczanie cmentarza", "goal": "Nieumarli na cmentarzach", "zone": "cmentarz", "grades": [0, 6], "need": 8, "pay": 1.7, "icon": "nagrobek"},
	"wilk": {"title": "Wilki u bram", "goal": "Wilki", "monster": "wilk", "where": "lasy i pola", "grades": [0, 5], "need": 6, "pay": 1.2, "icon": "lapa"},
	"pajak": {"title": "Pajęcze gniazda", "goal": "Jadowite pająki", "monster": "pajak", "where": "lasy, pola i bagna", "grades": [0, 5], "need": 5, "pay": 1.2, "icon": "lapa"},
	"szkielet": {"title": "Kości bez spoczynku", "goal": "Szkielety", "monster": "szkielet", "where": "cmentarze i lochy", "grades": [0, 6], "need": 6, "pay": 1.4, "icon": "czaszka"},
	"bandyta": {"title": "Bandyci na trakcie", "goal": "Bandyci", "monster": "bandyta", "where": "lasy i pola", "grades": [1, 6], "need": 5, "pay": 1.4, "icon": "miecze"},
	"ghul": {"title": "Głodne ghule", "goal": "Ghule", "monster": "ghul", "where": "cmentarze i bagna", "grades": [1, 6], "need": 4, "pay": 1.5, "icon": "czaszka"},
	"upior": {"title": "Szepty po zmroku", "goal": "Upiory", "monster": "upior", "where": "cmentarze, bagna i śniegi", "grades": [2, 6], "need": 3, "pay": 1.6, "icon": "czaszka"},
	"golem": {"title": "Chodzące skały", "goal": "Golemy", "monster": "golem", "where": "ośnieżone lasy", "grades": [3, 6], "need": 2, "pay": 1.8, "icon": "miecze"},
	"demon": {"title": "Ogień z otchłani", "goal": "Demony", "monster": "demon", "where": "popielne lasy wokół Popielnego Tronu", "grades": [4, 6], "need": 2, "pay": 2.0, "icon": "miecze"},
	"goblin": {"title": "Goblińskie myto", "goal": "Gobliny", "monster": "goblin", "where": "lasy i pola", "grades": [0, 4], "need": 7, "pay": 1.2, "icon": "miecze"},
	"nietoperz": {"title": "Skrzydła nad dachami", "goal": "Krwawe nietoperze", "monster": "nietoperz", "where": "lasy i cmentarze", "grades": [0, 3], "need": 6, "pay": 1.1, "icon": "lapa"},
	"plugawiec": {"title": "Szlam w studniach", "goal": "Plugawce", "monster": "plugawiec", "where": "lasy, pola i bagna", "grades": [0, 3], "need": 7, "pay": 1.1, "icon": "worek"},
	"dzik": {"title": "Zryte pola", "goal": "Odyńce", "monster": "dzik", "where": "lasy i pola", "grades": [1, 4], "need": 4, "pay": 1.3, "icon": "lapa"},
	"skorpion": {"title": "Kolce w trawie", "goal": "Skorpiony", "monster": "skorpion", "where": "dalsze lasy i pola, popielne lasy", "grades": [2, 6], "need": 3, "pay": 1.5, "icon": "lapa"},
	"troll": {"title": "Troll na trakcie", "goal": "Trolle", "monster": "troll", "where": "dalsze lasy i śniegi", "grades": [2, 6], "need": 2, "pay": 1.8, "icon": "miecze"},
	"drzewiec": {"title": "Las, który chodzi", "goal": "Drzewce", "monster": "drzewiec", "where": "dalsze lasy", "grades": [2, 5], "need": 2, "pay": 1.7, "icon": "drzewo"},
	"smok": {"title": "Cień nad krainą", "goal": "Smoki", "monster": "smok", "where": "ośnieżone i popielne lasy", "grades": [4, 6], "need": 1, "pay": 3.4, "icon": "korona"},
	"loch": {"title": "Zejście do lochu", "goal": "Poziom do osiągnięcia w dowolnym lochu", "grades": [0, 6], "pay": 2.3, "icon": "schody"},
	"boss": {"title": "Głowa bestii", "goal": "Bossowie w głębi lochów", "grades": [2, 6], "need": 1, "pay": 3.6, "icon": "korona"},
}

static var _listening := false


## Podpina się pod walkę. Bezpieczne do wołania przy każdej scenie.
static func listen() -> void:
	if _listening:
		return
	_listening = true
	Combat.bus().monster_killed.connect(func(monster: Monster) -> void: killed(monster.kind, monster.zone, monster.level))


## Najwyższa kategoria dostępna na danym poziomie postaci.
static func grade_for(level: int) -> int:
	var result := 0
	for i in GRADES.size():
		if level >= GRADE_LEVELS[i]:
			result = i
	return result


static func my_grade() -> int:
	return grade_for(Hero.current().progress.level)


## Uzupełnia zapisane zlecenie. Zwraca pusty słownik, gdy nie da się go odczytać.
static func restore(saved: Variant) -> Dictionary:
	if not saved is Dictionary or not KINDS.has(saved.get("kind")):
		return {}
	var job := {"id": "", "kind": "", "grade": 0, "to": "", "from": "", "need": int(KINDS[saved["kind"]].get("need", 1)), "min": 1,
			"pay": 0, "progress": 0, "signed": true, "place": "", "client": 0, "words": 0}
	for key: String in job:
		if typeof(saved.get(key)) == typeof(job[key]):
			job[key] = saved[key]
	job["grade"] = clampi(job["grade"], 0, GRADES.size() - 1)
	return job


static func progress(job: Dictionary) -> int:
	var food: String = KINDS[job["kind"]].get("food", "")
	return mini(Survival.current().amount(food) if food != "" else int(job["progress"]), int(job["need"]))


## Czy można odebrać zapłatę w okienku. List, rozkaz i wieści kończą się same, w rozmowie na miejscu.
static func is_ready(job: Dictionary) -> bool:
	return job["signed"] and job["kind"] not in ["list", "straz", "wiesci"] and progress(job) >= int(job["need"])


static func title(job: Dictionary) -> String:
	return KINDS[job["kind"]]["title"]


## Co trzeba zrobić, jednym zdaniem.
static func goal(job: Dictionary) -> String:
	match job["kind"]:
		"list":
			return "Zanieś list do karczmarza lub mistrza gildii: %s." % job["to"]
		"straz":
			return "Porozmawiaj ze strażnikiem w mieście: %s." % job["to"]
		"wiesci":
			return "Porozmawiaj z trzema mieszkańcami w mieście: %s. Nocą szukaj ich w karczmie albo gildii." % job["to"]
	return "%s: %d." % [KINDS[job["kind"]]["goal"], job["need"]]


## Dodatkowe warunki i podpowiedź, gdzie szukać. Pusty napis, gdy nic nie trzeba dodawać.
static func hint(job: Dictionary) -> String:
	var parts := PackedStringArray()
	if KINDS[job["kind"]].has("where"):
		parts.append("Gdzie: %s." % KINDS[job["kind"]]["where"])
	if job["place"] != "":
		parts.append("Najbliżej: %s." % job["place"])
	if int(job["min"]) > 1:
		parts.append("Liczą się potwory od %d poziomu. Im dalej od Popielnego Rynku, tym są silniejsze." % job["min"])
	return " ".join(parts)


## Krótki wiersz na ekran gry.
static func short(job: Dictionary) -> String:
	if not job["signed"]:
		return "%s: zgłoś kartkę w okienku" % title(job)
	if is_ready(job):
		return "%s: gotowe, wróć do gildii" % title(job)
	if job["kind"] in ["list", "straz"]:
		return "%s: %s" % [title(job), job["to"]]
	var text := "%s: %d z %d" % [title(job), progress(job), job["need"]]
	return "%s, %s" % [text, job["to"]] if job["kind"] == "wiesci" else text


## Pokonany potwór liczy się do każdego pasującego zlecenia.
static func killed(kind: String, zone: String, level: int) -> void:
	Errands.killed(kind, zone)
	_advance(func(job: Dictionary) -> int:
		var about: Dictionary = KINDS[job["kind"]]
		var fits: bool = about["zone"] == zone if about.has("zone") else about.has("monster") and kind.begins_with(about["monster"])
		return 1 if fits and level >= int(job["min"]) else 0)


## Potwory potrzebne teraz do zleceń: rodzaj potwora -> ile jeszcze brakuje.
static func hunted() -> Dictionary:
	var result := {}
	for job: Dictionary in Adventure.current().jobs:
		var about: Dictionary = KINDS[job["kind"]]
		if job["signed"] and about.has("monster"):
			result[about["monster"]] = maxi(result.get(about["monster"], 0), int(job["need"]) - int(job["progress"]))
	for errand: Dictionary in Adventure.current().errands:
		if Errands.about(errand)["kind"] == "monster":
			var prey: String = Errands.about(errand)["what"]
			result[prey] = maxi(result.get(prey, 0), int(errand["need"]) - int(errand["progress"]))
	for prey: String in result.keys():
		if result[prey] <= 0:
			result.erase(prey)
	return result


## Ile sztuk brakuje do zleceń na danym terenie („las”, „pole” albo „cmentarz”).
static func missing_in(zone: String) -> int:
	var result := 0
	for job: Dictionary in Adventure.current().jobs:
		if job["signed"] and KINDS[job["kind"]].get("zone", "") == zone:
			result = maxi(result, int(job["need"]) - int(job["progress"]))
	for errand: Dictionary in Adventure.current().errands:
		if Errands.about(errand)["kind"] == "zone" and Errands.about(errand)["what"] == zone:
			result = maxi(result, int(errand["need"]) - int(errand["progress"]))
	return result


static func boss_killed() -> void:
	Errands.boss_killed()
	_advance(func(job: Dictionary) -> int: return 1 if job["kind"] == "boss" else 0)


## Postać weszła na poziom lochu.
static func reached_depth(depth: int) -> void:
	Errands.reached_depth(depth)
	_advance(func(job: Dictionary) -> int: return maxi(depth - int(job["progress"]), 0) if job["kind"] == "loch" else 0)


static func _advance(steps: Callable) -> void:
	var state := Adventure.current()
	var changed := false
	for job: Dictionary in state.jobs:
		var by: int = steps.call(job) if job["signed"] else 0
		if by > 0 and int(job["progress"]) < int(job["need"]):
			job["progress"] = mini(int(job["progress"]) + by, int(job["need"]))
			changed = true
			if is_ready(job):
				state.news.emit("%s: gotowe!\nZapłata czeka w okienku gildii." % title(job))
	if changed:
		state.save()
