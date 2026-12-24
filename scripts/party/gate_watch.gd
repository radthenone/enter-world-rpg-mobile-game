class_name GateWatch
extends Node
## Pilnuje, żeby gracz nie wyszedł z miasta, zanim zbierze się drużyna, i prowadzi do niego towarzyszy ulicami.

const WALK_FROM := 400.0

var _roster := Roster.current()
var _town: Array = []
var _last_inside := Vector2.INF
var _quiet := 0.0

@onready var _player: Player = $"../Player"


func _ready() -> void:
	PartyCrew.join.call_deferred(_player)
	_roster.arrived.connect(_on_arrived)


func _physics_process(delta: float) -> void:
	_quiet -= delta
	if not _roster.waiting_for_team():
		_town = []
		return
	var cell := WorldMap.cell_of(_player.position)
	if _town.is_empty():
		_town = Routes.town_at(cell)
		_last_inside = _player.position
		return
	if (_town[1] as Rect2).has_point(cell):
		_last_inside = _player.position
		return
	_player.position = _last_inside
	if _quiet <= 0.0:
		_quiet = 3.0
		_say("Drużyna", "Zaczekaj, zanim wyjdziesz z miasta. W drodze do ciebie: %s (jeszcze %d s)." % [_roster.names(),
				ceili(_roster.arrive_left)])


func _on_arrived() -> void:
	_say("Drużyna", "%s: jesteśmy! Możemy ruszać." % _roster.names())
	var crew := $"../PartyCrew" as PartyCrew
	var town := Routes.town_at(WorldMap.cell_of(_player.position), 2.0)
	if crew == null or town.is_empty():
		return
	# przychodzą ulicą zza krawędzi ekranu
	var grid := Routes.walk_grid(town, $"../Town")
	var here := _street_near(grid, Vector2i(WorldMap.cell_of(_player.position).floor()))
	var start := _far_street(grid, here)
	if start == here:
		return
	var cells := grid.get_id_path(start, here)
	for i in crew.bodies.size():
		var way := PackedVector2Array()
		for cell in cells:
			way.append(Travel.iso(cell.x + 0.5, cell.y + 0.5))
		crew.bodies[i].jump(way[0] + Vector2(i * 22 - 22, i * 9 - 9))
		crew.bodies[i].approach = way


func _street_near(grid: AStarGrid2D, cell: Vector2i) -> Vector2i:
	for ring in 5:
		for y in range(-ring, ring + 1):
			for x in range(-ring, ring + 1):
				var at := cell + Vector2i(x, y)
				if grid.is_in_boundsv(at) and not grid.is_point_solid(at):
					return at
	return cell


func _far_street(grid: AStarGrid2D, here: Vector2i) -> Vector2i:
	var options: Array[Vector2i] = []
	for y in range(-10, 11):
		for x in range(-10, 11):
			var at := here + Vector2i(x, y)
			if grid.is_in_boundsv(at) and not grid.is_point_solid(at):
				var away := Travel.iso(at.x + 0.5, at.y + 0.5).distance_to(_player.position)
				if away > WALK_FROM and away < WALK_FROM + 260.0:
					options.append(at)
	options.shuffle()
	for at in options.slice(0, 12):
		if grid.get_id_path(at, here).size() in range(2, 26):
			return at
	return here


func _say(who: String, text: String) -> void:
	var hud := get_tree().get_first_node_in_group(&"talk_hud") as TalkHud
	if hud:
		hud.say(who, text)
