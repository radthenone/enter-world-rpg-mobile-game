class_name CompanionBody
extends CharacterBody2D
## Towarzysz w świecie: idzie śladem gracza, sam atakuje potwory i podnosi się po porażce.

const FOLLOW_GAP := 44.0
const SIGHT := 270.0
## Dalej od gracza nie goni potworów.
const LEASH := 330.0
const LOST := 760.0
const RECOVERY := 12.0

var companion: Companion
var player: Player
## Numer w szeregu: 1 idzie zaraz za graczem.
var place := 1
var trail: PackedVector2Array
## Droga, którą dochodzi po wezwaniu, zanim zacznie iść za graczem.
var approach := PackedVector2Array()
## Siedzi przy ognisku: stoi w miejscu i nie walczy.
var camping := false

var fighter := Fighter.new()
var visual := Character.new()
var _down := 0.0
var _think := 0.0
var _foe: Fighter
var _stuck := 0.0
var _detour := 0.0
var _side := 1.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 11.0
	shape.shape = circle
	add_child(shape)
	visual.load_on_ready = false
	add_child(visual)
	visual.apply(companion.appearance())
	visual.wear(Companion.GEAR[companion.progress.class_id])
	fighter.name = "Fighter"
	fighter.team = Fighter.HEROES
	fighter.visual = visual
	fighter.radius = 12.0
	add_child(fighter)
	_measure(true)
	fighter.died.connect(_on_died)
	companion.changed.connect(_measure)
	companion.progress.leveled.connect(func(_level: int) -> void: Fx.aura(self, Color("ffd75a")))
	add_to_group(&"companions")


func _measure(refill := false) -> void:
	fighter.level = companion.progress.level
	fighter.life_regen = 0.6 + 0.08 * fighter.level
	fighter.apply_stats(companion.stats(), refill)


func is_down() -> bool:
	return _down > 0.0


func revive(share := 1.0) -> void:
	_down = 0.0
	visual.seated = camping
	fighter.revive()
	fighter.life = ceili(fighter.max_life * share)


func _on_died(_from: Fighter) -> void:
	_down = RECOVERY
	velocity = Vector2.ZERO
	visual.seated = true


func _physics_process(delta: float) -> void:
	if camping:
		return
	if is_down():
		_down -= delta
		if _down <= 0.0:
			revive(0.4)
		return
	_think -= delta
	if _think <= 0.0:
		_think = 0.2
		_foe = _find_foe()
	if position.distance_to(player.position) > LOST and approach.is_empty():
		_foe = null
		jump(player.position)
	var goal := _goal()
	var way := goal - position
	velocity = Vector2.ZERO
	var basic := Classes.basic(companion.progress.class_id)
	if _foe != null and Combat.distance(position, goal) - _foe.radius < Skills.reach(basic) * 0.8 \
			and Combat.clear_line(self, global_position, _foe.body.global_position):
		fighter.use(basic, way, _foe)
	elif _foe != null or way.length() > 9.0:
		_walk(way, delta)
	visual.set_motion(velocity)


func jump(to: Vector2) -> void:
	position = to
	approach.clear()
	reset_physics_interpolation()


func _find_foe() -> Fighter:
	if not approach.is_empty():
		return null
	var found := Fighter.nearest(Fighter.MONSTERS, global_position, SIGHT)
	if found == null:
		return null
	return found if found.body.global_position.distance_to(player.global_position) < LEASH else null


func _goal() -> Vector2:
	if is_instance_valid(_foe) and _foe.is_alive():
		return _foe.body.position
	_foe = null
	while not approach.is_empty():
		if position.distance_to(approach[0]) > 14.0:
			return approach[0]
		approach.remove_at(0)
	# ślad gracza: punkt odległy o tyle, ile wynosi miejsce w szeregu
	var left := place * FOLLOW_GAP
	var last := player.position
	for i in range(trail.size() - 1, -1, -1):
		var part := trail[i].distance_to(last)
		if part >= left:
			return last.lerp(trail[i], left / part)
		left -= part
		last = trail[i]
	return position if position.distance_to(player.position) < (place + 1) * FOLLOW_GAP else last


func _walk(way: Vector2, delta: float) -> void:
	var direction := way.normalized()
	if _detour > 0.0:
		_detour -= delta
		direction = direction.rotated(_side * 1.2)
	# kto został w tyle, przyspiesza
	var hurry := clampf(way.length() / 60.0, 0.55, 1.35)
	var pace := Player.SPEED * hurry / Vector2(direction.x, direction.y / Player.VERTICAL_RATIO).length()
	velocity = fighter.motion(direction * minf(pace, way.length() / delta))
	var before := position
	move_and_slide()
	if position.distance_to(before) < velocity.length() * delta * 0.3:
		_stuck += delta
		if _stuck > 0.35:
			_stuck = 0.0
			_detour = 0.5
			_side = -_side
	else:
		_stuck = 0.0
