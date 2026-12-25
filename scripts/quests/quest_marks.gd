class_name QuestMarks
extends RefCounted
## Miejsca na mapie, w których da się wykonać przyjęte misje i zlecenia. Z tego korzystają mapka, duża mapa i znaczki w świecie.
##
## Znacznik: {kind ("zadanie" albo "gotowe"), name, title, cell, quest (id), up (wysokość znaczka nad ziemią), prey (szukany potwór)}.

## Tyle miejsc na misję, gdy jest z czego wybierać.
const PER_QUEST := 3
const FRESH := 800

static var _all: Array[Dictionary] = []
static var _stamp := -FRESH
## Kafelek gracza, od niego liczy się najbliższe okienko gildii i loch.
static var _here := Vector2.ZERO
## Legowiska w lasach: [kafelek, klucz, rodzaje potworów].
static var _lairs: Array = []


## Znaczniki wszystkich misji.
static func all(here: Vector2) -> Array[Dictionary]:
	if Time.get_ticks_msec() - _stamp < FRESH:
		return _all
	_stamp = Time.get_ticks_msec()
	_here = here
	_all = []
	for job: Dictionary in Adventure.current().jobs:
		_add(job["id"], Missions.title(job), "gotowe" if Missions.is_ready(job) or not job["signed"] else "zadanie", of_job(job), Missions.KINDS[job["kind"]].get("monster", ""))
	for errand: Dictionary in Adventure.current().errands:
		_add(errand["id"], Errands.title(errand), "gotowe" if Errands.is_ready(errand) else "zadanie", of_errand(errand), Errands.about(errand)["what"] if Errands.about(errand)["kind"] == "monster" else "")
	return _all


## Po zmianie misji znaczniki mają się policzyć od razu.
static func refresh() -> void:
	_stamp = -FRESH


static func _add(quest: String, title: String, kind: String, places: Array, prey: String) -> void:
	for place: Array in places:
		_all.append({"kind": kind, "name": title, "title": title, "cell": place[0], "up": place[1], "quest": quest, "prey": prey if kind == "zadanie" else ""})


## Najbliższy znacznik śledzonej misji albo pusty słownik.
static func tracked(here: Vector2) -> Dictionary:
	var quest := Adventure.current().tracked_quest()
	var best := {}
	for mark in all(here):
		if mark["quest"] == quest and (best.is_empty() or here.distance_squared_to(mark["cell"]) < here.distance_squared_to(best["cell"])):
			best = mark
	return best


# ---------- miejsca: [kafelek, wysokość znaczka] ----------
static func of_job(job: Dictionary) -> Array:
	var about: Dictionary = Missions.KINDS[job["kind"]]
	if not job["signed"] or Missions.is_ready(job):
		return _houses(["gildia"], _here, 1)
	var town := Routes.town_named(job["to"])
	var middle := _here if town.is_empty() else (town[1] as Rect2).get_center()
	match job["kind"]:
		"list":
			return _houses(["karczma", "gildia"], middle, 2, job["to"])
		"straz":
			var posts := WorldMap.GATES.filter(func(gate: Array) -> bool:
				return not town.is_empty() and (town[1] as Rect2).grow(2.0).has_point(Vector2(gate[0], gate[1])))
			return [[_square(job["to"]), 60.0]] if posts.is_empty() else posts.map(func(gate: Array) -> Array: return [Vector2(gate[0], gate[1]) + gate[2], 90.0])
		"wiesci":
			# nocą ulice są puste, ale w karczmie i gildii wciąż siedzą goście
			return [[_square(job["to"]), 60.0]] if DayTime.outside() > 0.3 else _houses(["karczma", "gildia"], middle, 2, job["to"])
		"loch", "boss":
			return _dungeons()
	if about.has("food"):
		return _food(middle)
	return hunting({"kind": "zone", "what": about["zone"]} if about.has("zone") else {"kind": "monster", "what": about["monster"]}, middle, int(job["min"]))


static func of_errand(errand: Dictionary) -> Array:
	var home: Vector2 = errand["giver"]["cell"]
	var up := 165.0 if errand["giver"]["room"] != "" else 100.0
	if Errands.is_ready(errand):
		return [[home, up]]
	var about := Errands.about(errand)
	match about["kind"]:
		"monster", "zone":
			return hunting(about, home, 1)
		"food":
			return _food(home)
		"carry":
			return [[errand["to"]["cell"], 165.0]]
		"visit":
			return WorldMap.PLACES.filter(func(place: Array) -> bool: return place[0] in errand["places"]).map(func(place: Array) -> Array:
				return [(place[1] as Rect2).get_center(), 60.0])
	return _dungeons()


## Najbliższe legowiska, pola i cmentarze, na których żyje szukany potwór na poziomie co najmniej level.
## Rozbite legowisko znika z listy, dopóki potwory nie wrócą.
static func hunting(about: Dictionary, from: Vector2, level: int, count := PER_QUEST) -> Array:
	var what: String = about["what"]
	var any: bool = about["kind"] == "zone"
	var now := Time.get_ticks_msec()
	var hero := Hero.current().progress.level
	var found: Array = []
	for lair: Array in lairs():
		if (what == "las" if any else lair[2].has(what)) and int(Wilds.beaten.get(lair[1], 0)) <= now:
			found.append(lair[0])
	for zone: Array in WorldMap.WILDS:
		var middle: Vector2 = (zone[1] as Rect2).get_center()
		if zone[2] == what if any else _lives(what, Wilds.zone_kinds(zone[2], Monsters.world_level(Wilds.level_at(middle), hero))):
			found.append(middle)
	# potwór może być o poziom słabszy niż okolica
	var fitting := found.filter(func(cell: Vector2) -> bool: return Monsters.world_level(Wilds.level_at(cell), hero) - 1 >= level or level <= 1)
	if fitting.is_empty():
		fitting = found.filter(func(cell: Vector2) -> bool: return Monsters.world_level(Wilds.level_at(cell), hero) >= level)
	return _nearest(fitting, from, count).map(func(cell: Vector2) -> Array: return [cell, 60.0])


static func lairs() -> Array:
	if _lairs.is_empty():
		WorldMap.build()
		for y in range(WorldMap.RECT.position.y / WorldMap.LAIR - 1, WorldMap.RECT.end.y / WorldMap.LAIR + 1):
			for x in range(WorldMap.RECT.position.x / WorldMap.LAIR - 1, WorldMap.RECT.end.x / WorldMap.LAIR + 1):
				var spot := WorldMap.lair(Vector2i(x, y))
				if spot != Vector2.INF:
					var kinds := {}
					for pack: Array in Wilds.forest_kinds(spot):
						# na początku watahy są obcinane do trzech
						for kind: String in pack.slice(0, 3):
							kinds[kind.get_slice("_", 0)] = true
					_lairs.append([spot, Vector2i(x, y), kinds])
	return _lairs


static func _lives(what: String, packs: Array) -> bool:
	return packs.any(func(pack: Array) -> bool: return pack.any(func(kind: String) -> bool: return kind.begins_with(what)))


## Potwory, na które misje wysyłają gracza w to miejsce. Wilds stawia tam właśnie je.
static func prey_at(cell: Vector2) -> Array:
	var result := []
	for mark in _all:
		if mark["prey"] != "" and (mark["cell"] as Vector2).distance_squared_to(cell) < 1.0:
			result.append(mark["prey"])
	return result


static func _nearest(cells: Array, from: Vector2, count: int) -> Array:
	cells.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(from) < b.distance_squared_to(from))
	return cells.slice(0, count)


static func _houses(kinds: Array, from: Vector2, count: int, town := "") -> Array:
	var cells := []
	for house in Household.buildings():
		if house["kind"] in kinds and (town == "" or house["town"] == town):
			cells.append(house["cell"])
	return _nearest(cells, from, count).map(func(cell: Vector2) -> Array: return [cell, 165.0])


static func _food(from: Vector2) -> Array:
	return _houses(["karczma"], from, 1) + _nearest(Shops.stalls_with("jadlo"), from, 1).map(func(cell: Vector2) -> Array: return [cell, 100.0])


static func _dungeons() -> Array:
	return _nearest(DungeonRun.current().sites.map(func(site: Dictionary) -> Vector2: return site["cell"]), _here, PER_QUEST).map(
			func(cell: Vector2) -> Array: return [cell, 110.0])


static func _square(town: String) -> Vector2:
	if WorldMap.SQUARES.has(town):
		return (WorldMap.SQUARES[town] as Rect2).get_center()
	var found := Routes.town_named(town)
	return Vector2.ZERO if found.is_empty() else (found[1] as Rect2).get_center()
