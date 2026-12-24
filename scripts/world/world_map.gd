class_name WorldMap
extends RefCounted
## Dane dużej mapy: teren, drogi, miasta, przyroda, strefy i drzwi.
##
## Wszystko liczone jest raz, z tego samego ziarna, więc świat zawsze wygląda tak samo.
## Współrzędne to kafelki siatki (jak w Travel.iso). Popielny Rynek leży w (0,0)–(22,22)
## i jest osobną sceną scenes/town/town.tscn.

## Obszar, po którym można chodzić, i margines widoczny za granicą świata.
const RECT := Rect2i(-34, -44, 130, 110)
const MARGIN := 14
const FULL := Rect2i(-48, -58, 158, 138)
const HOME := Rect2i(0, 0, 22, 22)
const CHUNK := 10

enum { SOIL, COBBLE, DIRT, WATER, FIELD }

## Nazwa, obszar i podpis na mapie. Pierwsza pasująca strefa wygrywa.
const TOWNS := [
	["Popielny Rynek", Rect2(-0.5, -0.5, 23, 23)],
	["Żelazna Warta", Rect2(54, -34, 20, 18)],
	["Krucze Opactwo", Rect2(72, 2, 20, 20)],
	["Czarna Przystań", Rect2(17, 38, 32, 20)],
]
const PLACES := [
	["Kamienny Krąg", Rect2(-23, -21, 10, 10)],
	["Stara Strażnica", Rect2(-18, 26, 9, 9)],
	["Rozstaje", Rect2(33, 7, 8, 8)],
	["Obozowisko", Rect2(60, 38, 9, 9)],
	["Kopalnia", Rect2(78, -28, 9, 9)],
]

## Budynki z wejściem: [rodzaj, x, y, nazwa wnętrza, nazwa miejsca].
const BUILDINGS := [
	["karczma", 32.0, 41.0, "karczma", "Tawerna Pod Kotwicą"],
	["chata_1", 42.5, 41.0, "dom", "Chata rybaka"],
	["chata_2", 31.0, 46.5, "dom", "Dom sieciarza"],
	["chata_1", 46.5, 46.0, "dom", "Chata przewoźnika"],
	["chata_2", 32.5, 53.0, "dom", "Dom szkutnika"],
	["chata_1", 42.0, 52.0, "dom", "Chata wdowy po kapitanie"],
	["warownia", 64.0, -30.5, "warownia", "Warownia"],
	["dom_kamienny_1", 58.0, -30.5, "dom", "Dom strażnika"],
	["dom_kamienny_2", 57.0, -25.5, "dom", "Dom sztygara"],
	["dom_kamienny_1", 70.5, -30.5, "dom", "Dom zbrojmistrza"],
	["dom_kamienny_1", 71.0, -24.0, "dom", "Dom górnika"],
	["kuznia", 57.5, -20.0, "kuznia", "Kuźnia Żelaznej Warty"],
	["katedra", 82.0, 8.0, "katedra", "Katedra Kruków"],
	["dom_kamienny_2", 75.5, 16.0, "dom", "Dom mnichów"],
	["dom_fioletowy", 88.5, 16.0, "dom", "Dom grabarza"],
]
## Gdzie budynek ma drzwi: [przesunięcie od środka, kierunek na zewnątrz].
const DOORS := {
	"karczma": [Vector2(2, 0), Vector2(1, 0)], "kuznia": [Vector2(1.5, 0), Vector2(1, 0)],
	"chata_1": [Vector2(0, 1.36), Vector2(0, 1)], "chata_2": [Vector2(1.36, 0), Vector2(1, 0)],
	"dom_kamienny_1": [Vector2(0, 1.45), Vector2(0, 1)], "dom_kamienny_2": [Vector2(1.45, 0), Vector2(1, 0)],
	"dom_fioletowy": [Vector2(0, 1.5), Vector2(0, 1)],
	"warownia": [Vector2(0, 1.95), Vector2(0, 1)], "katedra": [Vector2(0, 2.3), Vector2(0, 1)],
}

## Pozostałe obiekty ustawione ręcznie: rodzaj i kolejne miejsca.
const OBJECTS := {
	"drogowskaz": [34.4, 12.7, 38.7, 8.6, 38.6, 27.6],
	"latarnia": [28.0, 12.5, 34.4, 8.5, 38.7, 12.7, 41.7, 47.0, 34.6, 42.4, 34.4, 50.6, 41.4, 55.7,
			61.6, -13.9, 66.4, -13.9, 60.2, -23.2, 67.6, -23.2, 61.4, -27.5, 66.6, -27.5, 61.4, -18.6,
			74.4, 12.7, 79.0, 13.0, 85.2, 13.0, 79.0, 18.2],
	"studnia": [38.5, 45.5, 66.3, -25.3], "stragan_niebieski": [39.8, 49.2], "stragan_czerwony": [61.3, -21.3],
	"beczki": [34.7, 39.4, 41.0, 43.4, 60.0, -18.6, 35.6, 51.8], "beczka": [44.6, 47.3, 34.7, 48.7, 68.9, -28.2],
	"skrzynie": [29.8, 49.3, 40.5, 50.6, 59.6, -28.2, 68.8, -19.0, 44.4, 54.4], "siano": [70.2, -19.2, 71.2, -18.7, 66.2, 38.8],
	"lawka": [36.0, 42.2, 83.0, 13.2, 62.6, -23.4],
	"sieci": [29.6, 55.6, 38.6, 57.2, 45.2, 49.6],
	"lodz": [24.2, 49.6, 26.4, 46.6, 24.6, 54.6, 20.4, 51.6, 8.0, 41.6],
	"latarnia_morska": [18.0, 48.5],
	"baszta": [54.0, -34.0, 74.0, -34.0, 54.0, -16.0, 74.0, -16.0, 62.4, -16.0, 65.6, -16.0], "luk_bramy": [64.0, -16.0],
	"kopalnia": [82.0, -24.0], "woz": [79.4, -19.0, 67.5, 39.6, 43.6, 13.3], "brama_slup": [72.0, 9.9, 72.0, 12.1],
	"pomnik": [82.0, 16.2], "krypta": [89.0, 5.0, 75.0, 5.0, 89.0, 10.0],
	"nagrobek_1": [77.4, 4.2, 77.6, 6.6, 86.4, 4.4, 86.6, 7.0, 74.6, 8.2, 86.8, 20.0, 80.6, 20.2],
	"nagrobek_2": [78.6, 3.4, 78.2, 8.0, 86.8, 9.6, 90.6, 7.6, 76.0, 20.4, 83.4, 20.2],
	"nagrobek_3": [76.4, 8.6, 87.0, 3.2, 90.4, 13.0, 78.4, 20.6, 90.2, 20.2],
	"ruina": [-14.0, 30.0, 59.0, 24.0, 22.0, -26.0, 46.0, -26.0],
	"namiot": [63.0, 41.0, 63.0, 44.6], "ognisko": [65.0, 42.4, -11.4, 32.2],
	"most_x": [52.0, 11.0, 48.0, -6.0], "most_y": [37.0, 30.0],
}

## Drogi: [teren, szerokość, punkty...]; przebieg jest lekko falowany.
const ROADS := [
	[DIRT, 1.05, 41, 11, 46, 11, 50, 11, 54, 11, 60, 10.6, 66, 11.4, 71, 11],
	[DIRT, 1.05, 37, 8, 37.4, 3, 36.6, -2, 38, -5, 42, -6, 46, -6, 50, -6, 56, -6.6, 62, -7, 64, -10, 64, -15],
	[DIRT, 1.05, 37, 14, 36.4, 19, 37.4, 24, 37, 28, 37, 32, 36.6, 36, 37, 41],
	[DIRT, 0.8, 37, 27, 31, 26.4, 24, 27.6, 16, 27, 8, 29, 0, 28, -6, 30, -10.6, 31.8, -15, 26, -18, 18, -15.4, 9, -18, 0, -16, -8, -16.6, -12],
	[DIRT, 0.8, -14, -14, -6, -11, 3, -9, 12, -10.4, 20, -8, 28, -8.6, 36.8, -4],
	[DIRT, 0.8, 63, -8, 66, -4, 64, 2, 60, 6, 60, 10.6],
	[DIRT, 0.8, 64, -13, 70, -13.4, 76, -14.4, 81, -17, 82, -21.4],
	[DIRT, 0.8, 71, 11, 69, 17, 71, 25, 78, 28, 80, 35, 74, 41, 66, 41.6, 58, 45, 51, 47, 46, 48.4],
	[DIRT, 0.8, 69.4, 20, 64, 23, 60.4, 26],
]
const RIVER := [48, -58, 48, -40, 47, -30, 48.6, -18, 48, -9, 48, -3, 50, 2, 52, 7, 52, 15, 51, 22, 46, 28, 41, 30, 33, 30, 27, 32.4, 21, 35, 16, 40]

static var terrain := PackedByteArray()
## Rzeczy do narysowania w kawałkach mapy: Vector2i -> [[rodzaj, x, y], ...].
static var chunks := {}
static var _busy := PackedByteArray()
static var _snow_noise := FastNoiseLite.new()
static var _image: ImageTexture


static func cell_of(at: Vector2) -> Vector2:
	return Vector2(at.x / 64.0 + at.y / 32.0, at.y / 32.0 - at.x / 64.0) / 2.0


static func at(x: int, y: int) -> int:
	return terrain[(y - FULL.position.y) * FULL.size.x + x - FULL.position.x] if FULL.has_point(Vector2i(x, y)) else SOIL


## 0 to zielone niziny, 1 to śnieg w górach.
static func snow(x: float, y: float) -> float:
	var ridge := (x - 38.0) / 16.0 + (-6.0 - y) / 11.0 + _snow_noise.get_noise_2d(x, y) * 0.9
	return clampf(minf(ridge, (-7.0 - y) / 5.0), 0.0, 1.0)


## 0 to zwykła ziemia, 1 to środek bagien przy opactwie.
static func swamp(x: float, y: float) -> float:
	return clampf(1.6 - Vector2((x - 80.0) / 24.0, (y - 18.0) / 22.0).length() * 1.5, 0.0, 1.0)


static func place_name(cell: Vector2) -> String:
	for zone: Array in TOWNS + PLACES:
		if (zone[1] as Rect2).has_point(cell):
			return zone[0]
	if snow(cell.x, cell.y) > 0.5:
		return "Śnieżne Turnie"
	if swamp(cell.x, cell.y) > 0.4:
		return "Krucze Bagna"
	return "Mroczne Ostępy"


static func build() -> void:
	if not terrain.is_empty():
		return
	_snow_noise.seed = 5
	_snow_noise.frequency = 0.06
	terrain.resize(FULL.size.x * FULL.size.y)
	_busy.resize(terrain.size())
	_water()
	_ground()
	_objects()
	_nature()


static func _put(x: int, y: int, kind: int) -> void:
	if FULL.has_point(Vector2i(x, y)):
		terrain[(y - FULL.position.y) * FULL.size.x + x - FULL.position.x] = kind


static func _fill(x0: int, y0: int, x1: int, y1: int, kind: int) -> void:
	for y in range(y0, y1):
		for x in range(x0, x1):
			_put(x, y, kind)


static func _is_busy(x: float, y: float) -> bool:
	var cell := Vector2i(floori(x), floori(y))
	return FULL.has_point(cell) and _busy[(cell.y - FULL.position.y) * FULL.size.x + cell.x - FULL.position.x] == 1


## Zajmuje miejsce, żeby nie wyrosły tam drzewa.
static func _reserve(area: Rect2) -> void:
	var cells := Rect2i(Vector2i(area.position.floor()), Vector2i.ZERO).expand(Vector2i(area.end.ceil())).intersection(FULL)
	for y in range(cells.position.y, cells.end.y):
		for x in range(cells.position.x, cells.end.x):
			_busy[(y - FULL.position.y) * FULL.size.x + x - FULL.position.x] = 1


## Maluje pas o danej połowie szerokości wzdłuż łamanej.
static func _stroke(points: Array, half: float, kind: int, clear: float) -> void:
	for i in range(0, points.size() - 2, 2):
		var a := Vector2(points[i], points[i + 1])
		var b := Vector2(points[i + 2], points[i + 3])
		var steps := maxi(1, int(a.distance_to(b) * 2.0))
		for step in steps + 1:
			var p := a.lerp(b, float(step) / steps)
			for y in range(floori(p.y - half), ceili(p.y + half)):
				for x in range(floori(p.x - half), ceili(p.x + half)):
					if Vector2(x + 0.5, y + 0.5).distance_to(p) <= half and (kind == WATER or at(x, y) != WATER):
						_put(x, y, kind)
			_reserve(Rect2(p - Vector2(clear, clear), Vector2(clear, clear) * 2.0))


static func _water() -> void:
	var shore := FastNoiseLite.new()
	shore.seed = 11
	shore.frequency = 0.09
	for y in range(34, 66):
		for x in range(-14, 36):
			var d := Vector2((x - 11.0) / 18.0, (y - 50.0) / 11.5).length() + shore.get_noise_2d(x, y) * 0.28
			if d < 1.0 and x < 29 + (1 if y % 5 < 2 else 0):
				_put(x, y, WATER)
			if d < 1.15:
				_reserve(Rect2(x, y, 1, 1))
	_stroke(RIVER, 1.05, WATER, 1.6)
	# oczka wodne na bagnach
	for y in range(-2, 46):
		for x in range(60, 95):
			if shore.get_noise_2d(x * 1.7 + 200, y * 1.7) > 0.3 and swamp(x, y) > 0.25 and not Rect2(70, 0, 24, 24).has_point(Vector2(x, y)):
				_put(x, y, WATER)
				_reserve(Rect2(x, y, 1, 1))


static func _ground() -> void:
	for road: Array in ROADS:
		_stroke(road.slice(2), road[1], road[0], road[1] + 0.5)
	# bruk: ulica z bramy, rozstaje i place miast
	_fill(22, 10, 35, 12, COBBLE)
	_fill(35, 9, 39, 13, COBBLE)
	_fill(39, 10, 41, 12, COBBLE)
	_fill(36, 7, 38, 9, COBBLE)
	_fill(36, 13, 38, 15, COBBLE)
	_reserve(Rect2(22, 8.5, 20, 5))
	_fill(36, 38, 38, 43, COBBLE)
	_fill(34, 43, 42, 51, COBBLE)
	_fill(36, 51, 38, 56, COBBLE)
	_fill(34, 54, 44, 56, DIRT)
	_fill(36, 54, 38, 56, COBBLE)
	_fill(42, 47, 48, 49, DIRT)
	_fill(34, 40, 36, 42, COBBLE)
	_fill(42, 42, 44, 44, COBBLE)
	_fill(63, -28, 65, -13, COBBLE)
	_fill(59, -28, 69, -22, COBBLE)
	_fill(59, -21, 63, -19, COBBLE)
	_fill(69, -23, 72, -21, COBBLE)
	_fill(57, -29, 59, -27, COBBLE)
	_fill(69, -29, 72, -27, COBBLE)
	_fill(70, 10, 77, 12, COBBLE)
	_fill(75, 12, 77, 14, COBBLE)
	_fill(77, 11, 87, 18, COBBLE)
	_fill(87, 17, 90, 19, DIRT)
	for zone: Array in TOWNS:
		_reserve(zone[1])
	for zone: Array in PLACES:
		_reserve((zone[1] as Rect2).grow(-2))
	# pomosty nad wodą
	for deck: Array in [[19, 48, 31, 49], [22, 53, 30, 54], [17, 47, 19, 50]]:
		for y in range(deck[1], deck[3]):
			for x in range(deck[0], deck[2]):
				if x < 28 and at(x, y) != WATER:
					_put(x, y, WATER)
				_add("molo", x + 0.5, y + 0.5)


static func _objects() -> void:
	for item: Array in BUILDINGS:
		_add(item[0], item[1], item[2])
	for kind: String in OBJECTS:
		var places: Array = OBJECTS[kind]
		for i in range(0, places.size(), 2):
			_add(kind, places[i], places[i + 1])
			_reserve(Rect2(places[i] - 2.0, places[i + 1] - 2.0, 4, 4) if kind in ["ruina", "kopalnia"]
					else Rect2(places[i] - 0.8, places[i + 1] - 0.8, 1.6, 1.6))
	# mury twierdzy; w południowym jest brama
	for i in 20:
		var x := 54.5 + i
		_add("mur_x", x, -34.0)
		if x < 62.0 or x > 66.0:
			_add("mur_x", x, -16.0)
	for i in 18:
		_add("mur_y", 54.0, -33.5 + i)
		_add("mur_y", 74.0, -33.5 + i)
	# ogrodzenie opactwa
	for i in 20:
		_add("plot_x", 72.5 + i, 2.0)
		_add("plot_x", 72.5 + i, 22.0)
		_add("plot_y", 92.0, 2.5 + i)
		if i < 7 or i > 9:
			_add("plot_y", 72.0, 2.5 + i)
	for i in 9:
		var angle := TAU * i / 9.0
		_add("menhir_%d" % (1 + i % 2), -18.0 + cos(angle) * 3.4, -16.0 + sin(angle) * 3.4)


## Las, krzaki i skały na wolnych polach. Przy granicy świata robi się gęsto.
static func _nature() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 2024
	var density := FastNoiseLite.new()
	density.seed = 3
	density.frequency = 0.07
	for y in range(FULL.position.y, FULL.end.y):
		for x in range(FULL.position.x, FULL.end.x):
			var px := x + random.randf_range(0.15, 0.85)
			var py := y + random.randf_range(0.15, 0.85)
			var roll := random.randf()
			var pick := random.randf()
			if at(x, y) != SOIL or _is_busy(px, py):
				continue
			var edge := mini(mini(x - RECT.position.x, RECT.end.x - 1 - x), mini(y - RECT.position.y, RECT.end.y - 1 - y))
			var cold := snow(x, y)
			var wet := swamp(x, y)
			var trees := clampf(0.2 + density.get_noise_2d(x, y) * 0.75, 0.03, 0.5)
			if edge < 3:
				trees = 0.55 if edge >= 0 else 0.42
			elif wet > 0.3:
				trees *= 0.6
			var kind := ""
			if roll < trees:
				if cold > 0.45:
					kind = ("skala_%d" % (1 + int(pick * 9.0) % 3)) if pick < (0.5 if edge < 3 else 0.16) else "sosna_snieg"
				elif wet > 0.3 and edge >= 3:
					kind = "drzewo_%d" % (1 + int(pick * 3.0))
				else:
					kind = "sosna" if pick < 0.62 else "drzewo_%d" % (1 + int((pick - 0.62) / 0.38 * 3.0))
			elif roll < trees + 0.07:
				kind = "kamien" if pick < 0.35 or cold > 0.4 else ("krzak" if pick < 0.75 else "kwiaty_%d" % (1 + int(pick * 40.0) % 2))
			if kind != "":
				_add(kind, px, py)


static func _add(kind: String, x: float, y: float) -> void:
	var key := Vector2i(floori(x / CHUNK), floori(y / CHUNK))
	if not chunks.has(key):
		chunks[key] = []
	(chunks[key] as Array).append([kind, x, y])


## Obraz mapy: jeden piksel to jeden kafelek.
static func picture() -> ImageTexture:
	if _image:
		return _image
	build()
	var image := Image.create_empty(RECT.size.x, RECT.size.y, false, Image.FORMAT_RGBA8)
	var colors := {COBBLE: Color("8d8478"), DIRT: Color("7a5c3c"), WATER: Color("1d3d4c"), FIELD: Color("5a4326")}
	for y in RECT.size.y:
		for x in RECT.size.x:
			var cx := x + RECT.position.x
			var cy := y + RECT.position.y
			var kind := at(cx, cy)
			var color := Color("2f3325").lerp(Color("8d98a6"), snow(cx, cy) * 0.85).lerp(Color("262f33"), swamp(cx, cy) * 0.6)
			if kind != SOIL:
				color = colors[kind]
			image.set_pixel(x, y, color)
	for key: Vector2i in chunks:
		for item: Array in chunks[key]:
			var kind: String = item[0]
			var at_pixel := Vector2i(floori(item[1]), floori(item[2])) - RECT.position
			if not Rect2i(Vector2i.ZERO, RECT.size).has_point(at_pixel):
				continue
			if DOORS.has(kind) or kind.begins_with("latarnia_m") or kind == "ruina":
				image.fill_rect(Rect2i(at_pixel - Vector2i.ONE, Vector2i(3, 3)), Color("c2a477") if kind != "ruina" else Color("77707a"))
			elif kind.begins_with("sosna") or kind.begins_with("drzewo") or kind.begins_with("skala"):
				image.set_pixelv(at_pixel, image.get_pixelv(at_pixel).darkened(0.28))
			elif kind.begins_with("mur") or kind == "baszta":
				image.set_pixelv(at_pixel, Color("5d5b65"))
	image.fill_rect(Rect2i(HOME.position - RECT.position, HOME.size), Color("3d3a2a"))
	image.fill_rect(Rect2i(Vector2i(7, 9) - RECT.position, Vector2i(15, 3)), Color("8d8478"))
	for house: Vector2i in [Vector2i(11, 5), Vector2i(5, 10), Vector2i(16, 7), Vector2i(5, 3), Vector2i(9, 16), Vector2i(14, 15), Vector2i(16, 2)]:
		image.fill_rect(Rect2i(house - Vector2i.ONE - RECT.position, Vector2i(3, 3)), Color("c2a477"))
	# ciemna ramka, bo mapka przy granicy świata rozciąga skrajne piksele
	for x in RECT.size.x:
		image.set_pixel(x, 0, Color("0c0a10"))
		image.set_pixel(x, RECT.size.y - 1, Color("0c0a10"))
	for y in RECT.size.y:
		image.set_pixel(0, y, Color("0c0a10"))
		image.set_pixel(RECT.size.x - 1, y, Color("0c0a10"))
	_image = ImageTexture.create_from_image(image)
	return _image
