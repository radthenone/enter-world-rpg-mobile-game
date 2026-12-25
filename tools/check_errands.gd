extends SceneTree
## Sprawdza misje mieszkańców i kupców bez rysowania: czy każdą misję ma kto zlecić, czy da się ją wykonać, zaznaczyć na mapie,
## oddać i zapisać, oraz czy do straganów i drzwi da się dojść, a towar i ceny mają sens.
## Uruchamianie: godot --headless --path . -s tools/check_errands.gd (działa na osobnym zapisie, postępu gracza nie rusza)

const SAVE := "user://check_errands.cfg"
const HOMES := 10

var _bad := 0


func _initialize() -> void:
	WorldMap.build()
	DirAccess.remove_absolute(SAVE)
	var state := Adventure.load_saved(SAVE)
	Adventure._current = state
	var gear := Equipment.new()
	gear._path = "user://check_errands_gear.cfg"
	gear.bag.resize(Equipment.BAG_SIZE)
	var outfit := Equipment.current().outfit()
	gear._outfit = outfit
	Equipment._by_outfit[outfit] = gear
	var food := Survival.current()
	Survival._current = Survival.new()
	Survival.current()._path = "user://check_errands_food.cfg"
	var progress := Hero.current().progress
	var before := [progress.level, progress.xp]
	var share := Combat.share_xp
	Combat.share_xp = func(_amount: int) -> int: return 0
	var givers := _givers()
	var tried := _errands(state, givers)
	_shops()
	_ways()
	progress.level = before[0]
	progress.xp = before[1]
	Combat.share_xp = share
	Survival._current = food
	for path: String in [SAVE, "user://check_errands_gear.cfg", "user://check_errands_food.cfg"]:
		DirAccess.remove_absolute(path)
	print("Zleceniodawcy: %d, rodzaje misji: %d, sprawdzone misje: %d, stragany: %d, problemy: %d" % [givers.size(), ErrandBook.ALL.size(), tried, Shops.stalls().size(), _bad])
	quit(1 if _bad else 0)


## Wszyscy, którzy mogą coś zlecić. Z każdej miejscowości bierzemy do HOMES zwykłych domów, żeby wioski były sprawdzone w całości.
func _givers() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var homes := {}
	for house in Household.buildings():
		if house["kind"] == "dom":
			homes[house["town"]] = homes.get(house["town"], 0) + 1
			if homes[house["town"]] > HOMES:
				continue
		for role: String in Household.of(house["room"], house["place"], house["back"]):
			var who := Errands.giver(role, house["place"], house["town"], house["cell"], house["room"])
			who["back"] = house["back"]
			result.append(who)
	for stall in Shops.stalls():
		result.append(Errands.giver("kupiec_" + stall["kind"], stall["town"], stall["town"], stall["cell"]))
	for gate: Array in WorldMap.GATES:
		var town := Routes.town_at(Vector2(gate[0], gate[1]), 1.0)
		if not town.is_empty() and not Routes.is_castle_gate(Vector2(gate[0], gate[1])):
			result.append(Errands.giver("straz_bramy", town[0], town[0], Vector2(gate[0], gate[1])))
	return result


func _errands(state: Adventure, givers: Array[Dictionary]) -> int:
	var random := RandomNumberGenerator.new()
	var tried := 0
	var offers := {}
	for kind: String in ErrandBook.ALL:
		var book: Dictionary = ErrandBook.ALL[kind]
		for role: String in book["roles"]:
			_expect(IndoorLines.ROLES.has(role), "%s: nieznana rola %s" % [kind, role])
		var made := 0
		for who in givers:
			if who["role"] not in book["roles"]:
				continue
			Travel.return_position = who.get("back", Vector2.INF)
			for level: int in [1, 20]:
				Hero.current().progress.level = level
				var errand := Errands.make(kind, who, random)
				if errand.is_empty():
					continue
				made += 1
				if made <= 12:
					_try(state, errand, who)
					tried += 1
		_expect(made > 0, "%s: nikt nie może tego zlecić" % kind)
	Hero.current().progress.level = 1
	for who in givers:
		Travel.return_position = who.get("back", Vector2.INF)
		if not Errands.offer(who).is_empty():
			offers[who["town"]] = offers.get(who["town"], 0) + 1
	for town: Array in WorldMap.TOWNS:
		_expect(offers.get(town[0], 0) >= 1, "%s: nikt nie ma misji" % town[0])
	print("Misje do wzięcia teraz: ", offers)
	return tried


## Przyjmuje misję, wykonuje ją i oddaje.
func _try(state: Adventure, errand: Dictionary, who: Dictionary) -> void:
	var name_: String = errand["kind"]
	var book := Errands.about(errand)
	state.errands.clear()
	Errands.accept(errand)
	var mine: Dictionary = state.errands[0]
	_expect(Adventure.load_saved(SAVE).errands == state.errands, "%s: zapis zgubił misję" % name_)
	for text: String in ["ask", "wait", "thanks", "hear"]:
		_expect(not Errands._words(mine, book.get(text, "")).contains("{"), "%s: niepodmieniony tekst %s" % [name_, text])
	_expect(book["thanks"] != "" or book["kind"] == "carry" and not book.get("back", false), "%s: brak podziękowania" % name_)
	_expect(not QuestMarks.all(Vector2(11, 11)).is_empty(), "%s: brak znacznika (%s)" % [name_, who["place"]])
	_expect(not Errands.is_ready(mine), "%s: gotowa od razu" % name_)
	match book["kind"]:
		"monster", "zone":
			for i in int(mine["need"]):
				Missions.killed(book["what"], book["what"], 1)
		"boss":
			Missions.boss_killed()
		"deep":
			Missions.reached_depth(int(mine["need"]))
		"food":
			Survival.current().food[book["what"]] = int(mine["need"])
		"visit":
			for place: Array in WorldMap.PLACES:
				Errands.seen((place[1] as Rect2).get_center())
		"carry":
			var there: Dictionary = mine["to"]
			_expect(Errands.sign_for(Errands.giver(there["role"], there["place"], there["town"], there["cell"])) == "gotowe", "%s: odbiorca nie czeka" % name_)
			_expect(book.has("hear"), "%s: odbiorca milczy" % name_)
			mine["given"] = true
	_expect(Errands.is_ready(mine), "%s: nie da się skończyć" % name_)
	QuestMarks.refresh()
	_expect(not QuestMarks.all(Vector2(11, 11)).is_empty(), "%s: brak znacznika powrotu" % name_)
	var gold := state.gold
	Errands.finish(mine)
	_expect(state.gold >= gold + int(mine["pay"]) and state.errands.is_empty(), "%s: zła zapłata" % name_)
	Equipment.current().bag.fill("")
	state.errands_done.clear()


func _shops() -> void:
	var gear := Equipment.current()
	var outfit := gear.outfit()
	for role in CharacterAppearance.OUTFITS:
		gear._outfit = role
		for level: int in [1, 10, 30]:
			Hero.current().progress.level = level
			for kind: String in Shops.KINDS:
				var goods := Shops.goods(kind, "Próba")
				_expect((Shops.KINDS[kind]["slots"] as Array).is_empty() or goods.size() >= 3, "%s dla %s: %d rzeczy" % [kind, role, goods.size()])
				for item in goods:
					_expect(Shops.price(item) > Shops.offer(item) and Shops.offer(item) > Items.price(item), "złe ceny: " + item)
	gear._outfit = outfit
	var state := Adventure.current()
	state.gold = 100000
	var wanted := Shops.goods("bron", "Próba")[0]
	_expect(Shops.buy(wanted) and gear.bag.has(wanted) and wanted not in Shops.goods("bron", "Próba"), "zakup nie działa")
	var gold := state.gold
	Shops.sell(gear.bag.find(wanted))
	_expect(state.gold > gold and not gear.bag.has(wanted), "sprzedaż nie działa")


## Od bramy albo rynku da się dojść do każdych drzwi i do każdego kupca.
func _ways() -> void:
	var home: Node2D = load("res://scenes/town/town.tscn").instantiate()
	root.add_child(home)
	for town: Array in WorldMap.TOWNS:
		var grid := Routes.walk_grid(town, home)
		var square: Rect2 = WorldMap.SQUARES[town[0]]
		var start := _open_cell(grid, square.get_center(), 5)
		var goals := {}
		for house in Household.buildings():
			if house["town"] == town[0] and house["kind"] != "zamek":
				goals[house["place"] + str(house["cell"])] = house["cell"]
		for stall in Shops.stalls():
			if stall["town"] == town[0]:
				goals["stragan " + str(stall["cell"])] = stall["cell"] + Vector2(1.6, 0.95)
		for goal: String in goals:
			_expect(_reaches(grid, start, goals[goal]), "%s: nie da się dojść: %s" % [town[0], goal])


## Siatka mieszkańców nie zna wąskich ścieżek pod drzwi, więc wystarczy dojść na trzy kafelki od nich.
func _reaches(grid: AStarGrid2D, start: Vector2i, goal: Vector2) -> bool:
	for y in range(-3, 4):
		for x in range(-3, 4):
			var cell := Vector2i(goal.floor()) + Vector2i(x, y)
			if grid.is_in_boundsv(cell) and not grid.is_point_solid(cell) and not grid.get_id_path(start, cell).is_empty():
				return true
	return false


func _open_cell(grid: AStarGrid2D, around: Vector2, reach: int) -> Vector2i:
	var best := Vector2i.MAX
	var closest := INF
	for y in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			var cell := Vector2i(around.floor()) + Vector2i(x, y)
			var away := (Vector2(cell) + Vector2(0.5, 0.5)).distance_to(around)
			if grid.is_in_boundsv(cell) and not grid.is_point_solid(cell) and away < closest:
				closest = away
				best = cell
	return best


func _expect(fine: bool, problem: String) -> void:
	if not fine:
		_bad += 1
		print("ERROR " + problem)
