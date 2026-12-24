extends Control
## Kreator wyglądu. Zmiany widać od razu, a zapisują się przyciskiem.

const GAME_SCENE := "res://scenes/main.tscn"
const TEXT := Color("e8dcc0")
const BROWN := Color("171015")
const GOLD := Color("c9a45c")

var _appearance := CharacterAppearance.load_saved()
var _preview := Character.new()
var _stage := Control.new()
var _names := {}
var _swatches := {}
var _about := Label.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = _make_theme()

	var background := ColorRect.new()
	background.color = Color("120d14")
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 24)
	margin.add_child(columns)

	columns.add_child(_make_preview())
	columns.add_child(_make_panel())
	_refresh()


func _make_preview() -> Control:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = SIZE_EXPAND_FILL

	_stage.size_flags_vertical = SIZE_EXPAND_FILL
	_preview.portrait = true
	_preview.load_on_ready = false
	_stage.add_child(_preview)
	_stage.resized.connect(_place_preview)
	box.add_child(_stage)

	var turn := HBoxContainer.new()
	turn.alignment = BoxContainer.ALIGNMENT_CENTER
	turn.add_theme_constant_override("separation", 24)
	turn.add_child(_button("< Obróć", func() -> void: _preview.direction -= 1, 180))
	turn.add_child(_button("Obróć >", func() -> void: _preview.direction += 1, 180))
	box.add_child(turn)
	return box


## Postać wypełnia dostępne miejsce nad przyciskami obracania.
func _place_preview() -> void:
	var factor := minf(_stage.size.y / 600.0, _stage.size.x / 420.0)
	_preview.scale = Vector2(factor, factor)
	_preview.position = _stage.size / 2.0


func _make_panel() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 680
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 12)
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(rows)

	rows.add_child(_picker("Fryzura", "hair", CharacterAppearance.HAIR_NAMES))
	rows.add_child(_palette("Kolor włosów", "hair_color", CharacterAppearance.HAIR_COLORS))
	rows.add_child(_palette("Skóra", "skin", CharacterAppearance.SKIN_COLORS))
	rows.add_child(_picker("Rola", "outfit", CharacterAppearance.OUTFIT_NAMES))
	_about.add_theme_font_size_override("font_size", 21)
	_about.add_theme_color_override("font_color", Color("a89a80"))
	_about.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_about)
	rows.add_child(_palette("Kolor stroju", "primary", CharacterAppearance.PRIMARY_COLORS))
	rows.add_child(_palette("Dodatki", "secondary", CharacterAppearance.SECONDARY_COLORS))

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 16)
	actions.add_child(_button("Losuj", _on_random, 180))
	var play := _button("Zapisz i graj", _on_save, 180)
	play.name = "Save"
	play.size_flags_horizontal = SIZE_EXPAND_FILL
	actions.add_child(play)
	rows.add_child(actions)
	return panel


func _row(title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var label := Label.new()
	label.text = title
	label.custom_minimum_size.x = 176
	row.add_child(label)
	return row


func _picker(title: String, key: String, names: Array[String]) -> Control:
	var row := _row(title)
	row.add_child(_button("<", _on_step.bind(key, -1), 80))
	var value := Label.new()
	value.size_flags_horizontal = SIZE_EXPAND_FILL
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(value)
	row.add_child(_button(">", _on_step.bind(key, 1), 80))
	_names[key] = [value, names]
	return row


func _palette(title: String, key: String, colors: Array[Color]) -> Control:
	var row := _row(title)
	var buttons: Array[Button] = []
	for i in colors.size():
		var button := _button("", _on_pick.bind(key, i), 52)
		buttons.append(button)
		row.add_child(button)
	_swatches[key] = [buttons, colors]
	return row


func _button(text: String, action: Callable, width: float) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(width, 64)
	button.focus_mode = FOCUS_NONE
	button.pressed.connect(action)
	return button


func _on_step(key: String, by: int) -> void:
	_appearance.step(key, by)
	_refresh()


func _on_pick(key: String, index: int) -> void:
	_appearance.values[key] = index
	_refresh()


func _on_random() -> void:
	_appearance.randomize_all()
	_refresh()


func _on_save() -> void:
	var error := _appearance.save()
	if error != OK:
		var dialog := AcceptDialog.new()
		dialog.dialog_text = "Nie udało się zapisać wyglądu (błąd %d)." % error
		add_child(dialog)
		dialog.popup_centered()
		return
	Hero.forget_role()
	get_tree().change_scene_to_file(GAME_SCENE)


func _refresh() -> void:
	_preview.apply(_appearance)
	_preview.wear(Equipment.of(CharacterAppearance.OUTFITS[_appearance.values["outfit"]]).worn)
	_about.text = Classes.ALL[CharacterAppearance.OUTFITS[_appearance.values["outfit"]]]["about"]
	for key: String in _names:
		(_names[key][0] as Label).text = _names[key][1][_appearance.values[key]]
	for key: String in _swatches:
		var buttons: Array[Button] = _swatches[key][0]
		for i in buttons.size():
			var chosen: bool = i == _appearance.values[key]
			var style := _box(_swatches[key][1][i], GOLD if chosen else BROWN, 6 if chosen else 2)
			for state: String in ["normal", "hover", "pressed"]:
				buttons[i].add_theme_stylebox_override(state, style)


func _box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(12)
	return style


func _make_theme() -> Theme:
	var result := Theme.new()
	result.default_font_size = 28
	result.set_color("font_color", "Label", TEXT)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		result.set_color(state, "Button", TEXT)
	result.set_stylebox("normal", "Button", _box(Color("2a1c20"), Color("7a6238"), 3))
	result.set_stylebox("hover", "Button", _box(Color("3a252a"), GOLD, 3))
	result.set_stylebox("pressed", "Button", _box(Color("5a1c1e"), GOLD, 3))
	var panel := _box(Color(0.075, 0.05, 0.07, 0.94), Color("7a6238"), 3)
	panel.set_content_margin_all(20)
	result.set_stylebox("panel", "PanelContainer", panel)
	return result
