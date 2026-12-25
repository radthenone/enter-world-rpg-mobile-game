class_name RoomDoor
extends Node2D
## Drzwi między pomieszczeniami: same się otwierają przed graczem, a zamknięte na klucz tylko o nim informują.

const NEAR := 0.95

## Klucz z FloorPlans.KEYS, pusty dla zwykłych drzwi.
var lock := ""
var building := ""
## Środek przejścia w kafelkach.
var cell := Vector2.ZERO
var open := false

var _closed: Sprite2D
var _opened: Sprite2D
var _stub: Sprite2D
var _padlock: Sprite2D
var _shape: CollisionPolygon2D
var _spot: TalkSpot
var _low := false


func setup(sprites: Array, padlock: Sprite2D, shape: CollisionPolygon2D) -> void:
	_closed = sprites[0]
	_opened = sprites[1]
	_stub = sprites[2]
	_shape = shape
	for sprite: Sprite2D in sprites:
		add_child(sprite)
	if lock != "":
		_padlock = padlock
		add_child(padlock)
		_spot = TalkSpot.make("Zamknięte", _tell)
		add_child(_spot)
	_refresh()


func locked() -> bool:
	return not Adventure.current().opens(lock, building)


## Niska ściana pokazuje tylko dolny skrawek drzwi.
func set_low(low: bool) -> void:
	_low = low
	_refresh()


func update(player: Vector2) -> void:
	var barred := locked()
	if _spot and _spot.is_in_group(&"talk") != barred:
		if barred:
			_spot.add_to_group(&"talk")
		else:
			_spot.remove_from_group(&"talk")
	var wanted := not barred and player.distance_to(cell) < (NEAR if not open else NEAR + 0.35)
	if wanted != open:
		open = wanted
		_shape.set_deferred(&"disabled", open)
	_refresh()


func _refresh() -> void:
	_closed.visible = not open and not _low
	_opened.visible = open and not _low
	_stub.visible = not open and _low
	if _padlock:
		_padlock.visible = not open and locked()


func _tell(hud: TalkHud) -> void:
	hud.say("Zamknięte drzwi", FloorPlans.KEYS.get(lock, "Zamknięte na klucz."))
