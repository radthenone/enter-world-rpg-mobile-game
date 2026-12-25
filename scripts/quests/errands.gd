class_name Errands
extends RefCounted
## Misje od mieszkańców: kto coś zleca, przyjmowanie, postęp i nagroda. Treść jest w ErrandBook, przyjęte misje w Adventure.errands.
##
## Zleceniodawca (giver): {role, place, town, room, cell (próg budynku albo miejsce na ulicy), back (dla wnętrz)}. Tworzy go giver().
## Misja: id (kto zlecił), kind (klucz z ErrandBook), giver, level (kategoria gracza przy przyjęciu), need, progress, pay, places (do obejrzenia),
## to (odbiorca przesyłki: {role, place, town, room, cell}), given (przesyłka oddana).

const MAX := 6
## Po wykonaniu misji ta sama osoba odpoczywa tyle sekund, a wolne osoby zmieniają propozycje co OFFER sekund.
const REST := 900
const OFFER := 2400
## Tylu na stu mieszkańców z misjami ma teraz coś do zlecenia (poza tymi, którzy mają zawsze).
const BUSY := 65

## Ostatnio policzone propozycje: klucz -> misja albo pusty słownik.
static var _offers := {}
## Rozmówcy z własnym sklepem lub usługą, którym gracz przed chwilą odmówił: id -> czas (ms).
static var _refused := {}


static func giver(role: String, place: String, town: String, cell: Vector2, room := "") -> Dictionary:
	return {"role": role, "place": place, "town": town, "cell": cell, "room": room}


static func id_of(who: Dictionary) -> String:
	return "%s|%s|%s" % [who["role"], who["place"], Vector2i((who["cell"] as Vector2).round())]


static func active(who: Dictionary) -> Dictionary:
	var id := id_of(who)
	for errand: Dictionary in Adventure.current().errands:
		if errand["id"] == id:
			return errand
	return {}


static func about(errand: Dictionary) -> Dictionary:
	return ErrandBook.ALL[errand["kind"]]


static func restore(saved: Variant) -> bool:
	if not saved is Dictionary or not ErrandBook.ALL.has(saved.get("kind")):
		return false
	for key: String in ["id", "giver", "level", "need", "progress", "pay", "places", "to", "given"]:
		if not saved.has(key):
			return false
	return true


# ---------- propozycje ----------
## Misja, którą ta osoba chce teraz zlecić, albo pusty słownik.
static func offer(who: Dictionary) -> Dictionary:
	var state := Adventure.current()
	var id := id_of(who)
	var now := int(Time.get_unix_time_from_system())
	if absi(now - int(state.errands_done.get(id, 0))) < REST or not active(who).is_empty():
		return {}
	var turn := (now + absi(hash(id)) % OFFER) / OFFER
	var key := "%s/%d/%d/%d" % [id, turn, Missions.my_grade(), state.errands_done.size() * 100 + state.errands.size()]
	if not _offers.has(key):
		if _offers.size() > 300:
			_offers.clear()
		_offers[key] = _invent(who, hash([id, turn, int(state.errands_done.get(id, 0))]))
	return _offers[key]


static func _invent(who: Dictionary, luck: int) -> Dictionary:
	var random := RandomNumberGenerator.new()
	random.seed = luck
	var free := random.randi() % 100 < BUSY
	var kinds := ErrandBook.ALL.keys().filter(func(kind: String) -> bool:
		var book: Dictionary = ErrandBook.ALL[kind]
		# tej samej misji nie dostaje się od dwóch osób naraz
		return who["role"] in book["roles"] and (free or book.get("always", false)) \
				and not Adventure.current().errands.any(func(errand: Dictionary) -> bool: return errand["kind"] == kind))
	while not kinds.is_empty():
		var errand := make(kinds.pop_at(random.randi() % kinds.size()), who, random)
		if not errand.is_empty():
			return errand
	return {}


## Układa misję dla tej osoby. Pusty słownik, gdy w okolicy nie da się jej wykonać.
static func make(kind: String, who: Dictionary, random: RandomNumberGenerator) -> Dictionary:
	var book: Dictionary = ErrandBook.ALL[kind]
	var grade := Missions.my_grade()
	var pay: float = Missions.PAY[grade] * book["pay"] * random.randf_range(0.9, 1.15)
	var errand := {"id": id_of(who), "kind": kind, "giver": who, "level": grade, "need": int(book.get("n", 1)), "progress": 0, "pay": 0,
			"places": [], "to": {}, "given": false}
	match book["kind"]:
		"monster", "zone":
			errand["need"] = int(book["n"]) + (grade if int(book["n"]) > 3 else grade / 3)
			if QuestMarks.hunting(book, who["cell"], 1, 1).is_empty():
				return {}
		"food":
			errand["need"] = mini(int(book["n"]) + grade, Survival.MAX_EACH)
		"visit":
			var places := WorldMap.PLACES.duplicate()
			places.sort_custom(func(a: Array, b: Array) -> bool: return _away(a, who["cell"]) < _away(b, who["cell"]))
			# jedno z trzech najbliższych albo kilka najbliższych po kolei
			var first := random.randi() % 3 if int(book["n"]) == 1 else 0
			for place: Array in places.slice(first, first + int(book["n"])):
				errand["places"].append(place[0])
				pay += _away(place, who["cell"]) * 0.15
		"carry":
			errand["to"] = _receiver(book, who, random)
			if errand["to"].is_empty():
				return {}
			pay += (errand["to"]["cell"] as Vector2).distance_to(who["cell"]) * (0.3 if book.get("back", false) else 0.2)
		"deep":
			errand["need"] = mini(int(book["n"]) + grade, 11)
	errand["pay"] = maxi(8, roundi(pay))
	return errand


static func _away(place: Array, from: Vector2) -> float:
	return (place[1] as Rect2).get_center().distance_to(from)


## Osoba, do której trzeba coś zanieść. Budynki w innych miastach wybiera spośród trzech najbliższych.
static func _receiver(book: Dictionary, who: Dictionary, random: RandomNumberGenerator) -> Dictionary:
	var role: String = book["to"]
	if book["where"] == "tu":
		if who["room"] == "":
			return {}
		var here := Household.of(who["room"], who["place"], Travel.return_position)
		return {} if not here.has(role) else {"role": role, "place": who["place"], "room": here[role]["room"], "cell": who["cell"], "town": who["town"]}
	var options := Household.buildings().filter(func(house: Dictionary) -> bool:
		var near: bool = house["town"] == who["town"]
		return house["kind"] in book["at"] and house["place"] != who["place"] and near == (book["where"] == "miasto") \
				and Household.of(house["room"], house["place"], house["back"]).has(role))
	if options.is_empty():
		return {}
	options.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a["cell"] as Vector2).distance_squared_to(who["cell"]) < (b["cell"] as Vector2).distance_squared_to(who["cell"]))
	var house: Dictionary = options[random.randi() % mini(options.size(), 3)]
	return {"role": role, "place": house["place"], "room": Household.of(house["room"], house["place"], house["back"])[role]["room"], "cell": house["cell"], "town": house["town"]}


# ---------- opisy ----------
static func title(errand: Dictionary) -> String:
	return about(errand)["title"]


static func progress(errand: Dictionary) -> int:
	var book := about(errand)
	return mini(Survival.current().amount(book["what"]) if book["kind"] == "food" else int(errand["progress"]), int(errand["need"]))


## Czy można wrócić po nagrodę.
static func is_ready(errand: Dictionary) -> bool:
	return errand["given"] if about(errand)["kind"] == "carry" else progress(errand) >= int(errand["need"])


## Miejsce zleceniodawcy słowami.
static func home(errand: Dictionary) -> String:
	var who: Dictionary = errand["giver"]
	return "%s, %s" % [IndoorLines.title(who["role"]), _spot(who["place"], who["town"])]


static func _spot(place: String, town: String) -> String:
	return place if town == "" or place.contains(town) else "%s (%s)" % [place, town]


static func _target(errand: Dictionary) -> String:
	var to: Dictionary = errand["to"]
	if to["place"] == errand["giver"]["place"]:
		return "%s, %s w tym samym budynku" % [IndoorLines.title(to["role"]), to["room"]]
	return "%s, %s, %s" % [IndoorLines.title(to["role"]), _spot(to["place"], to["town"]), to["room"]]


static func goal(errand: Dictionary) -> String:
	if is_ready(errand):
		return "Gotowe. Wróć po nagrodę: %s." % home(errand)
	var book := about(errand)
	match book["kind"]:
		"monster":
			return "Pokonaj: %s, %d z %d. Miejsca są na mapie." % [Monsters.ALL[book["what"]]["name"].to_lower(), progress(errand), errand["need"]]
		"zone":
			return "Potwory %s: %d z %d." % [{"las": "w lasach", "pole": "na polach", "cmentarz": "na cmentarzach"}[book["what"]], progress(errand), errand["need"]]
		"food":
			return "Przynieś: %s, %d z %d. Kupisz je w karczmie i na targu, trafiają się też po walce." % [String(Survival.FOODS[book["what"]][0]).to_lower(), progress(errand), errand["need"]]
		"carry":
			return "Zanieś przesyłkę: %s.%s" % [_target(errand), " Potem wróć z odpowiedzią." if book.get("back", false) else ""]
		"visit":
			return "Zobacz na własne oczy: %s. %d z %d." % [", ".join(PackedStringArray(errand["places"])), errand["need"] - errand["places"].size(), errand["need"]]
		"deep":
			return "Zejdź na %d. poziom dowolnego lochu. Najgłębiej: %d." % [errand["need"], progress(errand)]
	return "Pokonaj władcę dowolnego lochu: %d z %d." % [progress(errand), errand["need"]]


## Krótki wiersz na ekran gry.
static func short(errand: Dictionary) -> String:
	if is_ready(errand):
		return "%s: gotowe, wróć do: %s" % [title(errand), errand["giver"]["place"]]
	match about(errand)["kind"]:
		"carry":
			return "%s: %s" % [title(errand), errand["to"]["place"]]
	return "%s: %d z %d" % [title(errand), progress(errand), errand["need"]]


static func _words(errand: Dictionary, text: String) -> String:
	return text.format({"gdzie": ", ".join(PackedStringArray(errand["places"])) if not errand["places"].is_empty() else _target(errand) if not errand["to"].is_empty() else "",
			"ile": errand["need"]})


static func reward(errand: Dictionary) -> String:
	var gift: int = about(errand).get("gift", 0)
	return "%d zł%s" % [errand["pay"], " i %s rzecz" % ["", "magiczna", "rzadka"][gift] if gift > 0 else ""]


# ---------- rozmowa ----------
## Znaczek nad głową: „gotowe” (można coś oddać), „zadanie” (nowa misja) albo pusty.
static func sign_for(who: Dictionary) -> String:
	if not _delivery(who).is_empty():
		return "gotowe"
	var mine := active(who)
	if not mine.is_empty():
		return "gotowe" if is_ready(mine) else ""
	return "" if offer(who).is_empty() else "zadanie"


static func _delivery(who: Dictionary) -> Dictionary:
	for errand: Dictionary in Adventure.current().errands:
		if about(errand)["kind"] == "carry" and not errand["given"] and errand["to"]["role"] == who["role"] and errand["to"]["place"] == who["place"]:
			return errand
	return {}


## Rozmowa o misjach. Zwraca false, gdy ta osoba nie ma teraz nic do powiedzenia o misjach.
## other to zwykłe zajęcie rozmówcy (sklep, karczma, pogawędka), a service mówi, że gracz przychodzi zwykle po nie.
static func talk(hud: TalkHud, who: Dictionary, other_label: String, other: Callable, service := false) -> bool:
	var state := Adventure.current()
	var name_ := IndoorLines.title(who["role"])
	var parcel := _delivery(who)
	if not parcel.is_empty():
		parcel["given"] = true
		var hear := _words(parcel, about(parcel)["hear"])
		if about(parcel).get("back", false):
			state.tracked = parcel["id"]
			state.save()
			hud.say(name_, "%s\n(Wróć po nagrodę: %s)" % [hear, home(parcel)])
		else:
			hud.say(name_, "%s\n%s" % [hear, finish(parcel)])
		return true
	var mine := active(who)
	if not mine.is_empty():
		if is_ready(mine):
			var thanks := _words(mine, about(mine)["thanks"])
			hud.say(name_, "%s\n%s" % [thanks, finish(mine)])
			return true
		if service:
			return false
		hud.say(name_, "%s\n%s" % [_words(mine, about(mine)["wait"]), goal(mine)])
		return true
	var errand := offer(who)
	var id := id_of(who)
	if errand.is_empty() or service and Time.get_ticks_msec() - int(_refused.get(id, -999999)) < 60000:
		return false
	var panel := MenuPanel.new()
	panel.title = name_
	panel.note = _words(errand, about(errand)["ask"])
	var full := state.errands.size() >= MAX
	panel.rows = func() -> Array:
		return [
			["Misja: " + title(errand), "%s\nNagroda: %s" % [goal(errand), reward(errand)] + ("\nMasz już %d misji. Dokończ albo porzuć którąś w dzienniku." % MAX if full else ""),
					"Przyjmij", not full, func() -> void:
						panel.close()
						accept(errand)
						hud.say(name_, "Dziękuję. Na mapie masz zaznaczone, dokąd iść.")],
			[other_label, "Misja zaczeka", "Wybierz", true, func() -> void:
				_refused[id] = Time.get_ticks_msec()
				# następne okno otwiera się dopiero, gdy to zniknie i odda pauzę
				panel.tree_exited.connect(other, CONNECT_DEFERRED | CONNECT_ONE_SHOT)
				panel.close()],
		]
	hud.open_panel(panel)
	return true


static func accept(errand: Dictionary) -> void:
	var state := Adventure.current()
	state.errands.append(errand.duplicate(true))
	state.tracked = errand["id"]
	MapView.goal = {}
	state.save()


static func drop(errand: Dictionary) -> void:
	var state := Adventure.current()
	state.errands.erase(errand)
	state.errands_done[errand["id"]] = int(Time.get_unix_time_from_system())
	state.save()


## Wypłaca nagrodę i zwraca jej opis.
static func finish(errand: Dictionary) -> String:
	var state := Adventure.current()
	var book := about(errand)
	if book["kind"] == "food":
		Survival.current().food[book["what"]] = Survival.current().amount(book["what"]) - int(errand["need"])
		Survival.current().save()
	state.gold += int(errand["pay"])
	Combat.award_xp(int(errand["pay"] * Missions.XP_PER_GOLD))
	var text := "Misja wykonana: +%d złota." % errand["pay"]
	if book.has("gift"):
		var gear := Equipment.current()
		var item := Items.roll(Hero.current().progress.level + 1, book["gift"], gear.outfit())
		if gear.add(item):
			text += " Nowa rzecz w plecaku: %s." % Items.data(item)["name"]
		else:
			state.gold += Items.price(item)
			text += " Plecak jest pełny, więc zamiast rzeczy jest jeszcze %d złota." % Items.price(item)
	drop(errand)
	return text


# ---------- postęp ----------
static func killed(kind: String, zone: String) -> void:
	_advance(func(errand: Dictionary, book: Dictionary) -> int:
		return 1 if book["kind"] == "zone" and book["what"] == zone or book["kind"] == "monster" and kind.begins_with(book["what"]) else 0)


static func boss_killed() -> void:
	_advance(func(_errand: Dictionary, book: Dictionary) -> int: return 1 if book["kind"] == "boss" else 0)


static func reached_depth(depth: int) -> void:
	_advance(func(errand: Dictionary, book: Dictionary) -> int: return maxi(depth - int(errand["progress"]), 0) if book["kind"] == "deep" else 0)


## Bohater stoi na tym kafelku: czy to miejsce, które miał zobaczyć.
static func seen(cell: Vector2) -> void:
	for place: Array in WorldMap.PLACES:
		if (place[1] as Rect2).grow(1.0).has_point(cell):
			_advance(func(errand: Dictionary, _book: Dictionary) -> int:
				if not errand["places"].has(place[0]):
					return 0
				errand["places"].erase(place[0])
				return 1)


static func _advance(steps: Callable) -> void:
	var state := Adventure.current()
	var changed := false
	for errand: Dictionary in state.errands:
		var by: int = steps.call(errand, about(errand))
		if by > 0 and int(errand["progress"]) < int(errand["need"]):
			errand["progress"] = mini(int(errand["progress"]) + by, int(errand["need"]))
			changed = true
			if is_ready(errand):
				state.news.emit("%s: gotowe!\nWróć po nagrodę: %s" % [title(errand), home(errand)])
	if changed:
		state.save()


## Czy straż ma wpuścić do zamku, bo gracz niesie tam przesyłkę albo wraca z misją.
static func opens_castle(town: String) -> bool:
	var castle := "Zamek: " + town
	return Adventure.current().errands.any(func(errand: Dictionary) -> bool:
		return errand["giver"]["place"] == castle or not errand["given"] and errand["to"].get("place", "") == castle)
