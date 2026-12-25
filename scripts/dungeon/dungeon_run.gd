class_name DungeonRun
extends RefCounted
## Lochy na mapie i bieżąca wyprawa: gdzie są wejścia, jak głęboko dotarł bohater i co już zrobił.
## Pokonany loch znika, a nowy pojawia się w innym losowym miejscu.

## Bohater dotarł na poziom (1–11) bieżącego lochu.
signal level_reached(depth: int)
signal boss_killed(title: String, dungeon_id: int)
signal sites_changed

const SAVE_PATH := "user://dungeons.cfg"
const SCENE := "res://scenes/dungeon.tscn"
const COUNT := 22
## Zmień po każdej zmianie układu poziomów: stare zapisy skrzyń i grup przestają wtedy pasować.
const LAYOUT := 2
## Najmniejsza odległość wejścia od miast, od innych miejsc i od drugiego wejścia, w kafelkach.
const FROM_TOWN := 9.0
const FROM_PLACE := 3.0
const APART := 26.0
## Wejście leży przy drodze: tyle kafelków od niej.
const ROAD_NEAR := 4
const ROAD_FAR := 9
const START := Vector2(11, 11)

static var _current: DungeonRun

## Wejścia: {"id", "cell", "level", "title", "theme", "boss", ...}.
var sites: Array[Dictionary] = []
## Loch, w którym jest bohater, albo pusty słownik.
var active := {}
var depth := 0
## Skąd bohater przyszedł: schodami z dołu („up”) czy z góry („down”).
var arrived := "down"
## Odkryte mapki bieżącego lochu: poziom -> Image.
var explored := {}

## id lochu -> {"checkpoint": poziom, "done": {klucz: true}} (skrzynie i zabite grupy potworów).
var _progress := {}
var _defeated := 0


static func current() -> DungeonRun:
	if _current == null:
		_current = DungeonRun.new()
		_current._load()
	return _current


## Poziom potworów rośnie z odległością od domu, z każdym piętrem w dół i razem z bohaterem.
func monster_level(at_depth := depth) -> int:
	var own := int(active.get("level", 1)) + at_depth - 1 + (1 if at_depth > DungeonLevel.REST[0] else 0)
	# loch poniżej poziomu bohatera dogania go, a w głąb i tak robi się coraz trudniej
	return mini(maxi(own, Hero.current().progress.level - 2 + at_depth / 2), Monsters.MAX_LEVEL)


## Najgłębsza strefa spokoju, z której można zacząć, albo 1.
func checkpoint(id: int) -> int:
	return maxi(1, int(_progress.get(id, {}).get("checkpoint", 1)))


func enter(tree: SceneTree, site: Dictionary, at_depth: int, back: Vector2) -> void:
	active = site
	explored.clear()
	arrived = "down"
	Travel.return_position = back
	go(tree, at_depth)


func go(tree: SceneTree, at_depth: int) -> void:
	depth = at_depth
	Travel.place = active["title"]
	Travel.town = ""
	Travel.change(tree, SCENE)


func leave(tree: SceneTree) -> void:
	active = {}
	depth = 0
	Travel.leave(tree)


## Woła to scena lochu po wejściu na poziom.
func reach_level() -> void:
	if DungeonLevel.is_rest(depth) and depth > checkpoint(active["id"]):
		_entry()["checkpoint"] = depth
		save()
	level_reached.emit(depth)


func is_done(key: String) -> bool:
	return _progress.get(active["id"], {}).get("done", {}).has("%d:%s" % [depth, key])


func mark_done(key: String) -> void:
	if active.get("beaten", false):
		return
	_entry()["done"]["%d:%s" % [depth, key]] = true
	save()


## Boss padł: loch znika z mapy, a w innym miejscu otwiera się nowy.
func finish() -> void:
	var id: int = active["id"]
	_defeated += 1
	_progress.erase(id)
	sites = sites.filter(func(site: Dictionary) -> bool: return site["id"] != id)
	_fill_map()
	save()
	boss_killed.emit(active["boss"], id)
	sites_changed.emit()


func _entry() -> Dictionary:
	var id: int = active["id"]
	if not _progress.has(id):
		_progress[id] = {"checkpoint": 1, "done": {}}
	return _progress[id]


func save() -> void:
	var file := ConfigFile.new()
	var places := []
	for site in sites:
		places.append([site["id"], site["cell"]])
	file.set_value("dungeons", "sites", places)
	file.set_value("dungeons", "progress", _progress)
	file.set_value("dungeons", "defeated", _defeated)
	file.set_value("dungeons", "layout", LAYOUT)
	var error := file.save(SAVE_PATH)
	if error != OK:
		push_error("Nie udało się zapisać lochów (błąd %d)." % error)


func _load() -> void:
	WorldMap.build()
	var file := ConfigFile.new()
	if file.load(SAVE_PATH) == OK:
		_defeated = int(file.get_value("dungeons", "defeated", 0))
		for place: Variant in file.get_value("dungeons", "sites", []):
			# po zmianie mapy dawne wejście mogło trafić do miasta albo do wody
			if place is Array and place.size() == 2 and place[0] is int and place[1] is Vector2 and _fits(place[1]):
				_add_site(place[0], place[1])
		var saved: Variant = file.get_value("dungeons", "progress", {})
		if saved is Dictionary:
			for site in sites:
				var entry: Variant = saved.get(site["id"])
				if entry is Dictionary and entry.get("done") is Dictionary:
					if file.get_value("dungeons", "layout", 1) != LAYOUT:
						entry["done"] = {}
					_progress[site["id"]] = entry
	if sites.size() < COUNT:
		_fill_map()
		save()


func _add_site(id: int, cell: Vector2) -> void:
	var site := DungeonThemes.describe(id)
	site["id"] = id
	site["cell"] = cell
	site["level"] = 1 + int(maxf(0.0, cell.distance_to(START) - 25.0) / 18.0)
	sites.append(site)


func _fill_map() -> void:
	var random := RandomNumberGenerator.new()
	random.randomize()
	# pierwszy loch zawsze jest niedaleko Popielnego Rynku
	var near := sites.any(func(site: Dictionary) -> bool: return site["level"] == 1)
	for attempt in 20000:
		if sites.size() >= COUNT:
			return
		var area := Rect2(WorldMap.RECT).grow(-8)
		if not near and attempt < 6000:
			area = Rect2(START - Vector2(34, 34), Vector2(68, 68))
		var cell := Vector2(floorf(random.randf_range(area.position.x, area.end.x)), floorf(random.randf_range(area.position.y, area.end.y))) + Vector2(0.5, 0.5)
		if _fits(cell) and _has_road(Vector2i(cell)):
			_add_site(random.randi(), cell)
			near = true


## Wolny kawałek dzikiej ziemi z dala od miast, zamków i innych wejść.
func _fits(cell: Vector2) -> bool:
	for town: Array in WorldMap.TOWNS:
		if (town[1] as Rect2).grow(FROM_TOWN).has_point(cell):
			return false
	for place: Array in WorldMap.PLACES + WorldMap.WILDS:
		if (place[1] as Rect2).grow(FROM_PLACE).has_point(cell):
			return false
	for site in sites:
		if cell.distance_to(site["cell"]) < APART:
			return false
	for y in range(-2, 5):
		for x in range(-2, 3):
			var spot := cell + Vector2(x, y)
			if WorldMap.at(floori(spot.x), floori(spot.y)) != WorldMap.SOIL:
				return false
	return Rect2(WorldMap.RECT).grow(-5).has_point(cell)


## Czy w pobliżu jest droga, do której prowadzi suchy odcinek.
func _has_road(cell: Vector2i) -> bool:
	for step: Vector2i in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1)]:
		for far in range(1, ROAD_FAR + 1):
			var kind := WorldMap.at(cell.x + step.x * far, cell.y + step.y * far)
			if kind == WorldMap.DIRT and far >= ROAD_NEAR:
				return true
			if kind != WorldMap.SOIL:
				break
	return false
