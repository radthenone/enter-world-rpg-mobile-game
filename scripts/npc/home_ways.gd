class_name HomeWays
extends RefCounted
## Drogi mieszkańców jednego miasta do drzwi domów i z powrotem.
##
## Osobna siatka, bo do drzwi idzie się też wąską ścieżką i kawałkiem trawnika. Trawa kosztuje więcej, więc każdy trzyma się bruku.
## Drogi to punkty w kafelkach, jak w Resident.

## Tyle najbliższych drzwi sprawdza ktoś, kto szuka drogi do domu.
const TRIES := 5

## Drzwi: [próg budynku, miejsce w ścianie, w którym się znika].
var doors: Array[PackedVector2Array] = []
var _grid: AStarGrid2D


static func make(town: Array, home: Node2D) -> HomeWays:
	var result := HomeWays.new()
	result._grid = Routes.walk_grid(town, home, true)
	for item: Array in WorldMap.BUILDINGS:
		if town[0] == Routes.HOME_NAME or (town[1] as Rect2).has_point(Vector2(item[1], item[2])):
			result._add(Vector2(item[1], item[2]), WorldMap.DOORS[item[0]])
	if town[0] == Routes.HOME_NAME:
		var known: Dictionary = preload("res://scripts/town/doors.gd").DOORS
		for building: Node2D in home.get_node(^"Buildings").get_children():
			result._add(WorldMap.cell_of(building.global_position), known[String(building.name)])
	return result


func _add(centre: Vector2, door: Array) -> void:
	var wall: Vector2 = centre + door[0]
	var out: Vector2 = door[1]
	for far: float in [0.65, 1.1, 1.6]:
		if _open(wall + out * far):
			doors.append(PackedVector2Array([wall + out * far, wall + out * 0.12]))
			return


func _open(cell: Vector2) -> bool:
	var tile := Vector2i(cell.floor())
	return _grid.is_in_boundsv(tile) and not _grid.is_point_solid(tile)


## Droga z tego miejsca do najbliższych osiągalnych drzwi. Pusta, gdy takich nie ma.
func to_door(from: Vector2) -> PackedVector2Array:
	var start := _nearest_open(from)
	if start == Vector2i.MAX:
		return PackedVector2Array()
	for door in _closest(from).slice(0, TRIES):
		var cells := _grid.get_id_path(start, Vector2i(door[0].floor()))
		if cells.is_empty():
			continue
		var way := PackedVector2Array()
		for cell in cells.slice(1 if cells.size() > 1 else 0, -1):
			way.append(Vector2(cell) + Vector2(0.5, 0.5))
		way.append_array(door)
		return way
	return PackedVector2Array()


## Droga z drzwi najbliższych temu miejscu aż do niego.
func from_door(to: Vector2) -> PackedVector2Array:
	var way := to_door(to)
	way.reverse()
	if not way.is_empty():
		way.append(to)
	return way


func _closest(cell: Vector2) -> Array[PackedVector2Array]:
	var result := doors.duplicate()
	result.sort_custom(func(a: PackedVector2Array, b: PackedVector2Array) -> bool:
		return a[0].distance_squared_to(cell) < b[0].distance_squared_to(cell))
	return result


func _nearest_open(cell: Vector2) -> Vector2i:
	var best := Vector2i.MAX
	var closest := INF
	for y in range(-2, 3):
		for x in range(-2, 3):
			var spot := cell.floor() + Vector2(x + 0.5, y + 0.5)
			if _open(spot) and spot.distance_squared_to(cell) < closest:
				closest = spot.distance_squared_to(cell)
				best = Vector2i(spot.floor())
	return best
