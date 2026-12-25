class_name QuestPins
extends Node2D
## Znaczki misji nad miejscami w świecie: nad drzwiami budynku, legowiskiem, cmentarzem albo wejściem do lochu.

const REACH := 1100.0
const SIDE := 44.0

var player: Node2D

var _time := 0.0


func _ready() -> void:
	# nad szyldami i budynkami
	z_index = 21
	# czytelne także w nocy
	material = Fx.unshaded(false)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var tracked := Adventure.current().tracked_quest()
	for mark in QuestMarks.all(WorldMap.cell_of(player.global_position)):
		var ground := Travel.iso(mark["cell"].x, mark["cell"].y)
		if ground.distance_to(player.global_position) < REACH:
			var at := ground + Vector2(0, -float(mark["up"]) + sin(_time * 2.6) * 4.0)
			if mark["quest"] == tracked:
				draw_circle(at, SIDE * 0.62, Color(1.0, 0.82, 0.35, 0.3))
			MapView.icon(self, mark["kind"], at, SIDE)
