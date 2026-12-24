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
}

const ROOMS := {
	"dom": {"size": Vector2(4, 4), "items": [
		["dywan", 2.1, 1.9], ["kominek", 2.0, 0.36], ["regal", 3.4, 0.2], ["lozko", 0.55, 1.0],
		["kufer", 0.45, 2.3], ["stol", 2.7, 2.0], ["stolek", 2.05, 2.0], ["stolek", 3.4, 2.0]]},
	"karczma": {"size": Vector2(6, 5), "items": [
		["dywan", 4.2, 1.4], ["stojak_beczek", 0.6, 0.3], ["regal", 2.0, 0.2], ["kominek", 4.2, 0.36],
		["swiecznik", 5.6, 0.45], ["lada", 1.55, 1.2], ["stol", 1.4, 3.2], ["stolek", 0.7, 3.2],
		["stolek", 2.1, 3.2], ["stol", 4.4, 2.1], ["stolek", 3.7, 2.1], ["stolek", 5.1, 2.1],
		["stol", 4.6, 3.8], ["stolek", 3.9, 3.8], ["stolek", 5.35, 3.8], ["beczka", 0.35, 4.5]]},
	"kuznia": {"size": Vector2(5, 4), "items": [
		["palenisko", 1.3, 0.5], ["kowadlo", 1.9, 1.7], ["bron", 3.6, 0.18], ["kufer", 4.5, 0.6],
		["beczka", 0.4, 1.7], ["beczka", 0.4, 2.2], ["skrzynie", 4.45, 2.6], ["stol", 0.65, 3.2]]},
	"ratusz": {"size": Vector2(6, 6), "items": [
		["chodnik", 3.0, 4.0], ["regal", 0.9, 0.2], ["regal", 5.1, 0.2], ["stolek", 2.2, 0.8],
		["stolek", 3.0, 0.8], ["stolek", 3.8, 0.8], ["stol_dlugi", 3.0, 1.4], ["swiecznik", 1.3, 2.6],
		["swiecznik", 4.7, 2.6], ["kufer", 0.45, 4.4], ["lawka", 5.3, 3.6], ["lawka", 5.3, 4.8]]},
}

## Światło mebla: kolor, siła, wielkość, wysokość w pikselach.
const LIGHTS := {
	"kominek": [FIRE, 1.3, 1.9, 24.0], "palenisko": [FIRE, 1.4, 1.9, 44.0],
	"swiecznik": [CANDLE, 0.8, 1.3, 90.0], "stol": [CANDLE, 0.5, 0.8, 52.0],
	"stol_dlugi": [CANDLE, 0.7, 1.2, 52.0],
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
	night.color = Color(0.72, 0.68, 0.74)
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
	camera.zoom = Vector2(1.25, 1.25)
	camera.reset_smoothing.call_deferred()
	Atmosphere.light(player, Vector2(0, -40), Color(0.9, 0.85, 1.0), 0.45, 1.4).name = "HeroLight"
	Travel.trigger(self, Travel.iso(size.x / 2.0, size.y - 0.08), 16.0, Travel.leave.bind(get_tree()))
	add_child(HUD.instantiate())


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
		node.z_index = -1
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
