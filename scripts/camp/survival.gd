class_name Survival
extends RefCounted
## Głód i prowiant. Bohater i towarzysze jedzą z jednego worka. Zapisuje się na urządzeniu.

signal changed

const SAVE_PATH := "user://survival.cfg"
const SECTION := "survival"
## Pełna sytość wystarcza na tyle sekund wędrówki.
const FULL_TIME := 1500.0
const HUNGRY := 25.0
## Towarzysz sam sięga po jedzenie, gdy ma mniej.
const SNACK_AT := 40.0
const MAX_EACH := 20
## Jedzenie: nazwa, cena w karczmie (0 = nie do kupienia), ile syci.
const FOODS := {
	"chleb": ["Bochenek chleba", 2, 22],
	"mieso": ["Suszone mięso", 4, 30],
	"warzywa": ["Warzywa i zioła", 2, 12],
}
const STEW := 65
const STEW_MINUTES := 8

static var _current: Survival
static var _listening := false

var satiety := 85.0
var food := {"chleb": 2, "mieso": 1, "warzywa": 1}

var _path := ""


static func current() -> Survival:
	if _current == null:
		_current = load_saved()
	return _current


static func load_saved(path := SAVE_PATH) -> Survival:
	var result := Survival.new()
	result._path = path
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return result
	result.satiety = clampf(float(file.get_value(SECTION, "satiety", result.satiety)), 0.0, 100.0)
	var saved: Variant = file.get_value(SECTION, "food", {})
	if saved is Dictionary:
		for kind: String in FOODS:
			result.food[kind] = clampi(int(saved.get(kind, 0)), 0, MAX_EACH)
	return result


## Upolowane zwierzę daje czasem mięso, a przy potworach w lesie i na polu trafiają się zioła.
static func listen() -> void:
	if _listening:
		return
	_listening = true
	Combat.bus().monster_killed.connect(func(monster: Monster) -> void:
		var found := ""
		if "bestia" in Monsters.ALL[monster.kind]["tags"] and randf() < 0.4:
			found = "mieso"
		elif monster.zone in ["las", "pole"] and randf() < 0.25:
			found = "warzywa"
		if found != "" and current().add(found):
			Fx.number(monster, monster.global_position + Vector2(0, -20), "+ " + String(FOODS[found][0]).to_lower(), Color("dcb93f"), 17))


func save() -> void:
	var file := ConfigFile.new()
	file.set_value(SECTION, "satiety", satiety)
	file.set_value(SECTION, "food", food)
	var error := file.save(_path)
	if error != OK:
		push_error("Nie udało się zapisać prowiantu (błąd %d)." % error)
	changed.emit()


func amount(kind: String) -> int:
	return int(food.get(kind, 0))


## Upływ czasu w drodze. Zwraca imiona tych, którzy właśnie coś zjedli.
func tick(delta: float) -> Array[String]:
	var loss := delta * 100.0 / FULL_TIME
	satiety = maxf(satiety - loss, 0.0)
	var ate: Array[String] = []
	for someone in Roster.current().present():
		someone.satiety = maxf(someone.satiety - loss, 0.0)
		if someone.satiety < SNACK_AT:
			for kind: String in ["chleb", "mieso"]:
				if amount(kind) > 0:
					food[kind] = amount(kind) - 1
					someone.satiety = minf(someone.satiety + int(FOODS[kind][2]), 100.0)
					ate.append(someone.name)
					break
	if not ate.is_empty():
		save()
	return ate


## Głodny chodzi wolniej.
func speed_factor() -> float:
	if satiety <= 0.0:
		return 0.8
	return 0.92 if satiety < HUNGRY else 1.0


func fill(points: float) -> void:
	satiety = minf(satiety + points, 100.0)
	save()


func eat(kind: String) -> bool:
	if amount(kind) < 1:
		return false
	food[kind] = amount(kind) - 1
	fill(FOODS[kind][2])
	return true


func add(kind: String, count := 1) -> bool:
	if amount(kind) >= MAX_EACH:
		return false
	food[kind] = mini(amount(kind) + count, MAX_EACH)
	save()
	return true


func buy(kind: String) -> bool:
	if amount(kind) >= MAX_EACH or not Adventure.current().pay(FOODS[kind][1]):
		return false
	Adventure.current().save()
	return add(kind)


## Tyle porcji mięsa i tyle warzyw trzeba na gulasz dla wszystkich.
func stew_needs() -> int:
	return ceili((1 + Roster.current().present().size()) / 2.0)


func can_cook() -> bool:
	return amount("mieso") >= stew_needs() and amount("warzywa") >= stew_needs()


## Gulasz z kociołka je cała drużyna.
func cook() -> bool:
	if not can_cook():
		return false
	var needs := stew_needs()
	food["mieso"] = amount("mieso") - needs
	food["warzywa"] = amount("warzywa") - needs
	for someone in Roster.current().present():
		someone.satiety = minf(someone.satiety + STEW, 100.0)
	Adventure.current().eat(0, STEW_MINUTES)
	fill(STEW)
	Roster.current().save()
	return true
