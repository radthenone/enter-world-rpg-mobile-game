class_name CharacterAppearance
extends RefCounted
## Wygląd postaci: dostępne opcje oraz zapis i odczyt z urządzenia.

const SAVE_PATH := "user://appearance.cfg"
const SECTION := "appearance"

const HAIR_STYLES: Array[String] = ["short", "long", "ponytail", "bun", "curly", "mohawk", "none"]
const HAIR_NAMES: Array[String] = ["Krótkie", "Długie", "Kucyk", "Kok", "Loki", "Irokez", "Brak"]
const OUTFITS: Array[String] = ["traveler", "mage", "knight", "ranger"]
const OUTFIT_NAMES: Array[String] = ["Podróżnik", "Mag", "Rycerz", "Łowca"]

const SKIN_COLORS: Array[Color] = [
	Color("f6cfae"), Color("e0a77e"), Color("c68a5f"), Color("a96f48"), Color("8a5536"), Color("5f3a26"),
]
const HAIR_COLORS: Array[Color] = [
	Color("2a2024"), Color("6b3f24"), Color("c98a3a"), Color("e8cf80"),
	Color("a8341f"), Color("d8d4d0"), Color("3f6fb5"), Color("8a4f9e"),
]
const PRIMARY_COLORS: Array[Color] = [
	Color("2f6b6a"), Color("b5523b"), Color("5a3f86"), Color("3b5ea8"),
	Color("4c7a3f"), Color("8c2b34"), Color("7a5a3a"), Color("45434f"),
]
const SECONDARY_COLORS: Array[Color] = [
	Color("d9a441"), Color("e8d9b0"), Color("a9b4c0"), Color("4c7a3f"), Color("a8433a"), Color("45434f"),
]

## Liczba opcji dla każdego pola. Zapisujemy numery opcji.
const COUNTS := {
	"hair": 7, "outfit": 4, "skin": 6, "hair_color": 8, "primary": 8, "secondary": 6,
}

var values := {
	"hair": 0, "outfit": 0, "skin": 1, "hair_color": 1, "primary": 0, "secondary": 0,
}


static func has_saved(path := SAVE_PATH) -> bool:
	return FileAccess.file_exists(path)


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
		values[key] = randi() % int(COUNTS[key])
