class_name Projectile
extends Node2D
## Pocisk: leci po prostej, zatrzymuje się na ścianach i rani wrogów na swojej drodze.

const HIT_RADIUS := 13.0

var _from: Fighter
var _team := 0
var _skill := {}
var _velocity := Vector2.ZERO
var _left := 0.0
var _height := 26.0
var _struck := {}
var _color := Color.WHITE
var _size := 1.0
var _age := 0.0


static func launch(from: Fighter, aim: Vector2, skill: Dictionary) -> void:
	var shot := Projectile.new()
	shot._from = from
	shot._team = from.enemy_team()
	shot._skill = skill
	# stała prędkość na ziemi, więc w pionie ekranu wolniej
	shot._velocity = aim / Combat.ground(aim).length() * float(skill["speed"])
	shot._left = float(skill["range"]) / float(skill["speed"])
	shot._height = from.chest
	shot._color = Color(skill["color"])
	shot._size = skill.get("size", 1.0)
	shot.material = Fx.unshaded(not skill.get("arrow", false))
	var parent := from.body.get_parent()
	parent.add_child(shot)
	shot.global_position = from.body.global_position + aim * 8.0
	shot.reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	_age += delta
	_left -= delta
	var next := global_position + _velocity * delta
	if _left <= 0.0 or not Combat.clear_line(self, global_position, next):
		_end()
		return
	global_position = next
	queue_redraw()
	for enemy in Fighter.in_circle(_team, global_position, HIT_RADIUS * _size):
		if _struck.has(enemy):
			continue
		_struck[enemy] = true
		if not _skill.has("blast") and is_instance_valid(_from):
			_from.strike(enemy, _skill["power"], _skill)
		if not _skill.get("pierce", false):
			_end()
			return


func _end() -> void:
	if _skill.has("blast"):
		Fx.ring(self, global_position, _skill["blast"], _color)
		if is_instance_valid(_from):
			for enemy in Fighter.in_circle(_team, global_position, _skill["blast"]):
				_from.strike(enemy, _skill["power"], _skill)
	else:
		Fx.hit(self, global_position + Vector2(0, -_height), _color)
	queue_free()


func _draw() -> void:
	var at := Vector2(0, -_height)
	var along := _velocity.normalized()
	if _skill.get("arrow", false):
		var side := along.orthogonal()
		var tip := at + along * 11.0 * _size
		var back := at - along * 11.0 * _size
		draw_line(back - along * 26.0, back, Color(_color, 0.22), 2.5 * _size)
		draw_line(back, tip, Color("6b4a2c").lerp(_color, 0.35), 2.2 * _size)
		draw_colored_polygon([tip + along * 5.0, tip + side * 3.0 * _size, tip - side * 3.0 * _size], _color)
		draw_line(back, back - along * 4.0 + side * 3.0, _color, 1.5)
		draw_line(back, back - along * 4.0 - side * 3.0, _color, 1.5)
		return
	for i in 6:
		var t := i / 6.0
		var wobble := along.orthogonal() * sin(_age * 30.0 + i) * 2.0 * t
		draw_circle(at - along * 34.0 * t * _size + wobble, (8.0 - 6.0 * t) * _size, Color(_color, 0.34 * (1.0 - t)))
	draw_circle(at, 9.0 * _size, Color(_color, 0.35))
	draw_circle(at, 5.0 * _size, _color.lerp(Color.WHITE, 0.35))
	draw_circle(at, 2.6 * _size, Color.WHITE)
