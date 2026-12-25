class_name CharacterAppearance
extends RefCounted
## Wygląd postaci: dostępne opcje oraz zapis i odczyt z urządzenia.

const SAVE_PATH := "user://appearance.cfg"
const SECTION := "appearance"

const HAIR_STYLES: Array[String] = ["short", "long", "ponytail", "bun", "curly", "mohawk", "none", "bob", "tails", "braid"]
const HAIR_NAMES: Array[String] = ["Krótkie", "Długie", "Kucyk", "Kok", "Puszyste", "Irokez", "Brak", "Bob", "Kitki", "Warkocz"]
## Strój to zarazem rola postaci (zob. Classes.ALL).
const OUTFITS: Array[String] = ["traveler", "mage", "knight", "ranger"]
const OUTFIT_NAMES: Array[String] = ["Łotrzyk", "Mag", "Rycerz", "Łowca"]
const OUTFIT_NAMES_F: Array[String] = ["Łotrzyca", "Magini", "Rycerka", "Łowczyni"]
const MOUTH_NAMES: Array[String] = ["spokojne", "uśmiech", "radosne", "półuśmiech", "drobne", "szerokie", "poważne", "smutne"]
const PRIMARY_COLORS: Array[Color] = [
	Color("28474a"), Color("6e2a26"), Color("3b2c55"), Color("2a3a5e"), Color("35462c"), Color("561a22"), Color("4a3a2a"), Color("2c2a32"),
]
const SECONDARY_COLORS: Array[Color] = [
	Color("a8843c"), Color("b8ab8c"), Color("8a909c"), Color("47603a"), Color("7a2e28"), Color("3a3842"),
]

## Barwy postaci. Numery znaczą to samo co w paletach wyżej.
const SKIN_TONES: Array[Color] = [
	Color("ffe9dc"), Color("fbd9c0"), Color("eebf9b"), Color("d59f76"), Color("ab7450"), Color("7d5138"),
]
const HAIR_TONES: Array[Color] = [
	Color("3a3540"), Color("7a4f35"), Color("b3814a"), Color("f2d27c"), Color("c4543a"), Color("e9e7ee"), Color("4d6fb0"), Color("9a78c8"),
	Color("f0a0b4"), Color("5fae8a"),
]
const EYE_COLORS: Array[Color] = [
	Color("4a90e2"), Color("4db36a"), Color("a06a3c"), Color("e0a030"), Color("a45fd6"), Color("e0506a"), Color("5cc4c8"), Color("8a8fa3"),
]

## Liczba opcji dla każdego pola. Zapisujemy numery opcji.
const COUNTS := {
	"hair": 10, "outfit": 4, "skin": 6, "hair_color": 10, "primary": 8, "secondary": 6,
	"sex": 2, "face": 5, "eyes": 4, "eye_color": 8, "mouth": 8, "build": 5, "bust": 5,
}

var values := {
	"hair": 0, "outfit": 0, "skin": 1, "hair_color": 1, "primary": 0, "secondary": 0,
	"sex": 1, "face": 0, "eyes": 0, "eye_color": 0, "mouth": 0, "build": 2, "bust": 2,
}


static func has_saved(path := SAVE_PATH) -> bool:
	return FileAccess.file_exists(path)


## Czy zapis pochodzi z obecnego kreatora. Starsze zapisy nie mają płci ani twarzy.
static func has_face(path := SAVE_PATH) -> bool:
	var file := ConfigFile.new()
	return file.load(path) == OK and file.has_section_key(SECTION, "face")


## Wczytuje zapis. Brakujące lub błędne pola dostają wartości domyślne.
static func load_saved(path := SAVE_PATH) -> CharacterAppearance:
	var appearance := CharacterAppearance.new()
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return appearance
	for key: String in COUNTS:
		var value: Variant = file.get_value(SECTION, key, appearance.values[key])
		if value is int and value >= 0 and value < COUNTS[key]:
			appearance.values[key] = value
	return appearance


func save(path := SAVE_PATH) -> Error:
	var file := ConfigFile.new()
	for key: String in values:
		file.set_value(SECTION, key, values[key])
	return file.save(path)


func step(key: String, by: int) -> void:
	values[key] = posmod(values[key] + by, COUNTS[key])


func randomize_all() -> void:
	for key: String in COUNTS:
		values[key] = randi() % COUNTS[key]
