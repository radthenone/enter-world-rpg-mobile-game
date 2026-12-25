class_name DungeonLevel
extends RefCounted
## Losowy poziom lochu jako dane: podłoga, ciecz, schody, skrzynie, rekwizyty i grupy potworów.
## To samo ziarno i ta sama głębokość dają zawsze ten sam poziom.

enum { VOID, FLOOR, LIQUID }

const LAST := 11
## Poziomy spokoju: w połowie drogi i tuż przed komnatą bossa.
const REST: Array[int] = [6, 10]
const RING: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1),
	Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0)]

var depth := 1
var theme := "krypta"
var size := 40
## Środek schodów w górę; bohater staje w start.
var up := Vector2i.ZERO
var start := Vector2i.ZERO
## Środek schodów w dół (na ostatnim poziomie: miejsce portalu po walce).
var down := Vector2i.ZERO
var boss := Vector2i.ZERO
var campfire := Vector2i.ZERO
var portal := Vector2i.ZERO
var chests: Array[Vector2i] = []
## Rekwizyty: [nazwa, komórka].
var props: Array = []
## Sale jako prostokąty (pieczary są w nie wpisane).
var rooms: Array[Rect2i] = []
## Bramy między salą a korytarzem: {"cell", "axis"}. Zajmują cell i sąsiada w osi x (axis 0) albo y (axis 1).
var gates: Array[Dictionary] = []
## Grupy potworów: {"cell", "count", "elite"}.
var packs: Array[Dictionary] = []

var _look: Dictionary
var _cells := PackedByteArray()
var _random := RandomNumberGenerator.new()
## Komórki zajęte przez schody, skrzynie i rekwizyty.
var _taken := {}


static func is_rest(at_depth: int) -> bool:
	return at_depth in REST


static func make(site_seed: int, at_depth: int, theme_name: String) -> DungeonLevel:
	# próba może się nie udać (np. za mała jaskinia), wtedy bierzemy następne ziarno
	for attempt in 40:
		var result := DungeonLevel.new()
		result.depth = at_depth
		result.theme = theme_name
		result._look = DungeonThemes.ALL[theme_name]
		result._random.seed = hash([site_seed, at_depth, attempt])
		if result._build():
			return result
	push_error("Nie udało się ułożyć poziomu %d." % at_depth)
	return null


func at(cell: Vector2i) -> int:
	if cell.x < 0 or cell.y < 0 or cell.x >= size or cell.y >= size:
		return VOID
	return _cells[cell.y * size + cell.x]


func is_floor(cell: Vector2i) -> bool:
	return at(cell) == FLOOR


## Czy po komórce da się chodzić (podłoga bez schodów, skrzyń i rekwizytów).
func is_open(cell: Vector2i) -> bool:
	return at(cell) == FLOOR and not _taken.has(cell)


func is_wall(cell: Vector2i) -> bool:
	if at(cell) != VOID:
		return false
	for step in RING:
		if at(cell + step) != VOID:
			return true
	return false


## Ściana, która zasłoniłaby podłogę za sobą, jest rysowana jako niski murek.
func is_low(cell: Vector2i) -> bool:
	for y in 3:
		for x in 3:
			if at(cell - Vector2i(x, y)) != VOID:
				return true
	return false


## Odległości w krokach od komórki, tylko po wolnej podłodze.
func distances(from: Vector2i) -> Dictionary:
	var result := {from: 0}
	var queue: Array[Vector2i] = [from]
	var index := 0
	while index < queue.size():
		var cell := queue[index]
		index += 1
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var next := cell + step
			if is_open(next) and not result.has(next):
				result[next] = result[cell] + 1
				queue.append(next)
	return result


func _build() -> bool:
	if is_rest(depth):
		_build_rest()
	elif depth == LAST:
		_build_boss()
	else:
		size = 44 + depth
		_reset()
		if not _dig_rooms():
			return false
		_place_gates()
		if not _place_stairs():
			return false
	if not _all_reachable():
		return false
	if not is_rest(depth) and depth != LAST:
		for i in rooms.size():
			_dress(rooms[i])
		_place_chests(2 + _random.randi() % 2 + (1 if depth > 6 else 0))
		_place_packs()
	_place_fires()
	_scatter()
	return _whole()


func _reset() -> void:
	_cells.resize(size * size)
	_cells.fill(VOID)


func _set_area(area: Rect2i, kind: int) -> void:
	for y in range(maxi(area.position.y, 1), mini(area.end.y, size - 1)):
		for x in range(maxi(area.position.x, 1), mini(area.end.x, size - 1)):
			_cells[y * size + x] = kind


# ---------- układy ----------

func _is_cave() -> bool:
	return _look["layout"] == "caves"


## Osobne sale rozdzielone litą ścianą, połączone korytarzami.
func _dig_rooms() -> bool:
	var wanted := 7 + depth / 3 + _random.randi() % 2
	for attempt in 400:
		if rooms.size() >= wanted:
			break
		var area := Rect2i(Vector2i.ZERO, Vector2i(_random.randi_range(8, 12), _random.randi_range(8, 12)))
		area.position = Vector2i(_random.randi_range(3, size - area.size.x - 3), _random.randi_range(3, size - area.size.y - 3))
		var free := true
		for other in rooms:
			free = free and not area.grow(4).intersects(other)
		if free:
			rooms.append(area)
	if rooms.size() < 6:
		return false
	for area in rooms:
		if _is_cave():
			_dig_chamber(area)
		else:
			_set_area(area, FLOOR)
	# każda sala łączy się z najbliższą już połączoną, potem dwa skróty
	var joined: Array[Rect2i] = [rooms[0]]
	var waiting := rooms.slice(1)
	while not waiting.is_empty():
		var best := [INF, null, null]
		for a in joined:
			for b: Rect2i in waiting:
				var away := a.get_center().distance_to(b.get_center())
				if away < best[0]:
					best = [away, a, b]
		_corridor(best[1], best[2])
		joined.append(best[2])
		waiting.erase(best[2])
	for i in 2:
		_corridor(rooms[_random.randi() % rooms.size()], rooms[_random.randi() % rooms.size()])
	return true


## Pieczara o nierównych brzegach, wpisana w prostokąt.
func _dig_chamber(area: Rect2i) -> void:
	var middle := Vector2(area.position) + Vector2(area.size) / 2.0
	var waves := [_random.randf() * TAU, _random.randf() * TAU]
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var away := (Vector2(x + 0.5, y + 0.5) - middle) / (Vector2(area.size) / 2.0)
			var angle := away.angle()
			var reach := 1.0 + 0.13 * sin(angle * 3.0 + waves[0]) + 0.09 * sin(angle * 5.0 + waves[1])
			if away.length() < reach:
				_cells[y * size + x] = FLOOR


## Korytarz w kształcie litery L, szeroki na dwa kafelki.
func _corridor(a: Rect2i, b: Rect2i) -> void:
	var from := a.get_center()
	var to := b.get_center()
	var corner := Vector2i(to.x, from.y) if _random.randf() < 0.5 else Vector2i(from.x, to.y)
	for part: Array in [[from, corner], [corner, to]]:
		var low := Vector2i(mini(part[0].x, part[1].x), mini(part[0].y, part[1].y))
		var high := Vector2i(maxi(part[0].x, part[1].x), maxi(part[0].y, part[1].y))
		_set_area(Rect2i(low, high - low + Vector2i(2, 2)), FLOOR)


## Bramy stoją tam, gdzie z sali wychodzi przejście na dwa kafelki ze ścianami po bokach.
func _place_gates() -> void:
	for area in rooms:
		for axis in 2:
			var along := Vector2i(1, 0) if axis == 0 else Vector2i(0, 1)
			var across := Vector2i(1, 1) - along
			var length: int = area.size[axis]
			for outer: int in [area.position[1 - axis] - 1, area.end[1 - axis]]:
				for i in range(-1, length):
					var cell := along * (area.position[axis] + i) + across * outer
					if not is_floor(cell) or not is_floor(cell + along):
						continue
					if at(cell - along) != VOID or at(cell + along * 2) != VOID:
						continue
					if gates.all(func(gate: Dictionary) -> bool: return cell.distance_to(gate["cell"]) > 4.0):
						gates.append({"cell": cell, "axis": axis})


func _near_gate(cell: Vector2i, reach: float) -> bool:
	for gate in gates:
		if Vector2(cell - gate["cell"]).length() < reach:
			return true
	return false


func _build_rest() -> void:
	size = 26
	_reset()
	var hall := Rect2i(5, 5, 15, 13)
	rooms.append(hall)
	if _is_cave():
		_dig_chamber(hall)
	else:
		_set_area(hall, FLOOR)
	campfire = Vector2i(12, 11)
	portal = Vector2i(16, 8)
	_take(Rect2i(campfire, Vector2i.ONE))
	_take(Rect2i(portal.x - 1, portal.y, 3, 1))
	_put_up(Vector2i(9, 6))
	_put_down(Vector2i(16, 14))
	chests.append(Vector2i(7, 9))
	_take(Rect2i(7, 9, 1, 1))
	# krąg ognia dookoła obozu
	for i in 8:
		for reach: float in [1.0, 0.85, 0.7]:
			var cell := campfire + Vector2i((Vector2.from_angle(TAU * (i + 0.5) / 8.0) * Vector2(6.0, 5.0) * reach).round())
			if _can_block(cell):
				_add_prop("kosz_ognia", cell)
				break


func _build_boss() -> void:
	size = 38
	_reset()
	_set_area(Rect2i(13, 27, 8, 7), FLOOR)
	var arena := Rect2i(6, 3, 22, 20)
	if _is_cave():
		_dig_chamber(arena)
	else:
		_set_area(arena, FLOOR)
		# ścięte narożniki
		for corner: Vector2i in [Vector2i(6, 3), Vector2i(25, 3), Vector2i(6, 20), Vector2i(25, 20)]:
			_set_area(Rect2i(corner, Vector2i(3, 3)), VOID)
	_set_area(Rect2i(16, 20, 2, 9), FLOOR)
	gates.append({"cell": Vector2i(16, 25), "axis": 0})
	boss = Vector2i(17, 10)
	down = Vector2i(17, 14)
	portal = down
	_put_up(Vector2i(17, 28))
	if not _look["liquid"].is_empty():
		for corner: Vector2i in [Vector2i(11, 8), Vector2i(23, 8), Vector2i(11, 17), Vector2i(23, 17)]:
			_flood(corner, Vector2(1.9, 1.9))
	for i in 8:
		var cell := Vector2i(17, 12) + Vector2i((Vector2.from_angle(TAU * i / 8.0 + 0.2) * 5.2).round())
		if _can_block(cell):
			_add_prop("kosz_ognia" if i % 2 else _look["column"], cell)


# ---------- schody i zawartość ----------

func _take(area: Rect2i) -> void:
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			_taken[Vector2i(x, y)] = true


## Schody w górę zajmują 2x2 kafelki przy ścianie, a bohater staje przed nimi.
func _put_up(cell: Vector2i) -> void:
	up = cell
	_set_area(Rect2i(cell.x - 1, cell.y - 1, 4, 5), FLOOR)
	_take(Rect2i(cell.x, cell.y - 1, 2, 2))
	start = cell + Vector2i(0, 2)


## Otwór 2x2 ze schodami w dół; wchodzi się od strony -x.
func _put_down(cell: Vector2i) -> void:
	down = cell
	_set_area(Rect2i(cell.x - 3, cell.y - 1, 6, 4), FLOOR)
	_take(Rect2i(cell.x, cell.y, 2, 2))


func _place_stairs() -> bool:
	var spots: Array[Vector2i] = []
	for y in range(3, size - 5):
		for x in range(5, size - 5):
			if _count_floor(Rect2i(x - 1, y - 1, 5, 5)) >= 23 and not _near_gate(Vector2i(x, y), 4.0):
				spots.append(Vector2i(x, y))
	if spots.is_empty():
		return false
	# start leży daleko od przypadkowego miejsca, a zejście jak najdalej od startu
	var from := distances(_farthest(spots, distances(spots[_random.randi() % spots.size()])))
	# schody w górę wyglądają najlepiej przy tylnej ścianie
	var backed := spots.filter(func(spot: Vector2i) -> bool: return at(spot + Vector2i(0, -2)) == VOID and at(spot + Vector2i(1, -2)) == VOID)
	_put_up(_farthest(spots if backed.is_empty() else backed, from))
	var steps := distances(start)
	var goal := _farthest(spots, steps)
	if steps.get(goal, 0) < size * 0.6:
		return false
	_put_down(goal)
	return true


func _farthest(spots: Array[Vector2i], steps: Dictionary) -> Vector2i:
	var best := spots[0]
	for spot in spots:
		if int(steps.get(spot, -1)) > int(steps.get(best, -1)):
			best = spot
	return best


func _count_floor(area: Rect2i) -> int:
	var result := 0
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			result += int(is_floor(Vector2i(x, y)))
	return result


func _all_reachable() -> bool:
	var steps := distances(start)
	for y in size:
		for x in size:
			var cell := Vector2i(x, y)
			if is_open(cell) and not steps.has(cell):
				# odcięty kawałek znika, chyba że to okolica ważnego miejsca
				_cells[y * size + x] = VOID
	return steps.has(boss) if depth == LAST else steps.has(down + Vector2i(-1, 0))


## Czy po ustawieniu wszystkiego nadal dojdzie się do każdej wolnej komórki.
func _whole() -> bool:
	var steps := distances(start)
	for y in size:
		for x in size:
			if is_open(Vector2i(x, y)) and not steps.has(Vector2i(x, y)):
				return false
	return true


## Czy zastawienie komórki nie zamknie przejścia: wolne komórki wokół muszą tworzyć jeden łuk.
func _can_block(cell: Vector2i) -> bool:
	if not is_open(cell) or cell.distance_to(start) < 2.0:
		return false
	# podejście do schodów w dół zostaje wolne
	if depth != LAST and Rect2i(down - Vector2i(2, 1), Vector2i(3, 4)).has_point(cell):
		return false
	var changes := 0
	var open := 0
	for i in RING.size():
		var here := is_open(cell + RING[i])
		open += int(here)
		if here != is_open(cell + RING[(i + 1) % RING.size()]):
			changes += 1
	return open >= 3 and changes <= 2


func _place_chests(count: int) -> void:
	var steps := distances(start)
	var spots: Array[Vector2i] = []
	for cell: Vector2i in steps:
		if steps[cell] > 10 and _beside_wall(cell) and not _near_gate(cell, 3.0):
			spots.append(cell)
	for i in count * 12:
		if chests.size() >= count or spots.is_empty():
			return
		var cell := spots[_random.randi() % spots.size()]
		var apart := _can_block(cell)
		for other in chests:
			apart = apart and other.distance_to(cell) > 9.0
		if apart:
			chests.append(cell)
			_taken[cell] = true


## Skrzynie stoją przy tylnej ścianie, przodem do kamery.
func _beside_wall(cell: Vector2i) -> bool:
	return at(cell + Vector2i(0, -1)) == VOID and is_open(cell + Vector2i(0, 1))


func _place_packs() -> void:
	var steps := distances(start)
	# potwory czekają w salach, gdzie jest miejsce na walkę, a nie w korytarzach
	var spots := steps.keys().filter(func(cell: Vector2i) -> bool: return rooms.any(func(area: Rect2i) -> bool: return area.has_point(cell)))
	var count := clampi(steps.size() / 62, 7, 13)
	for i in count * 14:
		if packs.size() >= count:
			break
		var cell: Vector2i = spots[_random.randi() % spots.size()]
		var fits: bool = steps[cell] > 9 and _count_floor(Rect2i(cell - Vector2i.ONE, Vector2i(3, 3))) >= 8
		for pack in packs:
			fits = fits and cell.distance_to(pack["cell"]) > 6.0
		if fits:
			packs.append({"cell": cell, "count": _random.randi_range(2, 3 + depth / 3), "elite": false})
	# od drugiego poziomu w głąb trafia się coraz więcej czempionów
	for i in mini(packs.size(), (depth + 2) / 4):
		packs[i]["elite"] = true


# ---------- wystrój ----------

func _add_prop(kind: String, cell: Vector2i) -> void:
	props.append([kind, cell])
	_taken[cell] = true


## Jezioro o nierównym brzegu. Zostaje przejście dookoła, więc nigdy niczego nie odcina.
func _flood(middle: Vector2i, reach: Vector2) -> bool:
	var cells: Array[Vector2i] = []
	var phase := _random.randf() * TAU
	for y in range(-ceili(reach.y), ceili(reach.y) + 1):
		for x in range(-ceili(reach.x), ceili(reach.x) + 1):
			var away := Vector2(x, y) / reach
			if away.length() < 1.0 + 0.22 * sin(away.angle() * 3.0 + phase):
				cells.append(middle + Vector2i(x, y))
	for cell in cells:
		for y in range(-1, 2):
			for x in range(-1, 2):
				if not is_open(cell + Vector2i(x, y)):
					return false
	for cell in cells:
		_cells[cell.y * size + cell.x] = LIQUID
	return true


## Każda sala dostaje jeden pomysł: jezioro, kolumny, rząd grobów albo coś ważnego na środku.
func _dress(area: Rect2i) -> void:
	var middle := area.get_center()
	var ideas: Array[String] = ["rows", "center"]
	if not _look["liquid"].is_empty():
		ideas.append_array(["pool", "pool"])
	if not _is_cave():
		ideas.append("columns")
	match ideas[_random.randi() % ideas.size()]:
		"pool":
			_flood(middle, Vector2(area.size) / 2.0 - Vector2(2.2, 2.2))
		"columns":
			for y in range(area.position.y + 2, area.end.y - 2, 3):
				for x: int in [area.position.x + 2, area.end.x - 3]:
					_try_prop(_look["column"], Vector2i(x, y))
		"rows":
			var kind: String = _pick(_look["row"])
			for y in range(area.position.y + 1, area.end.y - 1, 2):
				for x: int in [area.position.x + (1 if _is_cave() else 0), area.end.x - (2 if _is_cave() else 1)]:
					_try_prop(kind, Vector2i(x, y))
		"center":
			_try_prop(_look["center"], middle)
			for step: Vector2i in [Vector2i(-2, -2), Vector2i(2, -2), Vector2i(2, 2), Vector2i(-2, 2)]:
				_try_prop(_pick(_look["around"]), middle + step)


func _try_prop(kind: String, cell: Vector2i) -> void:
	if _can_block(cell) and not _near_gate(cell, 3.0):
		_add_prop(kind, cell)


func _pick(from: Array) -> String:
	return from[_random.randi() % from.size()]


## Ogień przy ścianach: jeden w każdej sali. W obozie krąg ognia stawia _build_rest.
func _place_fires() -> void:
	for i in rooms.size():
		if is_rest(depth):
			continue
		var spots: Array[Vector2i] = []
		var area := rooms[i].grow(-1)
		for y in range(rooms[i].position.y, rooms[i].end.y):
			for x in range(rooms[i].position.x, rooms[i].end.x):
				var cell := Vector2i(x, y)
				if (not area.has_point(cell) or _is_cave()) and _walls_around(cell) >= 2 and _can_block(cell) and not _near_gate(cell, 3.0):
					spots.append(cell)
		if not spots.is_empty():
			_add_prop(_look["fire"], spots[_random.randi() % spots.size()])


func _walls_around(cell: Vector2i) -> int:
	var result := 0
	for step in RING:
		result += int(at(cell + step) == VOID)
	return result


## Drobiazgi pod ścianami i kości w jeziorach.
func _scatter() -> void:
	var free: Array[Vector2i] = []
	for y in size:
		for x in size:
			var cell := Vector2i(x, y)
			if is_open(cell) and _walls_around(cell) >= 2 and cell.distance_to(boss) > 2.5 \
					and cell.distance_to(portal) > 2.5 and not _near_gate(cell, 2.5):
				free.append(cell)
			elif at(cell) == LIQUID and not _look["floats"].is_empty() and _random.randf() < 0.2:
				props.append([_pick(_look["floats"]), cell])
	var wanted := free.size() / 7
	for i in free.size() * 2:
		if wanted <= 0:
			break
		var cell := free[_random.randi() % free.size()]
		if _can_block(cell):
			_add_prop(_pick(_look["props"]), cell)
			wanted -= 1
