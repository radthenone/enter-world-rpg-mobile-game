class_name MapArt
extends RefCounted
## Obraz mapy świata: miniatura prawdziwej gry w trzech wielkościach, pocięta na kwadraty.
## Wczytuje tylko te, które widać, najwyżej jeden na klatkę. Do tego czasu widać mniejszy obraz.

## Piksele obrazu na piksel świata przy największej dokładności, lewy górny róg w świecie i liczba kwadratów.
const DENSITY := 2.0 / 9.0
const SIDE := 1024
const GRID := Vector2i(10, 5)
const ORIGIN := Vector2(-21760, -8960)
const OUTSIDE := Color("22304f")
const FILES := "res://assets/map/%d_%d_%d.webp"
## Ile razy mniejsze są kolejne obrazy.
const STEPS: Array[float] = [1.0, 2.0, 4.0]
## Tyle kwadratów zostaje w pamięci (każdy to 4 MB).
const KEEP := 18

static var _tiles := {}
static var _order: Array[String] = []
static var _loaded_at := -1


## Rysuje mapę na on. to_screen przelicza piksele świata na ekran, clip to widoczny obszar (wielokąt wypukły).
## Zwraca false, dopóki brakuje najlepszych kwadratów i trzeba narysować mapę jeszcze raz.
static func draw(on: CanvasItem, to_screen: Transform2D, clip: PackedVector2Array) -> bool:
	var zoom := to_screen.get_scale().x / DENSITY
	var level := 0
	while level < 2 and zoom * STEPS[level + 1] <= 1.01:
		level += 1
	return _draw_level(on, level, to_screen, clip, true)


static func _draw_level(on: CanvasItem, level: int, to_screen: Transform2D, clip: PackedVector2Array, fetch: bool) -> bool:
	var side := SIDE * STEPS[level] / DENSITY
	var back := to_screen.affine_inverse()
	var seen := Rect2(back * clip[0], Vector2.ZERO)
	for point in clip:
		seen = seen.expand(back * point)
	var from := Vector2i(((seen.position - ORIGIN) / side).floor()).max(Vector2i.ZERO)
	var to := Vector2i(((seen.end - ORIGIN) / side).floor()).min(Vector2i((Vector2(GRID) / STEPS[level]).ceil()) - Vector2i.ONE)
	var done := true
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			var area := Rect2(to_screen * (ORIGIN + Vector2(x, y) * side), to_screen.get_scale() * side)
			var square := PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)])
			var pieces := Geometry2D.intersect_polygons(clip, square)
			var path := FILES % [level, x, y]
			if pieces.is_empty() or not ResourceLoader.exists(path):
				continue
			var texture := _tile(path, fetch, level == 2)
			if texture == null:
				done = false
			for piece in pieces:
				if texture == null:
					# brakujący kwadrat zastępuje na chwilę mniej dokładny obraz
					_draw_level(on, level + 1, to_screen, piece, false)
					continue
				var uvs := PackedVector2Array()
				for point in piece:
					uvs.append((point - area.position) / area.size)
				on.draw_colored_polygon(piece, Color.WHITE, uvs, texture)
	return done


## Zostawia w pamięci tylko ostatnio używane kwadraty, np. po zamknięciu dużej mapy.
static func forget(keep: int) -> void:
	while _order.size() > keep:
		_tiles.erase(_order.pop_front())


static func _tile(path: String, fetch: bool, must: bool) -> Texture2D:
	if _tiles.has(path):
		_order.erase(path)
	else:
		if not must and (not fetch or _loaded_at == Engine.get_process_frames()):
			return null
		if not must:
			_loaded_at = Engine.get_process_frames()
		_tiles[path] = load(path)
	_order.append(path)
	forget(KEEP)
	return _tiles[path]
