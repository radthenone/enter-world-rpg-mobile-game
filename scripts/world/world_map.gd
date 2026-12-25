class_name WorldMap
extends RefCounted
## Dane dużej mapy: teren, drogi, miasta, przyroda, strefy i drzwi.
##
## Wszystko liczone jest raz, z tego samego ziarna, więc świat zawsze wygląda tak samo.
## Współrzędne to kafelki siatki (jak w Travel.iso). Popielny Rynek leży w (0,0)–(22,22)
## i jest osobną sceną scenes/town/town.tscn.

## Obszar, po którym można chodzić, i margines widoczny za granicą świata.
const RECT := Rect2i(-150, -130, 400, 320)
const MARGIN := 14
const FULL := Rect2i(-164, -144, 428, 348)
const HOME := Rect2i(0, 0, 22, 22)
const CHUNK := 10

enum { SOIL, COBBLE, DIRT, WATER, FIELD }

## Dotychczasowe miasta, ułożone ręcznie: nazwa i obszar.
const OLD_TOWNS := [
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
	["Zatopiona Kaplica", Rect2(-25, 159, 10, 10)],
	["Wiedźmi Krąg", Rect2(-135, -65, 10, 10)],
	["Skalny Obóz", Rect2(208, -48, 9, 9)],
	["Ruiny Twierdzy", Rect2(95, 95, 12, 12)],
	["Leśny Obóz", Rect2(-52, 100, 9, 9)],
	["Krąg Zorzy", Rect2(150, -118, 10, 10)],
	["Kapitańskie Ruiny", Rect2(214, 150, 10, 10)],
]
## Cmentarze i pola za miastami, na których czekają potwory: nazwa, lewy górny róg. Rozmiar: GRAVEYARD_SIZE i FARM_SIZE.
const GRAVEYARDS := [
	["Cmentarz Wisielców", 24, 14], ["Wronie Mogiły", -64, -3], ["Pole Skały", 144, -22], ["Zmarznięte Groby", 106, -55],
	["Topielisko", 50, 107], ["Popielne Kurhany", -60, -59], ["Żółty Cmentarz", -54, 128], ["Krwawe Mogiły", 149, 102],
	["Groby Górników", 180, -60], ["Mnisie Kurhany", 94, 20],
]
const FARMS := [
	["Zdziczałe Pole", -31, 6], ["Wilcze Łany", -107, 35], ["Królewskie Łany", 153, 37], ["Nadmorskie Zagony", 31, 108],
	["Spalone Pole", -44, -82], ["Bursztynowe Łany", -105, 93], ["Rdzawe Zagony", 208, 93], ["Mgliste Pole", 113, 85],
	["Dębowe Zagony", -27, 105],
]
const GRAVEYARD_SIZE := Vector2i(9, 8)
const FARM_SIZE := Vector2i(12, 8)
## Duże miasta z murem i zamkiem: nazwa, środek, styl (zob. STYLES).
const CITY_PLANS := [
	["Królewska Skała", 170, 10, "stolica"],
	["Wronogród", -90, 10, "las"],
	["Lodowa Cytadela", 110, -90, "mroz"],
	["Słone Wrota", 60, 140, "port"],
	["Popielny Tron", -70, -85, "popiol"],
	["Bursztynowy Gród", -80, 125, "bursztyn"],
	["Czerwony Bastion", 185, 125, "czerwien"],
]
## Wioski bez murów, przy drodze biegnącej z zachodu na wschód.
const VILLAGE_PLANS := [
	["Wilczy Dół", -75, 68, "las"], ["Zimny Bród", 20, -85, "mroz"], ["Dębowa Kłoda", -10, 125, "bursztyn"],
	["Mglisko", 120, 75, "stolica"], ["Kruszec", 185, -70, "mroz"], ["Solny Folwark", 125, 140, "port"],
	["Ostatni Popas", -30, -30, "las"], ["Sowie Siodło", 120, -30, "mroz"],
]
## Domy z drzwiami od strony osi y („l”) i osi x („r”), odcień murów i dachów, świątynia miasta, środek rynku.
const STYLES := {
	"stolica": {"l": ["kamienica_1", "kamienica_3", "dom_kamienny_1"], "r": ["kamienica_2", "kamienica_4"],
		"wall": Color(1.08, 1.05, 1.0), "home": Color.WHITE, "hall": "katedra", "centre": "fontanna"},
	"las": {"l": ["kamienica_3", "dom_zielony", "dom_czerwony"], "r": ["kamienica_4", "dom_niebieski"],
		"wall": Color(0.92, 1.0, 0.92), "home": Color(0.95, 1.0, 0.94), "hall": "ratusz", "centre": "studnia"},
	"mroz": {"l": ["dom_kamienny_1", "dom_kamienny_1", "kamienica_1"], "r": ["dom_kamienny_2", "kamienica_2"],
		"wall": Color(0.95, 1.02, 1.15), "home": Color(0.95, 1.0, 1.1), "hall": "ratusz", "centre": "pomnik"},
	"port": {"l": ["chata_1", "kamienica_1", "chata_1"], "r": ["chata_2", "kamienica_2"],
		"wall": Color(1.0, 1.03, 1.05), "home": Color.WHITE, "hall": "ratusz", "centre": "fontanna"},
	"popiol": {"l": ["dom_kamienny_1", "kamienica_3", "dom_fioletowy"], "r": ["dom_kamienny_2", "kamienica_2"],
		"wall": Color(0.78, 0.74, 0.76), "home": Color(1.05, 0.75, 0.76), "hall": "katedra", "centre": "pomnik"},
	"bursztyn": {"l": ["dom_czerwony", "kamienica_1", "kamienica_3"], "r": ["kamienica_4", "dom_niebieski"],
		"wall": Color(1.2, 1.05, 0.82), "home": Color(1.12, 1.0, 0.86), "hall": "ratusz", "centre": "fontanna"},
	"czerwien": {"l": ["kamienica_1", "dom_czerwony", "dom_kamienny_1"], "r": ["kamienica_2", "dom_kamienny_2"],
		"wall": Color(1.2, 0.86, 0.8), "home": Color(1.1, 0.9, 0.86), "hall": "katedra", "centre": "fontanna"},
}
## Krainy: środek, promień i odcień ziemi oraz roślin.
const LANDS := [
	[Vector2(-75, -85), 55.0, Color(0.66, 0.56, 0.55)], [Vector2(-60, 120), 60.0, Color(1.3, 1.0, 0.62)],
	[Vector2(185, 125), 58.0, Color(1.28, 0.78, 0.66)], [Vector2(160, 20), 50.0, Color(0.95, 1.1, 0.85)],
]

## Budynki z wejściem: [rodzaj, x, y, nazwa wnętrza, nazwa miejsca].
const OLD_BUILDINGS := [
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
	"dom_fioletowy": [Vector2(0, 1.5), Vector2(0, 1)], "dom_czerwony": [Vector2(0, 1.5), Vector2(0, 1)],
	"dom_zielony": [Vector2(0, 1.5), Vector2(0, 1)], "dom_niebieski": [Vector2(1.5, 0), Vector2(1, 0)],
	"kamienica_1": [Vector2(-0.46, 1.35), Vector2(0, 1)], "kamienica_2": [Vector2(1.35, -0.46), Vector2(1, 0)],
	"kamienica_3": [Vector2(-0.46, 1.35), Vector2(0, 1)], "kamienica_4": [Vector2(1.35, -0.46), Vector2(1, 0)],
	"gildia": [Vector2(0, 2), Vector2(0, 1)], "ratusz": [Vector2(0, 2), Vector2(0, 1)], "zamek": [Vector2(0, 3.8), Vector2(0, 1)],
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
	"ruina": [-14.0, 30.0, 59.0, 24.0, 22.0, -26.0, 46.0, -26.0, -20.0, 163.0, 101.0, 101.0, 98.0, 97.0, 219.0, 154.0, -110.0, 48.0, 150.0, 48.0, 230.0, -90.0],
	"namiot": [63.0, 41.0, 63.0, 44.6, 211.0, -45.0, 211.0, -41.6, -49.6, 103.0, -49.6, 106.4],
	"ognisko": [65.0, 42.4, -11.4, 32.2, 213.0, -43.4, -47.4, 104.6, 103.4, 104.0],
	"most_x": [52.0, 11.0, 48.0, -6.0, 48.0, -88.0, 14.0, 132.0], "most_y": [37.0, 30.0],
}

## Drogi: [teren, szerokość, punkty...]; przebieg jest lekko falowany.
const ROADS := [
	[DIRT, 1.05, 41, 11, 46, 11, 50, 11, 54, 11, 60, 10.6, 66, 11.4, 71, 11],
	[DIRT, 1.05, 37, 8, 37.4, 3, 36.6, -2, 38, -5, 42, -6, 46, -6, 50, -6, 56, -6.6, 62, -7, 64, -10, 64, -15],
	[DIRT, 1.05, 37, 14, 36.4, 19, 37.4, 24, 37, 28, 37, 32, 36.6, 36, 37, 41],
	[DIRT, 1.05, 37, 27, 31, 26.4, 24, 27.6, 16, 27, 8, 29, 0, 28, -6, 30, -10.6, 31.8, -15, 26, -18, 18, -15.4, 9, -18, 0, -16, -8, -16.6, -12],
	[DIRT, 1.05, -14, -14, -6, -11, 3, -9, 12, -10.4, 20, -8, 28, -8.6, 36.8, -4],
	[DIRT, 1.05, 63, -8, 66, -4, 64, 2, 60, 6, 60, 10.6],
	[DIRT, 1.05, 64, -13, 70, -13.4, 76, -14.4, 81, -17, 82, -21.4],
	[DIRT, 1.05, 71, 11, 69, 17, 71, 25, 78, 28, 80, 35, 74, 41, 66, 41.6, 58, 45, 51, 47, 46, 48.4],
	[DIRT, 1.05, 69.4, 20, 64, 23, 60.4, 26],
	# trakty do dużych miast i wiosek
	[DIRT, 1.35, 65, -4, 80, -6, 100, -4, 122, 4, 134, 9, 146, 10],
	[DIRT, 1.35, 70, -13.4, 84, -12, 98, -22, 107, -30],
	[DIRT, 1.35, 133, -30, 142, -16, 138, 0, 134, 9],
	[DIRT, 1.35, 104, -29, 101, -42, 103, -56, 110, -64, 110, -69],
	[DIRT, 1.35, -18, 18, -34, 16, -50, 10, -66, 10],
	[DIRT, 1.35, -16.6, -12, -11, -22, -17, -30],
	[DIRT, 1.35, -43, -30, -56, -42, -68, -54, -70, -64],
	[DIRT, 1.35, -46, -85, -20, -84, 7, -85],
	[DIRT, 1.35, 33, -85, 41, -88, 46, -88, 50, -88, 64, -89, 74, -90, 86, -90],
	[DIRT, 1.35, 134, -90, 150, -86, 164, -76, 172, -70],
	[DIRT, 1.35, 198, -70, 214, -58, 219, -40, 216, -20, 210, 4, 204, 10, 194, 10],
	[DIRT, 1.35, 170, 31, 168, 50, 156, 66, 146, 74, 133, 75],
	[DIRT, 1.35, 107, 75, 92, 66, 86, 50, 80, 38],
	[DIRT, 1.35, 144, 75, 142, 96, 148, 116, 154, 125, 161, 125],
	[DIRT, 1.35, 37, 56, 38, 70, 30, 90, 28, 112, 28, 134, 31, 140, 36, 140],
	[DIRT, 1.35, 29, 137, 24, 132, 18, 132, 14, 132, 8, 132, 5, 125, 3, 125],
	[DIRT, 1.35, -23, 125, -40, 124, -50, 125, -56, 125],
	[DIRT, 1.35, 84, 140, 98, 139, 112, 140],
	[DIRT, 1.35, 138, 140, 148, 136, 153, 126, 161, 125],
	[DIRT, 1.35, -90, 31, -92, 46, -96, 60, -92, 68, -88, 68],
	[DIRT, 1.35, -62, 68, -48, 80, -42, 100, -46, 116, -48, 125],
	[DIRT, 1.35, -10.6, 33, -28, 46, -46, 60, -56, 68, -62, 68],
	[DIRT, 1.35, -114, 10, -122, 8, -128, -10, -128, -44, -118, -76, -106, -85, -94, -85],
	[DIRT, 1.35, -104, 125, -118, 120, -126, 92, -112, 72, -96, 62],
	[DIRT, 1.35, 209, 125, 222, 118, 226, 80, 216, 30, 206, 12],
	[DIRT, 1.35, 60, 161, 60, 170, 84, 172, 130, 170, 166, 164, 184, 156, 185, 146],
	[DIRT, 1.35, -80, 146, -78, 156, -60, 163, -30, 164],
	[DIRT, 1.35, 96, 139, 98, 122, 101, 108],
	[DIRT, 1.35, 188, 154, 204, 158, 216, 156],
	[DIRT, 1.35, 148, -87, 152, -100, 154, -108],
]
const RIVER := [48, -144, 48, -120, 49, -104, 48, -96, 48, -78, 50, -60, 48, -40, 47, -30, 48.6, -18, 48, -9, 48, -3, 50, 2, 52, 7, 52, 15, 51, 22, 46, 28, 41, 30, 33, 30, 27, 32.4, 21, 35, 16, 40]
const SECOND_RIVER := [12, 58, 10, 72, 14, 88, 12, 104, 14, 120, 14, 142, 9, 158, 12, 176, 10, 204]

## Wszystkie miasta: [nazwa, obszar]. Wypełnia build(), tak jak pozostałe listy niżej.
static var TOWNS: Array = []
## Budynki z wejściem: [rodzaj, x, y, nazwa wnętrza, nazwa miejsca].
static var BUILDINGS: Array = []
## Nazwy dużych miast.
static var CITIES: Array[String] = []
## Bramy miast i zamków: [x, y, kierunek na zewnątrz]. Punkt to środek przejazdu.
static var GATES: Array = []
## Miejsca z potworami poza lasem: [nazwa, obszar, "cmentarz" albo "pole"].
static var WILDS: Array = []
## Rynki: nazwa miasta -> obszar w kafelkach.
static var SQUARES := {}
## Kafelki wody pod mostami i pomostami, po których można chodzić.
static var decks := {}
static var terrain := PackedByteArray()
## Rzeczy ustawione na stałe w kawałkach mapy: Vector2i -> [[rodzaj, x, y, odcień], ...].
## Las dokłada dopiero items(), bo cały świat naraz liczyłby się zbyt długo.
static var chunks := {}
static var _busy := PackedByteArray()
static var _snow_noise := FastNoiseLite.new()
static var _density := FastNoiseLite.new()
static var _image: ImageTexture
static var _tint := Color.WHITE


static func cell_of(at: Vector2) -> Vector2:
	return Vector2(at.x / 64.0 + at.y / 32.0, at.y / 32.0 - at.x / 64.0) / 2.0


static func at(x: int, y: int) -> int:
	return terrain[(y - FULL.position.y) * FULL.size.x + x - FULL.position.x] if FULL.has_point(Vector2i(x, y)) else SOIL


## 0 to zielone niziny, 1 to śnieg w górach.
static func snow(x: float, y: float) -> float:
	var ridge := (x - 38.0) / 16.0 + (-6.0 - y) / 11.0 + _snow_noise.get_noise_2d(x, y) * 0.9
	return clampf(minf(minf(ridge, (-7.0 - y) / 5.0), (x + 6.0) / 14.0), 0.0, 1.0)


## 0 to zwykła ziemia, 1 to środek bagien przy opactwie.
## Mrok miejsca: 0 to słoneczny dzień, 1 to cmentarz albo serce bagien. Tam są potwory, a lampy świecą.
static func gloom(x: float, y: float) -> float:
	var result := swamp(x, y)
	for zone: Array in WILDS:
		if zone[2] == "cmentarz":
			var r: Rect2 = zone[1]
			var gap := maxf(maxf(r.position.x - x, x - r.end.x), maxf(r.position.y - y, y - r.end.y))
			result = maxf(result, clampf(1.0 - (gap + 1.0) / 5.0, 0.0, 1.0))
	return result


static func swamp(x: float, y: float) -> float:
	return clampf(1.6 - Vector2((x - 80.0) / 24.0, (y - 18.0) / 22.0).length() * 1.5, 0.0, 1.0)


## Odcień krainy w danym miejscu; biały to zwykłe niziny.
static func land_tint(x: float, y: float) -> Color:
	var result := Color.WHITE
	for land: Array in LANDS:
		var reach: float = land[1]
		result = result.lerp(land[2], clampf((reach - (land[0] as Vector2).distance_to(Vector2(x, y))) / 22.0, 0.0, 1.0))
	return result


static func place_name(cell: Vector2) -> String:
	for zone: Array in TOWNS + PLACES + WILDS:
		if (zone[1] as Rect2).has_point(cell):
			return zone[0]
	if snow(cell.x, cell.y) > 0.5:
		return "Śnieżne Turnie"
	if swamp(cell.x, cell.y) > 0.4:
		return "Krucze Bagna"
	return "Zielone Ostępy"


static func build() -> void:
	if not terrain.is_empty():
		return
	_snow_noise.seed = 5
	_snow_noise.frequency = 0.06
	_density.seed = 3
	_density.frequency = 0.07
	terrain.resize(FULL.size.x * FULL.size.y)
	_busy.resize(terrain.size())
	TOWNS = OLD_TOWNS.duplicate()
	BUILDINGS = OLD_BUILDINGS.duplicate()
	GATES = [[22, 11, Vector2(1, 0)], [64, -16, Vector2(0, 1)], [72, 11, Vector2(-1, 0)]]
	SQUARES = {"Popielny Rynek": Rect2(8, 9, 7, 5), "Żelazna Warta": Rect2(59, -28, 10, 6),
			"Krucze Opactwo": Rect2(77, 12, 10, 6), "Czarna Przystań": Rect2(34, 43, 8, 8)}
	_water()
	_ground()
	for plan: Array in CITY_PLANS:
		_city(plan[0], plan[1], plan[2], STYLES[plan[3]])
	for plan: Array in VILLAGE_PLANS:
		_village(plan[0], plan[1], plan[2], STYLES[plan[3]])
	_tint = Color.WHITE
	_objects()
	_wilds()
	_ponds()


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
	_stroke(SECOND_RIVER, 1.05, WATER, 1.6)
	# morze na południu
	for x in range(FULL.position.x, FULL.end.x):
		var beach := 180 + int(shore.get_noise_1d(x) * 9.0)
		_fill(x, beach, x + 1, FULL.end.y, WATER)
		_reserve(Rect2(x, beach - 1, 1, FULL.end.y - beach))


## Oczka wodne na bagnach, tylko tam, gdzie nie ma dróg.
static func _ponds() -> void:
	var shore := FastNoiseLite.new()
	shore.seed = 11
	shore.frequency = 0.09
	for y in range(-2, 46):
		for x in range(60, 95):
			if shore.get_noise_2d(x * 1.7 + 200, y * 1.7) > 0.3 and swamp(x, y) > 0.25 and at(x, y) == SOIL and not _is_busy(x, y):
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
	for zone: Array in OLD_TOWNS:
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
				decks[Vector2i(x, y)] = true


static func _objects() -> void:
	for item: Array in OLD_BUILDINGS:
		_add(item[0], item[1], item[2])
	for kind: String in OBJECTS:
		var places: Array = OBJECTS[kind]
		for i in range(0, places.size(), 2):
			_add(kind, places[i], places[i + 1])
			if kind.begins_with("most"):
				var half := Vector2i(2, 1) if kind == "most_x" else Vector2i(1, 2)
				for x in range(int(places[i]) - half.x, int(places[i]) + half.x):
					for y in range(int(places[i + 1]) - half.y, int(places[i + 1]) + half.y):
						decks[Vector2i(x, y)] = true
			_reserve(Rect2(places[i] - 2.0, places[i + 1] - 2.0, 4, 4) if kind in ["ruina", "kopalnia"]
					else Rect2(places[i] - 1.05, places[i + 1] - 1.05, 1.6, 1.6))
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
	for ring: Vector2 in [Vector2(-18, -16), Vector2(-130, -60), Vector2(155, -113)]:
		for i in 9:
			var angle := TAU * i / 9.0
			_add("menhir_%d" % (1 + i % 2), ring.x + cos(angle) * 3.4, ring.y + sin(angle) * 3.4)


## Cmentarze i pola. Ogrodzenia mają wejścia z dwóch stron, żeby nie dało się w nich utknąć.
static func _wilds() -> void:
	WILDS = []
	for place: Array in GRAVEYARDS:
		var o := Vector2i(place[1], place[2])
		var size := GRAVEYARD_SIZE
		WILDS.append([place[0], Rect2(o, size), "cmentarz"])
		_reserve(Rect2(o, size).grow(0.5))
		var random := RandomNumberGenerator.new()
		random.seed = hash(place[0])
		_fill(o.x + 4, o.y + 3, o.x + 5, o.y + size.y, DIRT)
		_add("krypta", o.x + 4.5, o.y + 1.6)
		for i in size.x:
			_add("plot_x", o.x + i + 0.5, o.y)
			if i < 3 or i > 5:
				_add("plot_x", o.x + i + 0.5, o.y + size.y)
		for i in size.y:
			if i < 3 or i > 5:
				_add("plot_y", o.x, o.y + i + 0.5)
			_add("plot_y", o.x + size.x, o.y + i + 0.5)
		for row in 3:
			for x: float in [1.2, 2.7, 6.3, 7.8]:
				if random.randf() < 0.85:
					_add("nagrobek_%d" % (1 + random.randi() % 3), o.x + x + random.randf_range(-0.2, 0.2), o.y + 3.0 + row * 1.7)
		_add("drzewo_2", o.x + 1.2, o.y + 1.2)
	for place: Array in FARMS:
		var o := Vector2i(place[1], place[2])
		var size := FARM_SIZE
		WILDS.append([place[0], Rect2(o, size), "pole"])
		_reserve(Rect2(o, size).grow(0.5))
		_fill(o.x + 1, o.y + 1, o.x + size.x - 1, o.y + size.y - 1, FIELD)
		_scatter(o, {"siano": [0.7, 0.9, 11.2, 7.2, 10.4, 7.6], "woz": [2.2, 7.6], "skrzynie": [11.4, 0.8]})
		for i in size.x:
			if i < 4 or i > 7:
				_add("plot_x", o.x + i + 0.5, o.y)


## Dodaje budynek z wejściem.
static func _house(kind: String, x: float, y: float, room: String, title: String) -> void:
	_add(kind, x, y)
	BUILDINGS.append([kind, x, y, room, title])


## Duże miasto 48x42: mur z trzema bramami, zamek z dziedzińcem i własną bramą, rynek, gildia, tawerna i stajnia.
static func _city(title: String, cx: int, cy: int, style: Dictionary) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash(title)
	var o := Vector2i(cx - 24, cy - 21)
	TOWNS.append([title, Rect2(o, Vector2(48, 42))])
	CITIES.append(title)
	_reserve(Rect2(o, Vector2(48, 42)).grow(1.5))
	var pave := func(u0: int, v0: int, u1: int, v1: int, kind: int = COBBLE) -> void:
		_fill(o.x + u0, o.y + v0, o.x + u1, o.y + v1, kind)
	pave.call(1, 19, 47, 23)      # główna ulica z zachodu na wschód
	pave.call(0, 20, 48, 22)
	pave.call(17, 19, 31, 31)     # rynek
	pave.call(22, 31, 26, 41)     # ulica do bramy południowej
	pave.call(23, 41, 25, 43)
	pave.call(23, 13, 25, 19)     # brama zamku
	pave.call(16, 11, 32, 16)     # dziedziniec
	pave.call(3, 35, 45, 37)      # dolna ulica
	pave.call(2, 10, 13, 12)      # górne uliczki i zaułki
	pave.call(2, 12, 4, 19)
	pave.call(35, 10, 46, 12)
	pave.call(44, 12, 46, 19)
	pave.call(2, 28, 12, 30, DIRT)
	pave.call(2, 23, 3, 28, DIRT)
	pave.call(37, 23, 39, 31)
	pave.call(43, 23, 45, 35)
	pave.call(31, 29, 45, 31)
	SQUARES[title] = Rect2(o + Vector2i(17, 19), Vector2(14, 12))
	# mury i wieże
	_tint = style["wall"]
	for i in 48:
		_add("mur_x", o.x + i + 0.5, o.y)
		if i < 22 or i > 25:
			_add("mur_x", o.x + i + 0.5, o.y + 42)
	for i in 42:
		if i < 19 or i > 22:
			_add("mur_y", o.x, o.y + i + 0.5)
			_add("mur_y", o.x + 48, o.y + i + 0.5)
	for corner: Vector2 in [Vector2(0, 0), Vector2(48, 0), Vector2(0, 42), Vector2(48, 42), Vector2(12, 42), Vector2(36, 42),
			Vector2(0, 10), Vector2(48, 10), Vector2(0, 32), Vector2(48, 32), Vector2(22.4, 42), Vector2(25.6, 42),
			Vector2(0, 19.4), Vector2(0, 22.6), Vector2(48, 19.4), Vector2(48, 22.6)]:
		_add("baszta", o.x + corner.x, o.y + corner.y)
	_add("luk_bramy", o.x + 24, o.y + 42)
	_add("luk_bramy_y", o.x, o.y + 21)
	_add("luk_bramy_y", o.x + 48, o.y + 21)
	GATES.append([o.x, o.y + 21, Vector2(-1, 0)])
	GATES.append([o.x + 48, o.y + 21, Vector2(1, 0)])
	GATES.append([o.x + 24, o.y + 42, Vector2(0, 1)])
	# zamek za wewnętrznym murem
	for i in 16:
		_add("mur_y", o.x + 14, o.y + i + 0.5)
		_add("mur_y", o.x + 34, o.y + i + 0.5)
	for i in 20:
		if i < 8 or i > 11:
			_add("mur_x", o.x + 14.5 + i, o.y + 16)
	for u: float in [14.0, 22.4, 25.6, 34.0]:
		_add("baszta", o.x + u, o.y + 16)
	_add("luk_bramy", o.x + 24, o.y + 16)
	GATES.append([o.x + 24, o.y + 16, Vector2(0, 1)])
	_house("zamek", o.x + 24, o.y + 6.4, "warownia", "Zamek: " + title)
	var hall: String = style["hall"]
	# w części miast ratusz i gildia zamieniają się miejscami
	var swapped := random.randi() % 2 == 0
	_house(hall, o.x + (9.5 if swapped else 39.0), o.y + (15.6 if hall == "katedra" else 16.4), hall, ("Katedra: " if hall == "katedra" else "Ratusz: ") + title)
	_tint = style["home"]
	_house("gildia", o.x + (39.0 if swapped else 9.5), o.y + 16.4, "gildia", "Gildia: " + title)
	_house("karczma", o.x + 14.6, o.y + 26.2, "karczma", "Tawerna: " + title)
	_house("kuznia", o.x + 35, o.y + 25.6, "kuznia", "Kuźnia: " + title)
	_add("stajnia", o.x + 6, o.y + 25.6)
	for spot: Vector2 in [Vector2(3, 7.8), Vector2(7, 7.8), Vector2(11, 7.8), Vector2(37, 7.8), Vector2(41, 7.8), Vector2(45, 7.8),
			Vector2(4.5, 33), Vector2(8.6, 33), Vector2(12.7, 33), Vector2(17, 33), Vector2(30, 33), Vector2(34.4, 33), Vector2(39, 33)]:
		var homes: Array = style["l"]
		_house(homes[random.randi() % homes.size()], o.x + spot.x, o.y + spot.y, "dom", "Dom mieszkańców")
	var side: Array = style["r"]
	_house(side[random.randi() % side.size()], o.x + 41.2, o.y + 25.8, "dom", "Dom kupca")
	_tint = Color.WHITE
	# rynek i ulice
	_add(style["centre"], o.x + 24, o.y + 26)
	_scatter(o, {
		"stragan_czerwony": [19.6, 29.2, 28.6, 24.6], "stragan_niebieski": [28.4, 29.2, 20.4, 23.6],
		"latarnia": [17.6, 23.4, 30.4, 23.4, 21.4, 30.6, 26.6, 30.6, 8.0, 23.4, 12.0, 18.7, 35.4, 18.7, 42.6, 18.7, 4.4, 14.5,
				43.6, 14.5, 21.4, 37.4, 26.6, 37.4, 10.0, 37.4, 38.0, 37.4, 20.4, 12.0, 27.6, 12.0, 21.4, 18.4, 26.6, 18.4,
				39.4, 28.5, 12.4, 12.4, 35.6, 12.4],
		"lawka": [24.0, 30.4, 22.0, 23.4, 26.4, 23.4], "beczki": [16.9, 28.6, 36.0, 28.0], "beczka": [12.2, 24.2, 41.4, 14.2],
		"skrzynie": [31.4, 27.6, 7.0, 19.0 - 5.6, 46.2, 34.0], "siano": [9.4, 27.6, 3.4, 30.6, 10.6, 24.6], "woz": [8.4, 38.6, 32.6, 39.0],
		"drogowskaz": [21.6, 38.8], "drzewo_1": [5.0, 3.4, 42.0, 3.6], "drzewo_2": [9.5, 2.8, 14.6, 39.6], "sosna": [2.6, 39.4, 45.6, 39.6, 38.0, 2.6],
		"krzak": [18.6, 39.6, 29.4, 39.4, 12.4, 4.6, 35.6, 4.8], "kwiaty_1": [41.0, 39.4, 6.0, 4.6], "kwiaty_2": [19.4, 38.4, 44.6, 4.4],
	})


## Wioska: domy po obu stronach drogi, tawerna, studnia, wiatrak i pole.
static func _village(title: String, cx: int, cy: int, style: Dictionary) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash(title)
	var o := Vector2i(cx - 13, cy - 11)
	TOWNS.append([title, Rect2(o, Vector2(26, 21))])
	_reserve(Rect2(o, Vector2(26, 21)))
	_fill(o.x - 1, o.y + 10, o.x + 27, o.y + 12, DIRT)
	_fill(o.x + 11, o.y + 8, o.x + 20, o.y + 12, COBBLE)
	_fill(o.x + 17, o.y + 4, o.x + 19, o.y + 9, DIRT)
	_fill(o.x + 3, o.y + 16, o.x + 22, o.y + 18, DIRT)
	_fill(o.x + 13, o.y + 12, o.x + 15, o.y + 16, DIRT)
	_fill(o.x + 2, o.y + 18, o.x + 8, o.y + 21, FIELD)
	SQUARES[title] = Rect2(o + Vector2i(11, 8), Vector2(9, 4))
	_tint = style["home"]
	_house("karczma", o.x + 14.6, o.y + 5.6, "karczma", "Tawerna: " + title)
	for spot: Vector2 in [Vector2(3.4, 8.0), Vector2(8, 8.0), Vector2(23, 8.0), Vector2(5, 14.2), Vector2(10, 14.2), Vector2(19, 14.2)]:
		var homes: Array = style["l"]
		var kind: String = homes[random.randi() % homes.size()]
		# w wioskach nie ma wysokich kamienic
		_house("dom_zielony" if kind.begins_with("kamienica") else kind, o.x + spot.x, o.y + spot.y, "dom", "Dom wieśniaka")
	_add("wiatrak", o.x + 23.6, o.y + 14.6)
	_tint = Color.WHITE
	_scatter(o, {"studnia": [19.0, 9.0], "latarnia": [11.4, 9.4, 20.4, 12.6, 1.0, 12.5, 25.2, 9.5, 12.5, 15.5], "siano": [9.4, 19.0, 10.6, 19.6],
			"beczki": [16.0, 8.6 - 0.2], "skrzynie": [21.0, 9.3], "woz": [17.0, 19.2], "drogowskaz": [12.4, 12.6], "lawka": [16.4, 12.5],
			"drzewo_1": [2.0, 3.6, 21.6, 19.6], "drzewo_3": [10.4, 3.0], "krzak": [6.4, 4.2, 24.4, 18.6], "kwiaty_1": [21.8, 4.4]})


static func _scatter(o: Vector2i, props: Dictionary) -> void:
	for kind: String in props:
		var places: Array = props[kind]
		for i in range(0, places.size(), 2):
			_add(kind, o.x + places[i], o.y + places[i + 1])


## Wszystkie rzeczy w kawałku mapy: ustawione na stałe oraz las, krzaki i skały na wolnych polach.
## Ten sam kawałek zawsze wygląda tak samo. Przy granicy świata robi się gęsto.
static func items(key: Vector2i) -> Array:
	var result: Array = (chunks.get(key, []) as Array).duplicate()
	var area := Rect2i(key * CHUNK, Vector2i(CHUNK, CHUNK)).intersection(FULL)
	var random := RandomNumberGenerator.new()
	random.seed = hash(key)
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var px := x + random.randf_range(0.15, 0.85)
			var py := y + random.randf_range(0.15, 0.85)
			var roll := random.randf()
			var pick := random.randf()
			if at(x, y) != SOIL or _is_busy(px, py):
				continue
			var edge := mini(mini(x - RECT.position.x, RECT.end.x - 1 - x), mini(y - RECT.position.y, RECT.end.y - 1 - y))
			var cold := snow(x, y)
			var wet := swamp(x, y)
			var trees := clampf(0.2 + _density.get_noise_2d(x, y) * 0.75, 0.03, 0.5)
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
				var green := kind.begins_with("sosna") or kind.begins_with("drzewo") or kind == "krzak"
				result.append([kind, px, py, land_tint(px, py) if green else Color.WHITE])
	return result


static func _add(kind: String, x: float, y: float) -> void:
	var key := Vector2i(floori(x / CHUNK), floori(y / CHUNK))
	if not chunks.has(key):
		chunks[key] = []
	(chunks[key] as Array).append([kind, x, y, _tint])


## Obraz mapy: jeden piksel to kwadrat 2x2 kafelki.
static func picture() -> ImageTexture:
	if _image:
		return _image
	build()
	var size := RECT.size / 2
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	var colors := {COBBLE: Color("d3c8ba"), DIRT: Color("e0c08e"), WATER: Color("4fa3d8"), FIELD: Color("b07c50")}
	for y in size.y:
		for x in size.x:
			var cx := x * 2 + RECT.position.x
			var cy := y * 2 + RECT.position.y
			var kind := maxi(at(cx, cy), at(cx + 1, cy + 1))
			if x == 0 or y == 0 or x == size.x - 1 or y == size.y - 1:
				# ciemna ramka, bo mapka przy granicy świata rozciąga skrajne piksele
				image.set_pixel(x, y, Color("2b3a5c"))
			elif kind != SOIL:
				image.set_pixel(x, y, colors[kind])
			else:
				var color := (Color("7dbb55") * land_tint(cx, cy)).lerp(Color("eef3fb"), snow(cx, cy) * 0.85).lerp(Color("4d6650"), gloom(cx, cy) * 0.75)
				image.set_pixel(x, y, color.darkened(clampf(_density.get_noise_2d(cx, cy) * 0.5, 0.0, 0.3)))
	for zone: Array in TOWNS:
		var area := Rect2i(zone[1])
		if area.size.x == 48:
			var frame := Rect2i((area.position - RECT.position) / 2, area.size / 2)
			for side: Rect2i in [Rect2i(frame.position, Vector2i(frame.size.x, 1)), Rect2i(frame.position, Vector2i(1, frame.size.y)),
					Rect2i(frame.position + Vector2i(0, frame.size.y), Vector2i(frame.size.x, 1)), Rect2i(frame.position + Vector2i(frame.size.x, 0), Vector2i(1, frame.size.y + 1))]:
				image.fill_rect(side, Color("8a8494"))
	image.fill_rect(Rect2i((Vector2i(7, 9) - RECT.position) / 2, Vector2i(8, 2)), Color("d3c8ba"))
	var houses: Array[Vector2] = [Vector2(11, 5), Vector2(5, 10), Vector2(16, 7), Vector2(5, 3), Vector2(9, 16), Vector2(14, 15), Vector2(16, 2)]
	for item: Array in BUILDINGS:
		if item[0] == "zamek":
			image.fill_rect(Rect2i((Vector2i(floori(item[1]), floori(item[2])) - RECT.position) / 2 - Vector2i(2, 2), Vector2i(4, 4)), Color("c8574a"))
		else:
			houses.append(Vector2(item[1], item[2]))
	for house in houses:
		image.fill_rect(Rect2i((Vector2i(house.floor()) - RECT.position) / 2, Vector2i(2, 2)), Color("b5563f"))
	_image = ImageTexture.create_from_image(image)
	return _image
