class_name QuestBadge
extends Node2D
## Znaczek nad głową: wykrzyknik, gdy ta osoba ma misję, znak zapytania, gdy czeka na przesyłkę albo na wieści.

const SIDE := 30.0

var who := {}

var _kind := ""
var _tick := 0.0
var _time := randf() * TAU


static func make(giver: Dictionary, height := 78.0) -> QuestBadge:
	var result := QuestBadge.new()
	result.who = giver
	result.position.y = -height
	# nad sąsiednimi postaciami i meblami w tym samym pokoju
	result.z_index = 1
	# czytelne także w nocy
	result.material = Fx.unshaded(false)
	result.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return result


func _process(delta: float) -> void:
	_time += delta
	_tick -= delta
	if _tick <= 0.0:
		_tick = randf_range(0.7, 1.0)
		var kind := Errands.sign_for(who)
		if kind != _kind:
			_kind = kind
			queue_redraw()
	if _kind != "":
		scale = Vector2.ONE * (1.0 + sin(_time * 3.0) * 0.06)


func _draw() -> void:
	if _kind != "":
		MapView.icon(self, _kind, Vector2.ZERO, SIDE)
