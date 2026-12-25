class_name MenuPanel
extends CanvasLayer
## Okno z listą działań: karczma, gildia, dorożka. Gra stoi, dopóki okno jest otwarte.

const GOLD := Color("c9a45c")
const PARCHMENT := Color("e8dcc0")
const MUTED := Color("a89a80")

var title := ""
var note := ""
## Zwraca wiersze: [nazwa, opis, napis na przycisku (pusty = bez przycisku), czy aktywny, działanie],
## a dalej opcjonalnie drugi przycisk: napis i działanie.
var rows: Callable

var _note := Label.new()
var _purse := Label.new()
var _list := VBoxContainer.new()


func _ready() -> void:
	layer = 10
	process_mode = PROCESS_MODE_ALWAYS
	add_to_group(&"modal")
	get_tree().paused = true
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.02, 0.03, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(820, 0)
	panel.add_theme_stylebox_override("panel", _box(Color(0.08, 0.055, 0.06, 0.97), GOLD, 3, 24))
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	top.add_child(_label(title, 32, GOLD))
	(top.get_child(0) as Label).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style(_purse, 24, GOLD)
	top.add_child(_purse)
	var leave := _button("Zamknij")
	leave.pressed.connect(close)
	top.add_child(leave)
	column.add_child(top)
	_style(_note, 21, PARCHMENT)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_note)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 430)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 10)
	scroll.add_child(_list)
	_refresh()


func _exit_tree() -> void:
	# następne okno mogło się już otworzyć i trzymać pauzę
	get_tree().paused = get_tree().get_nodes_in_group(&"modal").any(func(other: Node) -> bool: return other != self)


func close() -> void:
	queue_free()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		close()


func _refresh() -> void:
	_note.text = note
	_note.visible = not note.is_empty()
	_purse.text = "Złoto: %d" % Adventure.current().gold
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	for row: Array in rows.call():
		var frame := PanelContainer.new()
		frame.mouse_filter = Control.MOUSE_FILTER_PASS
		frame.add_theme_stylebox_override("panel", _box(Color(0.15, 0.1, 0.1, 0.9), Color(0.45, 0.36, 0.22), 1, 12))
		var line := HBoxContainer.new()
		line.mouse_filter = Control.MOUSE_FILTER_PASS
		frame.add_child(line)
		var texts := VBoxContainer.new()
		texts.mouse_filter = Control.MOUSE_FILTER_PASS
		texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		texts.add_child(_label(row[0], 24, PARCHMENT))
		var about := _label(row[1], 18, MUTED)
		about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texts.add_child(about)
		line.add_child(texts)
		if row.size() > 5:
			line.add_child(_action(row[5], true, row[6]))
		if row[2] != "":
			line.add_child(_action(row[2], row[3], row[4]))
		_list.add_child(frame)


## Przycisk w wierszu; po działaniu lista się odświeża.
func _action(text: String, active: bool, action: Callable) -> Button:
	var button := _button(text)
	button.custom_minimum_size.x = 130
	button.disabled = not active
	button.pressed.connect(func() -> void:
		action.call()
		if not is_queued_for_deletion():
			_refresh())
	return button


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	_style(label, size, color)
	return label


func _style(label: Label, size: int, color: Color) -> void:
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(110, 60)
	button.add_theme_font_size_override("font_size", 22)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var back := Color(0.34, 0.1, 0.1) if state == "pressed" else Color(0.2, 0.07, 0.08)
		var edge := GOLD if state != "disabled" else Color(0.35, 0.3, 0.25)
		button.add_theme_stylebox_override(state, _box(back if state != "disabled" else Color(0.1, 0.08, 0.08), edge, 2, 10))
	button.add_theme_color_override("font_color", PARCHMENT)
	button.add_theme_color_override("font_disabled_color", Color(0.45, 0.4, 0.35))
	return button


static func _box(back: Color, edge: Color, border: int, margin: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = back
	box.border_color = edge
	box.set_border_width_all(border)
	box.set_corner_radius_all(10)
	box.set_content_margin_all(margin)
	return box
