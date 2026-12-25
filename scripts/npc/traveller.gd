class_name Traveller
extends Node2D
## Jeździec, wóz, dorożka albo kareta na drodze. Jedzie prawą stroną i staje przed postacią gracza.

## Prędkość w kafelkach na sekundę oraz konie: [arkusz, przesunięcie w bok].
const KINDS := {
	"jezdziec": [2.3, []], "rycerz_konny": [1.9, []],
	"woz": [1.15, [["kon_gniady", 0.0]]], "dorozka": [1.7, [["kon_gniady", 0.0]]],
	"kareta": [1.9, [["kon_siwy", -0.36], ["kon_siwy", 0.36]]],
}
const LANE := 0.42

var kind := ""
var road := PackedVector2Array()
## Położenie na drodze w kafelkach i zwrot jazdy (1 albo -1).
var along := 0.0
var heading := 1

var _sheets: Array[NpcSheet] = []
var _body := AnimatableBody2D.new()
var _length := 0.0
var _starts := PackedFloat32Array()
var _direction := -1
var _shift := Vector2.ZERO


static func make(name_: String) -> Traveller:
	var result := Traveller.new()
	result.kind = name_
	result.y_sort_enabled = true
	var wagon := NpcSheet.make(name_)
	result._sheets.append(wagon)
	result.add_child(wagon)
	for horse: Array in KINDS[name_][1]:
		var sheet := NpcSheet.make(horse[0])
		result._sheets.append(sheet)
		result.add_child(sheet)
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 16.0 if result._sheets.size() == 1 else 26.0
	shape.shape = circle
	result._body.sync_to_physics = false
	result._body.add_child(shape)
	result.add_child(result._body)
	return result


## Stawia pojazd na drodze (łamana w kafelkach).
func drive(line: PackedVector2Array, at: float, way: int) -> void:
	road = line
	along = at
	heading = way
	_starts = measure(line)
	_length = _starts[_starts.size() - 1]
	_place(0.0)


static func measure(line: PackedVector2Array) -> PackedFloat32Array:
	var result := PackedFloat32Array([0.0])
	for i in line.size() - 1:
		result.append(result[i] + line[i].distance_to(line[i + 1]))
	return result


static func point(line: PackedVector2Array, starts: PackedFloat32Array, at: float) -> Vector2:
	var i := clampi(starts.bsearch(at) - 1, 0, line.size() - 2)
	var span := maxf(starts[i + 1] - starts[i], 0.001)
	return line[i].lerp(line[i + 1], clampf((at - starts[i]) / span, 0.0, 1.0))


## Postój: dorożka czekająca na klientów.
func park(cell: Vector2, direction: int) -> void:
	position = Travel.iso(cell.x, cell.y)
	_turn(direction)
	_shift = _offset(direction)
	_arrange()


func is_parked() -> bool:
	return road.is_empty()


func _process(delta: float) -> void:
	if road.is_empty():
		return
	var tiles: float = KINDS[kind][0] * delta
	if _is_blocked():
		tiles = 0.0
	along += tiles * heading
	if along <= 0.0 or along >= _length:
		_change_road()
	_place(tiles)


func _place(tiles: float) -> void:
	# kierunek liczymy z odcinka przed i za pojazdem, żeby zakręty były łagodne
	var ahead := point(road, _starts, along + 0.9 * heading)
	var behind := point(road, _starts, along - 0.9 * heading)
	var way := (ahead - behind).normalized()
	var spot := (ahead + behind) / 2.0 + Vector2(-way.y, way.x) * LANE
	position = Travel.iso(spot.x, spot.y)
	var angle := Travel.iso(way.x, way.y)
	var wanted := NpcSheet.towards(angle)
	# mały zapas, żeby pojazd nie migotał między dwoma kierunkami
	if _direction < 0 or (wanted != _direction and absf(angle_difference(angle.angle(), _direction * TAU / 8.0 + PI / 2.0)) > 0.5):
		_turn(wanted)
	var goal := _offset(_direction)
	_shift = goal if tiles == 0.0 and _shift == Vector2.ZERO else _shift.lerp(goal, minf(1.0, tiles * 3.0))
	for sheet in _sheets:
		sheet.advance(tiles * 72.0)
	_arrange()


func _turn(direction: int) -> void:
	_direction = direction
	for sheet in _sheets:
		sheet.direction = direction


## Przesunięcie koni względem środka pojazdu na ekranie.
func _offset(direction: int) -> Vector2:
	var angle := direction * TAU / 8.0
	return Vector2(-sin(angle), cos(angle) * 0.5) * _sheets[0].reach


func _arrange() -> void:
	var horses: Array = KINDS[kind][1]
	var angle := _direction * TAU / 8.0
	for i in horses.size():
		_sheets[i + 1].position = _shift + Vector2(cos(angle), sin(angle) * 0.5) * float(horses[i][1]) * 44.0
	_body.position = _shift * 0.5


func _ready() -> void:
	add_to_group(&"traffic")
	Resident.wagons.append(self)


func _exit_tree() -> void:
	Resident.wagons.erase(self)


## Przed pojazdem stoi gracz albo jedzie ktoś wolniejszy w tę samą stronę.
func _is_blocked() -> bool:
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	if player and _in_front(player.global_position, 95.0):
		return true
	for other: Traveller in get_tree().get_nodes_in_group(&"traffic"):
		if other != self and other.road == road and other.heading == heading and _in_front(other.global_position, 130.0):
			return true
	return false


func _in_front(at: Vector2, margin: float) -> bool:
	var gap := at - global_position
	var forward := _offset(_direction).normalized() if _sheets.size() > 1 else Vector2(-sin(_direction * TAU / 8.0), cos(_direction * TAU / 8.0) * 0.5).normalized()
	var ahead := gap.dot(forward)
	return ahead > 0.0 and ahead < _sheets[0].reach + margin and absf(gap.dot(forward.orthogonal())) < 34.0


## Na końcu drogi skręca w inną drogę, która tam dochodzi, a gdy jej nie ma, zawraca.
func _change_road() -> void:
	along = clampf(along, 0.0, _length)
	var end := point(road, _starts, along)
	var options: Array = []
	for line in Routes.roads():
		if line == road:
			continue
		var starts := measure(line)
		for i in line.size():
			if line[i].distance_to(end) < 5.0:
				options.append([line, starts[i]])
				break
	if options.is_empty():
		heading = -heading
		return
	var choice: Array = options.pick_random()
	road = choice[0]
	_starts = measure(road)
	_length = _starts[_starts.size() - 1]
	along = clampf(choice[1], 0.5, _length - 0.5)
	heading = 1 if along < 1.0 else (-1 if along > _length - 1.0 else [1, -1].pick_random())
