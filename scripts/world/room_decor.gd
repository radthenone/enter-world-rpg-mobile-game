class_name RoomDecor
extends RefCounted
## Umeblowanie i mieszkańcy pomieszczenia, dobrane do jego przeznaczenia. Losuje z ziarna budynku, więc pokój jest zawsze taki sam.
##
## Wynik czyta interior.gd: items (meble), decor (ozdoby ścian), carpets, seats, people i spots. Współrzędne w kafelkach piętra.

## Mebel: połowa podstawy w kafelkach. Zero oznacza brak kolizji. Nazwa z końcówką _w to mebel odwrócony na wschód.
const SIZE := {
	"lozko": Vector2(0.42, 0.68), "stol": Vector2(0.48, 0.31), "stol_dlugi": Vector2(1.1, 0.35), "stolek": Vector2(0.12, 0.12),
	"regal": Vector2(0.46, 0.16), "kufer": Vector2(0.32, 0.2), "kominek": Vector2(0.74, 0.34), "lada": Vector2(1.1, 0.28),
	"stojak_beczek": Vector2(0.42, 0.2), "palenisko": Vector2(0.56, 0.4), "bron": Vector2(0.56, 0.1), "kowadlo": Vector2(0.2, 0.14),
	"swiecznik": Vector2(0.12, 0.12), "skrzynie": Vector2(0.4, 0.4), "beczka": Vector2(0.2, 0.2), "lawka": Vector2(0.45, 0.14),
	"dywan": Vector2.ZERO, "filar": Vector2(0.24, 0.24), "slup": Vector2(0.14, 0.14), "oltarz": Vector2(1.0, 0.45),
	"lawa": Vector2(0.66, 0.2), "tron": Vector2(0.5, 0.45), "zbroja": Vector2(0.22, 0.2), "koryto": Vector2(0.52, 0.24),
	"wegiel": Vector2(0.45, 0.4), "kuchnia": Vector2(0.78, 0.25), "szafka": Vector2(0.42, 0.14), "zyrandol": Vector2.ZERO,
	"worki": Vector2(0.32, 0.26), "krzeslo": Vector2(0.15, 0.15), "warsztat": Vector2(0.62, 0.3),
	"tablica_duza": Vector2(2.0, 0.06), "lozko_krolewskie": Vector2(0.78, 0.92), "biurko": Vector2(0.58, 0.3), "szafa": Vector2(0.48, 0.22),
	"skarb": Vector2(0.48, 0.34), "kociol": Vector2(0.4, 0.4), "donica": Vector2(0.2, 0.2), "zywoplot": Vector2(0.5, 0.18), "klatka": Vector2(0.3, 0.3),
	"pulpit": Vector2(0.18, 0.18), "szafka_nocna": Vector2(0.18, 0.16), "beczki_wino": Vector2(0.85, 0.2), "prycza": Vector2(0.4, 0.62),
	"jedzenie": Vector2(0.44, 0.3), "grobowiec": Vector2(0.5, 0.95), "sadzawka": Vector2(1.1, 1.1), "manekin": Vector2(0.18, 0.18),
	"regal_butelki": Vector2(0.4, 0.16), "slup_zamek": Vector2(0.24, 0.24), "porecz": Vector2(0.5, 0.05), "porecz_dluga": Vector2(1.0, 0.05),
	"drzewo_4": Vector2(0.3, 0.3), "drzewo_5": Vector2(0.3, 0.3), "drzewo_6": Vector2(0.3, 0.3), "krzak": Vector2(0.25, 0.25),
	"kwiaty_1": Vector2(0.2, 0.2), "kwiaty_2": Vector2(0.2, 0.2), "studnia": Vector2(0.5, 0.5),
}
## Pokoje bez okien.
const DARK := ["piwnica", "skarbiec", "krypta", "grobowiec", "loch", "cela", "podest", "magazyn"]
## Wystrój pokoi, które różnią się od reszty budynku: [ściana, podłoga]. Puste zostaje jak w budynku.
const OWN_LOOK := {
	"kuchnia": ["", "cegla"], "piwnica": ["kamien", "kamien"], "spizarnia": ["", "kamien"], "magazyn": ["kamien", "kamien"], "skarbiec": ["", "szachy"],
	"kantor": ["boazeria", "parkiet"], "mistrz": ["boazeria", "parkiet"], "trening": ["kamien", "jasna"], "zbrojownia": ["", "kamien"],
	"krypta": ["kamien", "kamien"], "grobowiec": ["zamek", "szachy"], "loch": ["kamien", "kamien"], "cela": ["kamien", "kamien"],
	"ogrod": ["zamek", "trawa"], "straznica": ["", "kamien"], "koszary": ["", "deski"],
}
## W zamku komnaty i biblioteka mają boazerię i parkiet zamiast gołego muru.
const NOBLE := ["biblioteka", "gabinet", "komnata", "komnata_krola", "salon", "jadalnia"]

const GAP := 0.12

var rng := RandomNumberGenerator.new()
var area: Rect2
var theme := ""
var plan: Dictionary
var items: Array = []
var decor: Array = []
var carpets: Array = []
var seats: Array = []
var people: Array = []
var spots: Array = []

## Zajęte prostokąty: meble, dojścia do drzwi, schody.
var _taken: Array[Rect2] = []


static func make(for_plan: Dictionary, id: String, room: Array, doors: Array, stairs: Array, way_out: Variant) -> RoomDecor:
	var result := RoomDecor.new()
	result.plan = for_plan
	result.area = Rect2(room[0], room[1], room[2], room[3])
	result.theme = room[4]
	result.rng.seed = hash([for_plan["seed"], id, room[0], room[1]])
	result._keep_ways(doors, stairs, way_out)
	result.call("_" + result.theme)
	return result


## Dojścia do drzwi i schodów muszą zostać wolne.
func _keep_ways(doors: Array, stairs: Array, way_out: Variant) -> void:
	var inner := area.grow(0.01)
	for door: Array in doors:
		var mark: Rect2
		if door[2] == "n":
			mark = Rect2(door[0] + 0.02, door[1] - 1.0, 0.96, 2.0)
		else:
			mark = Rect2(door[0] - 1.0, door[1] + 0.02, 2.0, 0.96)
		if mark.intersects(inner) and (area.intersects(Rect2(mark.get_center() - Vector2(0.1, 0.1), Vector2(0.2, 0.2)))):
			_taken.append(mark)
	for step: Array in stairs:
		if area.has_point(Vector2(step[0] + 0.5, step[1] + 0.5)):
			_taken.append(Rect2(step[0], step[1], 1.35, 3.5))
			if step[2] == "dol":
				_taken.append(Rect2(step[0], step[1], 2.0, 1.0))
	if way_out is Array and area.has_point(Vector2(way_out[0] + 0.5, way_out[1] + 0.5)):
		_taken.append(Rect2(way_out[0] - 0.3, way_out[1] - 1.0, 1.6, 2.0))


# ---------- ustawianie ----------
static func half(item: String) -> Vector2:
	if item.ends_with("_w"):
		var base: Vector2 = SIZE.get(item.trim_suffix("_w"), Vector2(0.2, 0.2))
		return Vector2(base.y, base.x)
	return SIZE.get(item, Vector2(0.2, 0.2))


func fits(mark: Rect2) -> bool:
	if not area.grow(0.01).encloses(mark):
		return false
	for other in _taken:
		if other.intersects(mark):
			return false
	return true


func put(item: String, at: Vector2, room_for_people := 0.0) -> bool:
	var h := half(item)
	var mark := Rect2(at - h, h * 2.0)
	if h != Vector2.ZERO:
		if not fits(mark.grow(room_for_people) if room_for_people > 0.0 else mark):
			return false
		_taken.append(mark.grow(GAP))
	items.append([item, at])
	return true


## Miejsce w pokoju: ułamki szerokości i głębokości.
func at(x: float, y: float) -> Vector2:
	return area.position + Vector2(area.size.x * x, area.size.y * y)


## Ustawia meble pod północną ścianą, po kolei od lewej. Zwraca miejsca ustawionych.
func north(names: Array, from := 0.0) -> Dictionary:
	var done := {}
	var x := area.position.x + 0.12 + from
	for item: String in names:
		var h := half(item)
		while x + h.x < area.end.x - 0.1:
			var spot := Vector2(x + h.x, area.position.y + h.y + 0.08)
			if put(item, spot):
				done[item] = spot
				x += h.x * 2.0 + rng.randf_range(0.06, 0.3)
				break
			x += 0.1
	return done


## To samo pod zachodnią ścianą, od góry. Nazwy bez końcówki _w.
func west(names: Array, from := 0.0) -> Dictionary:
	var done := {}
	var y := area.position.y + 0.25 + from
	for item: String in names:
		var side := item if ["beczka", "worki", "skrzynie", "swiecznik", "donica", "manekin", "wegiel", "jedzenie", "klatka", "koryto"].has(item) else item + "_w"
		var h := half(side)
		while y + h.y < area.end.y - 0.1:
			var spot := Vector2(area.position.x + h.x + 0.08, y + h.y)
			if put(side, spot):
				done[item] = spot
				y += h.y * 2.0 + rng.randf_range(0.06, 0.3)
				break
			y += 0.1
	return done


## Drobiazgi pod wschodnim i południowym brzegiem.
func corners(names: Array) -> void:
	for item: String in names:
		var h := half(item)
		for attempt in 12:
			var spot := Vector2(area.end.x - h.x - 0.2, rng.randf_range(area.position.y + h.y + 0.3, area.end.y - h.y - 0.2)) if rng.randf() < 0.6 \
					else Vector2(rng.randf_range(area.position.x + h.x + 0.2, area.end.x - h.x - 0.2), area.end.y - h.y - 0.2)
			if put(item, spot):
				break


## Stół z miejscami do siedzenia dookoła.
func table(kind: String, spot: Vector2, stools := 4, stool := "stolek") -> bool:
	var h := half(kind)
	if not put(kind, spot, 0.45):
		return false
	var places: Array[Vector2] = []
	if h.x >= h.y:
		var count := 2 if h.x > 0.8 else 1
		for i in count:
			var x := 0.0 if count == 1 else (i - 0.5) * h.x * 1.1
			places.append(Vector2(x, -h.y - 0.24))
			places.append(Vector2(x, h.y + 0.24))
		places.append(Vector2(-h.x - 0.24, 0))
		places.append(Vector2(h.x + 0.24, 0))
	else:
		for i in 2:
			places.append(Vector2(-h.x - 0.24, (i - 0.5) * h.y * 1.1))
			places.append(Vector2(h.x + 0.24, (i - 0.5) * h.y * 1.1))
	for i in mini(stools, places.size()):
		var place := spot + places[i]
		if put(stool, place):
			var focus := spot + Vector2(places[i].x, 0) if absf(places[i].y) > absf(places[i].x) or h.x > 0.8 and absf(places[i].x) < h.x else spot
			seats.append([place.x, place.y, focus.x, focus.y])
	_taken.append(Rect2(spot - h, h * 2.0).grow(0.62))
	return true


## Dywan z obszytym brzegiem. Kolor domyślnie w barwach miasta.
func carpet(mark: Rect2, color: Variant = null) -> void:
	carpets.append([mark, color if color is Color else plan["cloth"]])


## Postać w pokoju. Rola wybiera kwestie z IndoorLines. walk: chodzi po pokoju.
func person(sheet: String, role: String, spot: Vector2, walk := false, look_at := Vector2(0.5, 1)) -> void:
	for attempt in 30:
		if fits(Rect2(spot - Vector2(0.22, 0.22), Vector2(0.44, 0.44))):
			if not walk:
				_taken.append(Rect2(spot - Vector2(0.3, 0.3), Vector2(0.6, 0.6)))
			people.append([sheet, role, spot, walk, look_at])
			return
		spot = Vector2(rng.randf_range(area.position.x + 0.5, area.end.x - 0.5), rng.randf_range(area.position.y + 0.6, area.end.y - 0.5))


## Gospodarz stoi za ladą albo stołem, więc nie sprawdzamy wolnego miejsca.
func host(sheet: String, spot: Vector2) -> void:
	people.append([sheet, "", spot, false, Vector2(0, 1)])
	_taken.append(Rect2(spot - Vector2(0.3, 0.3), Vector2(0.6, 0.6)))


func some(names: Array, count: int) -> Array:
	var pool := names.duplicate()
	var result: Array = []
	while result.size() < count and not pool.is_empty():
		result.append(pool.pop_at(rng.randi() % pool.size()))
	return result


func chance(part: float) -> bool:
	return rng.randf() < part


func on_walls(names: Array) -> void:
	decor = names


# ---------- karczma ----------
func _karczma() -> void:
	on_walls(["d_pochodnia", "d_butelki", "d_proporzec", "d_pochodnia", "d_tarcza", "d_obraz", "d_polka"])
	var bar := Vector2(area.position.x + 2.9, area.position.y + 1.45)
	# lada nie może odciąć żadnych drzwi w północnej ścianie
	while not fits(Rect2(bar.x - 1.15, area.position.y + 0.05, 2.3, 1.7)) and bar.x < area.end.x - 1.5:
		bar.x += 0.1
	put("lada", bar)
	host("karczmarz", bar + Vector2(0.2, -0.62))
	spots.append(["Karczmarz", bar + Vector2(0.2, 0.5), "karczmarz"])
	_taken.append(Rect2(bar.x - 1.1, area.position.y, 2.2, 2.2))
	for i in 3:
		var stool := bar + Vector2(-0.75 + i * 0.75, 0.6)
		put("stolek", stool)
		if i != 1:
			seats.append([stool.x, stool.y, stool.x, bar.y])
	# za ladą zawsze coś innego: beczki, butelki albo regał
	var behind: Array = [["stojak_beczek", "stojak_beczek"], ["regal_butelki", "regal_butelki"], ["beczki_wino"], ["regal", "stojak_beczek"]][rng.randi() % 4]
	var x := bar.x - 0.8
	for item: String in behind:
		x += half(item).x
		items.append([item, Vector2(x, area.position.y + half(item).y + 0.08)])
		x += half(item).x + 0.08
	north(["kominek"], bar.x - area.position.x + 1.3)
	west(some(["beczka", "beczka", "worki", "stojak_beczek", "szafka", "skrzynie", "kominek"], 3), 0.6)
	if chance(0.6):
		put("slup", at(0.5, 0.5))
	if area.size.y >= 7.0:
		put("slup", at(0.78, 0.5))
	_tables(["stol_dlugi", "stol", "stol", "stol_dlugi_w", "stol", "stol"], 9)
	items.append(["zyrandol", at(0.55, 0.6)])
	corners(some(["beczka", "skrzynie", "worki", "beczka", "donica"], 3))
	person("sluzaca", "sluzaca_karczmy", at(0.5, 0.6), true)
	person(["wedrowiec", "kupiec", "gosc_1", "chlop"].filter(func(s: String) -> bool: return s != "gosc_1")[rng.randi() % 3], "podrozny", at(0.8, 0.7))


func _tables(kinds: Array, tries: int, stool := "stolek") -> int:
	var done := 0
	for i in tries:
		var kind: String = kinds[i % kinds.size()]
		for attempt in 14:
			var h := half(kind)
			var spot := Vector2(rng.randf_range(area.position.x + h.x + 0.5, area.end.x - h.x - 0.4), rng.randf_range(area.position.y + 1.6, area.end.y - h.y - 0.4))
			if table(kind, spot.snappedf(0.05), 2 + rng.randi() % 3, stool if chance(0.7) else "krzeslo"):
				done += 1
				break
	return done


func _biesiada() -> void:
	on_walls(["d_pochodnia", "d_proporzec", "d_tarcza", "d_pochodnia", "d_obraz"])
	west(["kominek", "beczka"], 0.6)
	_tables(["stol_dlugi", "stol_dlugi_w", "stol"], 5)
	items.append(["zyrandol", at(0.5, 0.5)])
	corners(["beczka", "worki"])
	person("mieszczanin", "bard", at(0.8, 0.3))


func _alkowa() -> void:
	on_walls(["d_obraz", "d_pochodnia"])
	carpet(Rect2(at(0.12, 0.2), area.size * Vector2(0.76, 0.62)))
	if put("stol", at(0.3, 0.45)):
		for side: float in [-0.72, 0.72]:
			put("krzeslo", at(0.3, 0.45) + Vector2(side, 0))
	west(["lawka", "beczka"])
	corners(["donica", "beczka"])
	north(["szafka"])
	person("kupiec", "szeptacz", at(0.85, 0.8))


func _kuchnia() -> void:
	on_walls(["d_polka", "d_wieszak", "d_pochodnia", "d_polka"])
	north(["kuchnia", "szafka", "regal", "szafka"])
	west(some(["szafka", "stojak_beczek", "worki", "jedzenie"], 2))
	if area.size.y > 3.5:
		put("stol", at(0.55, 0.62), 0.4)
	corners(["jedzenie", "beczka", "worki"])
	if chance(0.5) and area.size.y > 3.5:
		put("kociol", at(0.25, 0.75), 0.2)
	var royal: bool = plan["kind"] == "zamek"
	person("kucharka" if royal or plan["kind"] == "karczma" else "gospodyni", "kucharka", at(0.4, 0.4))
	if royal:
		person("sluzaca", "sluzaca_kuchni", at(0.7, 0.7), true)


func _spizarnia() -> void:
	on_walls(["d_polka", "d_wieszak"])
	north(some(["stojak_beczek", "regal", "regal", "szafka", "stojak_beczek"], 3))
	west(["worki", "beczka", "jedzenie"], 0.5)
	corners(["skrzynie", "jedzenie", "beczka", "worki", "klatka"])


func _piwnica() -> void:
	on_walls(["d_pochodnia"])
	north(["beczki_wino", "beczki_wino"])
	west(["beczki_wino", "beczka"])
	corners(["skrzynie", "beczka"])


func _magazyn() -> void:
	on_walls(["d_pochodnia", "d_wieszak"])
	north(some(["skrzynie", "regal", "wegiel", "skrzynie", "stojak_beczek"], 3))
	west(["skrzynie", "worki", "beczka"])
	corners(["skrzynie", "beczka", "worki", "klatka"])


func _pokoj_gracza() -> void:
	_sypialnia_meble()
	spots.append(["Śpij", _bed + Vector2(0.75, 0.2), "sen"])


var _bed := Vector2.ZERO

func _sypialnia_meble() -> void:
	on_walls(["d_obraz", "d_pochodnia", "d_wieszak", "d_polka"])
	carpet(Rect2(at(0.3, 0.36), area.size * Vector2(0.45, 0.42)), Color.from_hsv(rng.randf(), 0.45, 0.5))
	var beds := west(["lozko"]) if chance(0.5) else north(["lozko"])
	if beds.is_empty():
		beds = north(["lozko"]) if beds.is_empty() else beds
	if beds.is_empty():
		beds = west(["lozko"])
	if not beds.is_empty():
		_bed = beds["lozko"]
	north(some(["szafa", "szafka", "regal", "szafka_nocna", "biurko"], 3))
	west(some(["kufer", "szafka", "szafka_nocna"], 2))
	table("stol", at(0.62, 0.62), 2, "krzeslo")
	corners(some(["kufer", "donica", "swiecznik", "worki"], 2))


func _sypialnia() -> void:
	_sypialnia_meble()
	if chance(0.55):
		person(["mieszczanin", "mieszczka", "wedrowiec", "staruszka", "panna"][rng.randi() % 5], "gosc_pokoju" if plan["kind"] == "karczma" else "domownik", at(0.6, 0.45))


func _podest() -> void:
	on_walls(["d_pochodnia", "d_obraz", "d_proporzec"])
	north(["szafka", "donica"], 1.4)
	corners(["donica", "lawka"])


func _korytarz() -> void:
	on_walls(["d_pochodnia", "d_obraz", "d_pochodnia", "d_polka"])
	carpet(Rect2(area.position + Vector2(0.1, 0.55), Vector2(area.size.x - 0.4, 0.9)))
	north(["szafka", "donica"], 1.6)


func _salon() -> void:
	on_walls(["d_obraz", "d_pochodnia", "d_obraz", "d_mapa"])
	carpet(Rect2(at(0.2, 0.3), area.size * Vector2(0.6, 0.5)))
	north(["kominek", "regal", "szafka", "donica"], rng.randf_range(0.0, 1.0))
	west(["regal", "szafka"])
	_tables(["stol", "stol"], 2, "krzeslo")
	corners(["donica", "swiecznik"])
	if plan["kind"] == "zamek":
		person("dama", "dama", at(0.35, 0.5))
		person("panna", "dworka", at(0.55, 0.6))
	elif plan["kind"] == "gildia":
		person("wedrowiec", "lowca", at(0.4, 0.6))
	else:
		person(["mieszczka", "kupiec"][rng.randi() % 2], "rajca" if plan["kind"] == "ratusz" else "domownik", at(0.4, 0.6))


func _jadalnia() -> void:
	on_walls(["d_pochodnia", "d_sztandar", "d_obraz", "d_pochodnia"])
	var long := "stol_dlugi_w" if area.size.y > area.size.x else "stol_dlugi"
	carpet(Rect2(at(0.18, 0.22), area.size * Vector2(0.64, 0.6)))
	table(long, at(0.5, 0.5), 6, "krzeslo")
	north(["kominek", "szafka", "regal_butelki"])
	west(["szafka", "stojak_beczek"])
	corners(["swiecznik", "donica"])
	items.append(["zyrandol", at(0.5, 0.5)])
	person("sluzaca", "sluzaca_jadalni", at(0.8, 0.75), true)
	if plan["kind"] == "zamek":
		person("dworzanin", "dworzanin", at(0.2, 0.8))


# ---------- domy ----------
func _izba() -> void:
	on_walls(["d_polka", "d_pochodnia", "d_obraz", "d_wieszak"])
	north(["kominek", "szafka", "regal"], rng.randf_range(0.0, 0.8))
	west(some(["regal", "szafka", "kufer", "worki", "beczka"], 3))
	carpet(Rect2(at(0.3, 0.38), area.size * Vector2(0.45, 0.4)), Color.from_hsv(rng.randf(), 0.4, 0.5))
	table("stol", at(0.55, 0.58), 4, "krzeslo" if chance(0.5) else "stolek")
	corners(some(["donica", "worki", "beczka", "kufer", "skrzynie"], 2))
	person(["gospodyni", "chlop", "staruszka", "mieszczka", "rzemieslnik"][rng.randi() % 5], "domownik", at(0.75, 0.35), chance(0.5))


func _chata() -> void:
	on_walls(["d_polka", "d_wieszak", "d_pochodnia"])
	west(["lozko", "kufer"])
	north(["kominek", "szafka"], 1.4)
	carpet(Rect2(at(0.35, 0.4), area.size * Vector2(0.4, 0.35)), Color.from_hsv(rng.randf(), 0.4, 0.5))
	table("stol", at(0.62, 0.5), 3)
	corners(["worki", "beczka", "jedzenie"])
	person(["staruszka", "chlop", "mnich"][rng.randi() % 3], "domownik", at(0.4, 0.7))


func _warsztat() -> void:
	on_walls(["d_wieszak", "d_polka", "d_pochodnia"])
	north(["warsztat", "regal", "szafka"])
	west(["warsztat", "skrzynie"], 0.6)
	table("stol", at(0.6, 0.6), 1)
	corners(["skrzynie", "worki", "beczka"])
	person("rzemieslnik", "rzemieslnik_dom", at(0.4, 0.45))


func _hol() -> void:
	on_walls(["d_pochodnia", "d_sztandar", "d_obraz", "d_pochodnia"])
	north(["szafka", "donica"], 1.4)
	west(["lawka", "donica"], 0.4)
	corners(["lawka", "donica", "swiecznik"])
	if plan["kind"] == "ratusz":
		person("urzednik", "woźny", at(0.7, 0.4))


func _gabinet() -> void:
	on_walls(["d_mapa", "d_pochodnia", "d_obraz"])
	carpet(Rect2(at(0.2, 0.3), area.size * Vector2(0.6, 0.5)))
	north(["regal", "regal", "szafka", "swiecznik"])
	west(["regal", "kufer"])
	if put("biurko", at(0.52, 0.55), 0.3):
		_taken.append(Rect2(at(0.52, 0.55) - Vector2(0.6, 0.95), Vector2(1.2, 0.7)))
	corners(["donica", "pulpit"])
	match plan["kind"]:
		"zamek":
			person("dworzanin", "pisarz_zamku", at(0.25, 0.8))
		"ratusz":
			person("urzednik", "pisarz", at(0.25, 0.8))
		"warownia":
			person("rycerz", "porucznik", at(0.25, 0.8))


# ---------- kuźnia ----------
func _kuznia() -> void:
	on_walls(["d_wieszak", "d_pochodnia", "d_tarcza"])
	var fire := north(["palenisko", "wegiel", "koryto", "bron", "bron"], 1.2 if not _taken.is_empty() else 0.0)
	west(["warsztat", "beczka", "zbroja", "skrzynie"], 0.4)
	put("kowadlo", at(0.42, 0.42), 0.4)
	put("kowadlo", at(0.62, 0.6), 0.3)
	put("stol_dlugi", at(0.55, 0.82), 0.1)
	corners(["skrzynie", "worki", "zbroja", "beczka"])
	person("kowal", "kowal", at(0.42, 0.3))
	person("rzemieslnik", "czeladnik", at(0.72, 0.5))


func _zbrojownia() -> void:
	on_walls(["d_tarcza", "d_pochodnia", "d_tarcza", "d_proporzec"])
	north(["bron", "zbroja", "bron", "zbroja", "bron", "zbroja"])
	west(["bron", "zbroja", "bron"], 0.4)
	put("zbroja", at(0.4, 0.6), 0.3)
	put("zbroja", at(0.65, 0.6), 0.3)
	corners(["skrzynie", "kufer", "manekin"])
	person("rzemieslnik" if plan["kind"] in ["kuznia", "gildia"] else "straznik", "platnerz", at(0.75, 0.4))


# ---------- ratusz ----------
func _ratusz() -> void:
	on_walls(["d_sztandar", "d_pochodnia", "d_obraz", "d_sztandar", "d_pochodnia", "d_mapa"])
	carpet(Rect2(area.position.x + area.size.x / 2.0 - 0.7, area.position.y + 1.2, 1.4, area.size.y - 1.4))
	put("tron", Vector2(area.get_center().x, area.position.y + 0.6))
	north(["regal", "szafka", "regal"])
	west(["regal", "kufer", "regal"], 1.0)
	table("stol_dlugi", at(0.5, 0.3), 6, "krzeslo")
	for y: float in [0.55, 0.85]:
		for x: float in [0.2, 0.8]:
			put("filar" if y < 0.6 else "swiecznik", at(x, y), 0.1)
	for y: float in [0.62, 0.74]:
		for x: float in [0.32, 0.68]:
			put("lawa", at(x, y), 0.05)
	items.append(["zyrandol", at(0.5, 0.5)])
	corners(["donica", "donica"])
	person("mistrz", "burmistrz", Vector2(area.get_center().x + 0.9, area.position.y + 1.0))
	person("kupiec", "rajca", at(0.25, 0.45))
	person("mieszczka", "petentka", at(0.75, 0.9))
	person("mieszczanin", "petent", at(0.3, 0.92))


func _straznica() -> void:
	on_walls(["d_tarcza", "d_pochodnia", "d_wieszak", "d_mapa"])
	north(["bron", "prycza", "szafka", "prycza"])
	west(["prycza", "bron", "beczka"])
	table("stol", at(0.6, 0.6), 4)
	corners(["skrzynie", "beczka", "zbroja"])
	person("straznik", "straz", at(0.3, 0.7))
	person("straznik", "straz", at(0.8, 0.35))


func _koszary() -> void:
	on_walls(["d_tarcza", "d_pochodnia", "d_wieszak"])
	north(["prycza", "kufer", "prycza", "szafka", "prycza"])
	west(["prycza", "prycza"], 1.4)
	table("stol", at(0.65, 0.68), 4)
	corners(["skrzynie", "manekin"])
	person("rycerz" if plan["kind"] == "warownia" else "wedrowiec", "zolnierz" if plan["kind"] == "warownia" else "lowca", at(0.4, 0.6))


# ---------- katedra ----------
func _nawa() -> void:
	on_walls(["d_pochodnia", "d_sztandar"])
	var middle := area.get_center().x
	carpet(Rect2(middle - 0.7, area.position.y + 1.2, 1.4, area.size.y - 1.4))
	put("oltarz", Vector2(middle, area.position.y + 1.1))
	for side: float in [-1.0, 1.0]:
		put("swiecznik", Vector2(middle + side * 1.6, area.position.y + 0.9))
		for i in 4:
			put("slup_zamek", Vector2(middle + side * 3.4, area.position.y + 2.2 + i * 3.0))
		for i in 6:
			put("lawa", Vector2(middle + side * 1.7, area.position.y + 4.0 + i * 1.25))
	corners(["swiecznik", "donica"])
	person("kaplan", "kaplan", Vector2(middle - 1.0, area.position.y + 2.2))
	person("mnich", "mnich_katedry", at(0.15, 0.5), true)
	person("staruszka", "modlaca", at(0.72, 0.42))
	person("mieszczka", "modlaca", at(0.3, 0.75))
	person("rycerz", "straznik_wiary", at(0.8, 0.92))


func _kaplica() -> void:
	on_walls(["d_pochodnia", "d_sztandar", "d_pochodnia"])
	var middle := area.get_center().x
	carpet(Rect2(middle - 0.5, area.position.y + 0.9, 1.0, area.size.y - 1.4))
	put("oltarz", Vector2(middle, area.position.y + 0.65))
	for i in 2:
		for side: float in [-1.0, 1.0]:
			put("lawa", Vector2(middle + side * 1.3, area.position.y + 2.4 + i * 1.1), 0.05)
	corners(["swiecznik", "swiecznik", "donica"])
	person("kaplan" if plan["kind"] == "zamek" else "mnich", "kapelan", Vector2(middle + 1.2, area.position.y + 1.4))


func _krypta() -> void:
	on_walls(["d_pochodnia"])
	put("grobowiec", at(0.42, 0.32), 0.3)
	put("grobowiec", at(0.68, 0.32), 0.3)
	put("grobowiec", at(0.68, 0.75), 0.2)
	corners(["swiecznik", "swiecznik", "klatka"])
	person("mnich", "grabarz", at(0.4, 0.75))


func _grobowiec() -> void:
	on_walls(["d_sztandar", "d_pochodnia"])
	carpet(Rect2(at(0.2, 0.2), area.size * 0.6))
	put("grobowiec", at(0.5, 0.48), 0.3)
	north(["swiecznik", "zbroja", "swiecznik", "zbroja"])
	corners(["swiecznik", "swiecznik"])


# ---------- gildia ----------
func _gildia() -> void:
	on_walls(["d_proporzec", "d_pochodnia", "d_tarcza", "d_mapa", "d_pochodnia", "d_proporzec"])
	var board: Array = plan["board"]
	var north_side: bool = board[2] == "n"
	var spot := Vector2(board[0], board[1] + 0.06) if north_side else Vector2(board[0] + 0.06, board[1])
	items.append(["tablica_duza" if north_side else "tablica_duza_w", spot])
	_taken.append(Rect2(spot - Vector2(2.1, 0.1), Vector2(4.2, 1.7)) if north_side else Rect2(spot - Vector2(0.1, 2.1), Vector2(1.7, 4.2)))
	spots.append(["Tablica zleceń", spot + (Vector2(0, 0.75) if north_side else Vector2(0.75, 0)), "tablica"])
	carpet(Rect2(at(0.3, 0.28), area.size * Vector2(0.4, 0.66)))
	west(["bron", "zbroja", "kufer"], 3.6)
	put("filar", at(0.25, 0.55), 0.1)
	put("filar", at(0.75, 0.55), 0.1)
	_tables(["stol", "stol_dlugi", "stol", "stol"], 5)
	items.append(["zyrandol", at(0.5, 0.55)])
	corners(["skrzynie", "donica", "zbroja", "lawka"])
	person("mistrz", "", at(0.55, 0.42))
	spots.append(["Mistrz gildii", people[-1][2] + Vector2(0, 0.3), "mistrz"])
	person("wedrowiec", "lowca", at(0.8, 0.3))
	person("rycerz", "weteran", at(0.3, 0.8))
	person("panna", "nowicjuszka", at(0.6, 0.85), true)


## Za okienkami: urzędnicy stoją twarzą do sali.
func _kantor() -> void:
	on_walls(["d_mapa", "d_polka", "d_pochodnia"])
	north(["regal", "szafka", "regal", "regal", "szafka", "regal"])
	west(["regal"], 0.4)
	put("biurko", at(0.3, 0.45))
	var number := 0
	for door: Array in plan["levels"][0]["doors"]:
		if door[3] == "okienko":
			var spot := Vector2(door[0] + 0.5, door[1])
			people.append([["urzedniczka", "urzednik", "urzedniczka"][number % 3], "okienko_%d" % (1 + number % 3), spot + Vector2(-0.7, -0.7), false, Vector2(0, 1)])
			spots.append(["Okienko %d" % (number + 1), spot + Vector2(0, 0.65), "okienko"])
			number += 1


func _mistrz() -> void:
	on_walls(["d_mapa", "d_pochodnia", "d_tarcza", "d_obraz"])
	carpet(Rect2(at(0.2, 0.3), area.size * Vector2(0.6, 0.5)))
	north(["regal", "kominek", "regal", "zbroja"])
	west(["kufer", "regal"])
	put("biurko", at(0.45, 0.6), 0.3)
	corners(["swiecznik", "donica"])
	person("urzednik", "sekretarz", at(0.7, 0.55))


func _trening() -> void:
	on_walls(["d_tarcza", "d_pochodnia", "d_tarcza"])
	north(["bron", "zbroja", "bron"])
	west(["bron"], 0.3)
	for x: float in [0.35, 0.6, 0.85]:
		put("manekin", at(x, 0.42), 0.3)
	corners(["skrzynie", "beczka", "manekin", "lawka"])
	person("rycerz", "trener", at(0.45, 0.68))
	person("wedrowiec", "uczen", at(0.7, 0.62))


func _biblioteka() -> void:
	on_walls(["d_pochodnia", "d_mapa"])
	north(["regal", "regal", "regal", "regal", "regal"])
	west(["regal", "regal", "regal"], 0.4)
	carpet(Rect2(at(0.3, 0.35), area.size * Vector2(0.5, 0.45)))
	table("stol", at(0.55, 0.55), 3, "krzeslo")
	put("pulpit", at(0.3, 0.8), 0.2)
	corners(["pulpit", "swiecznik", "kufer"])
	person("mnich" if plan["kind"] in ["katedra", "zamek"] else "urzedniczka", "bibliotekarz", at(0.8, 0.4))


# ---------- zamek ----------
func _tron() -> void:
	on_walls(["d_sztandar", "d_pochodnia", "d_sztandar", "d_tarcza"])
	var middle := area.get_center().x
	carpet(Rect2(middle - 1.0, area.position.y + 0.3, 2.0, area.size.y - 0.4))
	put("tron", Vector2(middle - 0.55, area.position.y + 0.6))
	put("tron", Vector2(middle + 0.7, area.position.y + 0.6))
	for i in 3:
		for side: float in [-1.0, 1.0]:
			put("slup_zamek" if i != 0 else "swiecznik", Vector2(middle + side * (2.4 if i != 0 else 1.6), area.position.y + 0.9 + i * 2.2))
	north(["zbroja", "zbroja", "donica", "zbroja", "zbroja"])
	items.append(["zyrandol", at(0.5, 0.55)])
	corners(["lawka", "lawka", "donica"])
	host("krol", Vector2(middle - 0.55, area.position.y + 1.25))
	spots.append(["Król", Vector2(middle - 0.55, area.position.y + 1.5), "krol"])
	host("krolowa", Vector2(middle + 0.7, area.position.y + 1.25))
	spots.append(["Królowa", Vector2(middle + 0.7, area.position.y + 1.5), "krolowa"])
	person("rycerz", "gwardia", Vector2(middle - 1.7, area.position.y + 2.2))
	person("rycerz", "gwardia", Vector2(middle + 1.7, area.position.y + 2.2))
	person("dama", "dama", at(0.12, 0.6))
	person("dworzanin", "dworzanin", at(0.2, 0.7))
	person("kupiec", "posel", at(0.85, 0.6))
	person("panna", "dworka", at(0.85, 0.85))


func _galeria() -> void:
	on_walls(["d_sztandar", "d_pochodnia", "d_obraz", "d_pochodnia"])
	if area.size.x > area.size.y:
		carpet(Rect2(area.position + Vector2(0.0, 0.5), Vector2(area.size.x, 1.0)))
		north(["zbroja", "donica", "zbroja", "donica"], rng.randf_range(0.5, 1.5))
		var walker: String = ["dworzanin", "dama", "straznik"][rng.randi() % 3]
		person(walker, "straz_zamku" if walker == "straznik" else walker, at(0.25, 0.6), true)
		person("straznik", "straz_zamku", at(0.8, 0.3))
	else:
		carpet(Rect2(area.position + Vector2(0.5, 0.0), Vector2(1.0, area.size.y)))
		west(["zbroja", "donica"], rng.randf_range(0.8, 2.0))
		person("sluzaca", "sluzaca_zamku", at(0.5, 0.5), true)


func _ogrod() -> void:
	on_walls([])
	put("sadzawka", area.get_center(), 0.2)
	for corner: Vector2 in [Vector2(0.13, 0.17), Vector2(0.87, 0.17), Vector2(0.13, 0.83)]:
		put(["drzewo_4", "drzewo_5", "drzewo_6"][rng.randi() % 3], at(corner.x, corner.y))
	for i in 5:
		put("zywoplot", Vector2(area.position.x + 2.2 + i * 1.45, area.position.y + 1.5), 0.0)
	for i in 2:
		put("zywoplot_w", Vector2(area.position.x + 2.0, area.get_center().y - 0.4 + i * 1.3))
		put("zywoplot_w", Vector2(area.end.x - 2.0, area.get_center().y - 0.4 + i * 1.3))
	put("lawka", at(0.32, 0.74))
	put("lawka", at(0.68, 0.74))
	for i in 12:
		put(["kwiaty_1", "kwiaty_2", "krzak", "kwiaty_1"][rng.randi() % 4], Vector2(rng.randf_range(area.position.x + 0.4, area.end.x - 0.4), rng.randf_range(area.position.y + 0.4, area.end.y - 0.4)))
	person("chlop", "ogrodnik", at(0.3, 0.5))
	person("dama", "dama_ogrod", at(0.7, 0.62))
	person("panna", "dworka", at(0.75, 0.3), true)
	person("dworzanin", "poeta", at(0.4, 0.85))


func _hol_zamku() -> void:
	on_walls(["d_sztandar", "d_pochodnia", "d_tarcza", "d_sztandar"])
	carpet(Rect2(plan["exit"][0] - 0.2, area.position.y + 0.1, 1.4, area.size.y - 0.2))
	north(["zbroja", "zbroja"], 1.5)
	put("slup_zamek", at(0.32, 0.6), 0.1)
	put("slup_zamek", at(0.85, 0.6), 0.1)
	corners(["donica", "swiecznik", "lawka"])
	person("szambelan", "", at(0.72, 0.4))
	spots.append(["Szambelan", people[-1][2] + Vector2(0, 0.3), "szambelan"])
	person("straznik", "straz_zamku", at(0.36, 0.85))
	person("straznik", "straz_zamku", at(0.8, 0.85))


func _skarbiec() -> void:
	on_walls(["d_pochodnia", "d_sztandar"])
	north(["skarb", "kufer", "skarb", "zbroja", "skarb"])
	west(["kufer", "kufer"], 0.5)
	put("skarb", at(0.35, 0.6), 0.2)
	put("skarb", at(0.6, 0.5), 0.2)
	put("skarb", at(0.7, 0.8), 0.1)
	corners(["skrzynie", "kufer", "swiecznik"])


func _komnata() -> void:
	_royal_room(Color.from_hsv(rng.randf(), 0.4, 0.5))
	if plan["kind"] == "zamek" and chance(0.8):
		person(["dama", "panna"][rng.randi() % 2], "dworka", at(0.7, 0.75))


func _komnata_krola() -> void:
	_royal_room(plan["cloth"])
	north(["zbroja", "kominek", "zbroja"])
	person("sluzaca", "sluzaca_krola", at(0.7, 0.7), true)
	person("rycerz", "gwardia", at(0.85, 0.85))


func _royal_room(color: Color) -> void:
	on_walls(["d_obraz", "d_pochodnia", "d_sztandar", "d_obraz"])
	carpet(Rect2(at(0.25, 0.3), area.size * Vector2(0.55, 0.5)), color)
	if west(["lozko_krolewskie"], 0.2).is_empty():
		north(["lozko_krolewskie"])
	north(["szafka_nocna", "szafa", "regal", "biurko"])
	west(["szafka_nocna", "kufer"])
	table("stol", at(0.66, 0.6), 2, "krzeslo")
	corners(["donica", "swiecznik", "kufer"])


# ---------- warownia i loch ----------
func _warownia() -> void:
	on_walls(["d_sztandar", "d_pochodnia", "d_tarcza", "d_pochodnia"])
	var middle := area.get_center().x
	carpet(Rect2(middle - 0.7, area.position.y + 1.2, 1.4, area.size.y - 1.4))
	put("tron", Vector2(middle, area.position.y + 0.6))
	north(["kominek", "bron", "zbroja"], middle - area.position.x + 0.8)
	for x: float in [0.25, 0.75]:
		put("filar", at(x, 0.5), 0.1)
	_tables(["stol_dlugi", "stol_dlugi_w", "stol"], 3)
	items.append(["zyrandol", at(0.5, 0.5)])
	corners(["skrzynie", "zbroja", "beczka", "bron"])
	person("rycerz", "dowodca", Vector2(middle + 0.8, area.position.y + 1.3))
	person("straznik", "straz", at(0.35, 0.88))
	person("straznik", "zolnierz", at(0.8, 0.7))


func _loch() -> void:
	on_walls(["d_pochodnia"])
	corners(["klatka", "beczka", "stolek", "skrzynie"])
	north(["klatka", "beczka", "worki"], 1.8)
	person("straznik", "klucznik", at(0.85, 0.4))


func _cela() -> void:
	on_walls([])
	west(["prycza"])
	corners(["klatka"])
	if chance(0.75):
		person(["chlop", "wedrowiec"][rng.randi() % 2], "wiezien", at(0.65, 0.4))
