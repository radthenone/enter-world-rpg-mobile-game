class_name Player
extends CharacterBody2D
## Postać gracza: ruch z akcji move_* (joystick dotykowy lub klawiatura) i kolizje.
##
## Wygląd to węzeł „Visual” z metodą set_motion(velocity).

## Prędkość w poziomie, w pikselach na sekundę.
const SPEED := 190.0
## Ruch w pionie ekranu jest wolniejszy, bo w rzucie izometrycznym
## ten sam odcinek na ekranie to większa odległość w świecie.
const VERTICAL_RATIO := 0.7

@onready var _visual: Node2D = $Visual


func _ready() -> void:
	add_to_group(&"player")


func _physics_process(_delta: float) -> void:
	var input := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	velocity = input * _speed_towards(input)
	move_and_slide()
	_visual.call(&"set_motion", velocity)


## Kierunek na ekranie zostaje taki jak na joysticku, zmienia się tylko prędkość.
func _speed_towards(input: Vector2) -> float:
	if input.is_zero_approx():
		return 0.0
	var direction := input.normalized()
	return SPEED / Vector2(direction.x, direction.y / VERTICAL_RATIO).length()
