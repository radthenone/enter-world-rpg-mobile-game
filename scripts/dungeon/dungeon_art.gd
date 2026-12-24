class_name DungeonArt
extends RefCounted
## Grafika lochów: rekwizyty z przesunięciami i kształtami kolizji oraz ich światła.

const PATH := "res://assets/dungeon/%s.png"
const FIRE := Color(1.0, 0.58, 0.25)

## Połowa podstawy w kafelkach (x, y). Rzeczy spoza spisu nie mają kolizji.
const SIZE := {
	"sarkofag": Vector2(0.34, 0.45), "urny": Vector2(0.24, 0.24), "stalagmit": Vector2(0.32, 0.32), "krysztal": Vector2(0.32, 0.32),
	"obsydian": Vector2(0.32, 0.32), "wozek": Vector2(0.42, 0.28), "zlamany_filar": Vector2(0.3, 0.3), "kosz_ognia": Vector2(0.2, 0.2),
	"skrzynia": Vector2(0.32, 0.22), "skrzynia_otwarta": Vector2(0.32, 0.22), "ognisko": Vector2(0.35, 0.35),
	"wejscie_jaskinia": Vector2(1.2, 0.6), "wejscie_brama": Vector2(1.15, 0.36), "portal": Vector2.ZERO,
}
## Światła: [wysokość w pikselach, kolor, siła, wielkość, czy migocze].
const LIGHTS := {
	"kosz_ognia": [60.0, FIRE, 1.35, 1.5, true], "ognisko": [14.0, FIRE, 1.7, 2.4, true], "grzyby": [14.0, Color(0.3, 0.95, 0.85), 0.7, 0.8, false],
	"krysztal": [34.0, Color(0.5, 0.8, 1.0), 0.6, 0.8, false], "obsydian": [10.0, Color(1.0, 0.3, 0.12), 0.7, 0.8, true],
	"portal": [70.0, Color(0.45, 0.65, 1.0), 1.3, 1.5, false],
}

static var _offsets := {}


static func sprite(name_: String) -> Sprite2D:
	if _offsets.is_empty():
		_offsets = JSON.parse_string(FileAccess.get_file_as_string("res://assets/dungeon/offsets.json"))
	var result := Sprite2D.new()
	result.name = "Sprite"
	result.centered = false
	result.scale = Vector2(0.5, 0.5)
	if _offsets.has(name_):
		result.texture = load(PATH % name_)
		result.offset = Vector2(_offsets[name_][0], _offsets[name_][1])
	else:
		# rzecz wspólna z mapą świata, np. ognisko albo beczki
		var kind := World._kind(name_)
		result.texture = kind["texture"]
		result.offset = kind["offset"]
	return result


## Gotowy rekwizyt z kolizją i światłem.
static func prop(name_: String) -> Node2D:
	var half: Vector2 = SIZE.get(name_, Vector2.ZERO)
	var result: Node2D = StaticBody2D.new() if half != Vector2.ZERO else Node2D.new()
	result.add_child(sprite(name_))
	if half != Vector2.ZERO:
		result.add_child(World._collision(World._box(Vector2.ZERO, half)))
	if LIGHTS.has(name_):
		var light: Array = LIGHTS[name_]
		var lamp := Atmosphere.light(result, Vector2(0, -light[0]), light[1], light[2], light[3])
		if light[4]:
			lamp.add_to_group(&"flame")
	return result
