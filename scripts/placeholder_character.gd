extends Node2D
## ZASTĘPCZA postać, do podmiany na scenes/character/character.tscn.
## Punkt (0,0) jest między stopami, wysokość to ok. 96 px.

const OUTLINE := Color("3b2a26")
const SKIN := Color("f0c39a")
const HAIR := Color("7a4a2c")
const TUNIC := Color("4f86a8")
const LEGS := Color("5a4a4c")

var _velocity := Vector2.ZERO
var _facing := Vector2.DOWN
var _phase := 0.0


func set_motion(velocity: Vector2) -> void:
	_velocity = velocity
	if velocity.length() > 5.0:
		_facing = velocity.normalized()


func _process(delta: float) -> void:
	var moving := _velocity.length() > 5.0
	_phase = _phase + delta * _velocity.length() * 0.06 if moving else 0.0
	queue_redraw()


func _draw() -> void:
	var step := sin(_phase) * 6.0
	var bob := -absf(sin(_phase)) * 2.5
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 22.0, Color(0.17, 0.13, 0.25, 0.25))
	draw_set_transform(Vector2.ZERO)
	_draw_limb(Vector2(-6, -28), Vector2(-6, -4 + minf(step, 0.0)), 9.0, LEGS)
	_draw_limb(Vector2(6, -28), Vector2(6, -4 + minf(-step, 0.0)), 9.0, LEGS)
	_draw_limb(Vector2(-14, -54 + bob), Vector2(-16, -34 + bob + step * 0.6), 7.0, TUNIC)
	_draw_limb(Vector2(14, -54 + bob), Vector2(16, -34 + bob - step * 0.6), 7.0, TUNIC)
	_draw_limb(Vector2(0, -50 + bob), Vector2(0, -34 + bob), 24.0, TUNIC)
	var head := Vector2(0, -77 + bob)
	draw_circle(head, 18.0, OUTLINE, true, -1.0, true)
	draw_circle(head, 16.0, HAIR, true, -1.0, true)
	if _facing.y > -0.4:
		var face := head + Vector2(_facing.x * 5.0, 4.0)
		draw_circle(face, 11.0, SKIN, true, -1.0, true)
		draw_circle(face + Vector2(-4, 0), 1.8, OUTLINE)
		draw_circle(face + Vector2(4, 0), 1.8, OUTLINE)


func _draw_limb(from: Vector2, to: Vector2, width: float, color: Color) -> void:
	for layer: Array in [[width + 4.0, OUTLINE], [width, color]]:
		draw_line(from, to, layer[1], layer[0])
		draw_circle(from, layer[0] / 2.0, layer[1])
		draw_circle(to, layer[0] / 2.0, layer[1])
