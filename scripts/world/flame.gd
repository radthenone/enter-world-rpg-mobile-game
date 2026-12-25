class_name Flame
extends Node2D
## Płomień ogniska rysowany kodem. W świecie pali się tylko po ciemku, w obozie i w lochach zawsze.

const LAYERS := [[1.0, Color("e8541c")], [0.72, Color("ff9d2e")], [0.42, Color("ffe9a0")]]
## Języki ognia: przesunięcie, wielkość.
const TONGUES := [[Vector2(-7, 1), 0.72], [Vector2(8, 0), 0.66], [Vector2(0, 4), 1.0]]

var _always := false
var _time := randf() * 10.0


func _init(always := false) -> void:
	_always = always


func _ready() -> void:
	material = Fx.unshaded(false)


func _process(delta: float) -> void:
	_time += delta
	visible = _power() > 0.05
	if visible:
		queue_redraw()


func _power() -> float:
	return 1.0 if _always else smoothstep(0.1, 0.5, Atmosphere.dark)


func _draw() -> void:
	var power := _power()
	draw_texture_rect(Atmosphere.light_texture(), Rect2(-46, -62, 92, 92), false, Color(1.0, 0.5, 0.15, 0.5 * power))
	for layer: Array in LAYERS:
		for i in TONGUES.size():
			var points := PackedVector2Array()
			var size: float = layer[0] * TONGUES[i][1] * power * 1.2
			for k in 15:
				# łezka: okrągły dół, a czubek chwieje się i wydłuża
				var angle := k * TAU / 15.0
				var up := maxf(0.0, -sin(angle))
				var sway := sin(_time * 7.0 + i * 2.0 + up * 2.5) * 5.0 * up * up
				points.append(Vector2(TONGUES[i][0]) + size * Vector2(cos(angle) * 11.0 * (1.0 - 0.6 * up) + sway,
						sin(angle) * 8.0 - up * up * (24.0 + 5.0 * sin(_time * 11.0 + i * 1.7)) - 4.0))
			draw_colored_polygon(points, layer[1])
