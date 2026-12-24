class_name CharacterAppearance
extends RefCounted
## Wygląd postaci: dostępne opcje oraz zapis i odczyt z urządzenia.

const SAVE_PATH := "user://appearance.cfg"
const SECTION := "appearance"

const HAIR_STYLES: Array[String] = ["short", "long", "ponytail", "bun", "curly", "mohawk", "none"]
const HAIR_NAMES: Array[String] = ["Krótkie", "Długie", "Kucyk", "Kok", "Loki", "Irokez", "Brak"]
## Strój to zarazem rola postaci (zob. Classes.ALL).
const OUTFITS: Array[String] = ["traveler", "mage", "knight", "ranger"]
const OUTFIT_NAMES: Array[String] = ["Łotrzyk", "Mag", "Rycerz", "Łowca"]

const SKIN_COLORS: Array[Color] = [
	Color("e8c3a8"), Color("cf9d7c"), Color("b37e5c"), Color("956747"), Color("754c33"), Color("4e3325"),
]
const HAIR_COLORS: Array[Color] = [
	Color("1c181a"), Color("46301f"), Color("7a5630"), Color("b09a68"), Color("6e2a1c"), Color("b9b6b4"), Color("34465e"), Color("553a5e"),
]
const PRIMARY_COLORS: Array[Color] = [
	Color("28474a"), Color("6e2a26"), Color("3b2c55"), Color("2a3a5e"), Color("35462c"), Color("561a22"), Color("4a3a2a"), Color("2c2a32"),
]
const SECONDARY_COLORS: Array[Color] = [
	Color("a8843c"), Color("b8ab8c"), Color("8a909c"), Color("47603a"), Color("7a2e28"), Color("3a3842"),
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
