extends Node2D
## Wnętrze budynku złożone z danych: pokój, meble, światła i wyjście.

const PLAYER := preload("res://scenes/player.tscn")
const HUD := preload("res://scenes/hud.tscn")
const ROOMS_DIR := "res://assets/interiors/rooms/pokoj_%s.png"
const FIRE := Color(1.0, 0.55, 0.22)
const CANDLE := Color(1.0, 0.72, 0.4)

## Mebel: połowa podstawy w kafelkach (x, y). Zero oznacza brak kolizji.
const SIZE := {
	"lozko": Vector2(0.42, 0.68), "stol": Vector2(0.48, 0.31), "stol_dlugi": Vector2(1.1, 0.35),
	"stolek": Vector2(0.12, 0.12), "regal": Vector2(0.46, 0.16), "kufer": Vector2(0.32, 0.2),
	"kominek": Vector2(0.74, 0.34), "lada": Vector2(1.1, 0.28), "stojak_beczek": Vector2(0.42, 0.2),
	"palenisko": Vector2(0.56, 0.4), "bron": Vector2(0.56, 0.1), "kowadlo": Vector2(0.2, 0.14),
	"swiecznik": Vector2(0.12, 0.12), "skrzynie": Vector2(0.4, 0.4), "beczka": Vector2(0.2, 0.2),
	"lawka": Vector2(0.45, 0.14), "dywan": Vector2.ZERO, "chodnik": Vector2.ZERO,
	"chodnik_dlugi": Vector2.ZERO, "filar": Vector2(0.24, 0.24), "slup": Vector2(0.14, 0.14),
	"schody": Vector2(1.25, 0.42), "oltarz": Vector2(1.0, 0.45), "lawa": Vector2(0.66, 0.2),
	"tron": Vector2(0.5, 0.45), "zbroja": Vector2(0.22, 0.2), "koryto": Vector2(0.52, 0.24),
	"wegiel": Vector2(0.45, 0.4), "kuchnia": Vector2(0.78, 0.25), "tablica": Vector2(0.6, 0.12),
	"szafka": Vector2(0.42, 0.14), "zyrandol": Vector2.ZERO, "worki": Vector2(0.32, 0.26), "krzeslo": Vector2(0.15, 0.15), "warsztat": Vector2(0.62, 0.3),
}

const ROOMS := {
	"dom": {"size": Vector2(4, 4), "items": [
		["dywan", 2.1, 1.9], ["kominek", 2.0, 0.36], ["regal", 3.4, 0.2], ["lozko", 0.55, 1.0],
		["kufer", 0.45, 2.3], ["stol", 2.7, 2.0], ["stolek", 2.05, 2.0], ["stolek", 3.4, 2.0],
		["worki", 3.6, 3.2], ["beczka", 0.35, 3.3], ["szafka", 0.75, 0.2]]},
	"karczma": {"size": Vector2(9, 8), "items": [
		["schody", 1.35, 0.45], ["kominek", 5.2, 0.36], ["kuchnia", 7.7, 0.3], ["dywan", 5.2, 1.5],
		["stojak_beczek", 0.45, 1.8], ["beczka", 0.35, 2.6], ["lada", 2.3, 2.1], ["stolek", 1.6, 2.75],
		["stolek", 2.3, 2.75], ["stolek", 3.0, 2.75], ["slup", 4.0, 3.4], ["slup", 6.6, 3.4],
		["slup", 4.0, 5.9], ["slup", 6.6, 5.9], ["stol_dlugi", 2.0, 4.6], ["stolek", 1.3, 4.0],
		["stolek", 2.6, 4.0], ["stolek", 1.3, 5.2], ["stolek", 2.6, 5.2], ["stol", 5.3, 2.6],
		["stolek", 4.6, 2.6], ["stolek", 6.0, 2.6], ["stol", 7.8, 2.6], ["stolek", 7.1, 2.6],
		["stolek", 8.5, 2.6], ["stol", 7.8, 4.7], ["stolek", 7.1, 4.7], ["stolek", 8.5, 4.7],
		["stol", 2.0, 6.8], ["stolek", 1.3, 6.8], ["stolek", 2.7, 6.8], ["stol", 7.6, 6.7],
		["stolek", 6.9, 6.7], ["stolek", 8.3, 6.7], ["swiecznik", 8.6, 0.6], ["beczka", 0.35, 7.5],
		["zyrandol", 5.3, 4.6], ["worki", 0.5, 3.4], ["beczka", 0.8, 7.65], ["skrzynie", 8.5, 7.5], ["krzeslo", 5.3, 6.4], ["krzeslo", 3.2, 4.6], ["szafka", 6.45, 0.2]]},
	"kuznia": {"size": Vector2(7, 6), "items": [
		["palenisko", 2.0, 0.55], ["wegiel", 0.65, 0.7], ["koryto", 3.45, 1.2], ["kowadlo", 2.1, 2.1],
		["kowadlo", 3.6, 2.7], ["bron", 4.6, 0.18], ["bron", 6.0, 0.18], ["zbroja", 6.55, 1.3],
		["zbroja", 6.55, 2.3], ["stol_dlugi", 1.6, 4.4], ["stolek", 1.6, 5.0], ["beczka", 0.4, 2.0],
		["beczka", 0.4, 2.55], ["skrzynie", 6.4, 3.8], ["skrzynie", 6.4, 5.3], ["kufer", 0.45, 3.4],
		["warsztat", 4.0, 4.5], ["worki", 0.5, 5.3]]},
	"ratusz": {"size": Vector2(10, 9), "items": [
		["chodnik_dlugi", 5.0, 5.0], ["tron", 5.0, 0.6], ["regal", 0.9, 0.2], ["regal", 1.9, 0.2],
		["regal", 8.1, 0.2], ["regal", 9.1, 0.2], ["stol_dlugi", 5.0, 2.0], ["stolek", 3.6, 2.0],
		["stolek", 6.4, 2.0], ["stolek", 4.4, 1.35], ["stolek", 5.6, 1.35], ["swiecznik", 3.2, 0.9],
		["swiecznik", 6.8, 0.9], ["filar", 2.6, 3.4], ["filar", 7.4, 3.4], ["filar", 2.6, 6.2],
		["filar", 7.4, 6.2], ["stol", 0.9, 3.4], ["stolek", 1.6, 3.4], ["kufer", 0.45, 5.0],
		["regal", 0.9, 6.0], ["lawka", 8.9, 3.6], ["lawka", 8.9, 4.8], ["lawka", 8.9, 6.0],
		["zbroja", 3.3, 8.0], ["zbroja", 6.7, 8.0],
		["zyrandol", 5.0, 4.8], ["szafka", 3.0, 0.2], ["szafka", 7.0, 0.2], ["skrzynie", 0.6, 7.8], ["worki", 9.4, 7.8]]},
	"katedra": {"size": Vector2(10, 12), "items": [
		["chodnik_dlugi", 5.0, 7.6], ["oltarz", 5.0, 1.3], ["swiecznik", 3.2, 1.2], ["swiecznik", 6.8, 1.2],
		["filar", 2.4, 2.8], ["filar", 7.6, 2.8], ["filar", 2.4, 5.4], ["filar", 7.6, 5.4],
		["filar", 2.4, 8.0], ["filar", 7.6, 8.0], ["filar", 2.4, 10.6], ["filar", 7.6, 10.6],
		["lawa", 3.6, 4.0], ["lawa", 6.4, 4.0], ["lawa", 3.6, 5.2], ["lawa", 6.4, 5.2],
		["lawa", 3.6, 6.4], ["lawa", 6.4, 6.4], ["lawa", 3.6, 7.6], ["lawa", 6.4, 7.6],
		["lawa", 3.6, 8.8], ["lawa", 6.4, 8.8], ["swiecznik", 0.7, 2.0], ["swiecznik", 0.7, 7.0],
		["kufer", 0.5, 0.5]]},
	"warownia": {"size": Vector2(9, 9), "items": [
		["chodnik_dlugi", 4.5, 5.0], ["tron", 4.5, 0.6], ["bron", 1.6, 0.18], ["bron", 7.4, 0.18],
		["zbroja", 3.0, 0.6], ["zbroja", 6.0, 0.6], ["filar", 2.4, 3.0], ["filar", 6.6, 3.0],
		["filar", 2.4, 6.0], ["filar", 6.6, 6.0], ["stol_dlugi", 1.6, 4.5], ["stolek", 1.0, 5.1],
		["stolek", 2.2, 5.1], ["kominek", 7.6, 0.36], ["skrzynie", 0.6, 7.6], ["beczka", 0.4, 1.3],
		["kufer", 0.45, 2.4], ["zbroja", 8.5, 3.0], ["zbroja", 8.5, 4.5], ["zbroja", 8.5, 6.0],
		["zyrandol", 4.5, 4.5], ["stol_dlugi", 7.2, 7.4], ["krzeslo", 6.5, 6.9], ["krzeslo", 7.8, 6.9], ["worki", 1.4, 7.8], ["beczka", 0.4, 6.6]]},
	"gildia": {"size": Vector2(9, 8), "items": [
		["chodnik_dlugi", 4.5, 4.2], ["stol_dlugi", 4.5, 2.0], ["regal", 0.9, 0.2], ["regal", 1.9, 0.2],
		["tablica", 7.3, 0.25], ["bron", 3.1, 0.18], ["swiecznik", 2.9, 1.9], ["swiecznik", 6.1, 1.9],
		["filar", 1.8, 3.4], ["filar", 7.3, 3.4], ["filar", 1.8, 6.0], ["filar", 7.3, 6.0],
		["kufer", 0.45, 1.8], ["zbroja", 0.5, 3.0], ["stol", 1.0, 4.6], ["stolek", 1.0, 5.2], ["stolek", 1.7, 4.6],
		["stol", 8.0, 4.6], ["stolek", 7.3, 4.6], ["stolek", 8.0, 5.2], ["skrzynie", 8.4, 7.2], ["lawka", 1.0, 7.0],
		["zyrandol", 4.5, 4.8], ["szafka", 5.6, 0.2], ["worki", 0.5, 7.6], ["beczka", 8.6, 1.4], ["krzeslo", 3.1, 2.4], ["krzeslo", 5.9, 2.4]]},
	"pokoik": {"size": Vector2(4, 4), "items": [
		["dywan", 2.1, 2.1], ["lozko", 0.55, 1.0], ["kufer", 0.45, 2.3], ["regal", 2.0, 0.2], ["stol", 3.2, 0.9],
		["stolek", 3.2, 1.45], ["swiecznik", 3.7, 2.6],
		["szafka", 3.3, 0.2], ["worki", 0.5, 3.4]]},
}

## Światło mebla: kolor, siła, wielkość, wysokość w pikselach.
const LIGHTS := {
	"kominek": [FIRE, 1.3, 1.9, 24.0], "palenisko": [FIRE, 1.4, 1.9, 44.0],
	"swiecznik": [CANDLE, 0.8, 1.3, 90.0], "stol": [CANDLE, 0.5, 0.8, 52.0],
	"stol_dlugi": [CANDLE, 0.7, 1.2, 52.0],
	"zyrandol": [CANDLE, 0.8, 2.4, 110.0], "slup": [CANDLE, 0.7, 1.4, 95.0], "oltarz": [CANDLE, 1.1, 2.2, 80.0],
}

## Gość na stołku: miejsce stołka i środek stołu, przy którym siedzi.
const SEATS := {
	"karczma": [[1.3, 4.0, 2.0, 4.6], [2.6, 5.2, 2.0, 4.6], [4.6, 2.6, 5.3, 2.6], [8.5, 2.6, 7.8, 2.6], [7.1, 4.7, 7.8, 4.7],
		[8.5, 4.7, 7.8, 4.7], [1.3, 6.8, 2.0, 6.8], [8.3, 6.7, 7.6, 6.7], [2.3, 2.75, 2.3, 2.1]],
	"gildia": [[1.0, 5.2, 1.0, 4.6], [7.3, 4.6, 8.0, 4.6], [8.0, 5.2, 8.0, 4.6]],
}

var _offsets: Dictionary


func _ready() -> void:
	y_sort_enabled = true
	var room_name := Travel.room if ROOMS.has(Travel.room) else "dom"
	var room: Dictionary = ROOMS[room_name]
	var size: Vector2 = room["size"]
	_offsets = JSON.parse_string(FileAccess.get_file_as_string("res://assets/interiors/offsets.json"))
	RenderingServer.set_default_clear_color(Color(0.03, 0.025, 0.035))
	var night := CanvasModulate.new()
	night.color = Color(0.93, 0.88, 0.86)
	add_child(night)
	var shell := _sprite("pokoj_" + room_name, ROOMS_DIR % room_name)
	shell.z_index = -2
	add_child(shell)
	_walls(size)
	for item: Array in room["items"]:
		_furniture(item[0], Travel.iso(item[1], item[2]))
	var player: Player = PLAYER.instantiate()
	player.position = Travel.iso(size.x / 2.0, size.y - 0.8)
	add_child(player)
	var camera: Camera2D = player.get_node(^"Camera")
	camera.zoom = Vector2(2.3, 2.3)
	camera.reset_smoothing.call_deferred()
	Atmosphere.light(player, Vector2(0, -28), Color(0.9, 0.85, 1.0), 0.45, 1.4).name = "HeroLight"
	if room_name == "karczma" and Travel.from_upstairs:
		player.position = Travel.iso(3.4, 1.35)
	Travel.from_upstairs = false
	var way_out := Travel.downstairs if room_name == "pokoik" else Travel.leave
	Travel.trigger(self, Travel.iso(size.x / 2.0, size.y - 0.08), 16.0, way_out.bind(get_tree()))
	_people(room_name)
	add_child(HUD.instantiate())


## Gospodarz, goście i miejsca, w których można coś zrobić.
func _people(room_name: String) -> void:
	var seats: Array = SEATS.get(room_name, []).duplicate()
	seats.shuffle()
	var guests := mini(seats.size(), 4 if room_name == "karczma" else 2)
	for i in guests:
		var seat: Array = seats[i]
		var guest := Resident.make("gosc_%d" % (1 + i % 3))
		guest.seated = true
		guest.position = Travel.iso(seat[0], seat[1]) + Vector2(0, 0.5)
		guest.face(NpcSheet.towards(Travel.iso(seat[2] - seat[0], seat[3] - seat[1])))
		add_child(guest)
	if room_name == "karczma":
		_fill_free_seats(seats.slice(guests))
	match room_name:
		"karczma":
			_host("karczmarz", Vector2(2.6, 1.55))
			_spot("Karczmarz", Vector2(2.7, 2.6), TavernMenu.open)
			_spot("Na górę", Vector2(1.5, 1.2), _go_upstairs)
		"gildia":
			_host("mistrz", Vector2(4.5, 1.3))
			_spot("Mistrz gildii", Vector2(4.5, 2.5), GuildMenu.open)
			_spot("Zlecenia", Vector2(7.3, 0.7), GuildMenu.open)
		"pokoik":
			_spot("Śpij", Vector2(1.15, 1.2), _sleep)


## Towarzysze, którzy akurat nie są na misji, siedzą w karczmie. Jedno miejsce zostaje dla gracza.
func _fill_free_seats(seats: Array) -> void:
	var team := Roster.current()
	var here: Array[Companion] = []
	if team.state != Roster.COMING:
		here = team.chosen()
	here.append_array(team.resting())
	for someone in here:
		if seats.size() < 3:
			break
		var seat: Array = seats.pop_back()
		var direction := _seat_direction(seat)
		var figure := Character.new()
		figure.load_on_ready = false
		var holder := Node2D.new()
		holder.position = Travel.iso(seat[0], seat[1]) + Player.SEAT_FRONT
		figure.position = Player.seat_offset(direction)
		holder.add_child(figure)
		add_child(holder)
		figure.apply(someone.appearance())
		figure.wear(someone.gear())
		figure.seated = true
		figure.direction = direction
		var spot := TalkSpot.make(someone.name, TeamScreen.open.bind(someone.id))
		spot.position = holder.position
		add_child(spot)
	for seat: Array in seats:
		var spot := TalkSpot.make("Usiądź", Callable())
		spot.action = _sit.bind(seat, spot)
		spot.position = Travel.iso(seat[0], seat[1])
		add_child(spot)


func _seat_direction(seat: Array) -> int:
	return NpcSheet.towards(Travel.iso(seat[2] - seat[0], seat[3] - seat[1]))


## Pierwsze dotknięcie siada, następne zamawia coś do stołu.
func _sit(hud: TalkHud, seat: Array, spot: TalkSpot) -> void:
	if hud.player.seated:
		TavernMenu.open(hud)
		return
	hud.player.sit(Travel.iso(seat[0], seat[1]), _seat_direction(seat))
	spot.label = "Zamów"
	hud.player.stood_up.connect(func() -> void: spot.label = "Usiądź", CONNECT_ONE_SHOT)


func _host(look: String, at: Vector2) -> void:
	var sheet := NpcSheet.make(look)
	sheet.position = Travel.iso(at.x, at.y)
	sheet.direction = 1
	add_child(sheet)


func _spot(label: String, at: Vector2, action: Callable) -> void:
	var spot := TalkSpot.make(label, action)
	spot.position = Travel.iso(at.x, at.y)
	add_child(spot)


func _go_upstairs(hud: TalkHud) -> void:
	if Adventure.current().nights(Travel.place) > 0:
		Travel.upstairs(get_tree())
	else:
		hud.say("Karczmarz", "Hola! Pokoje są dla gości. Noc kosztuje %d złota." % Adventure.NIGHT_PRICE)


func _sleep(hud: TalkHud) -> void:
	if Adventure.current().nights(Travel.place) < 1:
		hud.say("Pokój", "Wynajem się skończył. Następną noc opłacisz u karczmarza na dole.")
		return
	hud.blink(func() -> void:
		Adventure.current().sleep(Travel.place)
		hud.player.fighter.revive()
		SavePoint.save("karczma", Travel.return_position)
		hud.say("Poranek", "Wypoczęty i zdrowy! Przez 15 minut skille odnawiają się o jedną piątą szybciej. Gra zapisana."))


func _sprite(key: String, path: String) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = load(path)
	sprite.centered = false
	sprite.scale = Vector2(0.5, 0.5)
	sprite.offset = Vector2(_offsets[key][0], _offsets[key][1])
	return sprite


func _furniture(item: String, at: Vector2) -> void:
	var half: Vector2 = SIZE[item]
	var path := "res://assets/interiors/props/%s.png" % item
	var sprite: Sprite2D
	if ResourceLoader.exists(path):
		sprite = _sprite(item, path)
	else:
		# rekwizyt wspólny z miasteczkiem
		var scene: Node2D = load("res://scenes/town/props/%s.tscn" % item).instantiate()
		scene.position = at
		add_child(scene)
		return
	var node: Node2D = StaticBody2D.new() if half != Vector2.ZERO else Node2D.new()
	node.position = at
	node.add_child(sprite)
	if half == Vector2.ZERO:
		node.z_index = 2 if item == "zyrandol" else -1      # żyrandol wisi nad głowami, dywan leży pod nogami
	else:
		var shape := CollisionPolygon2D.new()
		shape.polygon = PackedVector2Array([Travel.iso(-half.x, -half.y), Travel.iso(half.x, -half.y),
				Travel.iso(half.x, half.y), Travel.iso(-half.x, half.y)])
		node.add_child(shape)
	add_child(node)
	if LIGHTS.has(item):
		var light: Array = LIGHTS[item]
		Atmosphere.light(self, at + Vector2(0, -light[3]), light[0], light[1], light[2])


## Niewidzialne ściany wokół podłogi.
func _walls(size: Vector2) -> void:
	var body := StaticBody2D.new()
	for side: Rect2 in [Rect2(-1, -1, size.x + 2, 1.05), Rect2(-1, 0, 1.05, size.y + 1),
			Rect2(size.x, 0, 1, size.y + 1), Rect2(0, size.y, size.x, 1)]:
		var shape := CollisionPolygon2D.new()
		shape.polygon = PackedVector2Array([Travel.iso(side.position.x, side.position.y),
				Travel.iso(side.end.x, side.position.y), Travel.iso(side.end.x, side.end.y),
				Travel.iso(side.position.x, side.end.y)])
		body.add_child(shape)
	add_child(body)
