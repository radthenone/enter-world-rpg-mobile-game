class_name Resident
extends Node2D
## Mieszkaniec: spaceruje po ulicach, przystaje i odpowiada, gdy się go zagadnie.
## Strażnik na posterunku to mieszkaniec bez siatki ulic: stoi i pilnuje.

const OFFSCREEN := 480.0

var look := ""
## Rola we wnętrzu (IndoorLines). Pusta: zwykły przechodzień z kwestiami NpcLines.
var role := ""
## Kim jest jako zleceniodawca misji (Errands.giver). Puste: nie ma misji.
var giver := {}
## Rodzaj sklepu (Shops.KINDS), jeśli ta osoba handluje.
var shop := ""
var speed := 42.0
var grid: AStarGrid2D
## Gość na stołku nie odwraca się podczas rozmowy.
var seated := false
## Pojazdy w okolicy, wspólne dla wszystkich mieszkańców. Pojazdy same się dopisują i wypisują.
static var wagons: Array[Node2D] = []

var _sheet: NpcSheet
var _path := PackedVector2Array()
var _next := 0
var _wait := 0.0
var _late := 0.0
var _side := Vector2.ZERO


static func make(sheet: String, streets: AStarGrid2D = null) -> Resident:
	var result := Resident.new()
	result.look = sheet
	result.grid = streets
	result._sheet = NpcSheet.make(sheet)
	result.add_child(result._sheet)
	# każdy idzie trochę obok środka kafelka i własnym tempem
	result._side = Vector2(randf_range(-22, 22), randf_range(-11, 11))
	result.speed = randf_range(26.0, 32.0) if sheet == "staruszka" else randf_range(36.0, 50.0)
	result._wait = randf_range(0.0, 1.5)
	return result


func _ready() -> void:
	add_to_group(&"talk")


## Chodzi po jednym pokoju, więc trzyma się środka kafelków.
func stay_inside(cells: AStarGrid2D) -> void:
	grid = cells
	_side = Vector2.ZERO


## Ta osoba może zlecać misje, więc dostaje znaczek nad głową.
func hire(who: Dictionary) -> void:
	giver = who
	role = who["role"]
	add_child(QuestBadge.make(who))


func face(direction: int) -> void:
	_sheet.direction = direction


## Stoi z kimś w rozmowie przez podany czas, a potem idzie dalej.
func chat(center: Vector2, offset: Vector2, seconds: float) -> void:
	position = center + offset
	_side = offset
	_wait = seconds
	_sheet.direction = NpcSheet.towards(-offset)


## Nieruchoma postać zatrzymuje gracza.
func add_body() -> void:
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 9.0
	shape.shape = circle
	body.add_child(shape)
	add_child(body)


func talk_label() -> String:
	return "Handluj" if shop != "" else "Rozmawiaj"


func talk(hud: TalkHud) -> void:
	_wait = maxf(_wait, 5.0)
	if not seated:
		_look_at_player()
	var line := func() -> void: hud.say(IndoorLines.title(role), IndoorLines.pick(role))
	if shop != "":
		line = func() -> void: ShopScreen.open(hud, shop, IndoorLines.title(role), giver["place"] + role)
	if role != "":
		# zlecenia gildii mają pierwszeństwo przed własnymi sprawami strażnika
		var news := Adventure.current().heard(look) if role == "straz_bramy" else ""
		if news != "":
			hud.say(IndoorLines.title(role), news)
		elif giver.is_empty() or not Errands.talk(hud, giver, "Pokaż towary" if shop != "" else "Porozmawiaj", line, shop != ""):
			line.call()
		return
	var text := Adventure.current().heard(look)
	hud.say(NpcLines.TITLES[look], text if text != "" else NpcLines.pick(look))


func _process(delta: float) -> void:
	if grid == null:
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	# poza ekranem wystarczy ruch co czwartą klatkę
	_late += delta
	if player and Engine.get_process_frames() % 4 != get_instance_id() / 2 % 4 \
			and player.global_position.distance_squared_to(global_position) > OFFSCREEN * OFFSCREEN:
		return
	delta = _late
	_late = 0.0
	if _wait > 0.0:
		_wait -= delta
		_sheet.advance(0.0)
		return
	if _next >= _path.size():
		_choose()
		return
	var goal := Travel.iso(_path[_next].x, _path[_next].y) + _side
	var way := goal - position
	# w pionie ekranu wolniej, jak u gracza
	var pace := speed / Vector2(way.normalized().x, way.normalized().y / Player.VERTICAL_RATIO).length() if way != Vector2.ZERO else speed
	var step := pace * delta
	if player:
		var gap := player.global_position - global_position
		if gap.length_squared() < 900.0 and gap.dot(way) > 0.0:
			_look_at_player()
			_wait = 1.0
			return
	for wagon in wagons:
		var gap := wagon.global_position - global_position
		if gap.length_squared() < 7000.0 and gap.dot(way) > 0.0:
			_sheet.advance(0.0)   # przepuszcza pojazd
			_wait = 0.5
			return
	if way.length() <= step:
		position = goal
		_next += 1
		if _next >= _path.size():
			_wait = randf_range(1.5, 6.0)
		return
	position += way.normalized() * step
	_sheet.direction = NpcSheet.towards(way)
	_sheet.advance(speed * delta)


func _choose() -> void:
	_wait = 0.4
	var here := Vector2i(WorldMap.cell_of(position - _side).floor())
	if not grid.is_in_boundsv(here):
		return
	for attempt in 6:
		var goal := here + Vector2i(randi_range(-11, 11), randi_range(-11, 11))
		if goal != here and grid.is_in_boundsv(goal) and not grid.is_point_solid(goal):
			var cells := grid.get_id_path(here, goal)
			if cells.size() > 1 and cells.size() < 34:
				_path = PackedVector2Array()
				for cell in cells:
					_path.append(Vector2(cell) + Vector2(0.5, 0.5))
				_next = 1
				_wait = 0.0
				return


func _look_at_player() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	if player:
		_sheet.direction = NpcSheet.towards(player.global_position - global_position)
	_sheet.advance(0.0)
