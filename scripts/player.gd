class_name Player
extends CharacterBody2D
## Postać gracza: ruch z akcji move_* (joystick dotykowy lub klawiatura) i kolizje.
##
## Wygląd to węzeł „Visual” z metodą set_motion(velocity).

## Prędkość w poziomie, w pikselach na sekundę.
const SPEED := 210.0
## Ruch w pionie ekranu jest wolniejszy, bo w rzucie izometrycznym
## ten sam odcinek na ekranie to większa odległość w świecie.
const VERTICAL_RATIO := 0.7
## Zryw: krótkie przyspieszenie z przycisku w interfejsie.
const DASH_BOOST := 2.4
const DASH_TIME := 0.22
const DASH_COOLDOWN := 1.2

signal stood_up

## Siedzi na stołku albo przy ognisku. Ruch joystickiem wstaje.
var seated := false

var _stand_at := Vector2.ZERO
var _dash_left := 0.0
var _cooldown_left := 0.0

@onready var _visual: Node2D = $Visual


func _ready() -> void:
	add_to_group(&"player")


func can_dash() -> bool:
	return _cooldown_left <= 0.0


func dash() -> void:
	if can_dash():
		_dash_left = DASH_TIME
		_cooldown_left = DASH_COOLDOWN * Adventure.current().cooldown_factor()


## Siada w podanym miejscu, zwrócony w stronę direction (0-7, jak w Character).
func sit(at: Vector2, direction: int) -> void:
	if not seated:
		_stand_at = position
	seated = true
	velocity = Vector2.ZERO
	position = at + seat_offset(direction)
	reset_physics_interpolation()
	_visual.call(&"set_motion", Vector2.ZERO)
	_visual.set(&"seated", true)
	_visual.set(&"direction", direction)


func stand() -> void:
	if not seated:
		return
	seated = false
	_visual.set(&"seated", false)
	position = _stand_at
	reset_physics_interpolation()
	stood_up.emit()


## Stopy siedzącej postaci są przed stołkiem, a biodra nad nim.
static func seat_offset(direction: int) -> Vector2:
	var angle := direction * TAU / 8.0 + PI / 2.0
	return Vector2(cos(angle) * 13.0, sin(angle) * 6.5)


func _physics_process(delta: float) -> void:
	var input := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	if seated:
		if input.length() > 0.4:
			stand()
		return
	velocity = input * _speed_towards(input) * Adventure.current().speed_factor() * Survival.current().speed_factor()
	if _dash_left > 0.0:
		velocity *= DASH_BOOST
	_dash_left -= delta
	_cooldown_left -= delta
	move_and_slide()
	_visual.call(&"set_motion", velocity)


## Kierunek na ekranie zostaje taki jak na joysticku, zmienia się tylko prędkość.
func _speed_towards(input: Vector2) -> float:
	if input.is_zero_approx():
		return 0.0
	var direction := input.normalized()
	return SPEED / Vector2(direction.x, direction.y / VERTICAL_RATIO).length()
