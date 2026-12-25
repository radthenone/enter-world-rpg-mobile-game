class_name HeroLamp
extends Node2D
## Światło gracza pod przyciskiem światła: pochodnia rycerza i łotrzyka, kulka maga, świetliki łowcy.
##
## Po ciemku zapala się samo, w dzień gaśnie, a przycisk zmienia to do najbliższej zmiany pory. Scena podaje przez dark,
## jak ciemno jest wokół gracza. Płomień, kulka i świetliki to rysunki 2D przypięte do modelu, bo nie może ich przyciemniać noc.

## Rola -> [napis na przycisku, kolor światła, siła, wielkość].
const KINDS := {
	"knight": ["Pochodnia", Color(1.0, 0.66, 0.34), 0.85, 2.6],
	"traveler": ["Pochodnia", Color(1.0, 0.66, 0.34), 0.85, 2.6],
	"mage": ["Kulka", Color(0.60, 0.82, 1.0), 0.95, 2.6],
	"ranger": ["Świetliki", Color(0.78, 1.0, 0.50), 0.90, 2.6],
}
## Miejsca na modelu w metrach (X w lewo, Y w górę, Z do przodu): mag jest praworęczny, więc kulka wisi z tyłu po lewej.
const ORB := Vector3(0.42, 1.92, -0.30)
const AMULET := Vector3(0.0, 1.27, 0.17)
const FLIES := 9

## Co wybrał gracz: 0 samo z siebie, 1 zapalone, -1 zgaszone. Zostaje przy przejściu do wnętrza lub lochu.
static var _choice := 0
static var _was_dark := false

## Mrok wokół gracza: 0 dzień, 1 noc.
var dark := 0.0
## Słaba poświata bez zapalonego światła: kolor, siła i wielkość.
var ambient := [Color(1.0, 0.85, 0.62), 0.33, 1.6]
var lit := false

var _role := "traveler"
var _visual: Character
var _light := PointLight2D.new()
var _behind := Node2D.new()
var _front := Node2D.new()
var _time := 0.0
var _power := 0.0
## Kulka leci za postacią z lekkim opóźnieniem.
var _orb := Vector2.INF


func _init(visual: Character) -> void:
	name = "Lamp"
	_visual = visual


func _ready() -> void:
	_role = CharacterAppearance.OUTFITS[CharacterAppearance.load_saved().values["outfit"]]
	_light.name = "HeroLight"
	_light.texture = Atmosphere.light_texture()
	add_child(_light)
	for layer: Node2D in [_behind, _front]:
		layer.material = Fx.unshaded(false)
		_visual.add_child(layer)
		layer.draw.connect(_paint.bind(layer))
	_visual.move_child(_behind, 0)


func title() -> String:
	return KINDS[_role][0]


func toggle() -> void:
	_choice = -1 if lit else 1


func _process(delta: float) -> void:
	_time += delta
	var is_dark := dark > (0.25 if _was_dark else 0.4)
	if is_dark != _was_dark:
		_was_dark = is_dark
		_choice = 0
	lit = is_dark if _choice == 0 else _choice > 0
	_visual.torch = lit and _role in ["knight", "traveler"]
	_power = move_toward(_power, 1.0 if lit and (_visual.torch_shown() or not _visual.torch) else 0.0, delta * 3.0)
	var kind: Array = KINDS[_role]
	var flame := 1.0 + 0.05 * sin(_time * 7.0) + 0.03 * sin(_time * 17.0) if _visual.torch else 1.0 + 0.03 * sin(_time * 2.2)
	# w pełnym słońcu światło jest ledwie widoczne, po ciemku ma pełną siłę
	var energy: float = kind[2] * lerpf(0.35, 1.0, dark) * flame
	_light.color = (ambient[0] as Color).lerp(kind[1], _power)
	_light.energy = lerpf(ambient[1] * dark, energy, _power)
	_light.enabled = _light.energy > 0.02
	# krąg światła leży na ziemi, więc jest spłaszczony jak cała mapa
	_light.scale = Vector2(1.0, 0.72) * lerpf(ambient[2], kind[3], _power)
	_light.position = Vector2(0, -20)
	var orb := _visual.spot(ORB) + Vector2(0, sin(_time * 2.0) * 2.5)
	_orb = orb if _orb == Vector2.INF else _orb.lerp(orb, 1.0 - exp(-9.0 * delta))
	_behind.queue_redraw()
	_front.queue_redraw()


func _paint(on: Node2D) -> void:
	if _power < 0.02:
		return
	if _role == "mage":
		if _visual.is_front(ORB) == (on == _front):
			_draw_orb(on, _orb)
	elif _role == "ranger":
		_draw_flies(on)
	elif _visual.torch:
		var tip := _visual.torch_tip()
		if _visual.is_front(tip) == (on == _front):
			_draw_flame(on, _visual.spot(tip))


func _halo(on: Node2D, at: Vector2, radius: float, color: Color) -> void:
	on.draw_texture_rect(Atmosphere.light_texture(), Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, color)


func _draw_orb(on: Node2D, at: Vector2) -> void:
	var size := (5.0 + 0.4 * sin(_time * 3.0)) * _power
	_halo(on, at, size * 4.6, Color(0.45, 0.75, 1.0, 0.75))
	on.draw_circle(at, size, Color("5fb8ff"), true, -1.0, true)
	on.draw_circle(at, size * 0.72, Color("c4ecff"), true, -1.0, true)
	on.draw_circle(at - Vector2(size, size) * 0.2, size * 0.36, Color.WHITE, true, -1.0, true)
	for i in 3:
		var angle := _time * 1.7 + i * TAU / 3.0
		on.draw_circle(at + Vector2(cos(angle) * size * 1.9, sin(angle) * size * 0.9), 0.9, Color("e4f7ff"), true, -1.0, true)


func _draw_flame(on: Node2D, at: Vector2) -> void:
	_halo(on, at + Vector2(0, -6), 27.0 * _power, Color(1.0, 0.55, 0.18, 0.7))
	for layer: Array in [[1.0, Color("e8541c")], [0.72, Color("ff9d2e")], [0.42, Color("ffe9a0")]]:
		var size: float = layer[0] * _power
		var points := PackedVector2Array()
		for i in 15:
			# łezka: okrągły dół, a czubek chwieje się i wydłuża
			var angle := i * TAU / 15.0
			var up := maxf(0.0, -sin(angle))
			var sway := sin(_time * 9.0 + up * 2.5) * 2.2 * up * up
			var edge := Vector2(cos(angle) * 5.2 * (1.0 - 0.55 * up) + sway, sin(angle) * 4.2 - up * up * (11.0 + 2.0 * sin(_time * 13.0)) - 2.0)
			points.append(at + edge * size)
		on.draw_colored_polygon(points, layer[1])


func _draw_flies(on: Node2D) -> void:
	if on == _front and _visual.is_front(AMULET):
		var chest := _visual.spot(AMULET)
		_halo(on, chest, 11.0 * _power, Color(0.75, 1.0, 0.4, 0.8))
		on.draw_circle(chest, 1.7 * _power, Color("f4ffd0"), true, -1.0, true)
	for i in FLIES:
		# każdy świetlik krąży po własnej pochyłej ścieżce wokół postaci
		var angle := _time * (0.55 + 0.09 * (i % 4)) * (1.0 if i % 2 else -1.0) + i * 2.4
		var reach := 0.50 + 0.13 * (i % 3)
		var at := Vector3(cos(angle) * reach, 0.45 + 1.45 * i / (FLIES - 1.0) + 0.14 * sin(_time * 1.3 + i * 1.9), sin(angle) * reach)
		if _visual.is_front(at) != (on == _front):
			continue
		var blink := (0.72 + 0.28 * sin(_time * 2.6 + i * 1.7)) * _power
		var spot := _visual.spot(at)
		_halo(on, spot, 9.0 * blink, Color(0.72, 1.0, 0.35, 0.85))
		on.draw_circle(spot, 1.5 * blink, Color("f6ffc8"), true, -1.0, true)
