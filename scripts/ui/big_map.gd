class_name BigMap
extends Control
## Duża mapa świata: przesuwanie i przybliżanie palcami, podpisane miejsca, szukanie najbliższej karczmy, gildii itd.
## Dotknięcie miejsca ustawia je jako cel (MapView.goal), do którego prowadzi strzałka na mapce.

const GOLD := Color("c9a45c")
const PARCHMENT := Color("fff2d6")
const DARK := Color(0.07, 0.05, 0.08, 0.92)
const TOP := 60.0
const BOTTOM := 84.0
## Powiększenie obrazu mapy: 1.0 to jeden piksel obrazu na piksel ekranu.
const CLOSEST := 1.0
const START := 0.5
## Od tego powiększenia widać znaczki budynków, a od drugiego także ich podpisy.
const ICONS_FROM := 0.19
const NAMES_FROM := 0.4
## Wysokość dachu nad środkiem budynku w pikselach świata, żeby znaczek nie zasłaniał drzwi.
const ROOF := {"karczma": 200.0, "gildia": 260.0, "kuznia": 180.0, "ratusz": 290.0, "katedra": 330.0, "zamek": 400.0, "stajnia": 170.0, "dorozka": 40.0, "targ": 90.0}
const FINDER := [["karczma", "Karczma"], ["gildia", "Gildia"], ["kuznia", "Kuźnia"], ["ratusz", "Ratusz"], ["zamek", "Zamek"], ["targ", "Targ"], ["dorozka", "Dorożka"], ["loch", "Loch"]]

var player: Node2D

var _zoom := START
## Punkt świata (piksele) na środku ekranu.
var _centre := Vector2.ZERO
var _fingers := {}
var _dragged := 0.0
var _complete := true
## Zajęte miejsca na ekranie, żeby podpisy się nie nakładały.
var _taken: Array[Rect2] = []
## Miejsca narysowane ostatnio: [prostokąt do dotknięcia, cel].
var _spots: Array = []
## Podpisy czekające na miejsce [punkt, tekst, kolor, cel] i już ustawione [prostokąt, tekst, wielkość, kolor].
var _captions: Array = []
var _plates: Array = []
## Znaczki misji [punkt, znacznik], rysowane na wierzchu.
var _quests: Array = []


func _ready() -> void:
	name = "BigMap"
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_contents = true
	_button("×", Vector2(-76, 4), 0.0, 52.0, close, 28)
	_button("+", Vector2(-84, -250), 1.0, 66.0, _zoom_by.bind(1.45), 40)
	_button("−", Vector2(-84, -174), 1.0, 66.0, _zoom_by.bind(1.0 / 1.45), 40)
	_button("Ja", Vector2(-84, -326), 1.0, 66.0, _show_me, 26)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	row.offset_top = -BOTTOM + 9.0
	row.offset_bottom = -9.0
	row.offset_left = 14.0
	row.offset_right = -14.0
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	for item: Array in FINDER:
		var button := Button.new()
		button.text = item[1]
		button.icon = load(MapView.ICON % item[0])
		button.expand_icon = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_constant_override("icon_max_width", 44)
		button.add_theme_font_size_override("font_size", 22)
		_dress(button)
		button.pressed.connect(_find.bind(item[0]))
		row.add_child(button)


func open() -> void:
	_zoom = START
	_centre = player.global_position
	_fingers.clear()
	visible = true
	queue_redraw()


func close() -> void:
	visible = false
	MapArt.forget(6)


func _process(_delta: float) -> void:
	# kolejne kawałki obrazu wczytują się po jednym na klatkę
	if visible and not _complete:
		queue_redraw()


func _button(text: String, at: Vector2, bottom: float, side: float, action: Callable, font_size: int) -> void:
	var button := Button.new()
	button.text = text
	button.anchor_left = 1.0
	button.anchor_right = 1.0
	button.anchor_top = bottom
	button.anchor_bottom = bottom
	button.offset_left = at.x
	button.offset_top = at.y
	button.offset_right = at.x + side
	button.offset_bottom = at.y + side
	button.add_theme_font_size_override("font_size", font_size)
	_dress(button)
	button.pressed.connect(action)
	add_child(button)


static func _dress(button: Button) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_color_override("font_color", PARCHMENT)
	for state: String in ["normal", "hover", "pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("4a3524") if state == "pressed" else Color("241a20")
		box.border_color = GOLD
		box.set_border_width_all(2)
		box.set_corner_radius_all(12)
		box.set_content_margin_all(6)
		button.add_theme_stylebox_override(state, box)


# --- sterowanie

## Mysz też przychodzi jako dotyk (emulate_touch_from_mouse), więc tu wystarczą palce i kółko myszy.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if _fingers.is_empty():
				_dragged = 0.0
			_fingers[event.index] = event.position
		else:
			var alone := _fingers.size() == 1
			_fingers.erase(event.index)
			if alone and _dragged < 14.0:
				_tap(event.position)
	elif event is InputEventScreenDrag and _fingers.has(event.index):
		_drag(event.index, event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_zoom_at(event.position, 1.15 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15)
	accept_event()


func _drag(index: int, to: Vector2) -> void:
	var from: Vector2 = _fingers[index]
	_fingers[index] = to
	_dragged += from.distance_to(to)
	if _fingers.size() == 1:
		_move(to - from)
		return
	# dwa palce: środek przesuwa mapę, a odległość zmienia powiększenie
	for other: int in _fingers:
		if other != index:
			var still: Vector2 = _fingers[other]
			_move((to - from) / 2.0)
			_zoom_at((still + to) / 2.0, maxf(still.distance_to(to), 20.0) / maxf(still.distance_to(from), 20.0))
			return


func _move(by: Vector2) -> void:
	_centre -= by / _scale()
	_keep_inside()


func _zoom_by(factor: float) -> void:
	_zoom_at(size / 2.0, factor)


func _zoom_at(at: Vector2, factor: float) -> void:
	var before := (at - size / 2.0) / _scale()
	_zoom = clampf(_zoom * factor, _farthest(), CLOSEST)
	_centre += before - (at - size / 2.0) / _scale()
	_keep_inside()


## Najmniejsze powiększenie: cały świat na ekranie.
func _farthest() -> float:
	var whole := Vector2(MapArt.GRID * MapArt.SIDE)
	return minf(size.x / whole.x, (size.y - TOP - BOTTOM) / whole.y) * 0.98


func _keep_inside() -> void:
	var cell := WorldMap.cell_of(_centre)
	var world := Rect2(WorldMap.RECT)
	cell = cell.clamp(world.position, world.end)
	_centre = Travel.iso(cell.x, cell.y)
	# gdy cały świat mieści się na ekranie, stoi na środku między paskami
	var whole := Vector2(MapArt.GRID * MapArt.SIDE) / MapArt.DENSITY
	var room := Vector2(size.x, size.y - TOP - BOTTOM) / _scale()
	var middle := MapArt.ORIGIN + whole / 2.0 + Vector2(0, (BOTTOM - TOP) / 2.0 / _scale())
	if whole.x <= room.x:
		_centre.x = middle.x
	if whole.y <= room.y:
		_centre.y = middle.y
	queue_redraw()


## Piksele ekranu na piksel świata.
func _scale() -> float:
	return _zoom * MapArt.DENSITY


func _show_me() -> void:
	_centre = player.global_position
	_zoom = maxf(_zoom, START)
	queue_redraw()


func _tap(at: Vector2) -> void:
	var best := {}
	var nearest := 34.0
	for spot: Array in _spots:
		var area: Rect2 = spot[0]
		var gap := at.distance_to(at.clamp(area.position, area.end))
		if gap < nearest:
			nearest = gap
			best = spot[1]
	if best.is_empty():
		return
	# znaczek misji włącza śledzenie tej misji
	if best.has("quest"):
		Adventure.current().tracked = best["quest"]
		Adventure.current().save()
		MapView.goal = {}
		queue_redraw()
		return
	MapView.goal = {} if MapView.goal.get("cell") == best["cell"] else best
	queue_redraw()


## Ustawia jako cel najbliższe miejsce danego rodzaju i pokazuje je razem z postacią.
func _find(kind: String) -> void:
	var here := WorldMap.cell_of(player.global_position)
	var best := {}
	for mark in _all_marks():
		if mark["kind"] == kind and (best.is_empty() or here.distance_to(mark["cell"]) < here.distance_to(best["cell"])):
			best = mark
	if best.is_empty():
		return
	MapView.goal = best
	var spot := Travel.iso(best["cell"].x, best["cell"].y)
	_centre = (spot + player.global_position) / 2.0
	var gap := (spot - player.global_position).abs() * MapArt.DENSITY
	_zoom = clampf(minf((size.x - 420.0) / maxf(gap.x, 1.0), (size.y - TOP - BOTTOM - 200.0) / maxf(gap.y, 1.0)), _farthest(), 0.7)
	_keep_inside()


func _all_marks() -> Array[Dictionary]:
	var result := WorldMap.marks().duplicate()
	for site in DungeonRun.current().sites:
		result.append({"kind": "loch", "name": "Loch, poziom %d" % site["level"], "title": "Loch, poziom %d" % site["level"], "cell": site["cell"]})
	return result


# --- rysowanie

func _to_screen(world: Vector2) -> Vector2:
	return (world - _centre) * _scale() + size / 2.0


func _spot(cell: Vector2, up := 0.0) -> Vector2:
	return _to_screen(Travel.iso(cell.x, cell.y) + Vector2(0, -up))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), MapArt.OUTSIDE)
	var middle := Transform2D(0.0, Vector2.ONE * _scale(), 0.0, size / 2.0 - _centre * _scale())
	_complete = MapArt.draw(self, middle, PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]))
	var corners := PackedVector2Array()
	var world := Rect2(WorldMap.RECT)
	for corner: Vector2 in [world.position, Vector2(world.end.x, world.position.y), world.end, Vector2(world.position.x, world.end.y), world.position]:
		corners.append(_spot(corner))
	draw_polyline(corners, GOLD, 4.0, true)
	_spots.clear()
	_taken = [Rect2(0, 0, size.x, TOP), Rect2(0, size.y - BOTTOM, size.x, BOTTOM), Rect2(0, size.y - BOTTOM - 44.0, 860, 44), Rect2(size.x - 92.0, size.y - BOTTOM - 246.0, 92, 246)]
	_draw_places()
	var here := _to_screen(player.global_position)
	draw_circle(here, 13.0, Color.BLACK)
	draw_circle(here, 10.0, Color("ff5a3c"))
	draw_circle(here, 4.0, Color.WHITE)
	_draw_bars()


## Kolejność to ważność: cel, nazwy miast, znaczki, a na końcu ich podpisy. Podpis, na który nie ma miejsca, znika.
func _draw_places() -> void:
	var near := _zoom >= NAMES_FROM
	var goal := MapView.goal
	_plates.clear()
	_captions.clear()
	_quests.clear()
	if not goal.is_empty():
		var at := _spot(goal["cell"], _roof(goal))
		_taken.append(Rect2(at - Vector2(26, 26), Vector2(52, 52)))
		_label(at + Vector2(0, 26), goal["title"], 24, Color("ffc27a"), goal)
	for mark in QuestMarks.all(WorldMap.cell_of(player.global_position)):
		var at := _spot(mark["cell"], _roof(mark))
		var area := Rect2(at - Vector2(24, 24), Vector2(48, 48))
		if Rect2(Vector2.ZERO, size).intersects(area):
			_quests.append([at, mark])
			_taken.append(area.grow(-4.0))
			_spots.append([area, mark])
			if mark["quest"] == Adventure.current().tracked_quest() or near:
				_label(at + Vector2(0, 24), mark["title"], 21, Color("ffe066"), mark)
	for large: bool in [true, false]:
		for town: Array in WorldMap.TOWNS:
			if (town[0] in WorldMap.CITIES) != large:
				continue
			var zone: Rect2 = town[1]
			var at := _spot(zone.position if near else zone.get_center()) - Vector2(0, 58.0 if near else 34.0)
			var mark := {"kind": "miejsce", "name": town[0], "title": town[0], "cell": zone.get_center()}
			_label(at, town[0], (32 if large else 25) if near else (24 if large else 19), Color("ffd77a") if large else PARCHMENT, mark, 40.0)
	_taken.append(Rect2(_to_screen(player.global_position) - Vector2(14, 14), Vector2(28, 28)))
	if _zoom >= ICONS_FROM:
		for mark in WorldMap.marks():
			_badge(mark, 44.0 if near else 28.0, near, PARCHMENT, true)
	for mark in _all_marks():
		if mark["kind"] == "loch":
			_badge(mark, 38.0 if near else 24.0, near, Color("ffb09a"))
	for item: Array in [[WorldMap.PLACES, "miejsce", PARCHMENT], [WorldMap.WILDS, "potwory", Color("ffa48c")]]:
		for place: Array in item[0]:
			_badge({"kind": item[1], "name": place[0], "title": place[0], "cell": (place[1] as Rect2).get_center()},
					36.0 if near else 20.0, _zoom >= ICONS_FROM, item[2])
	for text: Array in _captions:
		_label(text[0], text[1], 20, text[2], text[3])
	if not goal.is_empty():
		MapView.icon(self, "cel", _spot(goal["cell"], _roof(goal)), 52.0)
	var tracked := Adventure.current().tracked_quest()
	for item: Array in _quests:
		if item[1]["quest"] == tracked:
			draw_circle(item[0], 31.0, Color("ffe066", 0.45))
		MapView.icon(self, item[1]["kind"], item[0], 48.0)
	var font := get_theme_default_font()
	for plate: Array in _plates:
		draw_style_box(_plate(), plate[0])
		draw_string(font, plate[0].position + Vector2(8.0, plate[2] + 1.0), plate[1], HORIZONTAL_ALIGNMENT_LEFT, -1, plate[2], plate[3])


static func _roof(mark: Dictionary) -> float:
	return ROOF.get(mark["kind"], 0.0)


## Znaczek miejsca. Ważny widać zawsze, pozostałe ustępują nazwom miast.
func _badge(mark: Dictionary, side: float, caption: bool, color: Color, important := false) -> void:
	var at := _spot(mark["cell"], _roof(mark))
	var area := Rect2(at - Vector2.ONE * side / 2.0, Vector2.ONE * side)
	if not Rect2(Vector2.ZERO, size).intersects(area) or MapView.goal.get("cell") == mark["cell"]:
		return
	if not important and not _is_free(area.grow(-3.0)):
		return
	MapView.icon(self, mark["kind"], at, side)
	_taken.append(area.grow(-3.0))
	_spots.append([area, mark])
	if caption:
		_captions.append([at + Vector2(0, side / 2.0), mark["name"], color, mark])


func _is_free(area: Rect2) -> bool:
	return not _taken.any(func(other: Rect2) -> bool: return other.intersects(area))


## Podpis na ciemnej tabliczce pod punktem at. Gdy nie ma miejsca, próbuje jeszcze po drugiej stronie znaczka.
func _label(at: Vector2, text: String, font_size: int, color: Color, mark: Dictionary, other_side := 0.0) -> void:
	var wide := get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var plate := Vector2(wide + 16.0, font_size + 10.0)
	for shift: float in [0.0, plate.y + other_side if other_side > 0.0 else -plate.y - 46.0]:
		var area := Rect2(at + Vector2(-plate.x / 2.0, 1.0 + shift), plate)
		if Rect2(Vector2.ZERO, size).intersects(area) and _is_free(area):
			_taken.append(area)
			_spots.append([area, mark])
			_plates.append([area, text, font_size, color])
			return


static var _plate_box: StyleBoxFlat


static func _plate() -> StyleBoxFlat:
	if _plate_box == null:
		_plate_box = StyleBoxFlat.new()
		_plate_box.bg_color = Color(0.09, 0.06, 0.09, 0.82)
		_plate_box.set_corner_radius_all(7)
	return _plate_box


func _draw_bars() -> void:
	draw_rect(Rect2(0, 0, size.x, TOP), DARK)
	draw_rect(Rect2(0, size.y - BOTTOM, size.x, BOTTOM), DARK)
	var font := get_theme_default_font()
	draw_string(font, Vector2(20, 41), "Mapa świata", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color("ffd77a"))
	var note := "Dotknij miejsca, a strzałka na mapce cię tam zaprowadzi. Na dole znajdziesz najbliższe."
	var quest := QuestMarks.tracked(WorldMap.cell_of(player.global_position))
	if not quest.is_empty():
		note = "Strzałka prowadzi do misji: %s, %s. Dotknij innego znaczka misji, aby ją śledzić." % [quest["title"], MapView.steps(WorldMap.cell_of(player.global_position), quest)]
	if not MapView.goal.is_empty():
		note = "Cel to %s, %s stąd. Dotknij celu, aby go usunąć." % [MapView.goal["title"], MapView.steps(WorldMap.cell_of(player.global_position))]
	# na dole, bo na górze strona z grą ma przycisk pełnego ekranu
	var wide := font.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	draw_style_box(_plate(), Rect2(14, size.y - BOTTOM - 40.0, wide + 24.0, 34))
	draw_string(font, Vector2(26, size.y - BOTTOM - 16.0), note, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, PARCHMENT)
