class_name World
extends Node2D
## Rysuje dużą mapę z danych WorldMap. Podłoże powstaje raz, a drzewa, budynki
## i światła tylko w pobliżu postaci, żeby telefon nie liczył całego świata.

signal place_changed(place: String)

const TILES := "res://assets/tiles/podloze.tres"
const ART := "res://assets/world/%s.png"
const FIRE := Color(1.0, 0.55, 0.22)
const LAMP := Color(1.0, 0.7, 0.38)
const RUNE := Color(0.35, 0.9, 0.85)

## Kształt podstawy w kafelkach (połowa boku x, y). Zero oznacza brak kolizji.
const SIZE := {
	"chata_1": Vector2(1.4, 1.4), "chata_2": Vector2(1.4, 1.4), "dom_kamienny_1": Vector2(1.5, 1.5),
	"dom_kamienny_2": Vector2(1.5, 1.5), "warownia": Vector2(2.25, 2.25), "katedra": Vector2(2.35, 2.45),
	"baszta": Vector2(0.64, 0.64), "mur_x": Vector2(0.5, 0.2), "mur_y": Vector2(0.2, 0.5), "luk_bramy": Vector2.ZERO,
	"kopalnia": Vector2(1.5, 1.2), "krypta": Vector2(1.0, 1.0), "latarnia_morska": Vector2(0.95, 0.95),
	"ruina": Vector2.ZERO, "pomnik": Vector2(0.65, 0.65), "nagrobek_1": Vector2(0.2, 0.12),
	"nagrobek_2": Vector2(0.18, 0.14), "nagrobek_3": Vector2(0.45, 0.1), "menhir_1": Vector2(0.32, 0.24),
	"menhir_2": Vector2(0.32, 0.24), "ognisko": Vector2(0.35, 0.35), "woz": Vector2(0.75, 0.45),
	"namiot": Vector2(0.65, 0.55), "sieci": Vector2(0.65, 0.08), "lodz": Vector2.ZERO, "molo": Vector2.ZERO,
	"most_x": Vector2.ZERO, "most_y": Vector2.ZERO, "skala_1": Vector2(0.85, 0.85), "skala_2": Vector2(0.85, 0.85),
	"skala_3": Vector2(0.55, 0.55), "sosna_snieg": Vector2(0.15, 0.15), "brama_slup": Vector2(0.24, 0.24),
	"zamek": Vector2(3.95, 3.95), "gildia": Vector2(2.05, 2.05), "stajnia": Vector2(1.9, 1.9), "fontanna": Vector2(1.0, 1.0),
	"wiatrak": Vector2(1.05, 1.05), "luk_bramy_y": Vector2.ZERO, "kamienica_1": Vector2(1.38, 1.38), "kamienica_2": Vector2(1.38, 1.38),
	"kamienica_3": Vector2(1.38, 1.38), "kamienica_4": Vector2(1.38, 1.38),
}
const SCENES := {
	"karczma": "buildings", "kuznia": "buildings", "dom_fioletowy": "buildings", "dom_czerwony": "buildings",
	"dom_zielony": "buildings", "dom_niebieski": "buildings", "ratusz": "buildings", "drogowskaz": "props", "latarnia": "props",
	"studnia": "props", "stragan_niebieski": "props", "stragan_czerwony": "props", "beczki": "props", "beczka": "props",
	"skrzynie": "props", "siano": "props", "lawka": "props", "plot_x": "props", "plot_y": "props", "sosna": "props",
	"drzewo_1": "props", "drzewo_2": "props", "drzewo_3": "props", "drzewo_4": "props", "drzewo_5": "props", "drzewo_6": "props", "kamien": "props", "krzak": "props",
	"kwiaty_1": "props", "kwiaty_2": "props",
}
## Rzeczy leżące na ziemi, zawsze pod postacią.
const FLAT := ["molo", "most_x", "most_y"]
## Rzeczy, które robią się przezroczyste, gdy zasłaniają postać.
const FADES := ["drzewo_4", "drzewo_5", "drzewo_6", "sosna", "karczma", "kuznia", "dom_fioletowy", "stragan_niebieski", "stragan_czerwony", "chata_1", "chata_2",
	"dom_kamienny_1", "dom_kamienny_2", "warownia", "katedra", "baszta", "mur_x", "mur_y", "luk_bramy", "kopalnia",
	"krypta", "latarnia_morska", "ruina", "skala_1", "skala_2",
	"dom_czerwony", "dom_zielony", "dom_niebieski", "ratusz", "zamek", "gildia", "stajnia", "wiatrak", "luk_bramy_y",
	"kamienica_1", "kamienica_2", "kamienica_3", "kamienica_4"]
## Światła: [przesunięcie w pikselach, kolor, siła, wielkość, czy migocze].
const LIGHTS := {
	"latarnia": [Vector2(0, -98), LAMP, 1.1, 1.5, true], "karczma": [Vector2(0, 40), LAMP, 0.55, 1.5, false],
	"kuznia": [Vector2(-134, 30), FIRE, 1.5, 1.3, true], "chata_1": [Vector2(0, 40), LAMP, 0.5, 1.4, false],
	"chata_2": [Vector2(0, 40), LAMP, 0.5, 1.4, false], "dom_kamienny_1": [Vector2(0, 40), LAMP, 0.5, 1.4, false],
	"dom_kamienny_2": [Vector2(0, 40), LAMP, 0.5, 1.4, false], "dom_fioletowy": [Vector2(0, 40), LAMP, 0.5, 1.4, false],
	"zamek": [Vector2(-125, 130), LAMP, 1.0, 2.6, false], "gildia": [Vector2(-60, 60), LAMP, 0.7, 1.7, false],
	"ratusz": [Vector2(-60, 60), LAMP, 0.6, 1.6, false], "stajnia": [Vector2(-60, 60), LAMP, 0.45, 1.3, false],
	"warownia": [Vector2(-60, 70), LAMP, 0.7, 2.0, false], "katedra": [Vector2(-70, 70), Color(0.75, 0.6, 1.0), 0.9, 2.4, false],
	"latarnia_morska": [Vector2(0, -235), LAMP, 1.6, 3.4, true], "kopalnia": [Vector2(-20, 20), FIRE, 0.9, 1.2, true],
	"pomnik": [Vector2(0, 0), FIRE, 0.9, 1.0, true], "ognisko": [Vector2(0, -12), FIRE, 1.6, 1.8, true],
	"krypta": [Vector2(50, 20), Color(0.4, 0.9, 0.65), 0.6, 0.9, false], "menhir_1": [Vector2(-10, -30), RUNE, 0.55, 0.7, false],
}

const GROUND_SHADER := """
shader_type canvas_item;
// Kafelek mówi tylko, gdzie jest bruk (R), droga (G), woda (B) i pole (R i G). Ziemię malują bezszwowe tekstury
// ułożone na całej mapie, więc nie widać siatki kafelków.
uniform sampler2D grass : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D cobble : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D path : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D water : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D field : source_color, repeat_enable, filter_linear_mipmap;
// Mapa krain: kolor to odcień trawy, a alfa to ilość śniegu.
uniform sampler2D lands : filter_linear, repeat_disable;
uniform vec2 origin;
uniform vec2 extent;
varying vec2 cell;
void vertex() {
	vec2 at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy / vec2(64.0, 32.0);
	cell = vec2(at.x + at.y, at.y - at.x) * 0.5;
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec4 mask = COLOR;
	vec4 land = texture(lands, (cell - origin) / extent);
	vec2 uv = cell / 3.0;
	float rough = (noise(cell * 5.0) * 0.6 + noise(cell * 13.0) * 0.4 - 0.5) * 0.42;
	float crop = step(0.9, min(mask.r, mask.g));
	float stone = mask.r * (1.0 - crop) + rough * 0.6, dirt = mask.g * (1.0 - crop) + rough, wet = mask.b + rough * 0.8;
	float road = max(stone, dirt);
	// trawa: dwie skale tej samej tekstury, żeby wzór się nie powtarzał
	vec3 green = mix(texture(grass, uv).rgb, texture(grass, uv.yx * 0.37 + 0.3).rgb, 0.45);
	green *= land.rgb * 2.0;
	float snow = smoothstep(0.30, 0.55, land.a + (noise(cell * 1.7) - 0.5) * 0.35);
	vec3 white = mix(vec3(0.80, 0.86, 0.97), vec3(0.97, 0.98, 1.0), smoothstep(0.35, 0.6, noise(cell * 2.3) * 0.6 + noise(cell * 6.0) * 0.4));
	green = mix(green, white, snow);
	// przy drodze i wodzie trawa rzuca wąski cień
	vec3 c = green * (1.0 - 0.22 * smoothstep(0.30, 0.5, max(road, wet)));
	vec3 soft = mix(vec3(1.0), land.rgb * 2.0, 0.35);
	c = mix(c, texture(path, uv).rgb * soft * mix(0.80, 1.0, smoothstep(0.5, 0.62, dirt)), smoothstep(0.48, 0.52, dirt));
	c = mix(c, texture(cobble, uv).rgb * soft * mix(0.78, 1.0, smoothstep(0.5, 0.60, stone)), smoothstep(0.48, 0.52, stone));
	c = mix(c, white, snow * 0.45 * step(0.48, road) * smoothstep(0.45, 0.6, noise(cell * 3.1)));
	c = mix(c, texture(field, uv).rgb * soft, crop);
	if (wet > 0.47) {
		vec2 flow = vec2(sin(TIME * 0.5 + cell.y * 2.0), cos(TIME * 0.4 + cell.x * 2.0)) * 0.012;
		vec3 blue = mix(texture(water, uv + flow + TIME * 0.006).rgb, texture(water, uv.yx * 0.7 - flow).rgb, 0.4);
		float shore = 1.0 - smoothstep(0.5, 0.78, wet);
		blue = mix(blue, vec3(0.62, 0.86, 0.90), shore * 0.55);
		float foam = smoothstep(0.05, 0.0, abs(wet - 0.60 - 0.03 * sin(TIME * 1.4 + cell.x * 3.0)));
		c = mix(c, mix(blue * mix(vec3(1.0), land.rgb * 2.0, 0.25), vec3(1.0), foam * 0.75), smoothstep(0.47, 0.5, wet));
	}
	COLOR = vec4(c, mask.a);
}
"""
const GROUND_TEXTURES := "res://assets/tiles/ground/%s.png"

## Kawałek mapy powstaje, gdy jest na ekranie albo tuż za nim. To połowa kawałka i zapas na wysokie budynki.
const LOAD_MARGIN := Vector2(740, 640)
const KEEP_EXTRA := Vector2(350, 300)

## Gotowe opisy rzeczy; zostają w pamięci, więc powrót z wnętrza jest szybki.
static var _kinds := {}
static var _lands: ImageTexture
static var _offsets := {}

var place := ""

var _loaded := {}
var _tiles: TileSet
var _ground_look: ShaderMaterial
var _waiting: Array[Vector2i] = []
var _last_check := Vector2.INF

@onready var _player: Node2D = $"../Player"


func _ready() -> void:
	y_sort_enabled = true
	WorldMap.build()
	_prepare_ground()
	_add_border()
	_refresh.call_deferred(true)


func _process(_delta: float) -> void:
	if _player.position.distance_squared_to(_last_check) > 64.0 * 64.0:
		_refresh(false)
	# najwyżej jeden kawałek na klatkę, żeby gra nie szarpała
	if not _waiting.is_empty():
		_build(_waiting.pop_front())


## Kiedy tłem jest śnieg, zamiast iskier pada śnieg.
func is_snowy() -> bool:
	var cell := WorldMap.cell_of(_player.position)
	return WorldMap.snow(cell.x, cell.y) > 0.45


func _refresh(all_now: bool) -> void:
	_last_check = _player.position
	var cell := WorldMap.cell_of(_player.position)
	var name_here := WorldMap.place_name(cell)
	if name_here != place:
		place = name_here
		Travel.place = place
		place_changed.emit(place)
	var camera: Camera2D = _player.get_node(^"Camera")
	var reach := get_viewport_rect().size / 2.0 / camera.zoom + LOAD_MARGIN
	for key: Vector2i in _loaded.keys():
		if not _near(key, reach + KEEP_EXTRA):
			(_loaded[key] as Node).queue_free()
			_loaded.erase(key)
	_waiting.clear()
	var middle := Vector2i((cell / WorldMap.CHUNK).floor())
	for y in range(middle.y - 4, middle.y + 5):
		for x in range(middle.x - 4, middle.x + 5):
			var key := Vector2i(x, y)
			if _exists(key) and not _loaded.has(key) and _near(key, reach):
				_waiting.append(key)
	_waiting.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _distance(a) < _distance(b))
	if all_now:
		for key in _waiting:
			_build(key)
		_waiting.clear()


func _exists(key: Vector2i) -> bool:
	return Rect2i(key * WorldMap.CHUNK, Vector2i(WorldMap.CHUNK, WorldMap.CHUNK)).intersects(WorldMap.FULL)


func _chunk_centre(key: Vector2i) -> Vector2:
	return Travel.iso((key.x + 0.5) * WorldMap.CHUNK, (key.y + 0.5) * WorldMap.CHUNK)


func _distance(key: Vector2i) -> float:
	return _chunk_centre(key).distance_squared_to(_player.position)


func _near(key: Vector2i, limit: Vector2) -> bool:
	var away := (_chunk_centre(key) - _player.position).abs()
	return away.x < limit.x and away.y < limit.y


func _prepare_ground() -> void:
	_tiles = (load(TILES) as TileSet).duplicate(true)
	var source: TileSetAtlasSource = _tiles.get_source(0)
	# woda pod mostem i pomostem nie zatrzymuje postaci
	for mask in 16:
		source.create_alternative_tile(_tile(40 + mask), 1)
	_ground_look = _ground_material()
	($"../Town/Ground" as TileMapLayer).material = _ground_look


## Podłoże jednego kawałka mapy.
func _ground(key: Vector2i) -> TileMapLayer:
	var ground := TileMapLayer.new()
	ground.z_index = -2
	ground.position = Vector2(-64, 0)
	ground.scale = Vector2(0.5, 0.5)
	ground.tile_set = _tiles
	ground.material = _ground_look
	var area := Rect2i(key * WorldMap.CHUNK, Vector2i(WorldMap.CHUNK, WorldMap.CHUNK)).intersection(WorldMap.FULL)
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var cell := Vector2i(x, y)
			if WorldMap.HOME.has_point(cell):
				continue
			var kind := WorldMap.at(x, y)
			var index := posmod(x * 7 + y * 13 + x * y, 8)
			if kind != WorldMap.SOIL:
				index = 56
				if kind != WorldMap.FIELD:
					var base: int = {WorldMap.COBBLE: 8, WorldMap.DIRT: 24, WorldMap.WATER: 40}[kind]
					index = base + _mask(x, y, kind == WorldMap.WATER)
			ground.set_cell(cell, 0, _tile(index), 1 if kind == WorldMap.WATER and WorldMap.decks.has(cell) else 0)
	return ground


static func _tile(index: int) -> Vector2i:
	return Vector2i(index % 8, index >> 3)


## Bity 1, 2, 4, 8: sąsiad w stronę -y, +x, +y, -x jest inny, więc tam wypada brzeg.
static func _mask(x: int, y: int, water: bool) -> int:
	var result := 0
	var bit := 1
	for step: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
		var kind := WorldMap.at(x + step.x, y + step.y)
		var same := kind == WorldMap.WATER if water else kind == WorldMap.COBBLE or kind == WorldMap.DIRT
		# ulica łączy się z brukiem Popielnego Rynku
		if x + step.x == 21 and (y == 10 or y == 11):
			same = true
		if not same:
			result |= bit
		bit <<= 1
	return result


func _ground_material() -> ShaderMaterial:
	var full := WorldMap.FULL
	if _lands == null:
		# jeden piksel na 4 kafelki wystarcza, bo krainy przechodzą w siebie łagodnie
		var image := Image.create_empty(full.size.x / 4, full.size.y / 4, false, Image.FORMAT_RGBA8)
		var tint := FastNoiseLite.new()
		tint.seed = 9
		tint.frequency = 0.05
		for y in image.get_height():
			for x in image.get_width():
				var cx := x * 4 + 2 + full.position.x
				var cy := y * 4 + 2 + full.position.y
				var shade := 0.5 + tint.get_noise_2d(cx, cy) * 0.12
				var color := (Color(shade, shade, shade) * WorldMap.land_tint(cx, cy)).lerp(Color(0.38, 0.47, 0.46), WorldMap.swamp(cx, cy))
				# wokół Popielnego Rynku podłoże ma zwykły kolor, żeby nie było widać szwu
				var gap := maxf(maxf(-cx, cx - 21.0), maxf(-cy, cy - 21.0))
				color = Color(0.5, 0.5, 0.5).lerp(color, clampf((gap - 3.0) / 8.0, 0.0, 1.0))
				color.a = WorldMap.snow(cx, cy) * 0.9
				image.set_pixel(x, y, color)
		_lands = ImageTexture.create_from_image(image)
	var shader := Shader.new()
	shader.code = GROUND_SHADER
	var result := ShaderMaterial.new()
	result.shader = shader
	for id: String in ["grass", "cobble", "path", "water", "field"]:
		result.set_shader_parameter(id, load(GROUND_TEXTURES % id))
	result.set_shader_parameter(&"lands", _lands)
	result.set_shader_parameter(&"origin", Vector2(full.position))
	result.set_shader_parameter(&"extent", Vector2(full.size))
	return result


## Niewidzialna granica świata.
func _add_border() -> void:
	var r := Rect2(WorldMap.RECT)
	var body := StaticBody2D.new()
	for side: Rect2 in [Rect2(r.position.x - 3, r.position.y - 3, r.size.x + 6, 3), Rect2(r.position.x - 3, r.end.y, r.size.x + 6, 3),
			Rect2(r.position.x - 3, r.position.y, 3, r.size.y), Rect2(r.end.x, r.position.y, 3, r.size.y)]:
		body.add_child(_collision(_box(side.get_center(), side.size / 2.0)))
	add_child(body)


static func _box(centre: Vector2, half: Vector2) -> PackedVector2Array:
	return PackedVector2Array([Travel.iso(centre.x - half.x, centre.y - half.y), Travel.iso(centre.x + half.x, centre.y - half.y),
			Travel.iso(centre.x + half.x, centre.y + half.y), Travel.iso(centre.x - half.x, centre.y + half.y)])


static func _collision(points: PackedVector2Array) -> CollisionPolygon2D:
	var shape := CollisionPolygon2D.new()
	shape.polygon = points
	return shape


## Przesunięcie grafiki z assets/world względem punktu na ziemi.
static func art_offset(name_: String) -> Vector2:
	if _offsets.is_empty():
		_offsets = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/offsets.json"))
	return Vector2(_offsets[name_][0], _offsets[name_][1])


## Opis rodzaju: tekstura, przesunięcie i kształty kolizji. Wspólny z rzeczami ze scen miasteczka.
static func _kind(name_: String) -> Dictionary:
	if _kinds.has(name_):
		return _kinds[name_]
	var result := {"shapes": []}
	if SCENES.has(name_):
		var node: Node = load("res://scenes/town/%s/%s.tscn" % [SCENES[name_], name_]).instantiate()
		var sprites: Array[Node] = [node] if node is Sprite2D else node.find_children("*", "Sprite2D", true, false)
		result["texture"] = (sprites[0] as Sprite2D).texture
		result["offset"] = (sprites[0] as Sprite2D).offset
		for shape: CollisionPolygon2D in node.find_children("*", "CollisionPolygon2D", true, false):
			result["shapes"].append(shape.polygon)
		node.free()
	else:
		var offsets: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/offsets.json"))
		result["texture"] = load(ART % name_)
		result["offset"] = Vector2(offsets[name_][0], offsets[name_][1])
		if offsets[name_].size() > 2:
			result["density"] = offsets[name_][2]
		var half: Vector2 = SIZE[name_]
		if half != Vector2.ZERO:
			result["shapes"].append(_box(Vector2.ZERO, half))
		if name_ == "ruina":
			for wall: Rect2 in [Rect2(0, -1.3, 1.47, 0.17), Rect2(-1.3, 0, 0.17, 1.47), Rect2(1.3, 0, 0.17, 1.47),
					Rect2(-0.9, 1.3, 0.52, 0.17), Rect2(0.9, 1.3, 0.52, 0.17)]:
				result["shapes"].append(_box(wall.position, wall.size))
	_kinds[name_] = result
	return result


func _build(key: Vector2i) -> void:
	var chunk := Node2D.new()
	chunk.y_sort_enabled = true
	chunk.add_child(_ground(key))
	var walls := StaticBody2D.new()
	for item: Array in WorldMap.items(key):
		var name_: String = item[0]
		# suche drzewa rosną tylko tam, gdzie jest mroczno
		if name_.begins_with("drzewo_") and WorldMap.gloom(item[1], item[2]) < 0.35:
			name_ = "drzewo_%d" % (int(name_) + 3)
			# kwitnące drzewa mają zdobić, więc co drugie zamieniamy na zielone
			if name_ == "drzewo_6" and int(item[1] * 7.0 + item[2] * 13.0) % 2 == 0:
				name_ = "drzewo_4"
		var kind := _kind(name_)
		var spot := Travel.iso(item[1], item[2])
		var sprite := Sprite2D.new()
		sprite.texture = kind["texture"]
		sprite.centered = false
		sprite.scale = Vector2(0.5, 0.5) / float(kind.get("density", 1.0))
		sprite.modulate = item[3]
		sprite.offset = kind["offset"]
		if name_ in FADES:
			var building := Building.new()
			building.position = spot
			sprite.name = "Sprite"
			building.add_child(sprite)
			for points: PackedVector2Array in kind["shapes"]:
				building.add_child(_collision(points))
			chunk.add_child(building)
		else:
			sprite.position = spot
			if name_ in FLAT:
				sprite.z_index = -1
			chunk.add_child(sprite)
			for points: PackedVector2Array in kind["shapes"]:
				var shape := _collision(points)
				shape.position = spot
				walls.add_child(shape)
		if LIGHTS.has(name_):
			var light: Array = LIGHTS[name_]
			var lamp := Atmosphere.light(chunk, spot + light[0], light[1], light[2], light[3])
			if light[4]:
				lamp.add_to_group(&"flame")
	chunk.add_child(walls)
	add_child(chunk)
	_loaded[key] = chunk
