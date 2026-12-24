extends Node
## Siatka przejść dla potworów goniących gracza między murami, grobami i drzewami.

const Iso := preload("iso.gd")
const STEP := 0.55
const FROM := Vector2(-31.0, -14.0)
const TO := Vector2(34.0, 49.0)

var _grid := AStarGrid2D.new()


func _init(walls: Array) -> void:
	add_to_group(&"nav_grid")
	_grid.region = Rect2i(Vector2i((FROM / STEP).floor()), Vector2i(((TO - FROM) / STEP).ceil()))
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for wall: Dictionary in walls:
		var middle := Vector2(wall.at[0], -wall.at[1])
		var half := Vector2(wall.size[0], wall.size[1]) / 2.0 + Vector2.ONE * 0.36
		var reach := half.length()
		for y in range(floori((middle.y - reach) / STEP), ceili((middle.y + reach) / STEP) + 1):
			for x in range(floori((middle.x - reach) / STEP), ceili((middle.x + reach) / STEP) + 1):
				# kąt jest liczony przy osi y skierowanej na północ, a tu y rośnie na południe
				var local := (Vector2(x, y) * STEP - middle).rotated(wall.rz)
				if absf(local.x) < half.x and absf(local.y) < half.y and _grid.is_in_boundsv(Vector2i(x, y)):
					_grid.set_point_solid(Vector2i(x, y))


func path_between(from: Vector2, to: Vector2) -> PackedVector2Array:
	var path := PackedVector2Array()
	for cell in _grid.get_id_path(_open_cell(from), _open_cell(to), true):
		path.append(Iso.screen(Vector3(cell.x * STEP, 0.0, cell.y * STEP)))
	return path


func _open_cell(at: Vector2) -> Vector2i:
	var spot := Iso.ground(at)
	var cell := Vector2i(roundi(spot.x / STEP), roundi(spot.z / STEP)).clamp(_grid.region.position, _grid.region.end - Vector2i.ONE)
	var best := cell
	var nearest := INF
	for y in range(-2, 3):
		for x in range(-2, 3):
			var near := cell + Vector2i(x, y)
			var away := (Vector2(near) * STEP).distance_squared_to(Vector2(spot.x, spot.z))
			if away < nearest and _grid.is_in_boundsv(near) and not _grid.is_point_solid(near):
				best = near
				nearest = away
	return best
