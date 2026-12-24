class_name Equipment
extends RefCounted
## Rzeczy gracza: założone na postać i schowane w plecaku. Każda zmiana zapisuje się na urządzeniu.

signal changed

const SAVE_PATH := "user://equipment.cfg"
const SECTION := "equipment"
const BAG_SIZE := 24

static var _current: Equipment

## Miejsce na postaci -> id przedmiotu. Puste miejsca nie mają wpisu.
var worn := {}
## Kratki plecaka: id przedmiotu albo pusty napis.
var bag: Array[String] = []

var _path := ""


## Ekwipunek gracza, wspólny dla całej gry.
static func current() -> Equipment:
	if _current == null:
		_current = load_saved()
	return _current


## Wczytuje zapis, a bez niego daje zestaw początkowy. Nieznane i powtórzone wpisy pomija.
static func load_saved(path := SAVE_PATH) -> Equipment:
	var result := Equipment.new()
	result._path = path
	result.bag.resize(BAG_SIZE)
	var file := ConfigFile.new()
	if file.load(path) != OK:
		result._fill_with_start()
		return result
	var seen := {}
	var saved_worn: Variant = file.get_value(SECTION, "worn", {})
	if saved_worn is Dictionary:
		for slot: Variant in saved_worn:
			var id: Variant = saved_worn[slot]
			if id is String and Items.exists(id) and Items.slot_of(id) == slot:
				result.worn[slot] = id
				seen[id] = true
	var saved_bag: Variant = file.get_value(SECTION, "bag", [])
	if saved_bag is Array:
		for i in mini(saved_bag.size(), BAG_SIZE):
			var id: Variant = saved_bag[i]
			if id is String and Items.exists(id) and not seen.has(id):
				result.bag[i] = id
				seen[id] = true
	return result


## Zakłada przedmiot z kratki plecaka. To, co było na postaci, trafia do tej samej kratki.
func equip(index: int) -> void:
	var id := bag[index]
	if id.is_empty():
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


## Wkłada przedmiot do pierwszej wolnej kratki plecaka. Zwraca false, gdy nie ma miejsca.
func add(id: String) -> bool:
	var index := bag.find("")
	if index < 0:
		return false
	bag[index] = id
	_commit()
	return true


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
	worn = Items.STARTING.duplicate()
	var index := 0
	for id: String in Items.ALL:
		if not worn.values().has(id):
			bag[index] = id
			index += 1


func _commit() -> void:
	var file := ConfigFile.new()
	file.set_value(SECTION, "worn", worn)
	file.set_value(SECTION, "bag", bag)
	var error := file.save(_path)
	if error != OK:
		push_error("Nie udało się zapisać ekwipunku (błąd %d)." % error)
	changed.emit()
