class_name Companion
extends RefCounted
## Towarzysz jako dane: wygląd, poziom, ścieżka rozwoju, punkty, sytość i plecak.
## W świecie pokazuje go CompanionBody.

const BAG_SIZE := 8
const POINTS_PER_LEVEL := 2
const ATTRIBUTES: Array[String] = ["power", "vigor", "guard"]
const ATTRIBUTE_NAMES := {"power": "Siła", "vigor": "Wytrzymałość", "guard": "Obrona"}
## O ile procent jeden punkt podnosi obrażenia, życie i pancerz.
const ATTRIBUTE_GAIN := {"power": 6, "vigor": 8, "guard": 8}
## Klasa -> ścieżki: [id, nazwa, opis, kolejność rozdawania punktów].
const PATHS := {
	"knight": [["obronca", "Obrońca", "Dużo życia i pancerza, osłania drużynę", ["guard", "vigor", "guard", "power"]],
		["msciciel", "Mściciel", "Mocne ciosy kosztem pancerza", ["power", "power", "vigor", "power"]]],
	"mage": [["zywioly", "Władca żywiołów", "Największe obrażenia z daleka", ["power", "power", "power", "vigor"]],
		["runy", "Strażnik run", "Trudniejszy do zabicia mag", ["vigor", "guard", "power", "guard"]]],
	"ranger": [["strzelec", "Strzelec", "Silne strzały z dystansu", ["power", "power", "vigor", "power"]],
		["tropiciel", "Tropiciel", "Wytrzymały na długich szlakach", ["vigor", "power", "guard", "vigor"]]],
	"traveler": [["skrytobojca", "Skrytobójca", "Szybkie, bolesne cięcia", ["power", "power", "power", "guard"]],
		["szermierz", "Szermierz", "Równowaga ataku i obrony", ["guard", "power", "vigor", "power"]]],
}
const OUTFITS := {"traveler": 0, "mage": 1, "knight": 2, "ranger": 3}
const GEAR := {
	"knight": {"weapon": "sword_guard", "shield": "shield_wood", "helm": "helm_iron"},
	"mage": {"weapon": "staff_ash"}, "ranger": {"weapon": "bow_hunter", "cloak": "cloak_wool"}, "traveler": {"weapon": "sword_guard"},
}
const NAMES: Array[String] = ["Bran", "Olgierd", "Jaro", "Zbyr", "Miron", "Dobek", "Gniew", "Radost", "Siemko", "Wit",
	"Kostek", "Lutek", "Borzym", "Mścibor", "Ziemowit", "Jarogniew", "Wszebor", "Krzesim", "Sulik", "Przemko"]

signal changed

var id := ""
var name := ""
var look := {}
var progress := Progress.new()
var path := ""
## Czy punkty rozdaje się samo według ścieżki.
var auto := true
var spent := {"power": 0, "vigor": 0, "guard": 0}
var bag: Array[String] = []
var carries := true
var satiety := 80.0


static func create(seed_: int, level: int) -> Companion:
	var random := RandomNumberGenerator.new()
	random.seed = seed_
	var result := Companion.new()
	result.id = "t%d" % absi(seed_)
	result.name = NAMES[random.randi() % NAMES.size()]
	var class_id: String = PATHS.keys()[random.randi() % PATHS.size()]
	result.progress = Progress.new(class_id, level)
	result.path = PATHS[class_id][0][0]
	for key: String in CharacterAppearance.COUNTS:
		result.look[key] = random.randi() % int(CharacterAppearance.COUNTS[key])
	result.look["outfit"] = OUTFITS[class_id]
	result._begin()
	return result


static func restore(data: Dictionary) -> Companion:
	var result := Companion.new()
	var saved: Variant = data.get("progress")
	result.progress = Progress.from_dict(saved if saved is Dictionary else {})
	for key: String in ["id", "name", "look", "path", "auto", "spent", "carries", "satiety"]:
		if typeof(data.get(key)) == typeof(result.get(key)):
			result.set(key, data[key])
	if result.id.is_empty():
		return null
	if result.path_info().is_empty():
		result.path = PATHS[result.progress.class_id][0][0]
	for item: Variant in data.get("bag", []):
		if item is String and result.bag.size() < BAG_SIZE:
			result.bag.append(item)
	result._begin()
	return result


func to_dict() -> Dictionary:
	return {"id": id, "name": name, "look": look, "path": path, "auto": auto, "spent": spent, "carries": carries,
			"satiety": satiety, "bag": bag, "progress": progress.to_dict()}


func _begin() -> void:
	progress.leveled.connect(func(_level: int) -> void:
		_spend()
		changed.emit())
	_spend()


func appearance() -> CharacterAppearance:
	var result := CharacterAppearance.new()
	result.values.merge(look, true)
	return result


## Strój bojowy klasy: miejsce na postaci -> przedmiot. Pomija rzeczy, których nie ma w spisie.
func gear() -> Dictionary:
	var result := {}
	for slot: String in GEAR[progress.class_id]:
		if Items.ALL.has(GEAR[progress.class_id][slot]):
			result[slot] = GEAR[progress.class_id][slot]
	return result


func title() -> String:
	return "%s, poziom %d" % [Classes.ALL[progress.class_id]["name"], progress.level]


## Opis wybranej ścieżki z PATHS, pusty przy nieznanej.
func path_info() -> Array:
	for option: Array in PATHS[progress.class_id]:
		if option[0] == path:
			return option
	return []


func points() -> int:
	var used := 0
	for key in ATTRIBUTES:
		used += int(spent.get(key, 0))
	return maxi((progress.level - 1) * POINTS_PER_LEVEL - used, 0)


func add_point(key: String) -> void:
	if points() > 0:
		spent[key] = int(spent.get(key, 0)) + 1
		changed.emit()


func choose_path(to: String) -> void:
	path = to
	changed.emit()


func set_auto(on: bool) -> void:
	auto = on
	_spend()
	changed.emit()


func _spend() -> void:
	if not auto:
		return
	var order: Array = path_info()[3]
	while points() > 0:
		var used := 0
		for key in ATTRIBUTES:
			used += int(spent.get(key, 0))
		var key: String = order[used % order.size()]
		spent[key] = int(spent.get(key, 0)) + 1


## Statystyki klasy i poziomu z dodatkiem z rozdanych punktów.
func stats() -> Dictionary:
	var result := Classes.stats(progress.class_id, progress.level)
	result["damage"] = roundi(result["damage"] * _factor("power"))
	result["life"] = roundi(result["life"] * _factor("vigor"))
	result["armor"] = roundi(result["armor"] * _factor("guard"))
	return result


func _factor(key: String) -> float:
	return 1.0 + int(spent.get(key, 0)) * int(ATTRIBUTE_GAIN[key]) / 100.0


func stash(item: String) -> bool:
	if not carries or bag.size() >= BAG_SIZE:
		return false
	bag.append(item)
	changed.emit()
	return true
