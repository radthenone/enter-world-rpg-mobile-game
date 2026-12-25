class_name MapView
extends Control
## Okrągła mapka w rogu, napis z nazwą odwiedzanego miejsca i strzałka do celu z dużej mapy (big_map.gd) albo do śledzonej misji.

const GOLD := Color("c9a45c")
const PARCHMENT := Color("e8dcc0")
const RADIUS := 100.0
## Ile pikseli ekranu ma na mapce jeden kafelek (w poziomie, na osi siatki).
const SMALL_SCALE := 5.5
## Bliżej niż tyle pikseli mapki strzałka jest zbędna, bo cel widać obok postaci.
const NEAR := 26.0
const ICON := "res://assets/ui/map/%s.png"
## Mapka jest mała, więc mniej ważne znaczki są tylko na dużej mapie.
const ONLY_BIG: Array[String] = ["stajnia"]

## Cel, do którego prowadzi strzałka: słownik z WorldMap.marks() albo pusty.
static var goal := {}
static var _icons := {}

var player: Node2D

var _big: BigMap
var _banner: Label
var _banner_tween: Tween


func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -224.0
	offset_top = 20.0
	offset_right = -24.0
	offset_bottom = 232.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var timer := Timer.new()
	timer.wait_time = 0.1
	timer.autostart = true
	timer.timeout.connect(_tick)
	add_child(timer)
	_add_banner.call_deferred()
	_big = BigMap.new()
	_big.player = player
	get_parent().add_child.call_deferred(_big)
	var world := get_node_or_null(^"../../World") as World
	if world:
		world.place_changed.connect(_on_place_changed)
		var pins := QuestPins.new()
		pins.player = player
		world.get_parent().add_child.call_deferred(pins)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_big.open()
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_M:
			if _big.visible:
				_big.close()
			else:
				_big.open()
		elif event.keycode == KEY_ESCAPE:
			_big.close()


func _tick() -> void:
	if not goal.is_empty() and WorldMap.cell_of(player.global_position).distance_to(goal["cell"]) < 4.5:
		goal = {}
	if not _big.visible:
		queue_redraw()


## Przekształca kafelki na piksele mapy o danej skali, z punktem centre pośrodku.
static func _projection(scale_: float, centre: Vector2, middle: Vector2) -> Transform2D:
	var x_axis := Vector2(scale_, scale_ * 0.5)
	var y_axis := Vector2(-scale_, scale_ * 0.5)
	return Transform2D(x_axis, y_axis, middle - x_axis * centre.x - y_axis * centre.y)


## Odległość do celu słowami, np. „84 kroki”.
static func steps(from: Vector2, to: Dictionary = goal) -> String:
	var count := roundi(from.distance_to(to["cell"]))
	var few := count % 10 in [2, 3, 4] and count % 100 not in [12, 13, 14]
	return "%d %s" % [count, "krok" if count == 1 else "kroki" if few else "kroków"]


## Znaczek o podanej średnicy, na przykład kufel karczmy.
static func icon(on: CanvasItem, kind: String, at: Vector2, side: float) -> void:
	if not _icons.has(kind):
		_icons[kind] = load(ICON % kind)
	on.draw_texture_rect(_icons[kind], Rect2(at - Vector2.ONE * side / 2.0, Vector2.ONE * side), false)


func _draw() -> void:
	var middle := size / 2.0
	var cell := WorldMap.cell_of(player.global_position)
	var to_screen := _projection(SMALL_SCALE, cell, middle)
	draw_circle(middle, RADIUS, MapArt.OUTSIDE)
	# koło wycięte z obrazu mapy
	var points := PackedVector2Array()
	for i in 48:
		points.append(middle + Vector2.from_angle(TAU * i / 48.0) * RADIUS)
	var zoom := SMALL_SCALE / 64.0
	MapArt.draw(self, Transform2D(0.0, Vector2.ONE * zoom, 0.0, middle - Travel.iso(cell.x, cell.y) * zoom), points)
	# strzałki tylko do pięciu najbliższych miejscowości, żeby mapka była czytelna
	var towns := WorldMap.TOWNS.duplicate()
	towns.sort_custom(func(a: Array, b: Array) -> bool:
		return (a[1] as Rect2).get_center().distance_squared_to(cell) < (b[1] as Rect2).get_center().distance_squared_to(cell))
	for town: Array in towns.slice(0, 5):
		var away := to_screen * (town[1] as Rect2).get_center() - middle
		# dalekie miasto wskazuje znacznik na brzegu mapki
		if away.length() > RADIUS - 9.0:
			_diamond(middle + away.normalized() * (RADIUS - 9.0), 7.0)
	for mark in WorldMap.marks():
		var at := to_screen * (mark["cell"] as Vector2)
		if mark["kind"] not in ONLY_BIG and at.distance_to(middle) < RADIUS - 14.0:
			icon(self, mark["kind"], at, 27.0)
	for site in DungeonRun.current().sites:
		var at := to_screen * (site["cell"] as Vector2)
		if at.distance_to(middle) < RADIUS - 14.0:
			icon(self, "loch", at, 27.0)
	var quests := QuestMarks.all(cell)
	for mark in quests:
		var at := to_screen * (mark["cell"] as Vector2)
		if at.distance_to(middle) < RADIUS - 14.0:
			icon(self, mark["kind"], at, 30.0)
	draw_circle(middle, 8.0, Color.BLACK)
	draw_circle(middle, 6.0, Color("ff5a3c"))
	draw_circle(middle, 2.5, Color.WHITE)
	draw_arc(middle, RADIUS, 0, TAU, 64, GOLD, 5.0, true)
	_draw_clock(Vector2(30, size.y - 20.0))
	# strzałka prowadzi do celu wybranego na dużej mapie, a bez niego do śledzonej misji
	var target := goal if not goal.is_empty() else QuestMarks.tracked(cell)
	if not target.is_empty():
		_draw_goal(target, to_screen, middle, cell)


## Strzałka wewnątrz obręczy, flaga w miejscu celu, a obok mapki nazwa i odległość.
func _draw_goal(target: Dictionary, to_screen: Transform2D, middle: Vector2, cell: Vector2) -> void:
	var away := to_screen * (target["cell"] as Vector2) - middle
	if target == goal and away.length() < RADIUS - 14.0:
		icon(self, "cel", middle + away, 34.0)
	if away.length() > NEAR:
		var way := away.normalized()
		var tip := middle + way * (RADIUS - 5.0)
		var side := way.orthogonal() * 12.0
		var shape := PackedVector2Array([tip, tip - way * 25.0 + side, tip - way * 18.0, tip - way * 25.0 - side])
		draw_colored_polygon(shape, Color("ff7a2e") if target == goal else Color("ffd23c"))
		shape.append(shape[0])
		draw_polyline(shape, Color.BLACK, 2.5, true)
	var font := get_theme_default_font()
	var lines := [[target["title"], 20, Color("ffd9a0")], [steps(cell, target), 18, PARCHMENT]]
	var y := 26.0
	for line: Array in lines:
		var left := Vector2(-14.0 - font.get_string_size(line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, line[1]).x, y)
		draw_string_outline(font, left, line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, line[1], 8, Color.BLACK)
		draw_string(font, left, line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, line[1], line[2])
		y += 24.0


## Zegar przy mapce: słońce albo księżyc i godzina.
func _draw_clock(at: Vector2) -> void:
	var font := get_theme_default_font()
	var dark := DayTime.night()
	var plate := Rect2(at - Vector2(30, 15), Vector2(92, 30))
	var style := StyleBoxFlat.new()
	style.bg_color = Color("2c4a6e").lerp(Color("12152c"), dark)
	style.border_color = GOLD
	style.set_border_width_all(2)
	style.set_corner_radius_all(15)
	draw_style_box(style, plate)
	var disc := at - Vector2(14, 0)
	if dark > 0.5:
		draw_circle(disc, 8.0, Color("e9ecff"), true, -1.0, true)
		draw_circle(disc + Vector2(4, -3), 7.0, style.bg_color, true, -1.0, true)
	else:
		draw_circle(disc, 6.0, Color("ffd23c"), true, -1.0, true)
		for i in 8:
			var ray := Vector2.from_angle(i * TAU / 8.0)
			draw_line(disc + ray * 8.0, disc + ray * 10.5, Color("ffd23c"), 2.0, true)
	draw_string(font, at + Vector2(2, 6), DayTime.text(), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, PARCHMENT)


func _diamond(at: Vector2, radius: float) -> void:
	var points := PackedVector2Array([at + Vector2(0, -radius), at + Vector2(radius, 0), at + Vector2(0, radius), at + Vector2(-radius, 0)])
	draw_colored_polygon(points, GOLD)
	points.append(points[0])
	draw_polyline(points, Color.BLACK, 2.0)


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
