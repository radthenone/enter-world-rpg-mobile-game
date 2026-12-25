class_name Undergrowth
extends Node2D
## Runo jednego kawałka mapy: trawa, liście, kwiaty i kamyki. Leży płasko pod postaciami.
##
## Wszystko pochodzi z jednego atlasu i rysuje się jednym poleceniem, więc prawie nic nie kosztuje.
## Atlas i spis miejsc robi tools/blender/runo.py.

const ATLAS := "res://assets/world/runo.png"
const TABLE := "res://assets/world/runo.json"
const LEAVES := ["trawa_1", "trawa_2", "trawa_3", "trawa_4", "trawa_1", "koniczyna_1", "koniczyna_2", "lisc_1", "lisc_2"]
const FOREST := ["paproc", "lisc_1", "lisc_2", "trawa_3", "trawa_4", "grzyb", "paproc", "koniczyna_1"]
const FLOWERS := ["kwiat_1", "kwiat_2", "kwiat_3", "kwiat_4"]
const STONES := ["kamyk_1", "kamyk_2", "kamyk_3", "kamyk_4"]

static var _atlas: Texture2D
## Nazwa -> [wycinek atlasu, przesunięcie względem punktu na ziemi].
static var _parts := {}

var _items := []


func _init(key: Vector2i) -> void:
	z_index = -1
	if _parts.is_empty():
		_atlas = load(ATLAS)
		var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
		for name_: String in table:
			var row: Array = table[name_]
			_parts[name_] = [Rect2(row[0], row[1], row[2], row[3]), Vector2(row[4], row[5])]
	_plant(key)


## Ten sam kawałek zawsze wygląda tak samo. Przy drodze rośnie najgęściej, z kamykami na brzegu.
func _plant(key: Vector2i) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash(key) + 5
	var area := Rect2i(key * WorldMap.CHUNK, Vector2i(WorldMap.CHUNK, WorldMap.CHUNK)).intersection(WorldMap.FULL)
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			if WorldMap.HOME.has_point(Vector2i(x, y)) or WorldMap.at(x, y) != WorldMap.SOIL:
				continue
			var verge := _is_road(x - 1, y) or _is_road(x + 1, y) or _is_road(x, y - 1) or _is_road(x, y + 1)
			var cold := WorldMap.snow(x, y)
			var thick := WorldMap.thicket(x, y)
			for i in (3 if verge else 1 + int(random.randf() < 0.5 + thick * 1.8)):
				var spot := Vector2(x + random.randf(), y + random.randf())
				var roll := random.randf()
				var kinds: Array = STONES if roll < (0.34 if verge else 0.08) else FLOWERS if roll > 0.88 else FOREST if random.randf() < thick * 3.0 else LEAVES
				if cold > 0.35 and kinds != STONES:
					continue
				var tint := WorldMap.land_tint(spot.x, spot.y) if kinds != STONES else Color.WHITE
				_items.append([kinds[random.randi() % kinds.size()], Travel.iso(spot.x, spot.y), random.randf_range(0.34, 0.52), tint])
	_items.sort_custom(func(a: Array, b: Array) -> bool: return a[1].y < b[1].y)


static func _is_road(x: int, y: int) -> bool:
	var kind := WorldMap.at(x, y)
	return kind == WorldMap.COBBLE or kind == WorldMap.DIRT


func _draw() -> void:
	for item: Array in _items:
		var part: Array = _parts[item[0]]
		var size: float = item[2]
		draw_texture_rect_region(_atlas, Rect2(item[1] + part[1] * size, (part[0] as Rect2).size * size), part[0], item[3])
