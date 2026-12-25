class_name Character
extends Node2D
## Postać w świecie: model 3D z kreatora z założonymi przedmiotami. Punkt (0,0) jest między stopami.
##
## Ruch i kolizje należą do rodzica, który co klatkę woła set_motion(velocity). Ruchy ciosów i czarów
## dobiera sygnał skill_used z podłączonego Fightera.

const Doll := preload("res://scripts/figures/doll.gd")
## Wielkość arkuszy NPC względem świata.
const WORLD_SCALE := 0.64
## Prędkości (m/s), dla których zrobione są animacje chodu i biegu.
const WALK := 1.75
const RUN := 4.7
## Rodzaj skilla: [animacja, od której sekundy, szybkość, ile sekund trwa].
const MOVES := {
	"nova": [&"spin", 0.05, 1.25, 0.5],
	"blast": [&"cast", 0.12, 1.3, 0.5],
	"rain": [&"cast", 0.12, 1.3, 0.5],
	"buff": [&"cast", 0.0, 1.1, 0.55],
	"chain": [&"cast", 0.2, 1.5, 0.38],
	"shot": [&"attack2", 0.12, 1.7, 0.3],
}

## Czy w _ready wczytać zapisany wygląd i ekwipunek gracza.
@export var load_on_ready := true

## 0 patrzy w dół ekranu, kolejne kierunki idą zgodnie z ruchem wskazówek zegara.
var direction := 0:
	set(value):
		direction = posmod(value, 8)
		_facing = Figure.heading_of(direction)
		_figure.yaw = _facing

## Siedzi: na stołku, przy ognisku albo po porażce. Broń i tarcza są wtedy odłożone.
var seated := false:
	set(value):
		if value != seated:
			seated = value
			_doll.bare_hands = value
			_dress()

## Trzyma zapaloną pochodnię (na siedząco jest odłożona).
var torch := false:
	set(value):
		if value != torch:
			torch = value
			_doll.torch = value
			_doll.dress(_look, _worn)

## Kto walczy tą postacią. Bez niego postać tylko chodzi.
var fighter: Fighter:
	set(value):
		fighter = value
		fighter.skill_used.connect(_on_skill)
		fighter.hurt.connect(func(_amount: int, _from: Fighter) -> void: _flash = 1.0)

var _figure := Figure.new()
var _doll := Doll.new()
var _look := {}
var _worn := {}
var _velocity := Vector2.ZERO
var _facing := 0.0
var _aim := 0.0
var _busy := 0.0
var _second := false
var _spin := 0.0
var _flash := 0.0
var _dead := false


func _ready() -> void:
	_doll.fine = false
	_figure.holder.add_child(_doll)
	add_child(_figure)
	if load_on_ready:
		_look = CharacterAppearance.load_saved().values
		_worn = Equipment.current().worn
		Equipment.current().changed.connect(_dress)
	elif _look.is_empty():
		_look = CharacterAppearance.new().values
	_facing = Figure.heading_of(direction)
	_dress()


func _draw() -> void:
	Figure.shade(self, 13.0)


func apply(appearance: CharacterAppearance) -> void:
	_look = appearance.values
	_dress()


## Pokazuje założone przedmioty: miejsce na postaci -> id przedmiotu.
func wear(worn: Dictionary) -> void:
	_worn = worn
	_dress()


func _dress() -> void:
	if not is_node_ready() and not _figure.is_inside_tree():
		return
	_doll.dress(_look, _worn)
	_play(&"sit" if seated else _styled(&"idle"), 0.0)


func torch_shown() -> bool:
	return torch and not seated and _figure.is_shown()


func torch_tip() -> Vector3:
	return _doll.torch_tip()


## Miejsce na modelu (metry względem stóp, X w lewo, Z do przodu) jako punkt rysunku 2D.
func spot(on_model: Vector3) -> Vector2:
	var at := on_model.rotated(Vector3.UP, _figure.yaw) * Figures.VIEW
	return Vector2(at.x, -at.y) * Figures.PIXELS


## Czy to miejsce modelu jest bliżej kamery niż środek postaci.
func is_front(on_model: Vector3) -> bool:
	return (Vector3(on_model.x, 0.0, on_model.z).rotated(Vector3.UP, _figure.yaw) * Figures.VIEW).z > 0.0


## velocity w pikselach świata na sekundę, zero oznacza postój.
func set_motion(velocity: Vector2) -> void:
	_velocity = velocity


## Cios albo rzucenie czaru w stronę aim, trwa time sekund. Woła Fighter.
func attack(aim: Vector2, _time: float) -> void:
	_aim = Figure.heading(aim)


## Kostur i łuk mają własne ruchy tam, gdzie się różnią.
func _styled(id: StringName) -> StringName:
	var own := _doll.style + String(id).trim_suffix("2")
	return StringName(own) if _doll.style and _doll.anim.has_animation(own) else id


func _on_skill(id: String) -> void:
	if seated:
		return
	var skill: Dictionary = Skills.ALL[id]
	var kind: String = skill["kind"]
	if kind == "melee":
		_second = not _second
		_play(_styled(&"attack2" if _second else &"attack"), 0.06, 1.55 if skill.get("hits", 1) == 1 else 2.4, 0.1)
		_busy = 0.36
	elif kind == "dash":
		_play(&"dash", 0.05, 1.0, 0.04)
		_busy = 0.24
	else:
		if skill.get("follow", false):
			kind = "nova"
		var move: Array = MOVES.get(kind, MOVES["nova"])
		_play(_styled(move[0]), 0.08, move[2], move[1])
		_busy = move[3]
		if kind == "nova":
			_spin = 1.0


func _play(id: StringName, blend: float, pace := 1.0, from := -1.0) -> void:
	var anim := _doll.anim
	if from >= 0.0:
		anim.stop(true)
		anim.play(id, blend)
		anim.seek(from)
	elif anim.current_animation != id:
		anim.play(id, blend)
	anim.speed_scale = pace


func _process(delta: float) -> void:
	_busy -= delta
	_flash = maxf(0.0, _flash - delta * 5.0)
	_doll.skin.set_shader_parameter(&"flash", _flash * 0.35)
	if seated:
		_play(&"sit", 0.15)
	elif fighter and not fighter.is_alive():
		if not _dead:
			_play(&"death", 0.12, 1.0, 0.0)
		_dead = true
	else:
		_dead = false
		_move(delta)
	_spin = maxf(0.0, _spin - delta / 0.42)
	_figure.yaw = _facing - TAU * _spin * _spin


func _move(delta: float) -> void:
	var speed := Figure.speed(_velocity)
	var rushing := speed > 8.5 or fighter != null and fighter.is_rushing()
	if _busy > 0.0 and not rushing:
		_turn(_aim, 22.0, delta)
	elif speed > 0.3:
		_turn(Figure.heading(_velocity), 14.0, delta)
	if rushing:
		if _doll.anim.current_animation != &"dash":
			_play(&"dash", 0.05, 1.0, 0.04)
		_busy = maxf(_busy, 0.05)
	elif _busy <= 0.0:
		if speed < 0.35:
			_play(_styled(&"idle"), 0.2)
		elif speed < 2.9:
			_play(_styled(&"walk"), 0.2, clampf(speed / WALK, 0.6, 1.5))
		else:
			_play(_styled(&"run"), 0.2, clampf(speed / RUN, 0.7, 1.4))


func _turn(target: float, rate: float, delta: float) -> void:
	_facing = lerp_angle(_facing, target, 1.0 - exp(-rate * delta))
