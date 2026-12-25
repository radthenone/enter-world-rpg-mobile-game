class_name Building
extends StaticBody2D
## Budynek, stragan albo drzewo: przezroczyste, gdy zasłania postać gracza.
##
## Punkt (0,0) to środek podstawy i po nim działa sortowanie Y. Jest poprawne dla
## podstaw, których boki różnią się najwyżej o jeden kafelek. Dłuższy budynek
## trzeba podzielić na kilka scen.
##
## Zasłanianie sprawdzamy na pikselach grafiki, więc działa dla każdego kształtu dachu.

const HIDDEN_ALPHA := 0.4
const FADE_SPEED := 3.0
## Słabsze piksele to cień na ziemi, który nie zasłania postaci.
const SOLID_ALPHA := 0.9
## Punkty sylwetki postaci względem jej stóp: kolana, tułów, głowa.
const BODY_POINTS: Array[Vector2] = [Vector2(0, -13), Vector2(0, -32), Vector2(0, -52)]

## Maski pikseli wspólne dla budynków z tą samą grafiką, bo ich liczenie jest wolne.
static var _masks := {}

var _solid: BitMap

@onready var _sprite: Sprite2D = $Sprite


func _ready() -> void:
	var key := _sprite.texture.resource_path
	if not _masks.has(key):
		var mask := BitMap.new()
		mask.create_from_image_alpha(_sprite.texture.get_image(), SOLID_ALPHA)
		_masks[key] = mask
	_solid = _masks[key]


func _process(delta: float) -> void:
	var target := HIDDEN_ALPHA if _hides_player() else 1.0
	_sprite.modulate.a = move_toward(_sprite.modulate.a, target, FADE_SPEED * delta)


func _hides_player() -> bool:
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	# Postać niżej na ekranie niż środek podstawy jest rysowana przed budynkiem.
	if player == null or player.global_position.y > global_position.y:
		return false
	# większość drzew i domów jest daleko od gracza, więc nie sprawdzamy ich pikseli
	if not _sprite.get_rect().has_point(_sprite.to_local(player.global_position)):
		return false
	var area := Rect2i(Vector2i.ZERO, _solid.get_size())
	for point in BODY_POINTS:
		var pixel := Vector2i(_sprite.to_local(player.global_position + point) - _sprite.offset)
		if area.has_point(pixel) and _solid.get_bitv(pixel):
			return true
	return false
