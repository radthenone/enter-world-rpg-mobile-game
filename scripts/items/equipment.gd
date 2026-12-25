class_name Equipment
extends RefCounted
## Rzeczy gracza: założone na postać i schowane w plecaku. Każda postać z kreatora ma własne.
## Każda zmiana zapisuje się na urządzeniu.

signal changed

const SAVE_PATH := "user://equipment.cfg"
const SECTION := "equipment_"
const BAG_SIZE := 24

static var _by_outfit := {}

## Miejsce na postaci -> id przedmiotu. Puste miejsca nie mają wpisu.
var worn := {}
## Kratki plecaka: id przedmiotu albo pusty napis.
var bag: Array[String] = []

var _path := ""
var _outfit := "traveler"


## Ekwipunek postaci wybranej w kreatorze.
static func current() -> Equipment:
	var appearance := CharacterAppearance.load_saved()
	return of(CharacterAppearance.OUTFITS[appearance.values["outfit"]])


static func of(outfit: String) -> Equipment:
	if not _by_outfit.has(outfit):
		_by_outfit[outfit] = load_saved(outfit)
	return _by_outfit[outfit]


## Wczytuje zapis, a bez niego daje zestaw początkowy. Nieznane i powtórzone wpisy pomija.
static func load_saved(outfit := "traveler", path := SAVE_PATH) -> Equipment:
	var result := Equipment.new()
	result._path = path
	result._outfit = outfit
	result.bag.resize(BAG_SIZE)
	var file := ConfigFile.new()
	if file.load(path) != OK or not file.has_section(SECTION + outfit):
		result._fill_with_start()
		return result
	var seen := {}
	var lost: Array[String] = []        # rzeczy, których ta rola już nie nosi, wracają do plecaka
	var saved_worn: Variant = file.get_value(SECTION + outfit, "worn", {})
	if saved_worn is Dictionary:
		for slot: Variant in saved_worn:
			var id: Variant = saved_worn[slot]
			if id is String and Items.exists(id) and Items.slot_of(id) == slot:
				seen[id] = true
				if Items.usable(id, outfit):
					result.worn[slot] = id
				else:
					lost.append(id)
	var saved_bag: Variant = file.get_value(SECTION + outfit, "bag", [])
	if saved_bag is Array:
		for i in mini(saved_bag.size(), BAG_SIZE):
			var id: Variant = saved_bag[i]
			if id is String and Items.exists(id) and not seen.has(id):
				result.bag[i] = id
				seen[id] = true
	for id in lost:
		result.add(id)
	# łowcy sprzed świetlików dostają je raz
	if outfit == "ranger" and not file.get_value(SECTION + outfit, "fireflies", false) and not seen.has("amulet_firefly"):
		if not result.worn.has("amulet"):
			result.worn["amulet"] = "amulet_firefly"
			result._commit()
		elif result.bag.has(""):
			result.add("amulet_firefly")
	return result


func outfit() -> String:
	return _outfit


func can_wear(id: String) -> bool:
	return Items.usable(id, _outfit)


## Zakłada przedmiot z kratki plecaka. To, co było na postaci, trafia do tej samej kratki.
func equip(index: int) -> void:
	var id := bag[index]
	if id.is_empty() or not Items.usable(id, _outfit):
		return
	var slot := Items.slot_of(id)
	bag[index] = worn.get(slot, "")
	worn[slot] = id
	_commit()


## Zdejmuje przedmiot do wskazanej lub pierwszej wolnej kratki. Zwraca jej numer, -1 gdy brak miejsca.
func unequip(slot: String, index := -1) -> int:
	if not worn.has(slot):
		return -1
	if index < 0 or not bag[index].is_empty():
		index = bag.find("")
	if index < 0:
		return -1
	bag[index] = worn[slot]
	worn.erase(slot)
	_commit()
	return index


## Wkłada rzecz do pierwszej wolnej kratki. Zwraca false, gdy plecak jest pełny.
func add(id: String) -> bool:
	var index := bag.find("")
	if index < 0:
		return false
	bag[index] = id
	_commit()
	return true


## Zamienia miejscami dwie kratki plecaka.
func move(from: int, to: int) -> void:
	var id := bag[from]
	bag[from] = bag[to]
	bag[to] = id
	_commit()


## Usuwa przedmiot z kratki plecaka.
func remove(index: int) -> void:
	bag[index] = ""
	_commit()


func total(stat: String) -> int:
	var sum := 0
	for id: String in worn.values():
		sum += int(Items.data(id)["stats"].get(stat, 0))
	return sum


func _fill_with_start() -> void:
	worn = Items.STARTING[_outfit].duplicate()


func _commit() -> void:
	var file := ConfigFile.new()
	file.load(_path)   # zapisy pozostałych postaci zostają
	file.set_value(SECTION + _outfit, "worn", worn)
	file.set_value(SECTION + _outfit, "bag", bag)
	file.set_value(SECTION + _outfit, "fireflies", true)
	var error := file.save(_path)
	if error != OK:
		push_error("Nie udało się zapisać ekwipunku (błąd %d)." % error)
	changed.emit()
