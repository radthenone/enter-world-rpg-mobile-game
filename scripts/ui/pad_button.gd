class_name PadButton
extends Control
## Przycisk pada: działa pod drugim palcem, gdy pierwszy trzyma joystick. Zwykły Button tego nie potrafi.

signal pressed

const GOLD := Color("c9a45c")
const DARK := Color(0.06, 0.04, 0.06, 0.82)
const PARCHMENT := Color("e8dcc0")

var text := ""
var round_shape := false
var icon: Texture2D
var icon_material: Material
## Część odnowienia, która jeszcze została (0 = gotowy), i liczba sekund na przycisku.
var cooldown := 0.0
var seconds := 0.0
## Napis na zablokowanym przycisku, np. poziom, na którym się odblokuje.
var locked := ""
var dimmed := false
## Włączony przełącznik, np. zapalone światło.
var active := false:
	set(value):
		if value != active:
			active = value
			queue_redraw()
## Trzymanie powtarza naciśnięcie.
var repeats := false

var _finger := -1


func _init(side := 84.0) -> void:
	custom_minimum_size = Vector2(side, side)
	size = custom_minimum_size
	focus_mode = FOCUS_NONE


func is_held() -> bool:
	return _finger >= 0


func _gui_input(event: InputEvent) -> void:
	# mysz też przychodzi jako dotyk (ustawienie projektu emulate_touch_from_mouse)
	if event is InputEventScreenTouch:
		if event.pressed and _finger < 0:
			_finger = event.index
			pressed.emit()
		elif not event.pressed and event.index == _finger:
			_finger = -1
		accept_event()
		queue_redraw()


func _process(_delta: float) -> void:
	if repeats and _finger >= 0:
		pressed.emit()


func _notification(what: int) -> void:
	# okno na wierzchu albo utrata fokusu nie może zostawić wciśniętego przycisku
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_VISIBILITY_CHANGED]:
		_finger = -1
		queue_redraw()


func _draw() -> void:
	var back := Color(0.3, 0.09, 0.09, 0.95) if is_held() else Color(0.42, 0.27, 0.08, 0.92) if active else DARK
	var edge := GOLD if locked.is_empty() else Color("5a4a34")
	var middle := size / 2.0
	if round_shape:
		draw_circle(middle, size.x / 2.0, back)
		draw_arc(middle, size.x / 2.0 - 2.0, 0.0, TAU, 48, edge, 4.0, true)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), back)
	if icon and icon_material == null:
		var tone := Color.WHITE
		if not locked.is_empty():
			tone = Color(0.3, 0.3, 0.32, 0.7)
		elif dimmed:
			tone = Color(0.5, 0.5, 0.62)
		draw_texture_rect(icon, Rect2(Vector2(4, 4), size - Vector2(8, 8)), false, tone)
	if cooldown > 0.0:
		# ciemny klin, który znika zgodnie z ruchem wskazówek zegara
		var points := PackedVector2Array([middle])
		var steps := 24
		for i in steps + 1:
			var angle := -PI / 2.0 - TAU * cooldown * (1.0 - float(i) / steps)
			var way := Vector2.from_angle(angle)
			points.append(middle + way * (size.x / 2.0 - 4.0) / (1.0 if round_shape else maxf(absf(way.x), absf(way.y))))
		if cooldown > 0.02:
			draw_colored_polygon(points, Color(0.02, 0.01, 0.03, 0.72))
	if not round_shape:
		draw_rect(Rect2(Vector2.ZERO, size).grow(-1.5), edge, false, 3.0)
	var font := get_theme_default_font()
	if not locked.is_empty():
		_centred(font, locked, 22, Color("a89a80"), middle.y + 8.0)
	elif seconds > 0.95:
		_centred(font, str(ceili(seconds)), 40, Color.WHITE, middle.y + 14.0)
	if not text.is_empty():
		_centred(font, text, 26 if size.x > 120.0 else 21 if text.length() < 9 else 18, PARCHMENT, middle.y + 7.0)


func _centred(font: Font, what: String, font_size: int, color: Color, y: float) -> void:
	var at := Vector2((size.x - font.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x) / 2.0, y)
	draw_string_outline(font, at, what, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 7, Color.BLACK)
	draw_string(font, at, what, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
