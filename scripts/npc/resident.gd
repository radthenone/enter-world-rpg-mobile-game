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
## Śpi: na łóżku (in_bed) albo na stojąco przy pracy. Rozmowa najpierw go budzi.
var asleep := false
## Idzie do domu i zniknie w drzwiach.
var leaving := false
## Pojazdy w okolicy, wspólne dla wszystkich mieszkańców. Pojazdy same się dopisują i wypisują.
static var wagons: Array[Node2D] = []

var _sheet: NpcSheet
var _path := PackedVector2Array()
var _next := 0
var _wait := 0.0
var _late := 0.0
var _side := Vector2.ZERO
var _body: StaticBody2D
var _badge: QuestBadge
## Co zrobić na końcu drogi z travel().
var _arrived := Callable()
## Ile razy na tej drodze stanął przed graczem.
var _blocked := 0
var _sleep_sign: SleepSign
var _head: Sprite2D
## Gdzie staje po wstaniu z łóżka.
var _beside := Vector2.ZERO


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
	_badge = QuestBadge.make(who)
	add_child(_badge)


## Przestaje handlować i zlecać misje, bo idzie do domu.
func retire() -> void:
	shop = ""
	role = ""
	giver = {}
	if _badge:
		_badge.queue_free()
		_badge = null
	drop_body()


# ---------- droga do domu i z domu ----------
## Idzie podaną drogą (kafelki), a na końcu woła arrived.
func travel(way: PackedVector2Array, arrived := Callable()) -> void:
	position = Travel.iso(way[0].x, way[0].y)
	_side = Vector2.ZERO
	_path = way
	_next = 1
	_wait = 0.0
	_arrived = arrived
	_blocked = 0


func _has_route() -> bool:
	return leaving or _arrived.is_valid()


## Idzie do drzwi i w nich znika. Bez drogi po prostu odchodzi w cień.
func go_home(way: PackedVector2Array) -> void:
	leaving = true
	if way.is_empty():
		_vanish()
		return
	var here := WorldMap.cell_of(position)
	travel(PackedVector2Array([here]) + way, _vanish)


func _vanish() -> void:
	remove_from_group(&"talk")
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.6)
	tween.tween_callback(queue_free)


func appear() -> void:
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.6)


# ---------- sen ----------
## Drzemie tam, gdzie stoi.
func doze() -> void:
	asleep = true
	_sleep_sign = SleepSign.make(Vector2(12, -66))
	add_child(_sleep_sign)


## Leży w łóżku: widać tylko głowę na poduszce. pillow to miejsce głowy względem środka łóżka, beside to miejsce obok niego.
func lie_down(pillow: Vector2, beside: Vector2) -> void:
	asleep = true
	_beside = beside
	_sheet.hide()
	_head = _sheet.head()
	_head.position = pillow
	_head.rotation = deg_to_rad(62.0 if pillow.x > 0.0 else -62.0)
	add_child(_head)
	_sleep_sign = SleepSign.make(pillow + Vector2(4, -14))
	add_child(_sleep_sign)


func _wake(hud: TalkHud) -> void:
	asleep = false
	_sleep_sign.queue_free()
	if _head:
		_head.queue_free()
		_head = null
		position = _beside
		_sheet.show()
		appear()
	_look_at_player()
	hud.say(IndoorLines.title(role), IndoorLines.WOKEN.pick_random())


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
	_body = body


func drop_body() -> void:
	if _body:
		_body.queue_free()
		_body = null


func talk_label() -> String:
	if asleep:
		return "Obudź"
	return "Handluj" if shop != "" else "Rozmawiaj"


func talk(hud: TalkHud) -> void:
	if asleep:
		_wake(hud)
		return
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
	hud.say(NpcLines.TITLES[look], text if text != "" else NpcLines.HOMEWARD.pick_random() if leaving else NpcLines.pick(look))


func _process(delta: float) -> void:
	if grid == null and _next >= _path.size():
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
		if leaving:
			return
		_choose()
		return
	var goal := Travel.iso(_path[_next].x, _path[_next].y) + _side
	var way := goal - position
	# w pionie ekranu wolniej, jak u gracza
	var pace := speed / Vector2(way.normalized().x, way.normalized().y / Player.VERTICAL_RATIO).length() if way != Vector2.ZERO else speed
	var step := pace * delta
	if player:
		var gap := player.global_position - global_position
		if gap.length_squared() < 900.0 and gap.dot(way) > 0.0 and _blocked < 3:
			_look_at_player()
			_wait = 1.0
			# kto ma wyznaczoną drogę, po chwili omija gracza, żeby nie stać do rana
			_blocked += int(_has_route())
			return
	for wagon in wagons:
		var gap := wagon.global_position - global_position
		# kto ma wyznaczoną drogę do drzwi, mija stojącą dorożkę, zamiast czekać na nią całą noc
		if _has_route() and (wagon as Traveller).is_parked():
			continue
		if gap.length_squared() < 7000.0 and gap.dot(way) > 0.0:
			_sheet.advance(0.0)   # przepuszcza pojazd
			_wait = 0.5
			return
	if way.length() <= step:
		position = goal
		_next += 1
		if _next >= _path.size():
			_wait = randf_range(1.5, 6.0)
			if _arrived.is_valid():
				_sheet.advance(0.0)
				var arrived := _arrived
				_arrived = Callable()
				arrived.call()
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
