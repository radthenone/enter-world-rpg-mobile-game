class_name Adventure
extends RefCounted
## Złoto, najedzenie, wypoczynek, wynajęte pokoje, przepustki do zamków i zlecenia gildii. Każda zmiana zapisuje się na urządzeniu.

signal changed

const SAVE_PATH := "user://adventure.cfg"
const SECTION := "adventure"
const START_GOLD := 60
const NIGHT_PRICE := 15
const ENTRY_PRICE := 12
const PASS_PRICE := 45
const FED_SPEED := 1.12
const RESTED_COOLDOWN := 0.8
const RESTED_TIME := 900.0
const RANKS: Array[String] = ["Nowicjusz", "Czeladnik", "Towarzysz", "Mistrz szlaku"]
## Tyle wykonanych zleceń daje kolejną rangę.
const RANK_STEPS: Array[int] = [0, 3, 8, 16]
## Rodzaje zleceń: tytuł, opis (%s to miasto) i zapłata podstawowa.
const JOBS := {
	"list": ["Pilny list", "Zanieś list do karczmarza lub mistrza gildii: %s.", 14],
	"straz": ["Rozkaz dla straży", "Porozmawiaj ze strażnikiem w mieście: %s.", 12],
	"wiesci": ["Wieści z ulic", "Porozmawiaj z trzema mieszkańcami w mieście: %s.", 18],
}
const NEWS_NEEDED := 3
const CHAMBER_PRICE := 40

static var _current: Adventure

var gold := START_GOLD
## Pozostały czas gry w sekundach.
var fed := 0.0
var rested := 0.0
## Karczma -> opłacone noce.
var rooms := {}
var member := false
var done_jobs := 0
## Zlecenie: kind, to, from, pay, progress. Puste, gdy żadnego nie ma.
var job := {}
## Miasta, do których zamków gracz ma stałą przepustkę.
var passes := {}
## Klucze do pomieszczeń: "klucz|budynek".
var keys := {}
## Miasto, w którego zamku trwa opłacona wizyta.
var visit := ""

var _path := ""
var _visited := false


static func current() -> Adventure:
	if _current == null:
		_current = load_saved()
	return _current


## Wczytuje zapis. Brakujące i błędne pola dostają wartości początkowe.
static func load_saved(path := SAVE_PATH) -> Adventure:
	var result := Adventure.new()
	result._path = path
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return result
	for key: String in ["gold", "fed", "rested", "rooms", "member", "done_jobs", "job", "passes", "visit", "keys"]:
		var value: Variant = file.get_value(SECTION, key, result.get(key))
		if typeof(value) == typeof(result.get(key)):
			result.set(key, value)
	result.gold = maxi(result.gold, 0)
	# karczmy nazywały się dawniej tawernami; opłacone noce mają zostać
	for tavern: String in result.rooms.keys():
		if tavern.begins_with("Tawerna"):
			result.rooms[tavern.replace("Tawerna", "Karczma")] = result.rooms[tavern]
			result.rooms.erase(tavern)
	if not result.job.is_empty() and not ((JOBS.has(result.job.get("kind"))
			or Missions.is_mission(result.job) and result.job.get("need") is int) and result.job.get("to") is String
			and result.job.get("pay") is int and result.job.get("progress") is int):
		result.job = {}
	return result


func save() -> void:
	var file := ConfigFile.new()
	for key: String in ["gold", "fed", "rested", "rooms", "member", "done_jobs", "job", "passes", "visit", "keys"]:
		file.set_value(SECTION, key, get(key))
	var error := file.save(_path)
	if error != OK:
		push_error("Nie udało się zapisać przygody (błąd %d)." % error)
	changed.emit()


func tick(delta: float) -> void:
	fed = maxf(fed - delta, 0.0)
	rested = maxf(rested - delta, 0.0)


func speed_factor() -> float:
	return FED_SPEED if fed > 0.0 else 1.0


func cooldown_factor() -> float:
	return RESTED_COOLDOWN if rested > 0.0 else 1.0


func pay(price: int) -> bool:
	if gold < price:
		return false
	gold -= price
	return true


## Złoto z łupów i nagród.
func earn(amount: int) -> void:
	gold += amount
	save()


## Umiejętność kupca należy do rozwoju postaci (scripts/rpg/hero.gd).
static func is_merchant() -> bool:
	return Hero.current().has_ability("kupiec")


func may_enter(town: String) -> bool:
	return visit == town or passes.has(town) or is_merchant()


## Wpuszcza do zamku na jedną wizytę albo na stałe.
func admit(town: String, forever: bool) -> void:
	if forever:
		passes[town] = true
	else:
		visit = town
		_visited = false
	save()


func entered_castle(town: String) -> void:
	_visited = _visited or visit == town


## Opłacona wizyta kończy się dopiero po wejściu na dziedziniec i odejściu od bramy.
func left_castle(town: String) -> void:
	if _visited and visit == town:
		visit = ""
		_visited = false
		save()


func eat(price: int, minutes: int) -> bool:
	if not pay(price):
		return false
	fed = maxf(fed, minutes * 60.0)
	save()
	return true


func rent(tavern: String) -> bool:
	if not pay(NIGHT_PRICE):
		return false
	rooms[tavern] = nights(tavern) + 1
	save()
	return true


func nights(tavern: String) -> int:
	return int(rooms.get(tavern, 0))


## Noc w wynajętym pokoju.
func sleep(tavern: String) -> bool:
	if nights(tavern) < 1:
		return false
	rooms[tavern] = nights(tavern) - 1
	if rooms[tavern] == 0:
		rooms.erase(tavern)
	rested = RESTED_TIME
	save()
	return true


## Czy zamek w drzwiach puści: pokój za opłacony nocleg, archiwum od drugiej rangi, reszta tylko z kluczem.
func opens(lock: String, building: String) -> bool:
	match lock:
		"":
			return true
		"pokoj":
			return nights(building) > 0
		"archiwum":
			return member and rank() >= 1
	return keys.has(lock + "|" + building)


func give_key(lock: String, building: String) -> void:
	keys[lock + "|" + building] = true
	save()


func rank() -> int:
	var result := 0
	for i in RANK_STEPS.size():
		if done_jobs >= RANK_STEPS[i]:
			result = i
	return result


## Trzy zlecenia na tablicy. Do czasu wykonania następnego są zawsze takie same.
func offers(town: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var targets := Routes.towns_with_host().filter(func(name_: String) -> bool: return name_ != town)
	var random := RandomNumberGenerator.new()
	random.seed = hash(town) + done_jobs * 7919
	for kind: String in JOBS:
		if targets.is_empty():
			break
		var to: String = targets[random.randi() % targets.size()]
		targets.erase(to)
		var reward := int(JOBS[kind][2]) + int(Routes.distance(town, to) * 0.2)
		result.append({"kind": kind, "to": to, "from": town, "pay": reward + reward * rank() / 5, "progress": 0})
	return result


func take(offer: Dictionary) -> void:
	job = offer.duplicate()
	save()
	Roster.current().summon()


func drop() -> void:
	job = {}
	save()
	Roster.current().dismiss()


## Oddanie wyprawy mistrzowi gildii. Pusty napis, gdy nie ma czego oddać.
func hand_in() -> String:
	return _finish() if Missions.is_ready(job) else ""


static func title(what: Dictionary) -> String:
	return Missions.title(what) if Missions.is_mission(what) else String(JOBS[what["kind"]][0])


static func describe(what: Dictionary) -> String:
	if Missions.is_mission(what):
		return Missions.describe(what)
	return String(JOBS[what["kind"]][1]) % what["to"]


## Rozmowa z kimś w mieście. Zwraca kwestię związaną ze zleceniem albo pusty napis.
func heard(look: String) -> String:
	if job.is_empty() or job["to"] != Travel.town:
		return ""
	match job["kind"]:
		"straz":
			if look == "straznik":
				var extra := ""
				if Routes.has_castle(Travel.town) and not passes.has(Travel.town):
					passes[Travel.town] = true
					extra = " Masz też stałą przepustkę do zamku."
				return "Rozkaz z gildii? Dobrze, że jesteś. " + _finish() + extra
		"list":
			if look in ["karczmarz", "mistrz"]:
				return "List do mnie? Nareszcie! " + _finish()
		"wiesci":
			if look not in ["straznik", "karczmarz", "mistrz"]:
				job["progress"] = int(job["progress"]) + 1
				if job["progress"] >= NEWS_NEEDED:
					return "To już wszystko, co wiem. " + _finish()
				save()
				return "Słyszałem to i owo… (wieści %d z %d)" % [job["progress"], NEWS_NEEDED]
	return ""


func _finish() -> String:
	var reward: int = job["pay"]
	var before := rank()
	gold += reward
	done_jobs += 1
	Combat.award_xp(int(reward * Missions.XP_PER_GOLD))
	job = {}
	save()
	var team := Roster.current()
	var goodbye := " %s: do zobaczenia przy następnym zleceniu!" % team.names() if not team.present().is_empty() else ""
	team.dismiss()
	var text := "Zlecenie wykonane: +%d złota." % reward
	if rank() > before:
		text += " Nowa ranga w gildii: %s!" % RANKS[rank()]
	return text + goodbye
