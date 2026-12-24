extends Control
## Kreator postaci w 3D. Najpierw płeć i rola, potem wygląd. Zmiany widać od razu, a zapisują się przyciskiem.

const DollView := preload("doll_view.gd")
const TEXT := Color("f4ead2")
const MUTED := Color("c9b99a")
const GOLD := Color("e2b95c")
const DARK := Color("2b2233")
const PANEL := Color(0.15, 0.12, 0.19, 0.93)
const TABS: Array[String] = ["Sylwetka", "Twarz", "Oczy", "Włosy"]
const PANEL_WIDTH := 690.0
const BUILDS: Array = [["bardzo szczupła", "szczupła", "średnia", "krągła", "pełna"], ["bardzo szczupły", "szczupły", "średni", "umięśniony", "potężny"]]
const BUSTS: Array = ["bardzo mały", "mały", "średni", "duży", "bardzo duży"]
## Wygląd, od którego zaczyna się każda rola: [kobieta, mężczyzna].
const PRESETS := {
	"traveler": [{"face": 3, "eyes": 2, "eye_color": 3, "hair": 7, "hair_color": 0, "primary": 0, "skin": 1},
		{"face": 4, "eyes": 1, "eye_color": 3, "hair": 0, "hair_color": 6, "primary": 0, "skin": 1}],
	"mage": [{"face": 2, "eyes": 3, "eye_color": 4, "hair": 1, "hair_color": 7, "primary": 2, "skin": 0},
		{"face": 1, "eyes": 0, "eye_color": 6, "hair": 4, "hair_color": 5, "primary": 3, "skin": 0}],
	"knight": [{"face": 0, "eyes": 0, "eye_color": 0, "hair": 9, "hair_color": 3, "primary": 5, "skin": 0},
		{"face": 0, "eyes": 2, "eye_color": 0, "hair": 0, "hair_color": 1, "primary": 5, "skin": 0}],
	"ranger": [{"face": 1, "eyes": 1, "eye_color": 1, "hair": 2, "hair_color": 4, "primary": 4, "skin": 0},
		{"face": 3, "eyes": 2, "eye_color": 1, "hair": 2, "hair_color": 2, "primary": 4, "skin": 0}],
}
const ROLE_ORDER: Array[int] = [2, 1, 3, 0]

var _look := CharacterAppearance.load_saved()
## Czy gracz ma już własny wygląd, którego nie wolno zastąpić gotowym przy zmianie roli.
var _own := CharacterAppearance.has_face()
var _page: Control
var _preview: DollView
var _content: VBoxContainer
var _tab := 0
var _tab_buttons: Array[Button] = []
## Odświeżanie elementów bieżącej strony po zmianie wyglądu.
var _updates: Array[Callable] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = _make_theme()
	var sky := TextureRect.new()
	var colors := Gradient.new()
	colors.offsets = PackedFloat32Array([0.0, 0.62, 0.72, 1.0])
	colors.colors = PackedColorArray([Color("7fb8dc"), Color("d9ecdf"), Color("a9cd86"), Color("7dab64")])
	var paint := GradientTexture2D.new()
	paint.gradient = colors
	paint.fill_to = Vector2(0, 1)
	sky.texture = paint
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(sky)
	if not _own:
		_look.values["outfit"] = ROLE_ORDER[0]
		_look.values["sex"] = 0
	_show_roles()


func _open(page: Control) -> void:
	_updates.clear()
	if _page:
		_page.queue_free()
	_page = page
	page.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 20)
	add_child(page)


# ---------- strona 1: płeć i rola ----------

func _show_roles() -> void:
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 12)
	_open(rows)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	rows.add_child(top)
	var title := _label("Kim chcesz być?", 38, DARK)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(title)
	for sex in 2:
		var button := _button(["Kobieta", "Mężczyzna"][sex], func() -> void:
			_look.values["sex"] = sex
			_refresh(), 220)
		button.name = "Sex%d" % sex
		_updates.append(func() -> void: _mark(button, _look.values["sex"] == sex))
		top.add_child(button)

	var cards := HBoxContainer.new()
	cards.size_flags_vertical = SIZE_EXPAND_FILL
	cards.add_theme_constant_override("separation", 14)
	rows.add_child(cards)
	for role in ROLE_ORDER:
		cards.add_child(_role_card(role))

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 14)
	rows.add_child(actions)
	if _own:
		actions.add_child(_button("Wróć do gry", func() -> void: get_tree().change_scene_to_file(Travel.TOWN), 220))
	var hint := _label("Każda rola zaczyna w prostym ubraniu i ze skromną bronią.", 20, DARK)
	hint.size_flags_horizontal = SIZE_EXPAND_FILL
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	actions.add_child(hint)
	var next := _button("Dalej: wygląd", _show_look, 300)
	next.name = "Next"
	_mark(next, true)
	actions.add_child(next)
	_refresh()


func _role_card(role: int) -> Button:
	var id := CharacterAppearance.OUTFITS[role]
	var card := _button("", func() -> void:
		_look.values["outfit"] = role
		_refresh(), 0)
	card.name = "Role_" + id
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	card.clip_contents = true
	var rows := VBoxContainer.new()
	rows.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 10)
	rows.mouse_filter = MOUSE_FILTER_IGNORE
	card.add_child(rows)
	var view := DollView.new()
	view.size_flags_vertical = SIZE_EXPAND_FILL
	view.wear(Items.STARTING[id])
	rows.add_child(view)
	var title := _label("", 28, GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(title)
	var about := _label(Classes.ALL[id]["about"], 18, TEXT)
	about.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size.y = 78
	rows.add_child(about)
	_updates.append(func() -> void:
		var look := _look.values.duplicate()
		look["outfit"] = role
		if not _own:
			look.merge(PRESETS[id][look["sex"]], true)
		view.show_look(look)
		title.text = _role_name(role)
		_mark(card, _look.values["outfit"] == role))
	return card


func _role_name(role: int) -> String:
	return (CharacterAppearance.OUTFIT_NAMES_F if _look.values["sex"] == 0 else CharacterAppearance.OUTFIT_NAMES)[role]


# ---------- strona 2: wygląd ----------

func _show_look() -> void:
	var role := CharacterAppearance.OUTFITS[_look.values["outfit"]]
	if not _own:
		_look.values.merge(PRESETS[role][_look.values["sex"]], true)
	var page := Control.new()
	_open(page)
	# postać zajmuje całą wysokość ekranu, a przyciski leżą na niej
	_preview = DollView.new()
	_preview.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_preview.offset_left = -20.0
	_preview.offset_top = -20.0
	_preview.offset_bottom = 20.0
	_preview.offset_right = -PANEL_WIDTH
	_preview.mouse_filter = MOUSE_FILTER_STOP
	_preview.gui_input.connect(_on_drag)
	_preview.wear(Items.STARTING[role])
	page.add_child(_preview)
	var back := _button("Wstecz", _show_roles, 150)
	back.name = "Back"
	back.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT, PRESET_MODE_MINSIZE)
	page.add_child(back)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE)
	panel.offset_left = -PANEL_WIDTH
	page.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 14)
	panel.add_child(rows)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	rows.add_child(tabs)
	_tab_buttons.clear()
	for i in TABS.size():
		var button := _button(TABS[i], _open_tab.bind(i), 0)
		button.name = "Tab%d" % i
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 25)
		_tab_buttons.append(button)
		tabs.add_child(button)
	_content = VBoxContainer.new()
	_content.size_flags_vertical = SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 10)
	rows.add_child(_content)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 14)
	rows.add_child(actions)
	actions.add_child(_button("Losuj", _on_random, 170))
	var play := _button("Zapisz i graj", _on_save, 0)
	play.name = "Save"
	play.size_flags_horizontal = SIZE_EXPAND_FILL
	_mark(play, true)
	actions.add_child(play)
	_open_tab(0)


func _open_tab(index: int) -> void:
	_tab = index
	_updates.clear()
	for old in _content.get_children():
		_content.remove_child(old)
		old.queue_free()
	for i in _tab_buttons.size():
		_mark(_tab_buttons[i], i == index)
	_preview.frame = [DollView.FULL, DollView.FACE, DollView.FACE, DollView.HAIR][index]
	var sex: int = _look.values["sex"]
	match index:
		0:
			_picker("Budowa", "build", BUILDS[sex])
			if sex == 0:
				_picker("Biust", "bust", BUSTS)
			_palette("Cera", "skin", CharacterAppearance.SKIN_TONES)
			var colors: Array[Color] = []
			for color in CharacterAppearance.PRIMARY_COLORS:
				colors.append(DollView.Doll.lively(color))
			_palette("Kolor stroju", "primary", colors)
		1:
			_gallery("Twarz", "face", DollView.THUMB, 5, 122, [])
			_gallery("Usta", "mouth", DollView.MOUTH, 4, 100, CharacterAppearance.MOUTH_NAMES)
		2:
			_gallery("Wzór oczu", "eyes", DollView.EYES, 2, 150, [])
			_palette("Kolor oczu", "eye_color", CharacterAppearance.EYE_COLORS)
		3:
			_gallery("Fryzura", "hair", DollView.HAIR, 5, 142, CharacterAppearance.HAIR_NAMES)
			_palette("Kolor włosów", "hair_color", CharacterAppearance.HAIR_TONES)
	_refresh()


func _picker(title: String, key: String, names: Array) -> void:
	_content.add_child(_label(title, 24, MUTED))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_content.add_child(row)
	var value := _label("", 28, TEXT)
	value.size_flags_horizontal = SIZE_EXPAND_FILL
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var less := _button("−", _on_slide.bind(key, -1), 96)
	var more := _button("+", _on_slide.bind(key, 1), 96)
	less.name = key + "Less"
	more.name = key + "More"
	for node: Control in [less, value, more]:
		row.add_child(node)
	_updates.append(func() -> void:
		var at: int = _look.values[key]
		value.text = names[at]
		less.disabled = at == 0
		more.disabled = at == names.size() - 1)


func _palette(title: String, key: String, colors: Array[Color]) -> void:
	_content.add_child(_label(title, 24, MUTED))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_content.add_child(row)
	for i in colors.size():
		var button := _button("", _on_pick.bind(key, i), 0)
		button.name = "%s%d" % [key, i]
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(button)
		_updates.append(func() -> void:
			var chosen: bool = _look.values[key] == i
			var style := _box(colors[i], GOLD if chosen else DARK, 6 if chosen else 2)
			for state: String in ["normal", "hover", "pressed"]:
				button.add_theme_stylebox_override(state, style))


## Miniaturki, na których widać każdą opcję na własnej postaci.
func _gallery(title: String, key: String, frame: Array, columns: int, height: float, names: Array) -> void:
	_content.add_child(_label(title, 24, MUTED))
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_content.add_child(grid)
	var side := (650.0 - 8.0 * (columns - 1)) / columns
	for i: int in CharacterAppearance.count(key):
		var button := _button("", _on_pick.bind(key, i), side)
		button.name = "%s%d" % [key, i]
		button.custom_minimum_size.y = height
		button.clip_contents = true
		grid.add_child(button)
		var view := DollView.new(true)
		view.only_head = true
		view.frame = frame
		view.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 5)
		button.add_child(view)
		if not names.is_empty():
			var tag := _label(names[i], 16, TEXT)
			tag.add_theme_color_override("font_outline_color", DARK)
			tag.add_theme_constant_override("outline_size", 6)
			tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tag.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE, PRESET_MODE_MINSIZE, 4)
			button.add_child(tag)
		_updates.append(func() -> void:
			var look := _look.values.duplicate()
			look[key] = i
			view.show_look(look)
			_mark(button, _look.values[key] == i))


# ---------- działania ----------

func _on_drag(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_preview.yaw += event.relative.x * 0.6


func _on_slide(key: String, by: int) -> void:
	_on_pick(key, clampi(_look.values[key] + by, 0, CharacterAppearance.COUNTS[key] - 1))


func _on_pick(key: String, index: int) -> void:
	_own = true
	_look.values[key] = index
	_refresh()


func _on_random() -> void:
	_own = true
	var keep := {"outfit": _look.values["outfit"], "sex": _look.values["sex"]}
	_look.randomize_all()
	_look.values.merge(keep, true)
	_refresh()


func _on_save() -> void:
	var error := _look.save()
	if error != OK:
		var dialog := AcceptDialog.new()
		dialog.dialog_text = "Nie udało się zapisać wyglądu (błąd %d)." % error
		add_child(dialog)
		dialog.popup_centered()
		return
	Hero.forget_role()
	get_tree().change_scene_to_file(Travel.TOWN)


func _refresh() -> void:
	for update in _updates:
		update.call()
	if is_instance_valid(_preview) and not _preview.is_queued_for_deletion() and _page.is_ancestor_of(_preview):
		_preview.apply(_look)


# ---------- wygląd okna ----------

func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	return label


func _button(text: String, action: Callable, width: float) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(width, 64)
	button.focus_mode = FOCUS_NONE
	button.pressed.connect(action)
	return button


## Wybrana opcja ma złotą ramkę.
func _mark(button: Button, chosen: bool) -> void:
	for state: String in ["normal", "hover", "pressed"]:
		if chosen:
			button.add_theme_stylebox_override(state, _box(Color("5a4466"), GOLD, 5))
		else:
			button.remove_theme_stylebox_override(state)


func _box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(14)
	return style


func _make_theme() -> Theme:
	var result := Theme.new()
	result.default_font_size = 27
	for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		result.set_color(state, "Button", TEXT)
	result.set_stylebox("normal", "Button", _box(Color("3a3046"), Color("6f6080"), 2))
	result.set_stylebox("hover", "Button", _box(Color("463a55"), GOLD, 2))
	result.set_stylebox("pressed", "Button", _box(Color("5a4466"), GOLD, 3))
	result.set_stylebox("disabled", "Button", _box(Color("2c2536"), Color("463c52"), 2))
	var panel := _box(PANEL, Color("6f6080"), 2)
	panel.set_content_margin_all(18)
	result.set_stylebox("panel", "PanelContainer", panel)
	return result
