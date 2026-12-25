class_name Crowd
extends Node2D
## Życie w świecie: mieszkańcy i straż w miastach, jeźdźcy i pojazdy na drogach.
##
## NPC istnieją tylko w pobliżu gracza. Pojawiają się i znikają poza ekranem, a ich liczba
## ma stały limit, więc duża mapa nie obciąża telefonu.

const MAX_RESIDENTS := 72
const MAX_TRAVELLERS := 4
## Odległości od gracza w pikselach: poza ekranem i z zapasem.
const HIDDEN := 480.0
const FAR := 1150.0
## Mieszkańcy znikają bliżej niż pojazdy, żeby tłum był tam, gdzie patrzy gracz.
const CROWD_FAR := 760.0
## Jeden mieszkaniec na tyle kafelków ulicy.
const STREET_PER_PERSON := 3.0
const TRAFFIC: Array[String] = ["jezdziec", "jezdziec", "rycerz_konny", "woz", "woz", "dorozka", "kareta", "kareta"]

var _town: Array = []
var _grid: AStarGrid2D
var _streets: Array[Vector2i] = []
var _residents: Array[Resident] = []
var _travellers: Array[Traveller] = []
## Numer bramy -> węzeł z jej strażą i dorożką.
var _posts := {}
var _near_streets: Array[Vector2i] = []
var _tick := 0.0

@onready var _player: Node2D = $"../Player"
@onready var _home: Node2D = $"../Town"


func _ready() -> void:
	y_sort_enabled = true
	# NPC ruszają się w _process, więc interpolacja fizyki tylko by je szarpała
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_fill.call_deferred()


func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.25
	_clean()
	_find_town()
	_man_posts()
	_scan_streets()
	# kilka osób na raz, żeby tłum nadążał za biegnącym graczem
	if _residents.size() < _wanted():
		for i in 5:
			_add_resident(HIDDEN)
	if _travellers.size() < MAX_TRAVELLERS and randf() < 0.6:
		_add_traveller(HIDDEN + 120.0)


## Na starcie ulice od razu są pełne, także na ekranie.
func _fill() -> void:
	WorldMap.build()
	_find_town()
	_man_posts()
	_scan_streets()
	var wanted := _wanted()
	while _residents.size() < wanted:
		var before := _residents.size()
		_add_resident(70.0)
		if _residents.size() == before:
			break
	for i in 2:
		_add_traveller(160.0)


func _find_town() -> void:
	var town := Routes.town_at(WorldMap.cell_of(_player.position), 9.0)
	if town == _town or town.is_empty():
		return
	_town = town
	_grid = Routes.walk_grid(town, _home)
	_streets.clear()
	for y in range(_grid.region.position.y, _grid.region.end.y):
		for x in range(_grid.region.position.x, _grid.region.end.x):
			if not _grid.is_point_solid(Vector2i(x, y)):
				_streets.append(Vector2i(x, y))


## Ulice, na których teraz warto kogoś postawić.
func _scan_streets() -> void:
	_near_streets.clear()
	for cell in _streets:
		if Travel.iso(cell.x + 0.5, cell.y + 0.5).distance_squared_to(_player.position) < CROWD_FAR * CROWD_FAR:
			_near_streets.append(cell)


func _wanted() -> int:
	return mini(MAX_RESIDENTS, int(_near_streets.size() / STREET_PER_PERSON))


func _clean() -> void:
	for list: Array in [_residents, _travellers]:
		for i in range(list.size() - 1, -1, -1):
			if _away(list[i].position) > (FAR if list == _travellers else CROWD_FAR + 60.0):
				list[i].queue_free()
				list.remove_at(i)


func _away(at: Vector2) -> float:
	return at.distance_to(_player.position)


func _add_resident(closest: float) -> void:
	for attempt in 12:
		if _near_streets.is_empty():
			return
		var cell: Vector2i = _near_streets.pick_random()
		var at := Travel.iso(cell.x + 0.5, cell.y + 0.5)
		if _away(at) < closest:
			continue
		# co trzecie miejsce to grupka zajęta rozmową
		var group := randi_range(2, 3) if randf() < 0.3 else 1
		var turn := randf() * TAU
		var seconds := randf_range(25.0, 70.0)
		for i in group:
			var someone := Resident.make(_look(at), _grid)
			if group > 1:
				someone.chat(at, Vector2.from_angle(turn + TAU * i / group) * Vector2(27, 15), seconds)
			else:
				someone.position = at + someone._side
			_residents.append(someone)
			add_child(someone)
		return


## Losuje wygląd inny niż u najbliższych sąsiadów. Na dziedzińcu zamku bywają inni ludzie niż na ulicy.
func _look(at: Vector2) -> String:
	var folk := NpcLines.COURT if _in_castle(WorldMap.cell_of(at)) else NpcLines.STREET
	var seen := {}
	for someone in _residents:
		if someone.position.distance_squared_to(at) < 40000.0:
			seen[someone.look] = true
	var options := folk.filter(func(look: String) -> bool: return not seen.has(look))
	return (options if not options.is_empty() else folk).pick_random()


func _in_castle(cell: Vector2) -> bool:
	for gate: Array in WorldMap.GATES:
		var gap := cell - Vector2(gate[0], gate[1])
		if absf(gap.x) < CastleGate.HALF_WIDTH and gap.y < 0.0 and gap.y > -CastleGate.DEPTH and Routes.is_castle_gate(cell - gap):
			return true
	return false


func _add_traveller(closest: float) -> void:
	var spot := Routes.road_spot(_player.position, closest, FAR - 100.0)
	if spot == Vector2.INF:
		return
	var rider := Traveller.make(TRAFFIC.pick_random())
	rider.drive(Routes.roads()[int(spot.x)], spot.y, [1, -1].pick_random())
	for other in _travellers:
		if other.position.distance_to(rider.position) < 260.0:
			rider.free()
			return
	_travellers.append(rider)
	add_child(rider)


## Stałe miejsca: straż i dorożki przy bramach, dziedzińce zamków, kupcy przy straganach.
func _man_posts() -> void:
	var gates := WorldMap.GATES
	var stalls := Shops.stalls()
	for i in gates.size() + stalls.size():
		var spot := Vector2(gates[i][0], gates[i][1]) if i < gates.size() else stalls[i - gates.size()]["cell"] as Vector2
		var away := _away(Travel.iso(spot.x, spot.y))
		if _posts.has(i):
			if away > FAR + 300.0:
				(_posts[i] as Node).queue_free()
				_posts.erase(i)
		elif away < FAR + 150.0:
			_posts[i] = _make_post(spot, gates[i][2]) if i < gates.size() else _make_stall(stalls[i - gates.size()])


func _make_post(spot: Vector2, out: Vector2) -> Node2D:
	var post := Node2D.new()
	post.y_sort_enabled = true
	add_child(post)
	var side := Vector2(-out.y, out.x)
	# przed bramą zwróconą w głąb ekranu mur zasłoniłby straż, więc stoi po stronie miasta
	var front := out if out.x + out.y > 0.0 else -out
	for k: float in [-1.0, 1.0]:
		var guard := _stand(post, "straznik", spot + front * 0.95 + side * 1.35 * k, front)
		var town := Routes.town_at(spot, 1.0)
		if k > 0.0 and not town.is_empty() and not Routes.is_castle_gate(spot):
			guard.hire(Errands.giver("straz_bramy", town[0], town[0], spot + front * 0.95 + side * 1.35))
	if Routes.is_castle_gate(spot):
		_man_castle(post, spot)
		return post
	var cab := Traveller.make("dorozka")
	var stand := _free_stand(spot, out, side)
	cab.park(stand, NpcSheet.towards(Travel.iso(out.x, out.y)))
	post.add_child(cab)
	var talk := TalkSpot.make("Dorożka", func(hud: TalkHud) -> void: CabMenu.open(hud))
	talk.position = cab.position
	post.add_child(talk)
	return post


## Nieruchoma postać zwrócona w podaną stronę (kafelki).
func _stand(post: Node2D, look: String, cell: Vector2, way: Vector2) -> Resident:
	var someone := Resident.make(look)
	someone.position = Travel.iso(cell.x, cell.y)
	someone.face(NpcSheet.towards(Travel.iso(way.x, way.y)))
	someone.add_body()
	post.add_child(someone)
	return someone


## Krata w bramie zamku, warta przy drzwiach i szpaler na dziedzińcu.
func _man_castle(post: Node2D, spot: Vector2) -> void:
	post.add_child(CastleGate.make(Routes.town_at(spot)[0], spot))
	for k: float in [-1.0, 1.0]:
		_stand(post, "straznik", spot + Vector2(1.7 * k, -5.0), Vector2(0, 1))
		for y: float in [-3.4, -1.9]:
			_stand(post, "straznik", spot + Vector2(6.2 * k, y), Vector2(-k, 0))
	var knight := Traveller.make("rycerz_konny")
	knight.park(spot + Vector2(-4.4, -1.7), NpcSheet.towards(Travel.iso(1, 0)))
	post.add_child(knight)


## Kupiec i klientka przy straganie, a nad straganem szyld.
func _make_stall(stall: Dictionary) -> Node2D:
	var spot: Vector2 = stall["cell"]
	var kind: String = stall["kind"]
	var post := Node2D.new()
	post.y_sort_enabled = true
	add_child(post)
	var merchant := _stand(post, Shops.KINDS[kind]["look"], spot + Vector2(0.95, 0.25), Vector2(1, 1))
	merchant.shop = kind
	merchant.hire(Errands.giver("kupiec_" + kind, stall["town"], stall["town"], spot))
	var board := SignBoard.new()
	board.kind = "targ"
	board.text = Shops.KINDS[kind]["name"]
	board.position = Travel.iso(spot.x, spot.y) + Vector2(0, -104)
	post.add_child(board)
	_stand(post, ["gospodyni", "mieszczka", "rzemieslnik"][absi(hash(spot)) % 3], spot + Vector2(1.6, 0.95), Vector2(-1, -1))
	return post


## Miejsce przy drodze, w którym dorożki nie zasłonią drzewa ani latarnie.
func _free_stand(spot: Vector2, out: Vector2, side: Vector2) -> Vector2:
	for far: float in [4.0, 5.5, 7.0, 8.5, 10.0]:
		for off: float in [2.3, -2.3]:
			var stand := spot + out * far + side * off
			if _is_free(stand):
				return stand
	return spot + out * 4.0 + side * 1.1


func _is_free(stand: Vector2) -> bool:
	var key := Vector2i((stand / WorldMap.CHUNK).floor())
	for y in range(key.y - 1, key.y + 2):
		for x in range(key.x - 1, key.x + 2):
			for item: Array in WorldMap.items(Vector2i(x, y)):
				var gap := Vector2(item[1], item[2]) - stand
				# rzeczy bliżej kamery zasłaniają więcej
				if gap.length() < 1.7 or (gap.x > -1.0 and gap.y > -1.0 and gap.length() < 3.2 and absf(gap.x - gap.y) < 1.8):
					return false
	return WorldMap.at(floori(stand.x), floori(stand.y)) != WorldMap.WATER
