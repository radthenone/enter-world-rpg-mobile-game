class_name Missions
extends RefCounted
## Wyprawy z gildii: potwory w lasach, na polach i cmentarzach oraz lochy.
## Trwająca wyprawa siedzi w Adventure.job, a zapłatę wydaje mistrz dowolnej gildii.

## Rodzaj: tytuł, opis (%d to cel), cel podstawowy, zapłata, od której rangi.
const KINDS := {
	"las": ["Wyprawa do lasu", "Pokonaj potwory w lasach: %d.", 6, 30, 0],
	"pole": ["Bezpieczne pola", "Przepędź potwory z pól: %d.", 5, 24, 0],
	"cmentarz": ["Oczyszczanie cmentarza", "Pokonaj nieumarłych na cmentarzu: %d.", 8, 42, 0],
	"loch": ["Zejście do lochu", "Dotrzyj na poziom %d w dowolnym lochu.", 3, 70, 1],
	"boss": ["Głowa bestii", "Pokonaj bossa w głębi lochu: %d.", 1, 180, 2],
}
## Tyle doświadczenia za każdą sztukę złota zapłaty.
const XP_PER_GOLD := 1.5

static var _listening := false


## Podpina się pod walkę. Bezpieczne do wołania przy każdej scenie.
static func listen() -> void:
	if _listening:
		return
	_listening = true
	Combat.bus().monster_killed.connect(func(monster: Monster) -> void: advance(monster.zone))


static func is_mission(job: Dictionary) -> bool:
	return KINDS.has(job.get("kind"))


static func is_ready(job: Dictionary) -> bool:
	return is_mission(job) and int(job["progress"]) >= int(job["need"])


static func title(job: Dictionary) -> String:
	return KINDS[job["kind"]][0]


static func describe(job: Dictionary) -> String:
	if is_ready(job):
		return "%s: zrobione. Wróć do gildii po zapłatę." % title(job)
	var text: String = String(KINDS[job["kind"]][1]) % int(job["need"])
	return text if int(job["progress"]) == 0 else "%s Postęp: %d z %d" % [text, job["progress"], job["need"]]


## Wyprawy na tablicy w danym mieście. Rosną z rangą w gildii.
static func offers(town: String) -> Array[Dictionary]:
	var state := Adventure.current()
	var result: Array[Dictionary] = []
	for kind: String in KINDS:
		var about: Array = KINDS[kind]
		if state.rank() < int(about[4]):
			continue
		# wyprawy do lochów pojawią się na tablicy razem z lochami
		if kind in ["loch", "boss"] and not ResourceLoader.exists("res://scenes/dungeon.tscn"):
			continue
		var harder := 0 if kind == "boss" else state.rank()
		result.append({"kind": kind, "to": town, "from": town, "progress": 0, "need": int(about[2]) + harder,
				"pay": int(about[3]) * (4 + state.rank()) / 4})
	return result


## Kolejny pokonany potwór albo zdobyty cel danego rodzaju.
static func advance(kind: String, by := 1) -> void:
	var state := Adventure.current()
	if state.job.get("kind") != kind or is_ready(state.job):
		return
	state.job["progress"] = mini(int(state.job["progress"]) + by, int(state.job["need"]))
	state.save()


## Postać weszła na poziom lochu.
static func reached_depth(depth: int) -> void:
	var state := Adventure.current()
	if state.job.get("kind") == "loch" and depth > int(state.job["progress"]):
		advance("loch", depth - int(state.job["progress"]))
