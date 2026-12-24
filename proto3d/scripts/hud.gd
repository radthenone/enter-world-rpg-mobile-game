class_name Hud
extends CanvasLayer
## Joystick w lewym dolnym rogu, przyciski w prawym, zbliżenie dwoma palcami lub kółkiem.

signal attack_pressed
signal dash_pressed
signal zoomed(factor: float)

const GOLD := Color("c9a45c")
const PARCHMENT := Color("e8dcc0")
const STICK_RADIUS := 145.0

var _pad := Control.new()
var _title := Label.new()
var _stick_touch := -1
var _stick := Vector2.ZERO
var _free: Dictionary = {}
var _pressed: Dictionary = {}
var _fps_label := Label.new()


func _ready() -> void:
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = "shader_type canvas_item; void fragment() { vec2 p = UV * 2.0 - 1.0; COLOR = vec4(0.01, 0.01, 0.03, smoothstep(0.55, 1.75, dot(p, p)) * 0.8); }"
	shade.material = m
	add_child(shade)
	_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pad.draw.connect(_draw_pad)
	add_child(_pad)
	_title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_title.offset_top = 40.0
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 34)
	_title.add_theme_color_override("font_color", PARCHMENT)
	_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_title.add_theme_constant_override("outline_size", 10)
	_title.modulate.a = 0.0
	add_child(_title)


func announce(text: String) -> void:
	_title.text = text
	var t := _title.create_tween()
	t.tween_property(_title, "modulate:a", 1.0, 0.4)
	t.tween_interval(1.8)
	t.tween_property(_title, "modulate:a", 0.0, 0.8)


## Kierunek z joysticka albo klawiatury, długość 0..1.
func direction() -> Vector2:
	if _stick_touch >= 0:
		return _stick
	var v := Vector2.ZERO
	for k: Array in [[KEY_A, KEY_LEFT, Vector2.LEFT], [KEY_D, KEY_RIGHT, Vector2.RIGHT], [KEY_W, KEY_UP, Vector2.UP], [KEY_S, KEY_DOWN, Vector2.DOWN]]:
		if Input.is_physical_key_pressed(k[0]) or Input.is_physical_key_pressed(k[1]):
			v += k[2]
	return v.normalized()


func _center() -> Vector2:
	return Vector2(185.0, _pad.size.y - 181.0)


## Nazwa, środek i promień przycisków.
func _buttons() -> Array:
	var s := _pad.size
	return [["Atak", Vector2(s.x - 142.0, s.y - 142.0), 98.0, attack_pressed], ["Zryw", Vector2(s.x - 330.0, s.y - 104.0), 70.0, dash_pressed]]


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_touch(event.index, _pad.get_global_transform_with_canvas().affine_inverse() * event.position, event.pressed)
	elif event is InputEventScreenDrag:
		var at := _pad.get_global_transform_with_canvas().affine_inverse() * (event as InputEventScreenDrag).position
		if event.index == _stick_touch:
			_stick = ((at - _center()) / STICK_RADIUS).limit_length()
			_pad.queue_redraw()
		elif _free.has(event.index):
			var before := _spread()
			_free[event.index] = at
			if _free.size() == 2 and before > 1.0:
				zoomed.emit(before / maxf(1.0, _spread()))
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zoomed.emit(0.92 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.09)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode in [KEY_J, KEY_SPACE]:
			attack_pressed.emit()
		elif event.physical_keycode in [KEY_K, KEY_SHIFT]:
			dash_pressed.emit()


func _spread() -> float:
	return (_free.values()[0] as Vector2).distance_to(_free.values()[1]) if _free.size() == 2 else 0.0


func _touch(index: int, at: Vector2, down: bool) -> void:
	if down:
		for b: Array in _buttons():
			if at.distance_to(b[1]) < b[2] * 1.15:
				_pressed[index] = b[0]
				(b[3] as Signal).emit()
				_pad.queue_redraw()
				return
		if _stick_touch < 0 and at.distance_to(_center()) < STICK_RADIUS * 1.35:
			_stick_touch = index
			_stick = ((at - _center()) / STICK_RADIUS).limit_length()
		else:
			_free[index] = at
	else:
		if index == _stick_touch:
			_stick_touch = -1
			_stick = Vector2.ZERO
		_free.erase(index)
		_pressed.erase(index)
	_pad.queue_redraw()


func _draw_pad() -> void:
	var c := _center()
	_pad.draw_circle(c, STICK_RADIUS, Color(0.03, 0.03, 0.05, 0.35))
	_pad.draw_arc(c, STICK_RADIUS, 0, TAU, 64, Color(GOLD, 0.55), 3.0, true)
	_pad.draw_circle(c + _stick * STICK_RADIUS * 0.6, 68.0, Color(GOLD, 0.42))
	_pad.draw_arc(c + _stick * STICK_RADIUS * 0.6, 68.0, 0, TAU, 40, Color(PARCHMENT, 0.5), 2.0, true)
	var font := ThemeDB.fallback_font
	for b: Array in _buttons():
		var on: bool = b[0] in _pressed.values()
		_pad.draw_circle(b[1], b[2], Color(0.34, 0.07, 0.06, 0.85) if on else Color(0.05, 0.04, 0.06, 0.62))
		_pad.draw_arc(b[1], b[2], 0, TAU, 64, Color(GOLD, 0.85), 3.5, true)
		_pad.draw_arc(b[1], b[2] - 7.0, 0, TAU, 64, Color(GOLD, 0.25), 1.5, true)
		var size := 27 if b[2] > 80.0 else 21
		var w := font.get_string_size(b[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		_pad.draw_string(font, b[1] + Vector2(-w / 2.0, size * 0.36), b[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size, PARCHMENT)
