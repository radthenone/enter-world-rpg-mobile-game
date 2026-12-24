class_name PadLayout
extends CanvasLayer
## Ustawianie pada: przeciąganie joysticka i przycisków oraz ich wielkość. Zapis w user://controls.cfg.

const SAVE_PATH := "user://controls.cfg"
const SECTION := "layout_2"   # nowy numer po zmianie domyślnych miejsc, bo stare przesunięcia nie pasują
const GOLD := Color("c9a45c")
const SIZES: Array[float] = [0.8, 1.0, 1.15]
const SIZE_NAMES: Array[String] = ["małe", "średnie", "duże"]

## Nazwa elementu -> Control na HUD.
var parts := {}

var _boxes := {}
var _held := ""
var _size_button := Button.new()


## Przestawia elementy HUD na zapisane miejsca. Domyślne położenie zapamiętuje przy pierwszym wywołaniu.
static func apply(parts_: Dictionary) -> void:
	var file := ConfigFile.new()
	file.load(SAVE_PATH)
	var scale_ := _saved_scale(file)
	for key: String in parts_:
		var part: Control = parts_[key]
		if not part.has_meta(&"home"):
			part.set_meta(&"home", [part.offset_left, part.offset_top, part.offset_right, part.offset_bottom])
		var home: Array = part.get_meta(&"home")
		var shift: Variant = file.get_value(SECTION, key, Vector2.ZERO)
		if not shift is Vector2:
			shift = Vector2.ZERO
		shift += _spread(part, scale_)
		part.offset_left = home[0] + shift.x
		part.offset_top = home[1] + shift.y
		part.offset_right = home[2] + shift.x
		part.offset_bottom = home[3] + shift.y
		# element rośnie od swojego rogu ekranu, więc duży nie wychodzi poza krawędź
		part.pivot_offset = Vector2(part.anchor_left, part.anchor_top) * part.size
		part.scale = Vector2(scale_, scale_)
		_keep_inside(part)


## Odstęp od rogu ekranu rośnie razem z elementem, więc powiększone przyciski na siebie nie wchodzą.
static func _spread(part: Control, scale_: float) -> Vector2:
	var home: Array = part.get_meta(&"home")
	return Vector2(lerpf(home[0], home[2], part.anchor_left), lerpf(home[1], home[3], part.anchor_top)) * (scale_ - 1.0)


static func _saved_scale(file: ConfigFile) -> float:
	var value: Variant = file.get_value(SECTION, "scale", 1.0)
	return value if value is float and value in SIZES else 1.0


## Element zapisany na innym ekranie też musi być cały widoczny.
static func _keep_inside(part: Control) -> void:
	if not part.is_inside_tree():
		return
	var screen := part.get_viewport_rect().size
	var area := _area(part)
	var fix := Vector2(maxf(0.0, -area.position.x) - maxf(0.0, area.end.x - screen.x),
			maxf(0.0, -area.position.y) - maxf(0.0, area.end.y - screen.y))
	part.position += fix


static func _area(part: Control) -> Rect2:
	return part.get_global_transform() * Rect2(Vector2.ZERO, part.size)


func _ready() -> void:
	layer = 12
	process_mode = PROCESS_MODE_ALWAYS
	get_tree().paused = true
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.gui_input.connect(_on_input)
	root.draw.connect(_draw_boxes.bind(root))
	add_child(root)
	var bar := VBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.offset_top = 84.0
	bar.add_theme_constant_override("separation", 12)
	root.add_child(bar)
	var note := Label.new()
	note.text = "Przeciągnij joystick i przyciski tam, gdzie Ci wygodnie."
	note.add_theme_font_size_override("font_size", 24)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(note)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	bar.add_child(row)
	for item: Array in [[_size_button, "", _next_size], [Button.new(), "Domyślne", _reset], [Button.new(), "Gotowe", queue_free]]:
		var button: Button = item[0]
		button.text = item[1]
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(190, 62)
		button.add_theme_font_size_override("font_size", 23)
		for state: String in ["normal", "hover", "pressed"]:
			button.add_theme_stylebox_override(state, MenuPanel._box(Color(0.34, 0.1, 0.1) if state == "pressed" else Color(0.2, 0.07, 0.08), GOLD, 2, 10))
		button.pressed.connect(item[2])
		row.add_child(button)
	for part: Control in parts.values():
		part.show()
	_refresh()


func _exit_tree() -> void:
	get_tree().paused = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		queue_free()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func _refresh() -> void:
	apply(parts)
	var file := ConfigFile.new()
	file.load(SAVE_PATH)
	_size_button.text = "Wielkość: " + SIZE_NAMES[SIZES.find(_saved_scale(file))]
	(get_node(^"Root") as Control).queue_redraw()


func _on_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_held = ""
			var best := INF
			for key: String in parts:
				var area := _area(parts[key]).grow(10.0)
				# z nakładających się elementów wygrywa mniejszy
				if area.has_point(event.position) and area.get_area() < best:
					_held = key
					best = area.get_area()
		elif not _held.is_empty():
			_store(_held)
			_held = ""
			_refresh()
	elif event is InputEventMouseMotion and not _held.is_empty():
		var part: Control = parts[_held]
		part.position += event.relative
		_keep_inside(part)
		(get_node(^"Root") as Control).queue_redraw()


func _store(key: String) -> void:
	var part: Control = parts[key]
	var home: Array = part.get_meta(&"home")
	var file := ConfigFile.new()
	file.load(SAVE_PATH)
	file.set_value(SECTION, key, Vector2(part.offset_left - home[0], part.offset_top - home[1]) - _spread(part, _saved_scale(file)))
	_save(file)


func _next_size() -> void:
	var file := ConfigFile.new()
	file.load(SAVE_PATH)
	file.set_value(SECTION, "scale", SIZES[(SIZES.find(_saved_scale(file)) + 1) % SIZES.size()])
	_save(file)
	_refresh()


func _reset() -> void:
	_save(ConfigFile.new())
	_refresh()


func _save(file: ConfigFile) -> void:
	var error := file.save(SAVE_PATH)
	if error != OK:
		push_error("Nie udało się zapisać układu przycisków (błąd %d)." % error)


func _draw_boxes(root: Control) -> void:
	root.draw_rect(Rect2(Vector2.ZERO, root.size), Color(0.03, 0.02, 0.04, 0.45))
	for key: String in parts:
		var area := _area(parts[key]).grow(6.0)
		root.draw_rect(area, Color(GOLD, 0.28 if key == _held else 0.12))
		root.draw_rect(area, GOLD, false, 3.0)
		root.draw_string_outline(root.get_theme_default_font(), area.position + Vector2(6, -8), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 6, Color.BLACK)
		root.draw_string(root.get_theme_default_font(), area.position + Vector2(6, -8), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, GOLD)
