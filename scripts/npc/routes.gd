class_name Routes
extends RefCounted
## Gdzie NPC mogą chodzić i jeździć. Wszystko wynika z WorldMap, więc nowe miasta działają same.

## Popielny Rynek jest osobną sceną, więc jego karczmę podajemy tutaj.
const HOME_NAME := "Popielny Rynek"
const HOME_TAVERN := "Karczma Pod Krukiem"

static var _roads: Array[PackedVector2Array] = []
## Punkty dróg co dwa kafelki: miejsce w pikselach oraz numer drogi i odległość od jej początku.
static var _spots := PackedVector2Array()
static var _stalls: Array[Vector2] = []
static var _spot_roads: Array[Vector2] = []


static func town_at(cell: Vector2, margin := 0.0) -> Array:
	for town: Array in WorldMap.TOWNS:
		if (town[1] as Rect2).grow(margin).has_point(cell):
			return town
	return []


static func town_named(title: String) -> Array:
	for town: Array in WorldMap.TOWNS:
		if town[0] == title:
			return town
	return []


## Miasto, w którym stoi budynek o tej nazwie.
static func town_of_place(place: String) -> String:
	if place == HOME_TAVERN:
		return HOME_NAME
	for item: Array in WorldMap.BUILDINGS:
		if item[4] == place:
			var town := town_at(Vector2(item[1], item[2]))
			return "" if town.is_empty() else town[0]
	return ""


static func has_castle(title: String) -> bool:
	return WorldMap.BUILDINGS.any(func(item: Array) -> bool: return item[4] == "Zamek: " + title)


## Brama zamku stoi wewnątrz miasta, a nie w jego murach.
static func is_castle_gate(spot: Vector2) -> bool:
	return not town_at(spot, -6.0).is_empty()


## Stragany całego świata: miejsca w kafelkach.
static func stalls() -> Array[Vector2]:
	if _stalls.is_empty():
		_stalls.assign(WorldMap.HOME_STALLS)
		for items: Array in WorldMap.chunks.values():
			for item: Array in items:
				if String(item[0]).begins_with("stragan"):
					_stalls.append(Vector2(item[1], item[2]))
	return _stalls


## Miasta z karczmą lub gildią, czyli takie, do których można coś zanieść.
static func towns_with_host() -> Array[String]:
	WorldMap.build()
	var result: Array[String] = [HOME_NAME]
	for item: Array in WorldMap.BUILDINGS:
		if item[3] in ["karczma", "gildia"]:
			var town := town_at(Vector2(item[1], item[2]))
			if not town.is_empty() and not result.has(town[0]):
				result.append(town[0])
	return result


static func distance(from: String, to: String) -> float:
	var a := town_named(from)
	var b := town_named(to)
	if a.is_empty() or b.is_empty():
		return 0.0
	return (a[1] as Rect2).get_center().distance_to((b[1] as Rect2).get_center())


## Kafelek, na którym staje się po przyjeździe do miasta.
static func arrival(title: String) -> Vector2:
	var town := town_named(title)
	var area: Rect2 = town[1]
	var found := Vector2.INF
	for gate: Array in WorldMap.GATES:
		var spot := Vector2(gate[0], gate[1])
		if area.grow(2.0).has_point(spot) and not area.grow(-6.0).has_point(spot):
			var out: Vector2 = gate[2]
			# najchętniej brama zwrócona do kamery, bo nie zasłania jej mur
			if found == Vector2.INF or out.x + out.y > 0.0:
				found = spot + out * 2.0
	if found != Vector2.INF:
		return found
	var best := area.get_center()
	var closest := INF
	for y in range(int(area.position.y), int(area.end.y)):
		for x in range(int(area.position.x), int(area.end.x)):
			var spot := Vector2(x + 0.5, y + 0.5)
			var away := spot.distance_to(area.get_center())
			if away < closest and WorldMap.at(x, y) == WorldMap.COBBLE and not _blocked(Vector2i(x, y)):
				closest = away
				best = spot
	return best


static func roads() -> Array[PackedVector2Array]:
	if _roads.is_empty():
		for road: Array in WorldMap.ROADS:
			var line := PackedVector2Array()
			for i in range(2, road.size(), 2):
				line.append(Vector2(road[i], road[i + 1]))
			_roads.append(line)
		# ulica z Popielnego Rynku i główne ulice dużych miast, od bramy do bramy
		_roads.append(PackedVector2Array([Vector2(23, 11), Vector2(32, 11), Vector2(41, 11)]))
		for west: Array in WorldMap.GATES:
			for east: Array in WorldMap.GATES:
				if west[2] == Vector2(-1, 0) and east[2] == Vector2(1, 0) and west[1] == east[1] and east[0] - west[0] == 48:
					_roads.append(PackedVector2Array([Vector2(west[0], west[1]), Vector2(west[0] + 24, west[1]), Vector2(east[0], east[1])]))
		for i in _roads.size():
			var starts := Traveller.measure(_roads[i])
			var at := 1.0
			while at < starts[starts.size() - 1] - 1.0:
				var cell := Traveller.point(_roads[i], starts, at)
				_spots.append(Travel.iso(cell.x, cell.y))
				_spot_roads.append(Vector2(i, at))
				at += 2.0
	return _roads


## Losowe miejsce na drodze w podanej odległości: (numer drogi, odległość od początku) albo Vector2.INF.
static func road_spot(around: Vector2, closest: float, furthest: float) -> Vector2:
	roads()
	var options: Array[Vector2] = []
	for i in _spots.size():
		var away := _spots[i].distance_squared_to(around)
		if away > closest * closest and away < furthest * furthest:
			options.append(_spot_roads[i])
	return Vector2.INF if options.is_empty() else options.pick_random()


## Siatka chodzenia po ulicach miasta: bruk i ścieżki bez budynków i rekwizytów.
## Z lawns wolno też iść po trawie, ale taka droga kosztuje więcej (zob. HomeWays).
static func walk_grid(town: Array, home: Node2D, lawns := false) -> AStarGrid2D:
	var area := Rect2i((town[1] as Rect2).grow(3.0))
	var grid := AStarGrid2D.new()
	grid.region = area
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var is_home: bool = town[0] == HOME_NAME
	var ground: TileMapLayer = home.get_node(^"Ground") if is_home else null
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var cell := Vector2i(x, y)
			var kind := WorldMap.at(x, y)
			var open := kind == WorldMap.COBBLE or kind == WorldMap.DIRT
			var lawn := lawns and kind != WorldMap.WATER
			if is_home and WorldMap.HOME.has_point(cell):
				var tile := ground.get_cell_atlas_coords(cell)
				var index := tile.x + tile.y * 8
				open = index >= 8 and index < 40
				lawn = lawns and index < 40
			if not open and lawn:
				grid.set_point_weight_scale(cell, 4.0)
			elif not open:
				grid.set_point_solid(cell)
	if is_home:
		for shape: CollisionPolygon2D in home.find_children("*", "CollisionPolygon2D", true, false):
			_fill(grid, shape.polygon, (shape.get_parent() as Node2D).global_position + shape.position)
	for key: Vector2i in _keys(area):
		for item: Array in WorldMap.chunks[key]:
			for points: PackedVector2Array in World._kind(item[0])["shapes"]:
				_fill(grid, points, Travel.iso(item[1], item[2]))
	# krata zamku dzieli miasto: na dziedzińcu są osobni ludzie
	for gate: Array in WorldMap.GATES:
		var spot := Vector2(gate[0], gate[1])
		if is_castle_gate(spot):
			for y in [-1, 0]:
				for x in range(-3, 3):
					var cell := Vector2i(spot) + Vector2i(x, y)
					if grid.is_in_boundsv(cell):
						grid.set_point_solid(cell)
	return grid


static func _keys(area: Rect2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var first := Vector2i((Vector2(area.position) / WorldMap.CHUNK).floor())
	var last := Vector2i((Vector2(area.end) / WorldMap.CHUNK).floor())
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			if WorldMap.chunks.has(Vector2i(x, y)):
				result.append(Vector2i(x, y))
	return result


static func _bounds(points: PackedVector2Array, at: Vector2) -> Rect2:
	var box := Rect2(WorldMap.cell_of(points[0] + at), Vector2.ZERO)
	for point in points:
		box = box.expand(WorldMap.cell_of(point + at))
	return box.grow(0.22)


static func _fill(grid: AStarGrid2D, points: PackedVector2Array, at: Vector2) -> void:
	var box := _bounds(points, at)
	for y in range(floori(box.position.y), ceili(box.end.y)):
		for x in range(floori(box.position.x), ceili(box.end.x)):
			if box.has_point(Vector2(x + 0.5, y + 0.5)) and grid.is_in_boundsv(Vector2i(x, y)):
				grid.set_point_solid(Vector2i(x, y))


static func _blocked(cell: Vector2i) -> bool:
	for key: Vector2i in _keys(Rect2i(cell - Vector2i(3, 3), Vector2i(6, 6))):
		for item: Array in WorldMap.chunks[key]:
			for points: PackedVector2Array in World._kind(item[0])["shapes"]:
				if _bounds(points, Travel.iso(item[1], item[2])).has_point(Vector2(cell) + Vector2(0.5, 0.5)):
					return true
	return false
