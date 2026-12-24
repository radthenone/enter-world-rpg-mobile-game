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

## Życie, mana, skille i obrażenia.
var fighter: HeroFighter

var _dash_left := 0.0
var _cooldown_left := 0.0

@onready var _visual: Node2D = $Visual


func _ready() -> void:
	add_to_group(&"player")
	fighter = HeroFighter.new()
	fighter.visual = _visual
	add_child(fighter)


func can_dash() -> bool:
	return _cooldown_left <= 0.0


func dash() -> void:
	if can_dash():
		_dash_left = DASH_TIME
		_cooldown_left = DASH_COOLDOWN * Adventure.current().cooldown_factor()


func _physics_process(delta: float) -> void:
	var input := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	velocity = input * _speed_towards(input) * Adventure.current().speed_factor()
	if _dash_left > 0.0:
		velocity *= DASH_BOOST
	_dash_left -= delta
	_cooldown_left -= delta
	fighter.look(input)
	velocity = fighter.motion(velocity)
	move_and_slide()
	_visual.call(&"set_motion", velocity)


## Kierunek na ekranie zostaje taki jak na joysticku, zmienia się tylko prędkość.
func _speed_towards(input: Vector2) -> float:
	if input.is_zero_approx():
		return 0.0
	var direction := input.normalized()
	return SPEED / Vector2(direction.x, direction.y / VERTICAL_RATIO).length()
