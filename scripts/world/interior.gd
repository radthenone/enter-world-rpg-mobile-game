extends Node2D
## Wnętrze budynku: składa plan z FloorPlans z modułów ścian, podłóg i mebli, a gracz przechodzi przez drzwi i po schodach.
##
## Każdy pokój to osobny węzeł. Pokoje rysują się od tylnego do przedniego, a pokój gracza ma z_index 0 dla mebli i postaci.
## Ściana, która zasłoniłaby pokój gracza, zamienia się w niski skrawek. Pozostałe pokoje są przyciemnione.

const PLAYER := preload("res://scenes/player.tscn")
const HUD := preload("res://scenes/hud.tscn")
const ART := "res://assets/interiors/%s/%s.png"
const GRASS := "res://assets/tiles/ground/grass.png"
const FIRE := Color(1.0, 0.55, 0.22)
const CANDLE := Color(1.0, 0.72, 0.4)

## Warstwy w obrębie pokoju.
const Z_WALL := 1
const Z_THINGS := 3
const Z_FRONT := 4
const Z_STEP := 6
## Jak daleko w górę ekranu sięga ściana, w kafelkach po obu osiach.
const WALL_REACH := 3.1
const DIM := Color(0.5, 0.47, 0.52)
const UNKNOWN := Color(0.2, 0.18, 0.24)
## Krypty i lochy są mroczniejsze od reszty budynku.
const GLOOM := Color(0.56, 0.56, 0.68)
const GLOOMY := ["krypta", "loch", "cela", "piwnica", "grobowiec"]
const STAIRS_UP := 2.4

## Kto w kuźni handluje i czym.
const SHOPS := {"kowal": "bron", "platnerz": "zbroja"}

## Gdzie na łóżku leży głowa, w pikselach od jego środka.
const PILLOWS := {"lozko": Vector2(26, -31), "lozko_w": Vector2(-26, -31), "prycza": Vector2(24, -22), "prycza_w": Vector2(-24, -22)}

## Światło mebla: kolor, siła, wielkość, wysokość w pikselach.
const LIGHTS := {
	"kominek": [FIRE, 1.2, 1.8, 24.0], "palenisko": [FIRE, 1.4, 1.9, 44.0], "kociol": [FIRE, 0.9, 1.1, 14.0],
	"swiecznik": [CANDLE, 0.7, 1.2, 90.0], "zyrandol": [CANDLE, 0.8, 2.6, 110.0], "oltarz": [CANDLE, 1.0, 2.0, 80.0],
}

var _plan: Dictionary
var _offsets: Dictionary
var _player: Player
var _hud: TalkHud
var _level := 0
var _room := ""
## Role, które na tym piętrze już mają swojego zleceniodawcę.
var _hired := {}
## Wszystko, co należy do bieżącego piętra.
var _floor: Node2D
## Nazwa pokoju -> {node, area, order, lights, near, title}.
var _rooms := {}
## Ściany: [pełny duszek, środek w kafelkach, drzwi albo null].
var _walls: Array = []
## Wyższe meble: [węzeł, środek w kafelkach, jak daleko zasłaniają]. Te z przednich pokoi blakną, gdy wchodzą na pokój gracza.
var _tall: Array = []
var _doors: Array[RoomDoor] = []
var _stairs: Array = []
var _here := ""
## Czy ludzie na tym piętrze są rozstawieni jak w nocy.
var _night := false
var _moving := false
var _seen := {}
var _curtain := ColorRect.new()
var _tone := CanvasModulate.new()


func _ready() -> void:
	y_sort_enabled = true
	var room := Travel.room
	# dawne zapisy pamiętają pokój na górze jako osobne wnętrze
	if room == "pokoik":
		room = "karczma"
		Travel.arrive = "sen"
	if not FloorPlans.has(room):
		room = "dom"
	if WorldMap.BUILDINGS.is_empty():
		WorldMap.build()
	_room = room
	_plan = FloorPlans.pick(room, Travel.place, Travel.return_position)
	_offsets = JSON.parse_string(FileAccess.get_file_as_string("res://assets/interiors/offsets.json"))
	RenderingServer.set_default_clear_color(Color(0.03, 0.025, 0.035))
	add_child(_tone)
	_dim()
	_player = PLAYER.instantiate()
	add_child(_player)
	_player.lamp.ambient = [Color(0.9, 0.85, 1.0), 0.24, 1.3]
	var hud := HUD.instantiate()
	add_child(hud)
	_hud = get_tree().get_first_node_in_group(&"talk_hud")
	_curtain.color = Color(0.02, 0.015, 0.025, 0.0)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(_curtain)
	hud.move_child(_curtain, 0)
	if Travel.arrive == "sen" and _plan["kind"] == "karczma":
		_show_level(1)
		for spot: TalkSpot in _floor.find_children("*", "TalkSpot", true, false):
			if spot.label == "Śpij":
				_place_player(WorldMap.cell_of(spot.position) + Vector2(0.15, 0.25))
	else:
		_show_level(0)
		_place_player(Vector2(_plan["exit"][0] + 0.5, _plan["exit"][1] + 0.25))
	Travel.arrive = ""


func _place_player(cell: Vector2) -> void:
	_player.position = Travel.iso(cell.x, cell.y)
	_player.reset_physics_interpolation()
	(_player.get_node(^"Camera") as Camera2D).reset_smoothing.call_deferred()
	_update_place(true)


## Wieczorem w izbach robi się ciemniej, a świece i kominki widać mocniej.
func _dim() -> void:
	_tone.color = Color(1.0, 0.96, 0.93).lerp(Color(0.54, 0.50, 0.64), DayTime.night())


func _physics_process(_delta: float) -> void:
	_dim()
	if _moving:
		return
	_update_place(false)
	_climb()
	if _night != DayTime.bedtime():
		_change_shift()


# ---------- budowa piętra ----------
func _show_level(index: int) -> void:
	if _floor:
		_floor.free()
	_level = index
	_floor = Node2D.new()
	_floor.y_sort_enabled = true
	add_child(_floor)
	_rooms.clear()
	_night = DayTime.bedtime()
	_hired.clear()
	_walls.clear()
	_tall.clear()
	_doors.clear()
	_stairs.clear()
	_here = ""
	var level: Dictionary = _plan["levels"][index]
	var doors := FloorPlans.arcade(_plan, level) if index == 0 else level["doors"] as Array
	var openings := {}
	for door: Array in doors:
		openings["%d,%d,%s" % [door[0], door[1], door[2]]] = door
	var owner_of := {}
	for id: String in level["rooms"]:
		var room: Array = level["rooms"][id]
		for x in range(room[0], room[0] + room[2]):
			for y in range(room[1], room[1] + room[3]):
				owner_of[Vector2i(x, y)] = id
	var way_out: Variant = _plan["exit"] if index == 0 else null
	var solid: Array[Rect2] = []
	var number := 0
	for id: String in _back_to_front(level["rooms"]):
		var room: Array = level["rooms"][id]
		var decor := RoomDecor.make(_plan, id, room, doors, level.get("stairs", []), way_out)
		_build_room(id, room, decor, number, openings, owner_of, way_out, solid)
		number += 1
	for stair: Array in level.get("stairs", []):
		_build_stairs(stair, owner_of, solid)
	var body := StaticBody2D.new()
	for mark in _merged(solid):
		body.add_child(_block(mark))
	_floor.add_child(body)
	if way_out:
		Travel.trigger(_floor, Travel.iso(way_out[0] + 0.5, way_out[1] + 1.12), 14.0, _leave)


func _leave() -> void:
	if not _moving:
		_moving = true
		Travel.leave(get_tree())


## Kolejność rysowania: pokój bardziej na północ albo na zachód jest z tyłu.
static func _back_to_front(rooms: Dictionary) -> Array:
	var left := rooms.keys()
	var result: Array = []
	while not left.is_empty():
		var chosen: String = left[0]
		for id: String in left:
			var area := _area(rooms[id])
			var last := left.all(func(other: String) -> bool:
				return other == id or not _behind(_area(rooms[other]), area))
			if last:
				chosen = id
				break
		result.append(chosen)
		left.erase(chosen)
	return result


static func _behind(a: Rect2, b: Rect2) -> bool:
	var north := a.end.y <= b.position.y or a.end.x <= b.position.x
	var south := b.end.y <= a.position.y or b.end.x <= a.position.x
	return north and not south


static func _area(room: Array) -> Rect2:
	return Rect2(room[0], room[1], room[2], room[3])


func _build_room(id: String, room: Array, decor: RoomDecor, order: int, openings: Dictionary, owner_of: Dictionary,
		way_out: Variant, solid: Array[Rect2]) -> void:
	var node := Node2D.new()
	node.name = id
	node.y_sort_enabled = true
	_floor.add_child(node)
	var area := _area(room)
	var theme: String = room[4]
	var info := {"node": node, "area": area, "order": order, "lights": [], "near": {id: true}, "title": room[5], "theme": theme, "tone": GLOOM if theme in GLOOMY else Color.WHITE}
	_rooms[id] = info
	var look: Array = _plan["look"]
	var own: Array = RoomDecor.OWN_LOOK.get(theme, ["", ""])
	var wall: String = own[0] if own[0] != "" else look[0]
	var ground: String = own[1] if own[1] != "" else look[1]
	var tint: Color = look[2] if own[0] == "" else Color.WHITE
	if _plan["kind"] == "zamek" and RoomDecor.NOBLE.has(theme):
		wall = "boazeria"
		ground = "parkiet"
		tint = (_plan["cloth"] as Color).lightened(0.72)
	_ground(node, area, ground)
	for item: Array in decor.carpets:
		_carpet(node, item[0], item[1])
	# ściany: północna i zachodnia pełne, od strony kamery tylko niski brzeg budynku
	var ornaments := decor.decor
	var turn := decor.rng.randi() % 7
	for side: String in ["n", "w"]:
		var count := int(area.size.x if side == "n" else area.size.y)
		for i in count:
			var cell := Vector2i(int(area.position.x) + i, int(area.position.y)) if side == "n" else Vector2i(int(area.position.x), int(area.position.y) + i)
			var beyond: String = owner_of.get(cell + (Vector2i.UP if side == "n" else Vector2i.LEFT), "")
			var door: Array = openings.get("%d,%d,%s" % [cell.x, cell.y, side], [])
			if not door.is_empty() and beyond != "":
				info["near"][beyond] = true
				if _rooms.has(beyond):
					_rooms[beyond]["near"][id] = true
				if door[3] == "otwarte":
					continue
			turn += 1
			var extra := ""
			var window := false
			if door.is_empty() and not _behind_board(theme, cell, side):
				window = beyond == "" and turn % 3 == 0 and not RoomDecor.DARK.has(theme)
				if not window and turn % 3 == 1 and not ornaments.is_empty():
					extra = ornaments[(turn / 3) % ornaments.size()]
			_wall(info, cell, side, wall, tint, door, window, extra, i == 0, i == count - 1, solid)
	for x in int(area.size.x):
		var cell := Vector2i(int(area.position.x) + x, int(area.end.y))
		if not owner_of.has(cell):
			var gate: bool = way_out is Array and way_out[0] == cell.x and way_out[1] == cell.y - 1
			_low_edge(node, Vector2(cell.x + 0.5, cell.y), "niskie_przejscie_" + wall if gate else "niski_" + wall, tint)
			_solid_edge(solid, cell, "n", gate)
			if gate:
				_carpet(node, Rect2(cell.x + 0.12, cell.y - 0.62, 0.76, 0.56), Color(0.45, 0.12, 0.13))
	for y in int(area.size.y):
		var cell := Vector2i(int(area.end.x), int(area.position.y) + y)
		if not owner_of.has(cell):
			_low_edge(node, Vector2(cell.x, cell.y + 0.5), "niski_" + wall + "_w", tint)
			_solid_edge(solid, cell, "w", false)
	for item: Array in decor.items:
		_furniture(info, item[0], Travel.iso(item[1].x, item[1].y))
	if theme == "ogrod":
		_light(info, Travel.iso(area.get_center().x, area.get_center().y), [Color(1.0, 0.93, 0.78), 0.3, 5.0, 0.0])
	_people(info, decor)


func _behind_board(theme: String, cell: Vector2i, side: String) -> bool:
	if theme != "gildia" or _plan["board"][2] != side:
		return false
	return absf((cell.x if side == "n" else cell.y) + 0.5 - _plan["board"][0 if side == "n" else 1]) < 2.4


func _wall(info: Dictionary, cell: Vector2i, side: String, style: String, tint: Color, door: Array, window: bool, ornament: String,
		first: bool, last: bool, solid: Array[Rect2]) -> void:
	var node: Node2D = info["node"]
	var tail := "" if side == "n" else "_w"
	var middle := Vector2(cell.x + 0.5, cell.y) if side == "n" else Vector2(cell.x, cell.y + 0.5)
	var kind: String = door[3] if not door.is_empty() else ""
	var passage := kind != "" and kind != "okienko"
	var name_ := "okienko_" + ("krata" if style == "krata" else "boazeria") if kind == "okienko" else "przejscie_" + style if passage else ("okno_" if window else "mur_") + style
	var base := _piece(node, "walls", ("niskie_przejscie_" if passage else "niski_") + style + tail, middle, Z_WALL)
	base.modulate = tint
	var full := _piece(node, "walls", name_ + tail, middle, Z_WALL)
	full.self_modulate = tint
	# słupki domykają narożniki
	for end: float in ([-0.5] if first else []) + ([0.5] if last else []):
		var corner := middle + (Vector2(end, 0) if side == "n" else Vector2(0, end))
		var stub := _piece(node, "walls", "niski_slupek_" + style, corner, Z_WALL)
		stub.modulate = tint
		var post := _piece(node, "walls", "slupek_" + style, corner, Z_WALL)
		post.modulate = tint
		post.reparent(full)
	var leaf: RoomDoor = null
	if passage:
		_solid_edge(solid, cell, side, true)
		if kind != "luk":
			leaf = _door(node, middle, side, {"drzwi": "drewno", "ozdobne": "ozdobne", "krata": "krata"}[kind], door[4] if door.size() > 4 else "")
	else:
		_solid_edge(solid, cell, side, false)
	if ornament != "":
		var thing := _piece(node, "props", ornament + tail, middle, Z_WALL)
		if ornament in ["d_sztandar", "d_proporzec"]:
			var cloth: Color = _plan["cloth"]
			thing.modulate = Color(cloth.r * 2.0, cloth.g * 2.0, cloth.b * 2.0)
		thing.reparent(full)
		if ornament == "d_pochodnia":
			_light(info, Travel.iso(middle.x, middle.y) + Vector2(0 if side == "n" else 8, -112), [FIRE, 0.75, 1.35, 0.0])
	_walls.append([full, middle, leaf])


func _door(node: Node2D, middle: Vector2, side: String, kind: String, lock: String) -> RoomDoor:
	var tail := "" if side == "n" else "_w"
	var door := RoomDoor.new()
	door.lock = lock
	door.building = Travel.place
	door.cell = middle
	door.position = Travel.iso(middle.x, middle.y)
	door.z_index = Z_WALL
	var body := StaticBody2D.new()
	var shape := _block(Rect2(-0.5, -0.12, 1.0, 0.16) if side == "n" else Rect2(-0.12, -0.5, 0.16, 1.0))
	body.add_child(shape)
	door.add_child(body)
	node.add_child(door)
	var sprites: Array = []
	for state: String in ["zamkniete", "otwarte", "niski"]:
		sprites.append(_sprite("drzwi_%s_%s%s" % [kind, state, tail], "walls"))
	var padlock := _sprite("klodka", "props")
	padlock.position = Vector2(0, -62)
	padlock.z_index = 2
	door.setup(sprites, padlock, shape)
	_doors.append(door)
	return door


func _build_stairs(stair: Array, owner_of: Dictionary, solid: Array[Rect2]) -> void:
	var x: float = stair[0]
	var y: float = stair[1]
	var info: Dictionary = _rooms[owner_of[Vector2i(stair[0], stair[1])]]
	var stony: bool = _plan["kind"] in ["zamek", "katedra", "warownia", "ratusz"]
	var kind := "kamien" if stony else "drewno"
	if stair[2] == "gora":
		_piece(info["node"], "props", "schody_" + kind, Vector2(x + 0.5, y), Z_WALL)
		solid.append(Rect2(x + 0.98, y, 0.12, 2.3))
	else:
		_piece(info["node"], "props", "otwor_" + kind, Vector2(x + 0.5, y + 1.0), Z_WALL)
		_piece(info["node"], "props", "porecz_dluga_w", Vector2(x + 1.05, y + 2.0), Z_THINGS)
		_piece(info["node"], "props", "porecz", Vector2(x + 0.52, y + 3.05), Z_THINGS)
		solid.append(Rect2(x + 1.0, y + 1.0, 0.1, 2.1))
		solid.append(Rect2(x, y + 3.0, 1.1, 0.1))
	_stairs.append([Rect2(x, y, 1.0, STAIRS_UP) if stair[2] == "gora" else Rect2(x, y + 1.0, 1.0, 2.0), stair[2] == "gora", stair[3]])


# ---------- części ----------
func _sprite(key: String, folder: String) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = load(ART % [folder, key])
	sprite.centered = false
	sprite.scale = Vector2(0.5, 0.5)
	sprite.offset = Vector2(_offsets[key][0], _offsets[key][1])
	return sprite


func _piece(node: Node2D, folder: String, key: String, cell: Vector2, layer: int) -> Sprite2D:
	var sprite := _sprite(key, folder)
	sprite.position = Travel.iso(cell.x, cell.y)
	sprite.z_index = layer
	node.add_child(sprite)
	return sprite


func _low_edge(node: Node2D, cell: Vector2, key: String, tint: Color) -> void:
	_piece(node, "walls", key, cell, Z_FRONT).modulate = tint


static func _corners(mark: Rect2) -> PackedVector2Array:
	return PackedVector2Array([Travel.iso(mark.position.x, mark.position.y), Travel.iso(mark.end.x, mark.position.y),
			Travel.iso(mark.end.x, mark.end.y), Travel.iso(mark.position.x, mark.end.y)])


func _ground(node: Node2D, area: Rect2, kind: String) -> void:
	var ground := _patch(node, area, load(GRASS if kind == "trawa" else ART % ["floors", "podloga_" + kind]), 7.0 if kind == "trawa" else 4.0)
	ground.z_index = 0
	# miękki cień pod ścianami
	for strip: Rect2 in [Rect2(area.position, Vector2(area.size.x, 0.6)), Rect2(area.position, Vector2(0.6, area.size.y))]:
		var shade := Polygon2D.new()
		shade.polygon = _corners(strip)
		var dark := Color(0.03, 0.01, 0.05, 0.42)
		var clear := Color(dark, 0.0)
		shade.vertex_colors = PackedColorArray([dark, dark, clear, clear] if is_equal_approx(strip.size.y, 0.6) else [dark, clear, clear, dark])
		node.add_child(shade)


func _patch(node: Node2D, mark: Rect2, texture: Texture2D, tiles: float) -> Polygon2D:
	var patch := Polygon2D.new()
	patch.polygon = _corners(mark)
	patch.texture = texture
	patch.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	patch.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var unit := texture.get_size() / tiles
	patch.uv = PackedVector2Array([mark.position * unit, Vector2(mark.end.x, mark.position.y) * unit, mark.end * unit, Vector2(mark.position.x, mark.end.y) * unit])
	node.add_child(patch)
	return patch


func _carpet(node: Node2D, mark: Rect2, color: Color) -> void:
	var cloth: Texture2D = load(ART % ["floors", "podloga_sukno"])
	var step := 0
	for part: Array in [[0.0, color.darkened(0.45)], [0.05, color * 1.1], [0.13, Color(0.85, 0.62, 0.28)], [0.16, color * 0.98]]:
		if mark.size.x > part[0] * 2.4 and mark.size.y > part[0] * 2.4:
			var patch := _patch(node, mark.grow(-part[0]), cloth, 4.0)
			patch.color = Color(part[1], 1.0)
			patch.z_index = Z_WALL
			step += 1


func _furniture(info: Dictionary, item: String, at: Vector2) -> void:
	var half := RoomDecor.half(item)
	var path := ART % ["props", item]
	if not ResourceLoader.exists(path):
		# rekwizyt wspólny z miasteczkiem
		var scene: Node2D = load("res://scenes/town/props/%s.tscn" % item).instantiate()
		scene.position = at
		scene.z_index = Z_THINGS
		info["node"].add_child(scene)
		return
	var node: Node2D = StaticBody2D.new() if half != Vector2.ZERO else Node2D.new()
	node.position = at
	node.add_child(_sprite(item, "props"))
	node.z_index = Z_THINGS
	if item.begins_with("tablica"):
		node.z_index = Z_WALL      # wisi na ścianie, więc nie zasłania stojących przed nią
	elif half == Vector2.ZERO:
		node.z_index = Z_THINGS + 1 if item == "zyrandol" else Z_WALL      # żyrandol wisi nad głowami
	if item == "zyrandol":
		node.modulate.a = 0.85
	if half != Vector2.ZERO:
		node.add_child(_block(Rect2(-half, half * 2.0)))
	info["node"].add_child(node)
	if node.z_index >= Z_THINGS:
		var sprite := node.get_child(0) as Sprite2D
		_tall.append([node, WorldMap.cell_of(at), (-sprite.offset.y * 0.5 - 16.0) / 64.0, node.modulate.a])
	var light: Array = LIGHTS.get(item.trim_suffix("_w"), [])
	if not light.is_empty():
		_light(info, at + Vector2(0, -light[3]), light)


func _light(info: Dictionary, at: Vector2, light: Array) -> void:
	info["lights"].append(Atmosphere.light(info["node"], at, light[0], light[1], light[2]))


static func _block(mark: Rect2) -> CollisionPolygon2D:
	var shape := CollisionPolygon2D.new()
	shape.polygon = _corners(mark)
	return shape


## Kolizja krawędzi kafelka; przejście zostawia tylko ościeża.
static func _solid_edge(solid: Array[Rect2], cell: Vector2i, side: String, passage: bool) -> void:
	for span: Array in ([[0.0, 0.08], [0.92, 1.0]] if passage else [[0.0, 1.0]]):
		solid.append(Rect2(cell.x + span[0], cell.y - 0.12, span[1] - span[0], 0.16) if side == "n"
				else Rect2(cell.x - 0.12, cell.y + span[0], 0.16, span[1] - span[0]))


## Łączy stykające się odcinki, żeby postać nie zahaczała o łączenia.
static func _merged(parts: Array[Rect2]) -> Array[Rect2]:
	var result: Array[Rect2] = []
	for part in parts:
		var joined := false
		for i in result.size():
			var other := result[i]
			var row := is_equal_approx(other.position.y, part.position.y) and is_equal_approx(other.size.y, part.size.y) \
					and (is_equal_approx(other.end.x, part.position.x) or is_equal_approx(part.end.x, other.position.x))
			var column := is_equal_approx(other.position.x, part.position.x) and is_equal_approx(other.size.x, part.size.x) \
					and (is_equal_approx(other.end.y, part.position.y) or is_equal_approx(part.end.y, other.position.y))
			if row or column:
				result[i] = other.merge(part)
				joined = true
				break
		if not joined:
			result.append(part)
	return result


# ---------- gdzie jest gracz ----------
func _update_place(at_once: bool) -> void:
	var cell := WorldMap.cell_of(_player.position)
	for door in _doors:
		door.update(cell)
	var now := _here
	for id: String in _rooms:
		if (_rooms[id]["area"] as Rect2).has_point(cell):
			now = id
	if now == _here or now == "":
		return
	_here = now
	var here: Dictionary = _rooms[now]
	_player.lamp.dark = 1.0 if here["theme"] in GLOOMY else 0.0
	for id: String in _rooms:
		var room: Dictionary = _rooms[id]
		var node: Node2D = room["node"]
		node.z_index = (room["order"] - here["order"]) * Z_STEP - Z_THINGS
		# przez okienka gildii widać urzędników w kantorze
		var glimpse: bool = room["theme"] == "kantor" and here["theme"] == "gildia"
		var known: bool = glimpse or here["near"].has(id) and not _locked_between(id)
		for light: PointLight2D in room["lights"]:
			light.visible = known
		_fade(node, "modulate", room["tone"] if id == now or glimpse else DIM if known or _seen.has("%d%s" % [_level, id]) else UNKNOWN, at_once)
	for wall: Array in _walls:
		var low := _covers(wall[1], here["area"])
		if wall[2]:
			(wall[2] as RoomDoor).set_low(low)
		_fade(wall[0], "modulate", Color(1, 1, 1, 0.0 if low else 1.0), at_once)
	for thing: Array in _tall:
		var inside: bool = (here["area"] as Rect2).has_point(thing[1])
		var shown: float = 0.22 if not inside and _covers(thing[1], here["area"], thing[2]) else thing[3]
		_fade(thing[0], "modulate", Color(1, 1, 1, shown), at_once)
	var key := "%d%s" % [_level, now]
	if not _seen.has(key):
		_seen[key] = true
		if _hud and _rooms.size() > 1:
			_hud.get_parent().toast(here["title"])


func _locked_between(id: String) -> bool:
	var area: Rect2 = (_rooms[id]["area"] as Rect2).grow(0.05)
	var mine: Rect2 = (_rooms[_here]["area"] as Rect2).grow(0.05)
	for door in _doors:
		if area.has_point(door.cell) and mine.has_point(door.cell):
			return door.locked()
	return false


## Czy ściana w tym miejscu zasłoniłaby kawałek pokoju, stojąc między nim a kamerą.
static func _covers(wall: Vector2, area: Rect2, reach := WALL_REACH) -> bool:
	var inner := area.grow(-0.05)
	var step := 0.2
	while step < reach:
		if inner.has_point(wall - Vector2(step, step)):
			return true
		step += 0.2
	return false


func _fade(node: Node, property: String, value: Color, at_once: bool) -> void:
	if at_once:
		node.set(property, value)
	elif node.get(property) != value:
		create_tween().tween_property(node, property, value, 0.22)


# ---------- schody ----------
## Na schodach postać unosi się ze stopniami, a w połowie biegu przechodzi na drugie piętro.
func _climb() -> void:
	if _player.seated:
		return
	var cell := WorldMap.cell_of(_player.position)
	var lift := 0.0
	for stair: Array in _stairs:
		var area: Rect2 = stair[0]
		if cell.x < area.position.x - 0.2 or cell.x > area.end.x or cell.y < area.position.y or cell.y > area.end.y:
			continue
		var part := (area.end.y - cell.y) / area.size.y if stair[1] else (cell.y - area.position.y) / area.size.y
		lift = part * (148.0 if stair[1] else -110.0)
		if part > 0.6:
			_change_level(stair[2], stair[1])
			break
	(_player.get_node(^"Visual") as Node2D).position.y = -lift


func _change_level(target: int, up: bool) -> void:
	_moving = true
	_player.set_physics_process(false)
	var tween := create_tween()
	tween.tween_property(_curtain, "color:a", 1.0, 0.16)
	tween.tween_callback(func() -> void:
		var from := _level
		_show_level(target)
		(_player.get_node(^"Visual") as Node2D).position.y = 0.0
		for stair: Array in _plan["levels"][target]["stairs"]:
			if stair[3] == from:
				# z dołu wychodzi się przed otworem w podłodze, z góry u stóp schodów
				_place_player(Vector2(stair[0] + 0.5, stair[1] + (0.5 if up else 2.85)))
		_player.set_physics_process(true)
		_moving = false)
	tween.tween_property(_curtain, "color:a", 0.0, 0.22)


# ---------- ludzie i miejsca, w których można coś zrobić ----------
func _people(info: Dictionary, decor: RoomDecor) -> void:
	info["decor"] = decor
	info["people"] = [] as Array[Node2D]
	_place_people(info, decor)
	_hosts(info, decor)


## Wieczorem część ludzi kładzie się spać, a rano wstaje: rozstawia ich od nowa, bez gospodarzy i gości.
func _change_shift() -> void:
	_night = DayTime.bedtime()
	for role: String in _hired.keys():
		if role not in Household.HOSTS:
			_hired.erase(role)
	for info: Dictionary in _rooms.values():
		for figure: Node2D in info["people"]:
			figure.queue_free()
		info["people"].clear()
		_place_people(info, info["decor"])


## Łóżka w pokoju: [mebel, miejsce]. Łóżko w pokoju gracza jest jego.
func _beds(decor: RoomDecor) -> Array:
	if decor.spots.any(func(spot: Array) -> bool: return spot[2] == "sen"):
		return []
	return decor.items.filter(func(item: Array) -> bool: return PILLOWS.has(item[0]))


## Miejsce, w którym staje się po wstaniu z łóżka: przy jego boku, a gdy tam ciasno, tam gdzie ta osoba stoi za dnia.
func _beside(decor: RoomDecor, bed: Array, usual: Vector2) -> Vector2:
	var half := RoomDecor.half(bed[0]) + Vector2(0.28, 0.28)
	for way: Vector2 in [Vector2(half.x, 0), Vector2(0, half.y), Vector2(-half.x, 0), Vector2(0, -half.y)]:
		var spot: Vector2 = bed[1] + way
		var mark := Rect2(spot - Vector2(0.15, 0.15), Vector2(0.3, 0.3))
		if decor.area.encloses(mark) and not decor.items.any(func(item: Array) -> bool:
				var other := RoomDecor.half(item[0])
				return Rect2(item[1] - other, other * 2.0).intersects(mark)):
			return spot
	return usual


func _place_people(info: Dictionary, decor: RoomDecor) -> void:
	var node: Node2D = info["node"]
	var cells: AStarGrid2D = null
	var beds := _beds(decor)
	for someone: Array in decor.people:
		var spot: Vector2 = someone[2]
		var figure: Node2D
		if someone[1] == "":
			var sheet := NpcSheet.make(someone[0])
			sheet.direction = 1 if someone[4] == Vector2(0.5, 1) else NpcSheet.towards(Travel.iso(someone[4].x, someone[4].y))
			figure = sheet
		else:
			var resident := Resident.make(someone[0])
			resident.role = someone[1]
			var gives := _gives(someone[1], info)
			var in_bed: bool = _night and not beds.is_empty() and someone[1] in IndoorLines.IN_BED
			var sleeps: bool = in_bed or _night and someone[1] not in IndoorLines.NIGHT_SHIFT
			# nocą zostają ci, na których czekają misje i zakupy, oraz śpiący we własnym łóżku
			if sleeps and not in_bed and not gives and not (someone[1] in SHOPS and _plan["kind"] == "kuznia"):
				resident.free()
				continue
			if gives:
				resident.hire(_giver(someone[1]))
			if someone[1] in SHOPS and _plan["kind"] == "kuznia":
				resident.shop = SHOPS[someone[1]]
				resident.giver = _giver(someone[1])
			figure = resident
			if in_bed:
				var bed: Array = beds.pop_front()
				var beside := _beside(decor, bed, spot)
				resident.lie_down(PILLOWS[bed[0]], Travel.iso(beside.x, beside.y))
				# tuż przed łóżkiem w kolejności rysowania
				spot = bed[1] + Vector2(0.01, 0.01)
			elif sleeps:
				resident.add_body()
				resident.face(0)
				resident.doze()
			elif someone[3]:
				if cells == null:
					cells = _walkable(decor)
				spot = spot.floor() + Vector2(0.5, 0.5)
				resident.stay_inside(cells)
			else:
				resident.add_body()
				resident.face(NpcSheet.towards(Travel.iso(someone[4].x, someone[4].y)) if someone[4] != Vector2(0.5, 1) else decor.rng.randi() % 8)
		figure.position = Travel.iso(spot.x, spot.y)
		figure.z_index = Z_THINGS
		node.add_child(figure)
		info["people"].append(figure)


func _hosts(info: Dictionary, decor: RoomDecor) -> void:
	var node: Node2D = info["node"]
	var actions := {"karczmarz": _host.bind("karczmarz", TavernMenu.open), "sen": _sleep, "tablica": BoardScreen.open, "okienko": GuildMenu.open, "mistrz": _host.bind("mistrz", GuildMenu.master),
		"szambelan": _host.bind("szambelan", _chamberlain),
		"krol": _host.bind("krol", _speak.bind("krol")), "krolowa": _host.bind("krolowa", _speak.bind("krolowa"))}
	for item: Array in decor.spots:
		_spot(node, item[0], item[1], actions[item[2]])
		if item[2] in Household.HOSTS and _gives(item[2], info):
			var badge := QuestBadge.make(_giver(item[2]), 96.0)
			badge.position += Travel.iso(item[1].x, item[1].y)
			badge.z_index = Z_FRONT
			node.add_child(badge)
	if decor.theme in ["karczma", "biesiada", "gildia"]:
		var seats := decor.seats.duplicate()
		seats.shuffle()
		var guests := mini(seats.size() / 2, 5 if decor.theme == "karczma" else 3)
		for i in guests:
			var seat: Array = seats[i]
			var guest := Resident.make("gosc_%d" % (1 + i % 3))
			guest.seated = true
			guest.position = Travel.iso(seat[0], seat[1]) + Vector2(0, 0.5)
			guest.z_index = Z_THINGS
			guest.face(_seat_direction(seat))
			node.add_child(guest)
		if decor.theme == "karczma":
			_fill_free_seats(node, seats.slice(guests))


## Wolne kafelki pokoju dla tych, którzy po nim chodzą.
func _walkable(decor: RoomDecor) -> AStarGrid2D:
	var cells := AStarGrid2D.new()
	cells.region = Rect2i(decor.area)
	cells.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	cells.update()
	var blocked: Array[Rect2] = []
	for item: Array in decor.items:
		var half := RoomDecor.half(item[0])
		if half != Vector2.ZERO:
			blocked.append(Rect2(item[1] - half, half * 2.0).grow(0.12))
	for stair: Array in _plan["levels"][_level].get("stairs", []):
		blocked.append(Rect2(stair[0], stair[1], 1.1, 3.0))
	for x in range(cells.region.position.x, cells.region.end.x):
		for y in range(cells.region.position.y, cells.region.end.y):
			for mark in blocked:
				if mark.intersects(Rect2(x + 0.3, y + 0.3, 0.4, 0.4)):
					cells.set_point_solid(Vector2i(x, y))
	return cells


func _giver(role: String) -> Dictionary:
	var cell := WorldMap.cell_of(Travel.return_position)
	var town := Routes.town_at(cell, 1.0)
	return Errands.giver(role, Travel.place, "" if town.is_empty() else town[0], cell, _room)


## Misje zleca tylko pierwsza osoba o danej roli, do której da się dojść bez klucza.
func _gives(role: String, info: Dictionary) -> bool:
	var home: Dictionary = Household.of(_room, Travel.place, Travel.return_position).get(role, {})
	return not home.is_empty() and home["level"] == _level and _rooms.get(home["id"], {}) == info and not _hired.has(role) and _hire(role)


func _hire(role: String) -> bool:
	_hired[role] = true
	return true


## Gospodarz z własnym oknem: najpierw misje, potem jego zwykłe sprawy.
func _host(hud: TalkHud, role: String, usual: Callable) -> void:
	var plain := role in ["krol", "krolowa"]
	if not Errands.talk(hud, _giver(role), "Porozmawiaj" if plain else "Inne sprawy", usual.bind(hud), not plain):
		usual.call(hud)


func _speak(hud: TalkHud, role: String) -> void:
	hud.say(IndoorLines.title(role), IndoorLines.pick(role))


## Szambelan ma klucz do komnaty gościnnej.
func _chamberlain(hud: TalkHud) -> void:
	var state := Adventure.current()
	if state.opens("goscinna", Travel.place):
		hud.say("Szambelan", "Komnata gościnna jest twoja, drzwi po prawej stronie holu. Król przyjmuje w sali tronowej, za ogrodem.")
		return
	var panel := MenuPanel.new()
	panel.title = "Szambelan"
	panel.note = "Szambelan: Witaj na zamku. Sala tronowa jest na północ, za ogrodem. Życzysz sobie komnaty?"
	panel.rows = func() -> Array:
		return [["Klucz do komnaty gościnnej", "Na stałe, tylko w tym zamku", "%d zł" % Adventure.CHAMBER_PRICE, state.gold >= Adventure.CHAMBER_PRICE, func() -> void:
			if state.pay(Adventure.CHAMBER_PRICE):
				state.give_key("goscinna", Travel.place)
				panel.close()
				hud.say("Szambelan", "Oto klucz. Drzwi po prawej stronie holu.")]]
	hud.open_panel(panel)


## Towarzysze, którzy akurat nie są na misji, siedzą w karczmie. Jedno miejsce zostaje dla gracza.
func _fill_free_seats(node: Node2D, seats: Array) -> void:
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
		holder.z_index = Z_THINGS
		node.add_child(holder)
		figure.apply(someone.appearance())
		figure.wear(someone.gear())
		figure.seated = true
		figure.direction = direction
		var spot := TalkSpot.make(someone.name, TeamScreen.open.bind(someone.id))
		spot.position = holder.position
		node.add_child(spot)
	for seat: Array in seats:
		var spot := TalkSpot.make("Usiądź", Callable())
		spot.action = _sit.bind(seat, spot)
		spot.position = Travel.iso(seat[0], seat[1])
		node.add_child(spot)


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


func _spot(node: Node2D, label: String, at: Vector2, action: Callable) -> void:
	var spot := TalkSpot.make(label, action)
	spot.position = Travel.iso(at.x, at.y)
	node.add_child(spot)


func _sleep(hud: TalkHud) -> void:
	if Adventure.current().nights(Travel.place) < 1:
		hud.say("Pokój", "Wynajem się skończył. Następną noc opłacisz u karczmarza na dole.")
		return
	hud.blink(func() -> void:
		Adventure.current().sleep(Travel.place)
		DayTime.sleep()
		hud.player.fighter.revive()
		SavePoint.save("karczma", Travel.return_position)
		hud.say("Poranek", "Wypoczęty i zdrowy! Przez 15 minut skille odnawiają się o jedną piątą szybciej. Gra zapisana."))
