class_name PartyCrew
extends Node2D
## Drużyna w bieżącej scenie: tworzy towarzyszy obok gracza, prowadzi ich i zbiera łupy do plecaków.
##
## W nowej scenie wystarczy PartyCrew.join(player). Siatka przejść jest potrzebna tylko do dojścia z daleka.

const STEP := 10.0
const TRAIL := 60

var player: Player
var grid: AStarGrid2D
var bodies: Array[CompanionBody] = []

var _roster := Roster.current()
var _trail := PackedVector2Array()


static func join(to: Player, paths: AStarGrid2D = null) -> PartyCrew:
	var result := PartyCrew.new()
	result.name = "PartyCrew"
	result.player = to
	result.grid = paths
	result.y_sort_enabled = true
	to.add_sibling(result)
	return result


func _ready() -> void:
	add_to_group(&"loot_carriers")
	_roster.changed.connect(_refresh)
	_refresh()


func _physics_process(delta: float) -> void:
	_roster.tick(delta)
	if _trail.is_empty() or _trail[_trail.size() - 1].distance_to(player.position) > STEP:
		_trail.append(player.position)
		if _trail.size() > TRAIL:
			_trail.remove_at(0)
	for body in bodies:
		body.trail = _trail


func take_loot(item: String) -> bool:
	for someone in _roster.present():
		if someone.stash(item):
			return true
	return false


func body_of(id: String) -> CompanionBody:
	for body in bodies:
		if body.companion.id == id:
			return body
	return null


## Podnosi i leczy wszystkich, np. po nocy w obozie.
func restore() -> void:
	for body in bodies:
		body.revive(1.0)


func _refresh() -> void:
	var here: Array[Companion] = _roster.present()
	for i in range(bodies.size() - 1, -1, -1):
		if not here.has(bodies[i].companion):
			bodies[i].queue_free()
			bodies.remove_at(i)
	for someone in here:
		if body_of(someone.id) == null:
			var body := CompanionBody.new()
			body.companion = someone
			body.player = player
			body.position = _free_spot(bodies.size())
			bodies.append(body)
			add_child(body)
	for i in bodies.size():
		bodies[i].place = i + 1


## Miejsce obok gracza, do którego da się dojść prosto, bez ściany po drodze.
func _free_spot(index: int) -> Vector2:
	var space := get_world_2d().direct_space_state
	for i in 8:
		var step := Vector2.from_angle(PI * 0.75 + index * 1.3 + i * TAU / 8.0) * Vector2(40, 24)
		var ray := PhysicsRayQueryParameters2D.create(player.global_position, player.global_position + step * 1.4, 1)
		if space.intersect_ray(ray).is_empty():
			return player.position + step
	return player.position
