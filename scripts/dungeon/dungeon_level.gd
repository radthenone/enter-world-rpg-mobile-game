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
## Grupy potworów: {"cell", "count", "elite"}.
var packs: Array[Dictionary] = []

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
		size = mini(34 + depth * 2, 52)
		_reset()
		var ok := _dig_cave() if DungeonThemes.ALL[theme]["layout"] == "cave" else _dig_rooms()
		if not ok or not _place_stairs():
			return false
	if not _all_reachable():
		return false
	if not is_rest(depth) and depth != LAST:
		_place_chests(2 + _random.randi() % 2 + (1 if depth > 6 else 0))
		_place_packs()
	_place_props()
	return true


func _reset() -> void:
	_cells.resize(size * size)
	_cells.fill(VOID)


func _set_area(area: Rect2i, kind: int) -> void:
	for y in range(maxi(area.position.y, 1), mini(area.end.y, size - 1)):
		for x in range(maxi(area.position.x, 1), mini(area.end.x, size - 1)):
			_cells[y * size + x] = kind


# ---------- układy ----------

func _dig_rooms() -> bool:
	var rooms: Array[Rect2i] = []
	var wanted := 7 + depth / 2 + _random.randi() % 3
	for attempt in 220:
		if rooms.size() >= wanted:
			break
		var area := Rect2i(Vector2i.ZERO, Vector2i(_random.randi_range(6, 10), _random.randi_range(6, 10)))
		area.position = Vector2i(_random.randi_range(2, size - area.size.x - 2), _random.randi_range(2, size - area.size.y - 2))
		var free := true
		for other in rooms:
			free = free and not area.grow(2).intersects(other)
		if free:
			rooms.append(area)
	if rooms.size() < 5:
		return false
	for area in rooms:
		_set_area(area, FLOOR)
		if not DungeonThemes.ALL[theme]["liquid"].is_empty() and mini(area.size.x, area.size.y) >= 8 and _random.randf() < 0.6:
			_set_area(area.grow(-3), LIQUID)
	# każdy pokój łączy się z najbliższym już połączonym, potem kilka skrótów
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


## Korytarz w kształcie litery L, szeroki na dwa kafelki. Przez wodę lub lawę prowadzi jak grobla.
func _corridor(a: Rect2i, b: Rect2i) -> void:
	var from := a.get_center()
	var to := b.get_center()
	var corner := Vector2i(to.x, from.y) if _random.randf() < 0.5 else Vector2i(from.x, to.y)
	for part: Array in [[from, corner], [corner, to]]:
		var low := Vector2i(mini(part[0].x, part[1].x), mini(part[0].y, part[1].y))
		var high := Vector2i(maxi(part[0].x, part[1].x), maxi(part[0].y, part[1].y))
		_set_area(Rect2i(low, high - low + Vector2i(2, 2)), FLOOR)


## Automat komórkowy: szum wygładzony do pieczar. Zostaje największa z nich.
func _dig_cave() -> bool:
	for y in range(2, size - 2):
		for x in range(2, size - 2):
			_cells[y * size + x] = FLOOR if _random.randf() < 0.55 else VOID
	for turn in 5:
		var next := _cells.duplicate()
		for y in range(2, size - 2):
			for x in range(2, size - 2):
				var open := 0
				for step in RING:
					open += _cells[(y + step.y) * size + x + step.x]
				next[y * size + x] = FLOOR if open >= 5 or (open == 4 and _cells[y * size + x] == FLOOR) else VOID
		_cells = next
	var best := {}
	var seen := {}
	for y in size:
		for x in size:
			var cell := Vector2i(x, y)
			if is_floor(cell) and not seen.has(cell):
				var region := distances(cell)
				seen.merge(region)
				if region.size() > best.size():
					best = region
	if best.size() < size * size * 0.3:
		return false
	_cells.fill(VOID)
	for cell: Vector2i in best:
		_cells[cell.y * size + cell.x] = FLOOR
	if not DungeonThemes.ALL[theme]["liquid"].is_empty():
		_flood_pools(best.keys())
	return true


## Jeziorka w szerokich miejscach jaskini, z przejściem dookoła.
func _flood_pools(cells: Array) -> void:
	for i in 14:
		var middle: Vector2i = cells[_random.randi() % cells.size()]
		var radius := _random.randf_range(1.3, 2.4)
		var reach := ceili(radius) + 2
		var wide := true
		for y in range(-reach, reach + 1):
			for x in range(-reach, reach + 1):
				if Vector2(x, y).length() < radius + 2.0 and at(middle + Vector2i(x, y)) != FLOOR:
					wide = false
		if not wide:
			continue
		for y in range(-reach, reach + 1):
			for x in range(-reach, reach + 1):
				if Vector2(x, y).length() < radius:
					_cells[(middle.y + y) * size + middle.x + x] = LIQUID


func _build_rest() -> void:
	size = 24
	_reset()
	_set_area(Rect2i(5, 6, 14, 11), FLOOR)
	_set_area(Rect2i(8, 4, 8, 15), FLOOR)
	if not DungeonThemes.ALL[theme]["liquid"].is_empty():
		_set_area(Rect2i(6, 14, 3, 2), LIQUID)
	campfire = Vector2i(12, 11)
	portal = Vector2i(16, 8)
	_take(Rect2i(campfire, Vector2i.ONE))
	_take(Rect2i(portal.x - 1, portal.y, 3, 1))
	_put_up(Vector2i(9, 5))
	_put_down(Vector2i(16, 13))
	chests.append(Vector2i(6, 7))
	_take(Rect2i(6, 7, 1, 1))


func _build_boss() -> void:
	size = 36
	_reset()
	var cave: bool = DungeonThemes.ALL[theme]["layout"] == "cave"
	_set_area(Rect2i(14, 26, 7, 7), FLOOR)
	_set_area(Rect2i(16, 21, 3, 6), FLOOR)
	for y in range(3, 23):
		for x in range(7, 28):
			var away := Vector2((x - 17) / 9.6, (y - 12) / 9.0)
			var edge := away.length() if cave else maxf(absf(away.x), absf(away.y))
			if edge < 1.0 - (_random.randf() * 0.1 if cave else 0.0):
				_cells[y * size + x] = FLOOR
	if not DungeonThemes.ALL[theme]["liquid"].is_empty():
		for corner: Vector2i in [Vector2i(10, 6), Vector2i(23, 6), Vector2i(10, 17), Vector2i(23, 17)]:
			_set_area(Rect2i(corner, Vector2i(2, 2)), LIQUID)
	else:
		for corner: Vector2i in [Vector2i(11, 7), Vector2i(23, 7), Vector2i(11, 17), Vector2i(23, 17)]:
			props.append(["zlamany_filar", corner])
			_taken[corner] = true
	boss = Vector2i(17, 9)
	down = Vector2i(17, 13)
	portal = down
	_put_up(Vector2i(17, 27))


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
			if _count_floor(Rect2i(x - 1, y - 1, 5, 5)) >= 21:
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


## Czy zastawienie komórki nie zamknie przejścia: wolne komórki wokół muszą tworzyć jeden łuk.
func _can_block(cell: Vector2i) -> bool:
	if not is_open(cell):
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
		if steps[cell] > 10 and _beside_wall(cell):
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
	var spots := steps.keys()
	var count := clampi(steps.size() / 75, 6, 13)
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


func _place_props() -> void:
	var kinds: Array = DungeonThemes.ALL[theme]["props"]
	var free: Array[Vector2i] = []
	for y in size:
		for x in size:
			var cell := Vector2i(x, y)
			if is_open(cell) and cell.distance_to(start) > 1.5 and cell.distance_to(boss) > 2.5 and cell.distance_to(portal) > 2.5:
				free.append(cell)
	var wanted := free.size() / 26
	var fires := maxi(3, free.size() / 70)
	for i in free.size() * 2:
		if wanted <= 0 and fires <= 0:
			break
		var cell := free[_random.randi() % free.size()]
		var walls := 0
		for step in RING:
			walls += int(at(cell + step) == VOID)
		if walls < 2 or not _can_block(cell):
			continue
		if fires > 0:
			var apart := true
			for prop: Array in props:
				apart = apart and (prop[0] != "kosz_ognia" or cell.distance_to(prop[1]) > 6.0)
			if apart:
				props.append(["kosz_ognia", cell])
				_taken[cell] = true
				fires -= 1
			elif i > free.size():
				fires = 0
		elif wanted > 0:
			props.append([kinds[_random.randi() % kinds.size()], cell])
			_taken[cell] = true
			wanted -= 1
