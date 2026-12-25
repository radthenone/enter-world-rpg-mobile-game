class_name SleepSign
extends Node2D
## Unoszące się „z z z” nad śpiącym.

const COLOR := Color(0.86, 0.9, 1.0)

var _time := randf() * 3.0


static func make(at: Vector2) -> SleepSign:
	var result := SleepSign.new()
	result.position = at
	result.z_index = 1
	result.material = Fx.unshaded(false)
	return result


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	for i in 3:
		var part := fposmod(_time / 3.0 + i / 3.0, 1.0)
		var at := Vector2(part * 15.0 + sin(part * 6.0) * 2.0, -part * 30.0)
		var side := 2.5 + part * 3.5
		var color := Color(COLOR, sin(part * PI) * 0.95)
		draw_polyline(PackedVector2Array([at + Vector2(-side, -side), at + Vector2(side, -side), at + Vector2(-side, side), at + Vector2(side, side)]), color, 2.0, true)
