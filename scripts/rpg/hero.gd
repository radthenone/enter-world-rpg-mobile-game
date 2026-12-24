class_name Hero
extends RefCounted
## Postęp gracza: poziom, umiejętności bierne i ustawienie skilli. Każda rola z kreatora ma własny zapis.

signal changed

const SAVE_PATH := "user://hero.cfg"

## Umiejętności bierne za punkty: nazwa, opis i najwyższy stopień.
const ABILITIES := {
	"sila": {"name": "Siła", "about": "+6% obrażeń za stopień", "max": 5},
	"hart": {"name": "Hart ducha", "about": "+8% życia za stopień", "max": 5},
	"pancerz": {"name": "Gruba skóra", "about": "+10% pancerza za stopień", "max": 5},
	"medytacja": {"name": "Medytacja", "about": "+10% many i szybszy jej powrót", "max": 5},
	"zwinnosc": {"name": "Zwinność", "about": "+3% szybkości biegu za stopień", "max": 5},
	"zielarz": {"name": "Zielarz", "about": "Rany goją się szybciej", "max": 5},
	"skarby": {"name": "Łowca skarbów", "about": "+15% złota z potworów za stopień", "max": 5},
	"kupiec": {"name": "Kupiec", "about": "Straż wpuszcza Cię do zamków za darmo", "max": 1},
}

static var _by_class := {}
static var _class := ""

var progress: Progress
## Umiejętność -> stopień.
var abilities := {}
## Skille na ośmiu kratkach; pusty napis to wolna kratka.
var slots: Array[String] = []
## Część życia i many zachowana między scenami.
var life_part := 1.0
var mana_part := 1.0


static func current() -> Hero:
	if _class.is_empty():
		_class = CharacterAppearance.OUTFITS[CharacterAppearance.load_saved().values["outfit"]]
	if not _by_class.has(_class):
		_by_class[_class] = _load(_class)
	return _by_class[_class]


## Po zmianie roli w kreatorze następne current() wczyta właściwą postać.
static func forget_role() -> void:
	_class = ""


static func _load(class_id: String) -> Hero:
	var hero := Hero.new()
	var file := ConfigFile.new()
	file.load(SAVE_PATH)
	hero.progress = Progress.new(class_id, int(file.get_value(class_id, "level", 1)), int(file.get_value(class_id, "xp", 0)))
	var saved: Variant = file.get_value(class_id, "abilities", {})
	if saved is Dictionary:
		for id: Variant in saved:
			if ABILITIES.has(id):
				hero.abilities[id] = clampi(int(saved[id]), 0, ABILITIES[id]["max"])
	hero.slots.resize(8)
	var order: Variant = file.get_value(class_id, "slots", [])
	for i in 8:
		var id: String = Classes.skills(class_id)[i]
		if order is Array and order.size() == 8 and str(order[i]) in Classes.skills(class_id) and not str(order[i]) in hero.slots:
			id = str(order[i])
		hero.slots[i] = id
	# uszkodzony układ z powtórzeniem wraca do domyślnego
	for id: String in Classes.skills(class_id):
		if not id in hero.slots:
			hero.slots.assign(Classes.skills(class_id))
			break
	hero.progress.leveled.connect(func(_level: int) -> void: hero.commit())
	return hero


## Zapisuje postęp i powiadamia interfejs.
func commit() -> void:
	save()
	changed.emit()


func save() -> void:
	var file := ConfigFile.new()
	file.load(SAVE_PATH)   # zapisy pozostałych ról zostają
	var section := progress.class_id
	file.set_value(section, "level", progress.level)
	file.set_value(section, "xp", progress.xp)
	file.set_value(section, "abilities", abilities)
	file.set_value(section, "slots", slots)
	var error := file.save(SAVE_PATH)
	if error != OK:
		push_error("Nie udało się zapisać postępu (błąd %d)." % error)


func rank(id: String) -> int:
	return abilities.get(id, 0)


func has_ability(id: String) -> bool:
	return rank(id) > 0


## Jeden punkt za każdy poziom od drugiego.
func free_points() -> int:
	var spent := 0
	for id: String in abilities:
		spent += int(abilities[id])
	return progress.level - 1 - spent


func learn(id: String) -> bool:
	if free_points() <= 0 or rank(id) >= int(ABILITIES[id]["max"]):
		return false
	abilities[id] = rank(id) + 1
	commit()
	return true


func swap_slots(a: int, b: int) -> void:
	var id := slots[a]
	slots[a] = slots[b]
	slots[b] = id
	commit()


func is_unlocked(skill_id: String) -> bool:
	return skill_id in Classes.unlocked(progress.class_id, progress.level)


## Pełne statystyki gracza: klasa, ekwipunek i umiejętności.
func stats() -> Dictionary:
	var result := Classes.stats(progress.class_id, progress.level)
	var gear := Equipment.current()
	for stat: String in result:
		result[stat] += gear.total(stat)
	result["damage"] = roundi(result["damage"] * (1.0 + 0.06 * rank("sila")))
	result["life"] = roundi(result["life"] * (1.0 + 0.08 * rank("hart")))
	result["armor"] = roundi(result["armor"] * (1.0 + 0.1 * rank("pancerz")))
	result["mana"] = roundi(result["mana"] * (1.0 + 0.1 * rank("medytacja")))
	return result
