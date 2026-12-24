class_name Roster
extends RefCounted
## Wszyscy zwerbowani towarzysze i drużyna, która idzie na misję. Zapisuje się na urządzeniu.
##
## Drużyna schodzi się po wzięciu misji z gildii i rozchodzi po jej oddaniu.
## Kto nie jest w drużynie, siedzi w karczmie i nie traci poziomów.

signal changed
## Drużyna właśnie doszła do gracza.
signal arrived

const SAVE_PATH := "user://party.cfg"
const SECTION := "party"
const TEAM_SIZE := 3
const MAX_KNOWN := 12
const ARRIVE_TIME := 20.0

enum { APART, COMING, TOGETHER }

static var _current: Roster

var known: Array[Companion] = []
var team: Array[String] = []
var state := APART
var arrive_left := 0.0
## Ilu już zwerbowano; dzięki temu w karczmach pojawiają się nowe osoby.
var hired := 0

var _path := ""


static func current() -> Roster:
	if _current == null:
		_current = load_saved()
		Combat.share_xp = _current.share_xp
	return _current


static func load_saved(path := SAVE_PATH) -> Roster:
	var result := Roster.new()
	result._path = path
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return result
	var saved: Variant = file.get_value(SECTION, "known", [])
	if saved is Array:
		for data: Variant in saved:
			var someone := Companion.restore(data) if data is Dictionary else null
			if someone != null and result.find(someone.id) == null:
				result._add(someone)
	for id: Variant in file.get_value(SECTION, "team", []):
		if id is String and result.find(id) != null and not result.team.has(id) and result.team.size() < TEAM_SIZE:
			result.team.append(id)
	result.hired = int(file.get_value(SECTION, "hired", 0))
	result.state = clampi(int(file.get_value(SECTION, "state", APART)), APART, TOGETHER)
	if result.state == COMING:
		result.arrive_left = ARRIVE_TIME
	return result


func save() -> void:
	var list: Array = []
	for someone in known:
		list.append(someone.to_dict())
	var file := ConfigFile.new()
	file.set_value(SECTION, "known", list)
	file.set_value(SECTION, "team", team)
	file.set_value(SECTION, "hired", hired)
	file.set_value(SECTION, "state", state)
	var error := file.save(_path)
	if error != OK:
		push_error("Nie udało się zapisać drużyny (błąd %d)." % error)


func find(id: String) -> Companion:
	for someone in known:
		if someone.id == id:
			return someone
	return null


## Wybrani na misje, niezależnie od tego, czy już przyszli.
func chosen() -> Array[Companion]:
	var result: Array[Companion] = []
	for id in team:
		result.append(find(id))
	return result


## Ci, którzy naprawdę idą teraz z graczem.
func present() -> Array[Companion]:
	var nobody: Array[Companion] = []
	return chosen() if state == TOGETHER else nobody


func resting() -> Array[Companion]:
	return known.filter(func(someone: Companion) -> bool: return not team.has(someone.id))


func waiting_for_team() -> bool:
	return state == COMING and not team.is_empty()


func names() -> String:
	var list := PackedStringArray()
	for someone in chosen():
		list.append(someone.name)
	return ", ".join(list)


## Chętni w danej karczmie: zawsze ci sami, dopóki kogoś się nie zwerbuje.
func offers(tavern: String, hero_level: int) -> Array[Companion]:
	var result: Array[Companion] = []
	for i in 3:
		var seed_ := hash("%s/%d/%d" % [tavern, i, hired])
		var someone := Companion.create(seed_, clampi(hero_level - 1 + absi(seed_) % 3, 1, 99))
		if find(someone.id) != null:
			continue
		# w drużynie i przy stole nie ma dwóch osób o tym samym imieniu
		var taken := (known + result).map(func(other: Companion) -> String: return other.name)
		while taken.has(someone.name):
			someone.name = Companion.NAMES[(Companion.NAMES.find(someone.name) + 1) % Companion.NAMES.size()]
		result.append(someone)
	return result


static func price(someone: Companion) -> int:
	return 15 + someone.progress.level * 10


func hire(someone: Companion) -> bool:
	if known.size() >= MAX_KNOWN or not Adventure.current().pay(price(someone)):
		return false
	Adventure.current().save()
	hired += 1
	_add(someone)
	if team.size() < TEAM_SIZE:
		team.append(someone.id)
	_commit()
	return true


func call_up(id: String) -> bool:
	if team.size() >= TEAM_SIZE or team.has(id):
		return false
	team.append(id)
	_commit()
	return true


## Zostawia w karczmie. Poziomy, punkty i plecak zostają.
func bench(id: String) -> void:
	team.erase(id)
	_commit()


## Misja wzięta: drużyna rusza do gracza.
func summon() -> void:
	if state != TOGETHER:
		state = COMING
		arrive_left = ARRIVE_TIME
	_commit()


## Misja oddana albo porzucona: każdy idzie w swoją stronę.
func dismiss() -> void:
	state = APART
	_commit()


func tick(delta: float) -> void:
	if state != COMING:
		return
	arrive_left -= delta
	if arrive_left <= 0.0:
		state = TOGETHER
		_commit()
		if not team.is_empty():
			arrived.emit()


func _add(someone: Companion) -> void:
	known.append(someone)
	someone.changed.connect(_commit)


func _commit() -> void:
	save()
	changed.emit()



## Doświadczenie dzieli się po równo między gracza i tych, którzy są obok niego. Zwraca część gracza.
func share_xp(amount: int) -> int:
	var here := present()
	var part := maxi(1, roundi(float(amount) / (here.size() + 1)))
	for someone in here:
		someone.progress.gain(part)
	return part
