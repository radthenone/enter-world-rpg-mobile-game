extends Control
## Kreator postaci w 3D. Najpierw płeć i rola, potem wygląd. Zmiany widać od razu, a zapisują się przyciskiem.

const DollView := preload("doll_view.gd")
## Ciemny napis na jasnym tle i duże litery, żeby dało się czytać na telefonie w słońcu.
const INK := Color("241a2e")
const CREAM := Color("fbf4e4")
const WHITE := Color("ffffff")
const LINE := Color("a8957c")
const GOLD := Color("ffc53d")
const GOLD_LINE := Color("a35f00")
const TABS: Array[String] = ["Sylwetka", "Twarz", "Usta", "Oczy", "Włosy", "Kolory"]
const PANEL_WIDTH := 770.0
const TAB_WIDTH := 184.0
## W pionie ekran jest węższy, więc wszystko jest powiększone, a panel leży pod postacią.
const TALL_SCALE := 1.9
const TALL_PANEL := 0.56
const GAP := 14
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

var _tall := false
var _look := CharacterAppearance.load_saved()
## Czy gracz ma już własny wygląd, którego nie wolno zastąpić gotowym przy zmianie roli.
var _own := CharacterAppearance.has_face()
var _page: Control
var _preview: DollView
var _content: VBoxContainer
var _tab := 0
var _on_looks := false
var _tab_buttons: Array[Button] = []
## Odświeżanie elementów bieżącej strony po zmianie wyglądu.
var _updates: Array[Callable] = []


func _ready() -> void:
	_fit()
	get_window().size_changed.connect(_fit)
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


func _exit_tree() -> void:
	get_window().content_scale_factor = 1.0


## Obrócenie telefonu zmienia układ.
func _fit() -> void:
	var window := get_window()
	var tall := window.size.y > window.size.x
	window.content_scale_factor = TALL_SCALE if tall else 1.0
	if tall != _tall:
		_tall = tall
		if _page:
			_reopen.call_deferred()


func _reopen() -> void:
	if _on_looks:
		_show_look(_tab)
	else:
		_show_roles()


## Strona: po lewej (w pionie u góry) duża postać, obok jasny panel. Zwraca kolumnę w panelu.
func _open(looks: bool) -> VBoxContainer:
	_on_looks = looks
	_updates.clear()
	if _page:
		_page.queue_free()
	_page = Control.new()
	_page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_page)
	_preview = DollView.new()
	_preview.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_preview.mouse_filter = MOUSE_FILTER_STOP
	_preview.gui_input.connect(_on_drag)
	_page.add_child(_preview)
	var panel := PanelContainer.new()
	_page.add_child(panel)
	if _tall:
		_preview.anchor_bottom = 1.0 - TALL_PANEL
		panel.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		panel.anchor_top = 1.0 - TALL_PANEL
	else:
		_preview.offset_right = -PANEL_WIDTH
		panel.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE)
		panel.offset_left = -PANEL_WIDTH
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", GAP)
	panel.add_child(rows)
	return rows


func _row(rows: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", GAP)
	rows.add_child(row)
	return row


# ---------- strona 1: płeć i rola ----------

func _show_roles() -> void:
	var rows := _open(false)
	rows.add_child(_label("Kim chcesz być?", 46))
	var sexes := _row(rows)
	for sex in 2:
		var button := _button(["Kobieta", "Mężczyzna"][sex], func() -> void:
			_look.values["sex"] = sex
			_refresh())
		button.name = "Sex%d" % sex
		_updates.append(func() -> void: _mark(button, _look.values["sex"] == sex))
		sexes.add_child(button)
	var roles := GridContainer.new()
	roles.columns = 2
	roles.add_theme_constant_override("h_separation", GAP)
	roles.add_theme_constant_override("v_separation", GAP)
	rows.add_child(roles)
	for role in ROLE_ORDER:
		roles.add_child(_role_button(role))
	var about := _label("", 32)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	about.size_flags_vertical = SIZE_EXPAND_FILL
	rows.add_child(about)
	_updates.append(func() -> void:
		var role: String = CharacterAppearance.OUTFITS[_look.values["outfit"]]
		about.text = Classes.ALL[role]["about"]
		_preview.wear(Items.STARTING[role]))
	var actions := _row(rows)
	if _own:
		var back := _button("Wróć do gry", func() -> void: get_tree().change_scene_to_file(Travel.TOWN))
		back.name = "Back"
		actions.add_child(back)
	var next := _button("Dalej", _show_look)
	next.name = "Next"
	_mark(next, true)
	actions.add_child(next)
	_refresh()


func _role_button(role: int) -> Button:
	var id := CharacterAppearance.OUTFITS[role]
	var button := _button("", func() -> void:
		_look.values["outfit"] = role
		_refresh())
	button.name = "Role_" + id
	button.custom_minimum_size.y = 128
	button.clip_contents = true
	var view := DollView.new(true)
	view.frame = DollView.THUMB
	view.only_head = true
	view.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
	view.offset_left = 6.0
	view.offset_top = 6.0
	view.offset_bottom = -6.0
	view.offset_right = 122.0
	button.add_child(view)
	var title := _label("", 34)
	title.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	title.offset_left = 128.0
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	button.add_child(title)
	_updates.append(func() -> void:
		view.show_look(_role_look(role))
		title.text = _role_name(role)
		_mark(button, _look.values["outfit"] == role))
	return button


## Wygląd z wybraną rolą. Dopóki gracz nic nie zmienił, każda rola ma własny gotowy.
func _role_look(role: int) -> Dictionary:
	var look := _look.values.duplicate()
	look["outfit"] = role
	if not _own:
		look.merge(PRESETS[CharacterAppearance.OUTFITS[role]][look["sex"]], true)
	return look


func _role_name(role: int) -> String:
	return (CharacterAppearance.OUTFIT_NAMES_F if _look.values["sex"] == 0 else CharacterAppearance.OUTFIT_NAMES)[role]


# ---------- strona 2: wygląd ----------

func _show_look(tab := 0) -> void:
	_look.values = _role_look(_look.values["outfit"])
	var rows := _open(true)
	_preview.wear(Items.STARTING[CharacterAppearance.OUTFITS[_look.values["outfit"]]])
	var middle := _row(rows)
	middle.size_flags_vertical = SIZE_EXPAND_FILL
	var tabs := VBoxContainer.new()
	tabs.custom_minimum_size.x = TAB_WIDTH
	tabs.add_theme_constant_override("separation", 8)
	middle.add_child(tabs)
	_tab_buttons.clear()
	for i in TABS.size():
		var button := _button(TABS[i], _open_tab.bind(i))
		button.name = "Tab%d" % i
		button.custom_minimum_size.y = 72
		button.size_flags_vertical = SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 32)
		_tab_buttons.append(button)
		tabs.add_child(button)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	middle.add_child(scroll)
	# miejsce na pasek przewijania, żeby nie zasłaniał prawej kolumny
	var side := MarginContainer.new()
	side.size_flags_horizontal = SIZE_EXPAND_FILL
	side.add_theme_constant_override("margin_right", 18)
	scroll.add_child(side)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", GAP)
	side.add_child(_content)
	var actions := _row(rows)
	var back := _button("Wstecz", _show_roles)
	back.name = "Back"
	actions.add_child(back)
	actions.add_child(_button("Losuj", _on_random))
	var play := _button("Graj", _on_save)
	play.name = "Save"
	_mark(play, true)
	actions.add_child(play)
	_open_tab(tab)


func _open_tab(index: int) -> void:
	_tab = index
	_updates.clear()
	for old in _content.get_children():
		_content.remove_child(old)
		old.queue_free()
	(_content.get_parent().get_parent() as ScrollContainer).scroll_vertical = 0
	for i in _tab_buttons.size():
		_mark(_tab_buttons[i], i == index)
	_preview.frame = [DollView.FULL, DollView.FACE, DollView.FACE, DollView.FACE, DollView.HAIR, DollView.FULL][index]
	var sex: int = _look.values["sex"]
	match index:
		0:
			_picker("Budowa ciała", "build", BUILDS[sex])
			if sex == 0:
				_picker("Biust", "bust", BUSTS)
		1:
			_gallery("Twarz", "face", DollView.THUMB, 2, 190, [])
		2:
			_gallery("Usta", "mouth", DollView.MOUTH, 2, 176, CharacterAppearance.MOUTH_NAMES)
		3:
			_gallery("Kształt oczu", "eyes", DollView.EYES, 2, 130, [])
			_palette("Kolor oczu", "eye_color", CharacterAppearance.EYE_COLORS)
		4:
			_gallery("Fryzura", "hair", DollView.HAIR, 2, 232, CharacterAppearance.HAIR_NAMES)
		5:
			_palette("Włosy", "hair_color", CharacterAppearance.HAIR_TONES)
			_palette("Cera", "skin", CharacterAppearance.SKIN_TONES)
			var colors: Array[Color] = []
			for color in CharacterAppearance.PRIMARY_COLORS:
				colors.append(DollView.Doll.lively(color))
			_palette("Strój", "primary", colors)
	_refresh()


func _picker(title: String, key: String, names: Array) -> void:
	_content.add_child(_label(title, 34))
	var value := _label("", 40)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_content.add_child(value)
	var row := _row(_content)
	var less := _button("−", _on_slide.bind(key, -1))
	var more := _button("+", _on_slide.bind(key, 1))
	less.name = key + "Less"
	more.name = key + "More"
	for button: Button in [less, more]:
		button.add_theme_font_size_override("font_size", 48)
		row.add_child(button)
	_updates.append(func() -> void:
		var at: int = _look.values[key]
		value.text = names[at]
		less.disabled = at == 0
		more.disabled = at == names.size() - 1)


func _palette(title: String, key: String, colors: Array[Color]) -> void:
	_content.add_child(_label(title, 34))
	var grid := _grid(5 if colors.size() > 8 else ceili(colors.size() / 2.0) if colors.size() > 6 else colors.size())
	for i in colors.size():
		var button := _button("", _on_pick.bind(key, i))
		button.name = "%s%d" % [key, i]
		button.custom_minimum_size.y = 66
		grid.add_child(button)
		_updates.append(func() -> void:
			var chosen: bool = _look.values[key] == i
			var style := _box(colors[i], INK if chosen else LINE, 8 if chosen else 2)
			for state: String in ["normal", "hover", "pressed"]:
				button.add_theme_stylebox_override(state, style))


func _grid(columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_content.add_child(grid)
	return grid


## Miniaturki, na których widać każdą opcję na własnej postaci. Podpis leży pod obrazkiem.
func _gallery(title: String, key: String, frame: Array, columns: int, height: float, names: Array) -> void:
	_content.add_child(_label(title, 34))
	var grid := _grid(columns)
	for i: int in CharacterAppearance.COUNTS[key]:
		var button := _button("", _on_pick.bind(key, i))
		button.name = "%s%d" % [key, i]
		button.custom_minimum_size.y = height
		button.clip_contents = true
		grid.add_child(button)
		var view := DollView.new(true)
		view.only_head = true
		view.frame = frame
		view.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
		button.add_child(view)
		if not names.is_empty():
			view.offset_bottom = -46.0
			var tag := _label(names[i], 28)
			tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tag.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE, PRESET_MODE_MINSIZE, 4)
			tag.offset_top = -46.0
			tag.offset_bottom = -4.0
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
		_preview.show_look(_look.values if _on_looks else _role_look(_look.values["outfit"]))


# ---------- wygląd okna ----------

func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", INK)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	return label


func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 84
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.focus_mode = FOCUS_NONE
	button.mouse_filter = MOUSE_FILTER_PASS   # przeciąganie po przyciskach przewija listę
	button.pressed.connect(action)
	return button


## Wybrana opcja jest złota.
func _mark(button: Button, chosen: bool) -> void:
	for state: String in ["normal", "hover", "pressed"]:
		if chosen:
			button.add_theme_stylebox_override(state, _box(GOLD, GOLD_LINE, 5))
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
	result.default_font_size = 34
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		result.set_color(state, "Button", INK)
	result.set_color("font_disabled_color", "Button", Color("b9ab98"))
	result.set_stylebox("normal", "Button", _box(WHITE, LINE, 3))
	result.set_stylebox("hover", "Button", _box(WHITE, GOLD_LINE, 3))
	result.set_stylebox("pressed", "Button", _box(GOLD, GOLD_LINE, 4))
	result.set_stylebox("disabled", "Button", _box(Color("eee4d2"), Color("d5c8b4"), 2))
	var panel := _box(CREAM, LINE, 0)
	panel.set_corner_radius_all(0)
	panel.set_content_margin_all(18)
	result.set_stylebox("panel", "PanelContainer", panel)
	return result
