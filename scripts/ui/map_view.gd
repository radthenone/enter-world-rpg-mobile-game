class_name MapView
extends Control
## Okrągła mapka w rogu, duża mapa po jej dotknięciu i napis z nazwą odwiedzanego miejsca.

const GOLD := Color("c9a45c")
const DARK := Color(0.06, 0.04, 0.06, 0.82)
const PARCHMENT := Color("e8dcc0")
const RADIUS := 100.0
## Ile pikseli ekranu ma na mapce jeden kafelek (w poziomie, na osi siatki).
const SMALL_SCALE := 3.4

var player: Node2D

## Powiększenie dużej mapy względem całego świata na ekranie.
const ZOOM := 2.0

var _big: Control
var _shift := Vector2.ZERO
var _dragged := 0.0
var _banner: Label
var _banner_tween: Tween


func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -224.0
	offset_top = 20.0
	offset_right = -24.0
	offset_bottom = 232.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	var timer := Timer.new()
	timer.wait_time = 0.1
	timer.autostart = true
	timer.timeout.connect(_redraw)
	add_child(timer)
	_add_banner.call_deferred()
	_add_big.call_deferred()
	var world := get_node_or_null(^"../../World") as World
	if world:
		world.place_changed.connect(_on_place_changed)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_open()
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_M:
			if _big.visible:
				_big.visible = false
			else:
				_open()
		elif event.keycode == KEY_ESCAPE:
			_big.visible = false


func _open() -> void:
	_shift = Vector2.ZERO
	_big.visible = true
	_big.queue_redraw()


func _redraw() -> void:
	queue_redraw()
	if _big and _big.visible:
		_big.queue_redraw()


## Przekształca kafelki na piksele mapy o danej skali, z punktem centre pośrodku.
static func _projection(scale_: float, centre: Vector2, middle: Vector2) -> Transform2D:
	var x_axis := Vector2(scale_, scale_ * 0.5)
	var y_axis := Vector2(-scale_, scale_ * 0.5)
	return Transform2D(x_axis, y_axis, middle - x_axis * centre.x - y_axis * centre.y)


func _draw() -> void:
	var middle := size / 2.0
	var cell := WorldMap.cell_of(player.global_position)
	var to_screen := _projection(SMALL_SCALE, cell, middle)
	var back := to_screen.affine_inverse()
	draw_circle(middle, RADIUS, Color("141118"))
	# koło wycięte z obrazu mapy
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var world := Rect2(WorldMap.RECT)
	for i in 48:
		points.append(middle + Vector2.from_angle(TAU * i / 48.0) * RADIUS)
		uvs.append((back * points[i] - world.position) / world.size)
	draw_colored_polygon(points, Color(1.35, 1.3, 1.2), uvs, WorldMap.picture())
	# strzałki tylko do pięciu najbliższych miejscowości, żeby mapka była czytelna
	var towns := WorldMap.TOWNS.duplicate()
	towns.sort_custom(func(a: Array, b: Array) -> bool:
		return (a[1] as Rect2).get_center().distance_squared_to(cell) < (b[1] as Rect2).get_center().distance_squared_to(cell))
	for town: Array in towns.slice(0, 5):
		var at := to_screen * (town[1] as Rect2).get_center()
		var away := at - middle
		# dalekie miasto wskazuje znacznik na brzegu mapki
		if away.length() > RADIUS - 9.0:
			at = middle + away.normalized() * (RADIUS - 9.0)
			_diamond(self, at, 7.0)
	for site in DungeonRun.current().sites:
		var at := to_screen * (site["cell"] as Vector2)
		if at.distance_to(middle) < RADIUS - 12.0:
			_skull(self, at, 7.0)
	draw_circle(middle, 7.0, Color.BLACK)
	draw_circle(middle, 5.0, Color("ffcf5a"))
	draw_arc(middle, RADIUS, 0, TAU, 64, GOLD, 5.0, true)


## Znak wejścia do lochu.
static func _skull(on: Control, at: Vector2, radius: float) -> void:
	on.draw_circle(at, radius + 2.5, Color("3a0c0e"))
	on.draw_circle(at + Vector2(0, -radius * 0.15), radius * 0.8, Color("e6d8c0"))
	on.draw_rect(Rect2(at + Vector2(-radius * 0.42, radius * 0.3), Vector2(radius * 0.84, radius * 0.6)), Color("e6d8c0"))
	for side: float in [-1.0, 1.0]:
		on.draw_circle(at + Vector2(side * radius * 0.33, -radius * 0.05), radius * 0.23, Color("1a0608"))


static func _diamond(on: Control, at: Vector2, radius: float) -> void:
	var points := PackedVector2Array([at + Vector2(0, -radius), at + Vector2(radius, 0), at + Vector2(0, radius), at + Vector2(-radius, 0)])
	on.draw_colored_polygon(points, GOLD)
	points.append(points[0])
	on.draw_polyline(points, Color.BLACK, 2.0)


func _add_big() -> void:
	_big = Control.new()
	_big.name = "BigMap"
	_big.visible = false
	_big.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_big.mouse_filter = Control.MOUSE_FILTER_STOP
	_big.draw.connect(_draw_big)
	_big.gui_input.connect(_on_big_input)
	get_parent().add_child(_big)


## Przeciąganie przesuwa mapę, a samo dotknięcie ją zamyka.
func _on_big_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragged = 0.0
		elif _dragged < 12.0:
			_big.visible = false
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_dragged += event.relative.length()
		_shift += event.relative
		_big.queue_redraw()
	_big.accept_event()


func _draw_big() -> void:
	var area := _big.size
	var world := Rect2(WorldMap.RECT)
	_big.draw_rect(Rect2(Vector2.ZERO, area), Color(0.03, 0.02, 0.04, 0.9))
	var sides := world.size.x + world.size.y
	var scale_ := minf((area.x - 60.0) / sides, (area.y - 110.0) / (sides * 0.5)) * ZOOM
	var cell := WorldMap.cell_of(player.global_position)
	# na środku jest postać; mapy nie da się wysunąć poza ekran
	var limit := Vector2(sides, sides * 0.5) * scale_
	_shift = _shift.clamp(-limit, limit)
	var to_screen := _projection(scale_, cell, area / 2.0 + _shift)
	_big.draw_set_transform_matrix(to_screen)
	_big.draw_texture_rect(WorldMap.picture(), world, false, Color(1.35, 1.3, 1.2))
	_big.draw_set_transform_matrix(Transform2D.IDENTITY)
	var corners := PackedVector2Array()
	for corner: Vector2 in [world.position, Vector2(world.end.x, world.position.y), world.end, Vector2(world.position.x, world.end.y), world.position]:
		corners.append(to_screen * corner)
	_big.draw_polyline(corners, GOLD, 4.0, true)
	for town: Array in WorldMap.TOWNS:
		var spot := to_screen * (town[1] as Rect2).get_center()
		var large: bool = town[0] in WorldMap.CITIES
		_diamond(_big, spot, 11.0 if large else 7.0)
		_text(spot + Vector2(0, -16), town[0], 28 if large else 21, GOLD if large else PARCHMENT)
	for place: Array in WorldMap.PLACES:
		var spot := to_screen * (place[1] as Rect2).get_center()
		_big.draw_circle(spot, 4.0, PARCHMENT)
		_text(spot + Vector2(0, -9), place[0], 17, Color("b8ab90"))
	for site in DungeonRun.current().sites:
		var spot := to_screen * (site["cell"] as Vector2)
		_skull(_big, spot, 9.0)
		_text(spot + Vector2(0, 26), "poziom %d" % site["level"], 15, Color("ff9a86"))
	# cmentarze i pola, na których są potwory
	for place: Array in WorldMap.WILDS:
		var spot := to_screen * (place[1] as Rect2).get_center()
		_big.draw_circle(spot, 5.0, Color("c23a2a"))
		_text(spot + Vector2(0, -9), place[0], 16, Color("c9806a"))
	var here := to_screen * WorldMap.cell_of(player.global_position)
	_big.draw_circle(here, 10.0, Color.BLACK)
	_big.draw_circle(here, 7.0, Color("ff5a3c"))
	_big.draw_rect(Rect2(0, 0, area.x, 48), Color(0.03, 0.02, 0.04, 0.85))
	_text(Vector2(area.x / 2.0, 34), "Mapa świata", 28, GOLD)
	_text(Vector2(230, area.y - 24), "Przeciągnij, aby przesunąć. Dotknij, aby zamknąć.", 18, PARCHMENT)


func _text(at: Vector2, text: String, font_size: int, color: Color) -> void:
	var font := get_theme_default_font()
	var left := at - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x / 2.0, 0)
	_big.draw_string_outline(font, left, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 8, Color.BLACK)
	_big.draw_string(font, left, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _add_banner() -> void:
	_banner = Label.new()
	_banner.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_banner.offset_top = 130.0
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.modulate.a = 0.0
	_banner.add_theme_font_size_override("font_size", 46)
	_banner.add_theme_color_override("font_color", GOLD)
	_banner.add_theme_color_override("font_outline_color", Color.BLACK)
	_banner.add_theme_constant_override("outline_size", 12)
	get_parent().add_child(_banner)


func _on_place_changed(place: String) -> void:
	if _banner == null:
		return
	_banner.text = place
	if _banner_tween:
		_banner_tween.kill()
	_banner_tween = _banner.create_tween()
	_banner_tween.tween_property(_banner, "modulate:a", 1.0, 0.5)
	_banner_tween.tween_interval(1.8)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.8)
