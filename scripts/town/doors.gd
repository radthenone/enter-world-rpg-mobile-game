extends Node2D
## Drzwi budynków: wejście w nie przenosi do wnętrza.

## Nazwa węzła budynku: [drzwi w siatce względem środka, kierunek od ściany, wnętrze, nazwa].
const DOORS := {
	"DomCzerwony": [Vector2(0, 1.5), Vector2(0, 1), "dom", "Dom przy bramie"],
	"DomNiebieski": [Vector2(1.5, 0), Vector2(1, 0), "dom", "Dom nad stawem"],
	"DomZielony": [Vector2(0, 1.5), Vector2(0, 1), "dom", "Dom pod lasem"],
	"DomFioletowy": [Vector2(0, 1.5), Vector2(0, 1), "dom", "Dom wdowy"],
	"Karczma": [Vector2(2, 0), Vector2(1, 0), "karczma", "Karczma Pod Krukiem"],
	"Ratusz": [Vector2(0, 2), Vector2(0, 1), "ratusz", "Ratusz"],
	"Kuznia": [Vector2(1.5, 0), Vector2(1, 0), "kuznia", "Kuźnia"],
}


func _ready() -> void:
	var player: Player = $"../Player"
	if Travel.return_position != Vector2.INF:
		player.position = Travel.return_position
		player.reset_physics_interpolation()
		(player.get_node(^"Camera") as Camera2D).reset_smoothing.call_deferred()
	for building: Node2D in $"../Town/Buildings".get_children():
		var door: Array = DOORS[String(building.name)]
		var at: Vector2 = door[0] + door[1] * 0.14
		var back: Vector2 = door[0] + door[1] * 0.65
		Travel.trigger(self, building.position + Travel.iso(at.x, at.y), 12.0,
				Travel.enter.bind(get_tree(), door[2], door[3],
						building.position + Travel.iso(back.x, back.y)))
