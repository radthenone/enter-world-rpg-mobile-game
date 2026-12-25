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
## Tylu strażników chodzi po ulicach, gdy reszta śpi.
const NIGHT_WATCH := 5
const TRAFFIC: Array[String] = ["jezdziec", "jezdziec", "rycerz_konny", "woz", "woz", "dorozka", "kareta", "kareta"]

var _town: Array = []
var _grid: AStarGrid2D
## Drogi do drzwi, liczone dopiero, gdy ktoś idzie do domu.
var _home_ways: HomeWays
var _streets: Array[Vector2i] = []
var _residents: Array[Resident] = []
var _travellers: Array[Traveller] = []
## Idący do domów, już poza liczbą mieszkańców na ulicach.
var _leaving: Array = []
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
	_near_stalls()
	_clean()
	_find_town()
	_man_posts()
	_scan_streets()
	# kilka osób na raz, żeby tłum nadążał za biegnącym graczem
	var missing := _wanted() - _residents.size()
	var morning := DayTime.outside() < 1.0 and DayTime.hour() < 12.0
	if missing > 0 and missing < 6 and morning:
		_come_out()
	elif missing > 0:
		for i in mini(missing, 5):
			_add_resident(HIDDEN)
	elif missing < 0:
		_send_home(-missing)
	# nocą drogi pustoszeją
	if _travellers.size() < roundi(lerpf(1.0, MAX_TRAVELLERS, DayTime.outside())) and randf() < 0.6:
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
	_home_ways = null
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
	var full := mini(MAX_RESIDENTS, int(_near_streets.size() / STREET_PER_PERSON))
	return maxi(_watch(), roundi(full * DayTime.outside()))


## Ilu strażników ma zostać na ulicach.
func _watch() -> int:
	return mini(NIGHT_WATCH, int(_near_streets.size() / 40.0))


func _guards() -> int:
	return _residents.reduce(func(sum: int, someone: Resident) -> int: return sum + int(someone.look == "straznik"), 0)


# ---------- wieczór i ranek ----------
func ways() -> HomeWays:
	if _home_ways == null and not _town.is_empty():
		_home_ways = HomeWays.make(_town, _home)
	return _home_ways


## Kilka osób naraz rusza do domów. Dalej prowadzi ich Resident, a tłum już ich nie liczy.
func _send_home(count: int) -> void:
	var options := _residents.duplicate()
	options.shuffle()
	var spare := _guards() - _watch()
	for someone: Resident in options:
		if count <= 0:
			return
		if someone.look == "straznik":
			if spare <= 0:
				continue
			spare -= 1
		count -= 1
		_residents.erase(someone)
		_leaving.append(someone)
		someone.go_home(ways().to_door(WorldMap.cell_of(someone.position)))


## Rano ktoś wychodzi z drzwi w okolicy, także na oczach gracza.
func _come_out() -> void:
	if _near_streets.is_empty():
		return
	var cell: Vector2i = _near_streets.pick_random()
	var way := ways().from_door(Vector2(cell) + Vector2(0.5, 0.5))
	if way.is_empty() or way.size() > 24:
		return
	var someone := Resident.make(_look(Travel.iso(way[0].x, way[0].y)), _grid)
	someone.travel(way)
	someone.appear()
	_residents.append(someone)
	add_child(someone)


## Kupcy zwijają i rozkładają stragany.
func _near_stalls() -> void:
	for post: Node in _posts.values():
		if post is StallPost:
			(post as StallPost).update(_player.position, _tick)


func _clean() -> void:
	for i in range(_leaving.size() - 1, -1, -1):
		if not is_instance_valid(_leaving[i]):
			_leaving.remove_at(i)
		elif _away(_leaving[i].position) > CROWD_FAR + 60.0:
			_leaving[i].queue_free()
			_leaving.remove_at(i)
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
		var watch := _residents.size() < _watch() and DayTime.outside() < 0.5
		var group := randi_range(2, 3) if randf() < 0.3 and not watch else 1
		var turn := randf() * TAU
		var seconds := randf_range(25.0, 70.0)
		for i in group:
			var someone := Resident.make("straznik" if watch else _look(at), _grid)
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


func _make_stall(stall: Dictionary) -> Node2D:
	var post := StallPost.make(stall, ways)
	add_child(post)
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
