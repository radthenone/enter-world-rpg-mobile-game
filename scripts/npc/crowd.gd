class_name Crowd
extends Node2D
## Życie w świecie: mieszkańcy i straż w miastach, jeźdźcy i pojazdy na drogach.
##
## NPC istnieją tylko w pobliżu gracza. Pojawiają się i znikają poza ekranem, a ich liczba
## ma stały limit, więc duża mapa nie obciąża telefonu.

const MAX_RESIDENTS := 16
const MAX_TRAVELLERS := 4
## Odległości od gracza w pikselach: poza ekranem i z zapasem.
const HIDDEN := 580.0
const FAR := 1150.0
const TRAFFIC: Array[String] = ["jezdziec", "jezdziec", "rycerz_konny", "woz", "woz", "dorozka", "kareta", "kareta"]

var _town: Array = []
var _grid: AStarGrid2D
var _streets: Array[Vector2i] = []
var _residents: Array[Resident] = []
var _travellers: Array[Traveller] = []
## Numer bramy -> węzeł z jej strażą i dorożką.
var _posts := {}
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
	# najwyżej jedna nowa postać na raz
	if _residents.size() < _wanted():
		_add_resident(HIDDEN)
	elif _travellers.size() < MAX_TRAVELLERS and randf() < 0.6:
		_add_traveller(HIDDEN + 120.0)


## Na starcie ulice od razu są pełne, także na ekranie.
func _fill() -> void:
	WorldMap.build()
	_find_town()
	_man_posts()
	for i in _wanted():
		_add_resident(70.0)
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


func _wanted() -> int:
	if _town.is_empty() or not (_town[1] as Rect2).grow(9.0).has_point(WorldMap.cell_of(_player.position)):
		return 0
	return mini(MAX_RESIDENTS, _streets.size() / 9)


func _clean() -> void:
	for list: Array in [_residents, _travellers]:
		for i in range(list.size() - 1, -1, -1):
			if _away(list[i].position) > FAR:
				list[i].queue_free()
				list.remove_at(i)


func _away(at: Vector2) -> float:
	return at.distance_to(_player.position)


func _add_resident(closest: float) -> void:
	for attempt in 12:
		if _streets.is_empty():
			return
		var cell: Vector2i = _streets.pick_random()
		var at := Travel.iso(cell.x + 0.5, cell.y + 0.5)
		if _away(at) < closest or _away(at) > FAR - 150.0:
			continue
		var someone := Resident.make(_look(), _grid)
		someone.position = at + someone._side
		_residents.append(someone)
		add_child(someone)
		return


## Nowy arkusz wczytujemy tylko wtedy, gdy kogoś takiego jeszcze nie widać w okolicy.
func _look() -> String:
	var seen := {}
	for someone in _residents:
		seen[someone.look] = true
	var options := NpcLines.STREET.filter(func(look: String) -> bool: return not seen.has(look))
	return (options if not options.is_empty() else NpcLines.STREET).pick_random()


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


## Straż po obu stronach bramy i dorożka na postoju przed nią.
func _man_posts() -> void:
	var gates := WorldMap.GATES
	for i in gates.size():
		var spot := Vector2(gates[i][0], gates[i][1])
		var away := _away(Travel.iso(spot.x, spot.y))
		if _posts.has(i):
			if away > FAR + 300.0:
				(_posts[i] as Node).queue_free()
				_posts.erase(i)
		elif away < FAR + 150.0:
			_posts[i] = _make_post(spot, gates[i][2])


func _make_post(spot: Vector2, out: Vector2) -> Node2D:
	var post := Node2D.new()
	post.y_sort_enabled = true
	add_child(post)
	var side := Vector2(-out.y, out.x)
	# przed bramą zwróconą w głąb ekranu mur zasłoniłby straż, więc stoi po stronie miasta
	var front := out if out.x + out.y > 0.0 else -out
	for k: float in [-1.0, 1.0]:
		var guard := Resident.make("straznik")
		var cell := spot + front * 0.95 + side * 1.35 * k
		guard.position = Travel.iso(cell.x, cell.y)
		guard.face(NpcSheet.towards(Travel.iso(front.x, front.y)))
		guard.add_body()
		post.add_child(guard)
	if WorldMap.TOWNS.any(func(town: Array) -> bool: return (town[1] as Rect2).grow(-6.0).has_point(spot)):
		return post   # brama zamku w środku miasta: bez postoju dorożek
	var cab := Traveller.make("dorozka")
	var stand := _free_stand(spot, out, side)
	cab.park(stand, NpcSheet.towards(Travel.iso(out.x, out.y)))
	post.add_child(cab)
	var talk := TalkSpot.make("Dorożka", func(hud: TalkHud) -> void: CabMenu.open(hud))
	talk.position = cab.position
	post.add_child(talk)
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
