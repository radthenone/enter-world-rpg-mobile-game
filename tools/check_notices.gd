extends SceneTree
## Sprawdza tablice gildii bez rysowania: liczbę ogłoszeń, limit trzech zleceń, zapis i to, czy każde zlecenie da się wykonać.
## Uruchamianie: godot --headless --path . -s tools/check_notices.gd (działa na osobnym zapisie, postępu gracza nie rusza)

const SAVE := "user://check_notices.cfg"

var _bad := 0


func _initialize() -> void:
	WorldMap.build()
	DirAccess.remove_absolute(SAVE)
	var state := Adventure.load_saved(SAVE)
	Adventure._current = state
	state.member = true
	var progress := Hero.current().progress
	var level_before := progress.level
	var living := _living()
	var guilds := WorldMap.BUILDINGS.filter(func(item: Array) -> bool: return item[3] == "gildia")
	for item: Array in guilds:
		var town := Routes.town_of_place(item[4])
		for grade in Missions.GRADES.size():
			progress.level = Missions.GRADE_LEVELS[grade]
			var list := NoticeBoard.notices(town)
			_expect(list.size() >= 20 and list.size() <= 30, "%s: %d ogłoszeń" % [town, list.size()])
			_expect(list.filter(func(job: Dictionary) -> bool: return job["grade"] <= grade).size() >= 10, "%s: za mało zleceń dla kategorii %s" % [town, Missions.GRADES[grade]])
			var same := {}
			for job: Dictionary in list:
				same[job["kind"]] = same.get(job["kind"], 0) + 1
			_expect(same.values().max() <= 6, "%s: za dużo podobnych kartek %s" % [town, same])
	var random := RandomNumberGenerator.new()
	for kind: String in Missions.KINDS:
		for grade in range(Missions.KINDS[kind]["grades"][0], Missions.KINDS[kind]["grades"][1] + 1):
			var job := NoticeBoard.make(kind, grade, "Wronogród", random, ["Słone Wrota"])
			_expect(Missions.goal(job) != "" and not NoticeBoard.words(job).is_empty() and job["pay"] > 0, "puste zlecenie " + kind)
			var about: Dictionary = Missions.KINDS[kind]
			if about.has("zone") or about.has("monster"):
				var top: int = living.get(about.get("zone", about.get("monster")), 0)
				_expect(top >= job["min"], "%s %s: potrzebny poziom %d, na mapie najwyżej %d" % [kind, Missions.GRADES[grade], job["min"], top])
			if about.has("food"):
				_expect(job["need"] <= Survival.MAX_EACH, "%s: worek nie pomieści %d" % [kind, job["need"]])
			if kind == "loch":
				_expect(job["need"] <= 11, "za głęboki loch")
	_rules(state, random)
	progress.level = level_before
	DirAccess.remove_absolute(SAVE)
	print("Gildie: %d, problemy: %d" % [guilds.size(), _bad])
	quit(1 if _bad else 0)


## Branie, zgłaszanie, postęp i zapłata.
func _rules(state: Adventure, random: RandomNumberGenerator) -> void:
	Hero.current().progress.level = 1
	var town := "Wronogród"
	var before := NoticeBoard.notices(town)
	var easy := before.filter(func(job: Dictionary) -> bool: return job["grade"] == 0)
	var hard := before.filter(func(job: Dictionary) -> bool: return job["grade"] > 0)
	_expect(not state.take(hard[0]), "wzięto zlecenie ponad kategorię")
	_expect(state.take(easy[0]) and state.take(easy[1]) and state.take(easy[2]), "nie da się wziąć trzech")
	_expect(not state.take(easy[3]), "wzięto czwarte zlecenie")
	_expect(NoticeBoard.notices(town).size() == before.size() - 3, "zdjęte kartki nadal wiszą")
	state.drop(state.jobs[0])
	_expect(NoticeBoard.notices(town).size() == before.size() - 2, "oddana kartka nie wróciła")
	_expect(Adventure.load_saved(SAVE).jobs == state.jobs, "zapis zgubił zlecenia")
	state.jobs = [NoticeBoard.make("wilk", 1, town, random, []), NoticeBoard.make("las", 0, town, random, [])]
	Missions.killed("wilk", "las", 5)
	_expect(state.jobs[0]["progress"] == 0, "niezgłoszona kartka liczy postęp")
	state.jobs[0]["signed"] = true
	state.jobs[1]["signed"] = true
	Missions.killed("wilk", "las", 1)
	_expect(state.jobs[0]["progress"] == 0 and state.jobs[1]["progress"] == 1, "zły poziom potwora")
	for i in 30:
		Missions.killed("wilk", "las", 5)
	var gold := state.gold
	var pay: int = state.jobs[0]["pay"]
	_expect(state.hand_in(state.jobs[0]) != "" and state.gold == gold + pay and state.jobs.size() == 1, "zła zapłata")
	var file := ConfigFile.new()
	file.set_value("adventure", "job", {"kind": "las", "to": town, "from": town, "need": 6, "pay": 30, "progress": 2})
	file.save(SAVE)
	var old := Adventure.load_saved(SAVE).jobs
	_expect(old.size() == 1 and old[0]["signed"] and old[0]["progress"] == 2, "dawny zapis nie przeszedł")


## Najwyższy poziom każdego rodzaju potwora i terenu, jaki trafia się na mapie.
func _living() -> Dictionary:
	var result := {}
	for y in range(WorldMap.RECT.position.y, WorldMap.RECT.end.y, 5):
		for x in range(WorldMap.RECT.position.x, WorldMap.RECT.end.x, 5):
			var cell := Vector2(x, y)
			if Wilds._is_wild(cell):
				result["las"] = maxi(result.get("las", 0), Wilds.level_at(cell))
				for pack: Array in Wilds._forest_kinds(cell):
					for kind: String in pack:
						result[kind] = maxi(result.get(kind, 0), Wilds.level_at(cell))
	for wild: Array in WorldMap.WILDS:
		result[wild[2]] = maxi(result.get(wild[2], 0), Wilds.level_at((wild[1] as Rect2).get_center()))
	return result


func _expect(fine: bool, problem: String) -> void:
	if not fine:
		_bad += 1
		print("ERROR " + problem)
