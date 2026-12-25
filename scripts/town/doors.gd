extends Node2D
## Drzwi budynków: wejście w nie przenosi do wnętrza.

const Interior := preload("res://scripts/world/interior.gd")

## Popielny Rynek. Nazwa węzła budynku: [drzwi w siatce względem środka, kierunek od ściany, wnętrze, nazwa].
const DOORS := {
	"DomCzerwony": [Vector2(0, 1.5), Vector2(0, 1), "dom", "Dom przy bramie"],
	"DomNiebieski": [Vector2(1.5, 0), Vector2(1, 0), "dom", "Dom nad stawem"],
	"DomZielony": [Vector2(0, 1.5), Vector2(0, 1), "dom", "Dom pod lasem"],
	"DomFioletowy": [Vector2(0, 1.5), Vector2(0, 1), "dom", "Dom wdowy"],
	"Karczma": [Vector2(2, 0.5), Vector2(1, 0), "karczma", "Karczma Pod Krukiem"],
	"Ratusz": [Vector2(-0.5, 2), Vector2(0, 1), "ratusz", "Ratusz"],
	"Kuznia": [Vector2(1.5, 0), Vector2(1, 0), "kuznia", "Kuźnia"],
}


func _enter_tree() -> void:
	# Zanim świat wczyta okolicę, postać musi już stać na swoim miejscu.
	if Travel.return_position != Vector2.INF:
		var player: Player = $"../Player"
		player.position = Travel.return_position
		player.reset_physics_interpolation()


func _ready() -> void:
	($"../Player/Camera" as Camera2D).reset_smoothing.call_deferred()
	for building: Node2D in $"../Town/Buildings".get_children():
		var door: Array = DOORS[String(building.name)]
		_add(building.position, door[0], door[1], door[2], door[3])
	# pozostałe miasta są opisane w WorldMap
	for item: Array in WorldMap.BUILDINGS:
		var door: Array = WorldMap.DOORS[item[0]]
		_add(Travel.iso(item[1], item[2]), door[0], door[1], item[3], item[4])


func _add(centre: Vector2, wall: Vector2, out: Vector2, room: String, title: String) -> void:
	var at := wall + out * 0.14
	var back := wall + out * 0.65
	# duże budynki bez własnego wnętrza otwierają na razie salę ratusza
	_sign(centre, at, room, title)
	var target := room if Interior.ROOMS.has(room) else "ratusz"
	Travel.trigger(self, centre + Travel.iso(at.x, at.y), 12.0,
			Travel.enter.bind(get_tree(), target, title, centre + Travel.iso(back.x, back.y)))


## Szyld ze znaczkiem i nazwą nad drzwiami. Zwykłe domy go nie mają.
func _sign(centre: Vector2, door: Vector2, room: String, title: String) -> void:
	var kind := "zamek" if room == "warownia" else room
	if not WorldMap.MARK_NAMES.has(kind):
		return
	var board := SignBoard.new()
	board.kind = kind
	board.text = title.get_slice(":", 0)
	board.position = centre + Travel.iso(door.x, door.y) + Vector2(0, -SignBoard.HEIGHT)
	add_child(board)
