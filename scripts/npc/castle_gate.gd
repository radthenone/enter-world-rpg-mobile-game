class_name CastleGate
extends Node2D
## Krata w bramie zamku. Podnosi się dla gracza z przepustką, opłaconym wejściem albo umiejętnością kupca.
## Z dziedzińca zawsze można wyjść.

## Dziedziniec względem bramy, w kafelkach: na boki i w głąb.
const HALF_WIDTH := 10.0
const DEPTH := 16.0
## Środek bramy na obrazku kraty (podaje go tools/blender/world.py).
const GRATE_OFFSET := Vector2(-152, -350)

var town := ""
var spot := Vector2.ZERO

var _body := StaticBody2D.new()
var _shape := CollisionPolygon2D.new()
var _grate := Sprite2D.new()
var _talk: TalkSpot
var _tick := 0.0
var _open := false
## Gracz jest na dziedzińcu albo właśnie z niego wychodzi.
var _inside := false


static func make(castle_town: String, at: Vector2) -> CastleGate:
	var result := CastleGate.new()
	result.town = castle_town
	result.spot = at
	return result


func _ready() -> void:
	# tuż za łukiem bramy, żeby łuk zasłaniał górę kraty
	position = Travel.iso(spot.x, spot.y) - Vector2(0, 3)
	_grate.texture = preload("res://assets/world/krata.png")
	_grate.centered = false
	_grate.offset = GRATE_OFFSET
	_grate.scale = Vector2(0.5, 0.5)
	add_child(_grate)
	_shape.polygon = PackedVector2Array([Travel.iso(-1.6, -0.15), Travel.iso(1.6, -0.15), Travel.iso(1.6, 0.15), Travel.iso(-1.6, 0.15)])
	_body.add_child(_shape)
	add_child(_body)
	_talk = TalkSpot.make("Do zamku", func(hud: TalkHud) -> void: CastleMenu.open(hud, town))
	_talk.position = Travel.iso(0.0, 0.5)
	_talk.weight = 0.3
	add_child(_talk)
	_check()
	_grate.visible = not _open


func _process(delta: float) -> void:
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.1
		_check()


func _check() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	if player == null:
		return
	var state := Adventure.current()
	var gap := WorldMap.cell_of(player.global_position) - spot
	# zapas po obu stronach kraty, żeby nie opadła na postać
	if absf(gap.x) < HALF_WIDTH and gap.y < -0.15 and gap.y > -DEPTH:
		_inside = true
		state.entered_castle(town)
	elif gap.y > 0.9 or absf(gap.x) >= HALF_WIDTH:
		_inside = false
		if gap.length() > 5.0:
			state.left_castle(town)
	_set_open(_inside or state.may_enter(town))


func _set_open(open: bool) -> void:
	if open == _open:
		return
	_open = open
	_shape.set_deferred(&"disabled", open)
	if open:
		_talk.remove_from_group(&"talk")
	else:
		_talk.add_to_group(&"talk")
	_grate.visible = true
	var tween := create_tween().set_parallel()
	tween.tween_property(_grate, "position:y", -46.0 if open else 0.0, 0.7)
	tween.tween_property(_grate, "modulate:a", 0.0 if open else 1.0, 0.7)
