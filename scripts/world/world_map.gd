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
## Las jest podzielony na kwadraty o tym boku (kafelki). W wielu mieszka wataha, a jej legowisko to polana o promieniu GLADE.
const LAIR := 16
const LAIR_CHANCE := 0.8
const GLADE := 5.6
## Tyle kafelków wokół pola albo cmentarza to otwarty teren, po którym też krążą potwory.
const OPEN_GROUND := 6.0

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
## Dawne domy („stara_”, „stary_dom”, kamienne) na zmianę z nowymi, żeby ulice były różnorodne.
## Domy z drzwiami od strony osi y („l”) i osi x („r”), odcień murów i dachów, świątynia miasta, środek rynku.
const STYLES := {
	"stolica": {"l": ["stara_1", "kamienica_1", "stara_3", "dom_kamienny_1", "kamienica_3"], "r": ["stara_2", "kamienica_4"],
		"wall": Color(1.08, 1.05, 1.0), "home": Color.WHITE, "hall": "katedra", "centre": "fontanna"},
	"las": {"l": ["stary_dom", "dom_czerwony", "dom_fioletowy", "dom_zielony", "stara_1"], "r": ["stara_4", "dom_niebieski"],
		"wall": Color(0.92, 1.0, 0.92), "home": Color(0.95, 1.0, 0.94), "hall": "ratusz", "centre": "studnia"},
	"mroz": {"l": ["dom_kamienny_1", "kamienica_1", "stara_3"], "r": ["dom_kamienny_2", "stara_2"],
		"wall": Color(0.95, 1.02, 1.15), "home": Color(0.95, 1.0, 1.1), "hall": "ratusz", "centre": "pomnik"},
	"port": {"l": ["chata_1", "stara_1", "dom_czerwony", "stary_dom"], "r": ["chata_2", "stara_2"],
		"wall": Color(1.0, 1.03, 1.05), "home": Color.WHITE, "hall": "ratusz", "centre": "fontanna"},
	"popiol": {"l": ["dom_kamienny_1", "stara_3", "kamienica_3", "dom_fioletowy"], "r": ["dom_kamienny_2", "kamienica_2"],
		"wall": Color(0.78, 0.74, 0.76), "home": Color(1.05, 0.75, 0.76), "hall": "katedra", "centre": "pomnik"},
	"bursztyn": {"l": ["dom_czerwony", "stara_1", "kamienica_3", "stary_dom"], "r": ["stara_4", "dom_niebieski"],
		"wall": Color(1.2, 1.05, 0.82), "home": Color(1.12, 1.0, 0.86), "hall": "ratusz", "centre": "fontanna"},
	"czerwien": {"l": ["stara_1", "dom_czerwony", "dom_kamienny_1", "kamienica_1"], "r": ["kamienica_2", "stara_2"],
		"wall": Color(1.2, 0.86, 0.8), "home": Color(1.1, 0.9, 0.86), "hall": "katedra", "centre": "fontanna"},
}
## Krainy: środek, promień i odcień ziemi oraz roślin.
const LANDS := [
	[Vector2(-75, -85), 55.0, Color(0.66, 0.56, 0.55)], [Vector2(-60, 120), 60.0, Color(1.3, 1.0, 0.62)],
	[Vector2(185, 125), 58.0, Color(1.28, 0.78, 0.66)], [Vector2(160, 20), 50.0, Color(0.95, 1.1, 0.85)],
]

## Budynki z wejściem: [rodzaj, x, y, nazwa wnętrza, nazwa miejsca].
const OLD_BUILDINGS := [
	["karczma", 32.0, 41.0, "karczma", "Karczma Pod Kotwicą"],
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
	"karczma": [Vector2(2, 0.5), Vector2(1, 0)], "kuznia": [Vector2(1.5, 0), Vector2(1, 0)],
	"chata_1": [Vector2(0, 1.36), Vector2(0, 1)], "chata_2": [Vector2(1.36, 0), Vector2(1, 0)],
	"dom_kamienny_1": [Vector2(0, 1.45), Vector2(0, 1)], "dom_kamienny_2": [Vector2(1.45, 0), Vector2(1, 0)],
	"dom_fioletowy": [Vector2(0, 1.5), Vector2(0, 1)], "dom_czerwony": [Vector2(0, 1.5), Vector2(0, 1)],
	"dom_zielony": [Vector2(0, 1.5), Vector2(0, 1)], "dom_niebieski": [Vector2(1.5, 0), Vector2(1, 0)],
	"kamienica_1": [Vector2(0, 1.37), Vector2(0, 1)], "kamienica_2": [Vector2(1.37, 0), Vector2(1, 0)],
	"stara_1": [Vector2(-0.46, 1.35), Vector2(0, 1)], "stara_2": [Vector2(1.35, -0.46), Vector2(1, 0)],
	"stara_3": [Vector2(-0.46, 1.35), Vector2(0, 1)], "stara_4": [Vector2(1.35, -0.46), Vector2(1, 0)],
	"stary_dom": [Vector2(0, 1.5), Vector2(0, 1)],
	"kamienica_3": [Vector2(0, 1.37), Vector2(0, 1)], "kamienica_4": [Vector2(1.37, 0), Vector2(1, 0)],
	"gildia": [Vector2(0, 2), Vector2(0, 1)], "ratusz": [Vector2(0, 2), Vector2(0, 1)], "zamek": [Vector2(0, 3.8), Vector2(0, 1)],
	"warownia": [Vector2(0, 1.95), Vector2(0, 1)], "katedra": [Vector2(0, 2.3), Vector2(0, 1)],
}

## Ścieżki pod drzwi w Popielnym Rynku, który ma własną scenę: [rodzaj, punkty...].
const HOME_TRAILS := [
	[DIRT, 5.5, 4.9, 5.6, 6.0, 6.4, 6.5, 7.6, 6.5], [DIRT, 17.9, 7.5, 18.8, 7.8, 19.2, 8.6, 19.2, 10.4],
	[DIRT, 10.9, 16.5, 11.6, 16.5], [DIRT, 14.5, 16.9, 14.5, 18.2], [DIRT, 16.5, 3.9, 16.5, 4.6],
	[COBBLE, 10.5, 6.9, 10.5, 8.0], [COBBLE, 6.9, 10.5, 8.0, 10.5],
]
## Połowa boku budynków i rzeczy, które mają własną scenę, więc nie ma ich w World.SIZE.
const SOLID := {
	"karczma": Vector2(2, 2), "ratusz": Vector2(2, 2), "kuznia": Vector2(1.5, 1.5), "dom_fioletowy": Vector2(1.5, 1.5),
	"dom_czerwony": Vector2(1.5, 1.5), "dom_zielony": Vector2(1.5, 1.5), "dom_niebieski": Vector2(1.5, 1.5),
	"studnia": Vector2(0.58, 0.58), "stragan_czerwony": Vector2(0.95, 0.55), "stragan_niebieski": Vector2(0.95, 0.55),
	"plot_x": Vector2(0.5, 0.1), "plot_y": Vector2(0.1, 0.5), "latarnia": Vector2(0.1, 0.1), "drogowskaz": Vector2(0.1, 0.1),
}
## Drobiazgi, które znikają, gdy przez ich miejsce biegnie ścieżka do drzwi. Reszta rzeczy ją odgina.
const MOVABLE := ["krzak", "kwiaty_1", "kwiaty_2", "beczki", "beczka", "skrzynie", "worki_dwor", "siano", "kamien", "wozek_dwor", "drzewo_1", "drzewo_2", "drzewo_3", "sosna"]

## Podpisy na mapie i szyldach. Zwykłe domy nie mają podpisu.
const MARK_NAMES := {
	"karczma": "Karczma", "gildia": "Gildia", "kuznia": "Kuźnia", "ratusz": "Ratusz", "katedra": "Katedra",
	"zamek": "Zamek", "stajnia": "Stajnia", "dorozka": "Dorożka", "targ": "Targ",
}
## Budynki Popielnego Rynku są ustawione w scenie town.tscn, więc na mapę wpisujemy je osobno.
const HOME_MARKS := [["ratusz", 11.0, 5.0], ["karczma", 5.0, 10.0], ["kuznia", 16.5, 7.5]]

## Stragany ze sceny Popielnego Rynku.
const HOME_STALLS: Array[Vector2] = [Vector2(9.25, 8.6), Vector2(13.0, 12.5)]

## Pozostałe obiekty ustawione ręcznie: rodzaj i kolejne miejsca.
const OBJECTS := {
	"drogowskaz": [34.4, 12.7, 38.7, 8.6, 38.6, 27.6],
	"latarnia": [28.0, 12.5, 34.4, 8.5, 38.7, 12.7, 41.7, 47.0, 34.6, 42.4, 34.4, 50.6, 41.4, 55.7,
			61.6, -13.9, 66.4, -13.9, 60.2, -23.2, 67.6, -23.2, 61.4, -27.5, 66.6, -27.5, 61.4, -18.6,
			74.4, 12.7, 79.0, 13.0, 85.2, 13.0, 79.0, 18.2],
	"studnia": [38.5, 45.5, 66.3, -25.3], "stragan_niebieski": [39.8, 49.2, 64.6, -24.4, 78.6, 16.6, 36.0, 47.4], "stragan_czerwony": [61.3, -21.3, 84.2, 16.4],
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
## Ścieżki pod drzwi: numer kafelka w terrain -> [COBBLE albo DIRT, siła 0-1]. Ułamki dają gładki brzeg pod dowolnym kątem.
static var trails := {}
## Rzeczy ustawione na stałe w kawałkach mapy: Vector2i -> [[rodzaj, x, y, odcień], ...].
## Las dokłada dopiero items(), bo cały świat naraz liczyłby się zbyt długo.
static var chunks := {}
static var _busy := PackedByteArray()
static var _snow_noise := FastNoiseLite.new()
static var _density := FastNoiseLite.new()
static var _marks: Array[Dictionary] = []
static var _stables: Array[Vector2] = []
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


## Czy to dziki las z potworami: z dala od miast, pól i cmentarzy.
static func is_wild(cell: Vector2) -> bool:
	if not Rect2(RECT).grow(-6).has_point(cell):
		return false
	for town: Array in TOWNS:
		if (town[1] as Rect2).grow(8.0).has_point(cell):
			return false
	for zone: Array in WILDS:
		if (zone[1] as Rect2).grow(OPEN_GROUND + 4.0).has_point(cell):
			return false
	return at(floori(cell.x), floori(cell.y)) == SOIL


## Środek legowiska w kwadracie lasu albo Vector2.INF, gdy nikt tu nie mieszka. Zawsze ten sam.
static func lair(key: Vector2i) -> Vector2:
	var random := RandomNumberGenerator.new()
	random.seed = hash(key) + 17
	var spot := (Vector2(key) + Vector2(random.randf_range(0.3, 0.7), random.randf_range(0.3, 0.7))) * LAIR
	return spot if random.randf() < LAIR_CHANCE and is_wild(spot) else Vector2.INF


## Polany w pobliżu prostokąta: [środek, promień] legowisk oraz [obszar] pól i cmentarzy.
static func _open_places(area: Rect2) -> Array:
	var result := []
	var wide := area.grow(GLADE + 1.0)
	for y in range(floori(wide.position.y / LAIR), floori(wide.end.y / LAIR) + 1):
		for x in range(floori(wide.position.x / LAIR), floori(wide.end.x / LAIR) + 1):
			var spot := lair(Vector2i(x, y))
			if spot != Vector2.INF and wide.has_point(spot):
				result.append(Rect2(spot, Vector2.ZERO))
	for zone: Array in WILDS:
		if (zone[1] as Rect2).grow(OPEN_GROUND + 1.0).intersects(area):
			result.append(zone[1])
	return result


## Czy w tym miejscu jest otwarta przestrzeń do walki. Brzeg polany jest nierówny.
static func _is_open(x: float, y: float, places: Array) -> bool:
	var ragged := _density.get_noise_2d(x * 6.0, y * 6.0) * 2.0
	for place: Rect2 in places:
		var gap := Vector2(maxf(maxf(place.position.x - x, x - place.end.x), 0.0), maxf(maxf(place.position.y - y, y - place.end.y), 0.0)).length()
		if gap < (OPEN_GROUND if place.has_area() else GLADE) + ragged:
			return true
	return false


static func swamp(x: float, y: float) -> float:
	return clampf(1.6 - Vector2((x - 80.0) / 24.0, (y - 18.0) / 22.0).length() * 1.5, 0.0, 1.0)


## Jak gęsty jest las: 0 polana, 0.27 gęstwina.
static func thicket(x: float, y: float) -> float:
	return clampf(0.13 + _density.get_noise_2d(x, y) * 0.55, 0.02, 0.27)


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
	_trails()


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


## Prowadzi ścieżkę od każdych drzwi do najbliższej ulicy albo drogi, z ominięciem budynków i murów.
static func _trails() -> void:
	for trail: Array in HOME_TRAILS:
		var line := PackedVector2Array()
		for i in range(1, trail.size(), 2):
			line.append(Vector2(trail[i], trail[i + 1]))
		_wear(line, trail[0])
	var solid := {}
	for key: Vector2i in chunks:
		for item: Array in chunks[key]:
			var half: Vector2 = Vector2.ZERO if item[0] in MOVABLE else World.SIZE.get(item[0], SOLID.get(item[0], Vector2(0.3, 0.3)))
			if half == Vector2.ZERO:
				continue
			# pół kafelka zapasu, żeby ścieżka nie tarła o ściany; punkty siatki leżą co pół kafelka
			var from := ((Vector2(item[1], item[2]) - half - Vector2(0.45, 0.45)) * 2.0).ceil()
			var to := ((Vector2(item[1], item[2]) + half + Vector2(0.45, 0.45)) * 2.0).floor()
			for y in range(int(from.y), int(to.y) + 1):
				for x in range(int(from.x), int(to.x) + 1):
					solid[Vector2i(x, y)] = true
	for item: Array in BUILDINGS:
		var door: Array = DOORS[item[0]]
		var wall: Vector2 = Vector2(item[1], item[2]) + door[0]
		var line := _trail(wall, door[1], solid)
		if line.is_empty():
			push_warning("Brak ścieżki do drzwi: %s" % [item])
			continue
		var kind := at(floori(line[-1].x), floori(line[-1].y))
		_wear(line, kind)
		_clear(line)


## Najkrótsza droga od drzwi do ulicy: przeszukiwanie wszerz, potem wyprostowanie i zaokrąglenie zakrętów.
static func _trail(wall: Vector2, out: Vector2, solid: Dictionary) -> PackedVector2Array:
	var start := Vector2i(((wall + out * 0.8) * 2.0).round())
	var from := {start: start}
	var queue: Array[Vector2i] = [start]
	var head := 0
	var end := Vector2i.MAX
	while head < queue.size() and head < 4000:
		var node := queue[head]
		head += 1
		if _is_street(node):
			end = node
			break
		for step: Vector2i in [Vector2i(out), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			var next := node + step
			if not from.has(next) and not solid.has(next) and at(next.x >> 1, next.y >> 1) != WATER:
				from[next] = node
				queue.append(next)
	if end == Vector2i.MAX:
		return PackedVector2Array()
	var nodes: Array[Vector2i] = [end]
	while nodes[-1] != start:
		nodes.append(from[nodes[-1]])
	nodes.reverse()
	var line := PackedVector2Array([wall - out * 0.1, Vector2(start) / 2.0])
	var i := 0
	while i < nodes.size() - 1:
		var j := nodes.size() - 1
		while j > i + 1 and not _is_clear(nodes[i], nodes[j], solid):
			j -= 1
		line.append(Vector2(nodes[j]) / 2.0)
		i = j
	for turn in 2:
		var smooth := PackedVector2Array([line[0]])
		for k in line.size() - 1:
			smooth.append(line[k].lerp(line[k + 1], 0.25))
			smooth.append(line[k].lerp(line[k + 1], 0.75))
		smooth.append(line[-1])
		line = smooth
	return line


## Czy punkt siatki leży w środku ulicy, a nie tylko na jej brzegu.
static func _is_street(node: Vector2i) -> bool:
	for corner: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
		var kind := at((node.x + corner.x) >> 1, (node.y + corner.y) >> 1)
		if kind != COBBLE and kind != DIRT:
			return false
	return true


static func _is_clear(a: Vector2i, b: Vector2i, solid: Dictionary) -> bool:
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 2
	for step in steps + 1:
		if solid.has(Vector2i(Vector2(a).lerp(Vector2(b), float(step) / steps).round())):
			return false
	return true


## Wydeptuje ścieżkę: kafelki dostają siłę zależną od odległości od linii.
static func _wear(line: PackedVector2Array, kind: int) -> void:
	var area := Rect2(line[0], Vector2.ZERO)
	for point in line:
		area = area.expand(point)
	area = area.grow(1.3)
	for y in range(floori(area.position.y), ceili(area.end.y)):
		for x in range(floori(area.position.x), ceili(area.end.x)):
			var index := (y - FULL.position.y) * FULL.size.x + x - FULL.position.x
			if terrain[index] != SOIL and not trails.has(index):
				continue
			var power := clampf((1.2 - _distance(Vector2(x + 0.5, y + 0.5), line)) / 0.7, 0.0, 1.0)
			if power > 0.0 and (not trails.has(index) or trails[index][1] < power):
				trails[index] = [kind, power]
				if power > 0.55:
					terrain[index] = kind


static func _distance(spot: Vector2, line: PackedVector2Array) -> float:
	var best := INF
	for i in line.size() - 1:
		best = minf(best, spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, line[i], line[i + 1])))
	return best


## Zabiera z przejścia krzaki, beczki i inne drobiazgi.
static func _clear(line: PackedVector2Array) -> void:
	var keys := {}
	for point in line:
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			keys[Vector2i(((point + corner) / CHUNK).floor())] = true
	for key: Vector2i in keys:
		if chunks.has(key):
			chunks[key] = (chunks[key] as Array).filter(func(item: Array) -> bool:
				return not item[0] in MOVABLE or _distance(Vector2(item[1], item[2]), line) > 0.8)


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
	pave.call(15, 1, 33, 16)      # dziedziniec wokół zamku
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
	_house("karczma", o.x + 14.6, o.y + 26.2, "karczma", "Karczma: " + title)
	_house("kuznia", o.x + 35, o.y + 25.6, "kuznia", "Kuźnia: " + title)
	_add("stajnia", o.x + 6, o.y + 25.6)
	_stables.append(Vector2(o.x + 6, o.y + 25.6))
	var turn := random.randi() % 5
	for spot: Vector2 in [Vector2(3, 7.8), Vector2(7, 7.8), Vector2(11, 7.8), Vector2(37, 7.8), Vector2(41, 7.8), Vector2(45, 7.8),
			Vector2(4.5, 33), Vector2(8.6, 33), Vector2(12.7, 33), Vector2(17, 33), Vector2(30, 33), Vector2(34.4, 33), Vector2(39, 33)]:
		var homes: Array = style["l"]
		turn += 1
		_house(homes[turn % homes.size()], o.x + spot.x, o.y + spot.y, "dom", "Dom mieszkańców")
	var side: Array = style["r"]
	_house(side[random.randi() % side.size()], o.x + 41.2, o.y + 25.8, "dom", "Dom kupca")
	_tint = Color.WHITE
	# dziedziniec: po lewej plac ćwiczeń, po prawej kuchnia i warsztaty
	_add("dywan_dwor", o.x + 24, o.y + 13.4)
	_scatter(o, {
		"sztandar": [22.4, 11.4, 25.6, 11.4, 15.2, 1.4, 32.8, 1.4], "manekin": [16.4, 4.0, 18.2, 4.6, 16.6, 6.4, 18.4, 7.0],
		"stojak_broni": [16.6, 1.6, 18.6, 1.6], "siano": [15.6, 9.0], "lawka": [18.6, 9.4], "skrzynie": [15.6, 11.4, 32.3, 9.8],
		"warsztat_dwor": [30.4, 1.6], "stol_dwor": [30.6, 5.6], "beczki": [32.4, 3.2, 32.4, 7.6], "beczka": [32.5, 4.0, 15.5, 13.0],
		"worki_dwor": [29.4, 8.2, 31.6, 11.6], "wozek_dwor": [30.6, 13.6], "studnia": [17.6, 12.6], "krzak": [15.2, 15.2, 20.0, 15.2, 28.0, 15.2, 32.7, 15.2],
	})
	# przed domami i w zaułkach
	_scatter(o, {
		"beczki": [5.2, 9.9, 38.8, 9.9, 10.5, 34.9], "worki_dwor": [9.0, 10.0, 42.8, 9.8, 15.0, 34.9, 32.2, 34.9], "wozek_dwor": [29.6, 25.4, 6.2, 36.6],
		"krzak": [1.0, 9.6, 13.2, 9.4, 34.9, 9.4, 47.0, 9.4, 1.0, 34.6, 6.5, 34.7, 20.4, 33.0, 27.5, 33.0, 36.6, 34.6, 41.4, 34.4, 46.8, 26.4, 1.0, 26.0, 13.4, 14.0, 35.0, 14.4],
		"kwiaty_1": [5.0, 9.4, 40.6, 9.6, 10.6, 32.0, 32.2, 31.8], "kwiaty_2": [9.0, 9.4, 45.0, 9.7, 15.0, 32.2, 37.0, 32.2], "drzewo_3": [1.4, 38.8, 46.8, 38.4, 30.4, 38.6, 1.3, 15.0, 46.9, 16.0],
	})
	# rynek i ulice
	_add(style["centre"], o.x + 24, o.y + 26)
	_scatter(o, {
		"stragan_czerwony": [19.6, 29.2, 28.6, 24.6, 24.2, 23.2], "stragan_niebieski": [28.4, 29.2, 20.4, 23.6, 20.0, 26.4, 27.9, 27.0],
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
	_house("karczma", o.x + 14.6, o.y + 5.6, "karczma", "Karczma: " + title)
	var turn := random.randi() % 5
	for spot: Vector2 in [Vector2(3.4, 8.0), Vector2(8, 8.0), Vector2(23, 8.0), Vector2(5, 14.2), Vector2(10, 14.2), Vector2(19, 14.2)]:
		var homes: Array = style["l"]
		turn += 1
		var kind: String = homes[turn % homes.size()]
		# w wioskach nie ma wysokich kamienic
		_house("dom_zielony" if kind.begins_with("kamienica") else "stary_dom" if kind.begins_with("stara") else kind, o.x + spot.x, o.y + spot.y, "dom", "Dom wieśniaka")
	_add("wiatrak", o.x + 23.6, o.y + 14.6)
	_tint = Color.WHITE
	_scatter(o, {"stragan_czerwony": [13.0, 8.9], "studnia": [19.0, 9.0], "latarnia": [11.4, 9.4, 20.4, 12.6, 1.0, 12.5, 25.2, 9.5, 12.5, 15.5], "siano": [9.4, 19.0, 10.6, 19.6],
			"beczki": [16.0, 8.6 - 0.2], "skrzynie": [21.0, 9.3], "woz": [17.0, 19.2], "drogowskaz": [12.4, 12.6], "lawka": [16.4, 12.5],
			"drzewo_1": [2.0, 3.6, 21.6, 19.6], "drzewo_3": [10.4, 3.0], "krzak": [6.4, 4.2, 24.4, 18.6, 1.6, 9.4, 6.0, 9.4, 21.0, 7.6, 3.0, 15.7, 7.6, 15.6, 12.2, 14.6, 17.0, 14.6, 21.4, 15.4],
			"worki_dwor": [10.2, 9.2], "beczka": [6.0, 8.8, 21.0, 14.4], "wozek_dwor": [18.4, 11.2], "kwiaty_1": [21.8, 4.4]})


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
	var open := _open_places(Rect2(area))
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
			var trees := thicket(x, y)
			if edge < 3:
				trees = 0.4 if edge >= 0 else 0.3
			elif wet > 0.3:
				trees *= 0.6
			var kind := ""
			if edge >= 3 and not open.is_empty() and _is_open(px, py, open):
				# na polanie tylko drobiazgi, przez które widać i przejdzie się w walce
				if roll < 0.05:
					kind = "kwiaty_%d" % (1 + int(pick * 40.0) % 2) if cold < 0.4 and wet < 0.3 else "kamien"
			elif roll < trees:
				if cold > 0.45:
					kind = ("skala_%d" % (1 + int(pick * 9.0) % 3)) if pick < (0.5 if edge < 3 else 0.16) else "sosna_snieg"
				elif wet > 0.3 and edge >= 3:
					kind = "drzewo_%d" % (1 + int(pick * 3.0))
				else:
					kind = "sosna" if pick < 0.62 else "drzewo_%d" % (1 + int((pick - 0.62) / 0.38 * 3.0))
			elif roll < trees + 0.17:
				kind = "kamien" if pick < 0.14 or cold > 0.4 else ("krzak" if pick < 0.86 else "kwiaty_%d" % (1 + int(pick * 40.0) % 2))
			if kind != "":
				var green := kind.begins_with("sosna") or kind.begins_with("drzewo") or kind == "krzak"
				result.append([kind, px, py, land_tint(px, py) if green else Color.WHITE])
	return result


static func _add(kind: String, x: float, y: float) -> void:
	var key := Vector2i(floori(x / CHUNK), floori(y / CHUNK))
	if not chunks.has(key):
		chunks[key] = []
	(chunks[key] as Array).append([kind, x, y, _tint])


## Miejsca do pokazania na mapie: rodzaj (znaczek z assets/ui/map), podpis, pełna nazwa i kafelek.
static func marks() -> Array[Dictionary]:
	if not _marks.is_empty():
		return _marks
	build()
	for item: Array in HOME_MARKS:
		_mark(item[0], Vector2(item[1], item[2]))
	for item: Array in BUILDINGS:
		var kind: String = "zamek" if item[0] == "warownia" else item[0]
		if MARK_NAMES.has(kind):
			_mark(kind, Vector2(item[1], item[2]))
	var markets := {}
	for stall in Shops.stalls():
		markets.get_or_add(stall["town"], []).append(stall["cell"])
	for cells: Array in markets.values():
		_mark("targ", cells.reduce(func(sum: Vector2, cell: Vector2) -> Vector2: return sum + cell, Vector2.ZERO) / cells.size())
	for spot in _stables:
		_mark("stajnia", spot)
	for gate: Array in GATES:
		var spot := Vector2(gate[0], gate[1])
		# przy bramie zamku nie ma dorożki
		if not Routes.is_castle_gate(spot):
			_mark("dorozka", spot + (gate[2] as Vector2) * 4.0)
	return _marks


static func _mark(kind: String, cell: Vector2) -> void:
	var town := ""
	for zone: Array in TOWNS:
		if (zone[1] as Rect2).grow(6.0).has_point(cell):
			town = zone[0]
	_marks.append({"kind": kind, "name": MARK_NAMES[kind], "title": MARK_NAMES[kind] if town == "" else "%s: %s" % [MARK_NAMES[kind], town], "cell": cell})
