class_name DungeonPanel
extends CanvasLayer
## Okno z opisem i kilkoma dużymi przyciskami, np. przed wejściem do lochu. Zatrzymuje grę.

const GOLD := Color("c9a45c")
const PARCHMENT := Color("e8dcc0")


## options: [napis, Callable]; ostatni przycisk „Zamknij” dodaje się sam, gdy closable.
static func open(parent: Node, title: String, text: String, options: Array, closable := true) -> DungeonPanel:
	var panel := DungeonPanel.new()
	panel._build(title, text, options, closable)
	for action: StringName in [&"move_left", &"move_right", &"move_up", &"move_down"]:
		Input.action_release(action)
	parent.add_child(panel)
	return panel


func _build(title: String, text: String, options: Array, closable: bool) -> void:
	layer = 11
	process_mode = PROCESS_MODE_ALWAYS
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.01, 0.03, 0.7)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _box(Color(0.075, 0.05, 0.07, 0.97), 30))
	center.add_child(frame)
	var rows := VBoxContainer.new()
	rows.custom_minimum_size.x = 620
	rows.add_theme_constant_override("separation", 14)
	frame.add_child(rows)
	rows.add_child(_label(title, 36, GOLD))
	rows.add_child(_label(text, 22, PARCHMENT))
	for option: Array in options + ([["Zamknij", Callable()]] if closable else []):
		var button := Button.new()
		button.text = option[0]
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size.y = 68
		button.add_theme_font_size_override("font_size", 26)
		for state: String in ["normal", "hover", "pressed"]:
			button.add_theme_stylebox_override(state, _box(Color("5a1c1e") if state == "pressed" else Color("2a1c20"), 10))
		for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
			button.add_theme_color_override(state, PARCHMENT)
		button.pressed.connect(_choose.bind(option[1]))
		rows.add_child(button)


func _enter_tree() -> void:
	get_tree().paused = true


func _exit_tree() -> void:
	get_tree().paused = false


func _choose(action: Callable) -> void:
	queue_free()
	if action.is_valid():
		action.call()


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


static func _box(fill: Color, margin: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = Color("7a6238")
	style.set_border_width_all(3)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(margin)
	return style
