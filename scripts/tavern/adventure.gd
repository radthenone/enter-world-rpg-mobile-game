class_name Adventure
extends RefCounted
## Złoto, najedzenie, wypoczynek, wynajęte pokoje, przepustki do zamków i zlecenia gildii. Każda zmiana zapisuje się na urządzeniu.

signal changed
## Ważna wiadomość o misji, pokazuje ją HUD.
signal news(text: String)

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
## Tyle kartek naraz można mieć w ręku, licząc zgłoszone zlecenia.
const MAX_JOBS := 3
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
## Wzięte kartki i zgłoszone zlecenia (opis pól: Missions).
var jobs: Array = []
## Kartki zdjęte z tablic: id -> czas zdjęcia (sekundy).
var taken := {}
## Miasta, do których zamków gracz ma stałą przepustkę.
var passes := {}
## Klucze do pomieszczeń: "klucz|budynek".
var keys := {}
## Miasto, w którego zamku trwa opłacona wizyta.
var visit := ""
## Misje od mieszkańców (opis pól: Errands).
var errands: Array = []
## Kto już dostał pomoc: id zleceniodawcy -> czas (sekundy).
var errands_done := {}
## Misja albo zlecenie, do którego prowadzi strzałka na mapce.
var tracked := ""
## Rzeczy kupione u kupców: id -> czas zakupu (sekundy). Znikają z półki.
var bought := {}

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
	for key: String in ["gold", "fed", "rested", "rooms", "member", "done_jobs", "jobs", "taken", "passes", "visit", "keys", "errands", "errands_done", "tracked", "bought"]:
		var value: Variant = file.get_value(SECTION, key, result.get(key))
		if typeof(value) == typeof(result.get(key)):
			result.set(key, value)
	result.gold = maxi(result.gold, 0)
	# karczmy nazywały się dawniej tawernami; opłacone noce mają zostać
	for tavern: String in result.rooms.keys():
		if tavern.begins_with("Tawerna"):
			result.rooms[tavern.replace("Tawerna", "Karczma")] = result.rooms[tavern]
			result.rooms.erase(tavern)
	# dawny zapis znał tylko jedno zlecenie
	var saved := result.jobs + [file.get_value(SECTION, "job", {})]
	result.jobs = saved.map(Missions.restore).filter(func(job: Dictionary) -> bool: return not job.is_empty()).slice(0, MAX_JOBS)
	result.errands = result.errands.filter(Errands.restore)
	var now := int(Time.get_unix_time_from_system())
	for old: Dictionary in [result.errands_done, result.bought]:
		for id: String in old.keys():
			if absi(now - int(old[id])) > Shops.TURN * 2:
				old.erase(id)
	return result


func save() -> void:
	var file := ConfigFile.new()
	for key: String in ["gold", "fed", "rested", "rooms", "member", "done_jobs", "jobs", "taken", "passes", "visit", "keys", "errands", "errands_done", "tracked", "bought"]:
		file.set_value(SECTION, key, get(key))
	var error := file.save(_path)
	if error != OK:
		push_error("Nie udało się zapisać przygody (błąd %d)." % error)
	QuestMarks.refresh()
	changed.emit()


## Śledzona misja, a gdy jej już nie ma, ostatnio przyjęta. Pusty napis: nie ma żadnej.
func tracked_quest() -> String:
	var ids := jobs.map(func(job: Dictionary) -> String: return job["id"]) + errands.map(func(errand: Dictionary) -> String: return errand["id"])
	return tracked if tracked in ids else "" if ids.is_empty() else ids[-1]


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
	return visit == town or passes.has(town) or is_merchant() or Errands.opens_castle(town)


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


## Zdejmuje kartkę z tablicy. Zlecenie rusza dopiero po zgłoszeniu w okienku.
func take(notice: Dictionary) -> bool:
	if jobs.size() >= MAX_JOBS or int(notice["grade"]) > Missions.my_grade():
		return false
	var now := int(Time.get_unix_time_from_system())
	for id: String in taken.keys():
		if absi(now - int(taken[id])) > NoticeBoard.LIFE:
			taken.erase(id)
	taken[notice["id"]] = now
	jobs.append(notice.duplicate())
	tracked = notice["id"]
	save()
	return true


## Okienko przyjmuje kartkę: od teraz liczy się postęp, a drużyna rusza do gracza.
func register(job: Dictionary) -> void:
	job["signed"] = true
	tracked = job["id"]
	save()
	Roster.current().summon()


## Kartka wraca na tablicę, a zgłoszone zlecenie przepada.
func drop(job: Dictionary) -> void:
	jobs.erase(job)
	taken.erase(job["id"])
	save()
	_send_home()


## Zapłata w okienku za wykonane zlecenie.
func hand_in(job: Dictionary) -> String:
	if not Missions.is_ready(job):
		return ""
	var food: String = Missions.KINDS[job["kind"]].get("food", "")
	if food != "":
		Survival.current().food[food] = Survival.current().amount(food) - int(job["need"])
		Survival.current().save()
	return _finish(job)


## Rozmowa z kimś w mieście. Zwraca kwestię związaną ze zleceniem albo pusty napis.
func heard(look: String) -> String:
	for job: Dictionary in jobs:
		if not job["signed"] or job["to"] != Travel.town:
			continue
		match job["kind"]:
			"straz":
				if look == "straznik":
					var extra := ""
					if Routes.has_castle(Travel.town) and not passes.has(Travel.town):
						passes[Travel.town] = true
						extra = " Masz też stałą przepustkę do zamku."
					return "Rozkaz z gildii? Dobrze, że jesteś. " + _finish(job) + extra
			"list":
				if look in ["karczmarz", "mistrz"]:
					return "List do mnie? Nareszcie! " + _finish(job)
			"wiesci":
				if look not in ["straznik", "karczmarz", "mistrz"]:
					job["progress"] = int(job["progress"]) + 1
					if job["progress"] >= int(job["need"]):
						return "To już wszystko, co wiem. " + _finish(job)
					save()
					return "Słyszałem to i owo… (wieści %d z %d)" % [job["progress"], job["need"]]
	return ""


func _finish(job: Dictionary) -> String:
	var reward: int = job["pay"]
	var before := rank()
	gold += reward
	done_jobs += 1
	Combat.award_xp(int(reward * Missions.XP_PER_GOLD))
	jobs.erase(job)
	save()
	var text := "Zlecenie wykonane: +%d złota." % reward
	if rank() > before:
		text += " Nowa ranga w gildii: %s!" % RANKS[rank()]
	return text + _send_home()


## Drużyna rozchodzi się po ostatnim zgłoszonym zleceniu. Zwraca pożegnanie.
func _send_home() -> String:
	if jobs.any(func(job: Dictionary) -> bool: return job["signed"]):
		return ""
	var team := Roster.current()
	var goodbye := " %s: do zobaczenia przy następnym zleceniu!" % team.names() if not team.present().is_empty() else ""
	team.dismiss()
	return goodbye
