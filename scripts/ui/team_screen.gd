class_name TeamScreen
extends CanvasLayer
## Ekran drużyny: towarzysze, ich ścieżka rozwoju, punkty i plecak oraz wspólny prowiant.

const GOLD := Color("c9a45c")
const PARCHMENT := Color("e8dcc0")
const MUTED := Color("a89a80")

var talk: TalkHud

var _roster := Roster.current()
var _chosen := ""
var _message := ""
var _names := VBoxContainer.new()
var _body := VBoxContainer.new()
var _stage := Control.new()
var _hero: Character


static func open(hud: TalkHud, id := "") -> void:
	for action: StringName in [&"move_left", &"move_right", &"move_up", &"move_down"]:
		Input.action_release(action)
	var screen := TeamScreen.new()
	screen.talk = hud
	screen._chosen = id
	hud.get_parent().add_child(screen)


func _ready() -> void:
	layer = 10
	process_mode = PROCESS_MODE_ALWAYS
	add_to_group(&"modal")
	get_tree().paused = true
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.02, 0.03, 0.85)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1130, 660)
	panel.add_theme_stylebox_override("panel", MenuPanel._box(Color(0.08, 0.055, 0.06, 0.97), GOLD, 3, 20))
	center.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 12)
	panel.add_child(rows)
	var top := HBoxContainer.new()
	var title := _label("Drużyna", 32, GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(_button("Prowiant", _open_food))
	top.add_child(_button("Zamknij", queue_free))
	top.add_theme_constant_override("separation", 12)
	rows.add_child(top)
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 18)
	rows.add_child(columns)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(230, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_names.add_theme_constant_override("separation", 8)
	scroll.add_child(_names)
	columns.add_child(scroll)
	_stage.custom_minimum_size = Vector2(250, 0)
	_stage.clip_contents = true
	columns.add_child(_stage)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 10)
	columns.add_child(_body)
	_roster.changed.connect(_refresh)
	_refresh()


func _exit_tree() -> void:
	# następne okno mogło się już otworzyć i trzymać pauzę
	get_tree().paused = get_tree().get_nodes_in_group(&"modal").any(func(other: Node) -> bool: return other != self)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		queue_free()


func _open_food() -> void:
	queue_free()
	var panel := MenuPanel.new()
	panel.title = "Prowiant"
	panel.note = "Towarzysze sami sięgają po chleb i mięso, gdy zgłodnieją. Gulasz ugotujesz przy ognisku."
	panel.rows = func() -> Array: return CampMenu.food_rows(panel)
	talk.open_panel(panel)


func _refresh() -> void:
	_clear(_names)
	_clear(_body)
	if _roster.find(_chosen) == null:
		_chosen = "" if _roster.known.is_empty() else (_roster.chosen() + _roster.resting())[0].id
	for someone in _roster.chosen() + _roster.resting():
		var where: String = "w karczmie" if not _roster.team.has(someone.id) else ["czeka na misję", "w drodze", "w drużynie"][_roster.state]
		var button := _button("%s (%d)\n%s" % [someone.name, someone.progress.level, where], func() -> void:
			_chosen = someone.id
			_message = ""
			_refresh.call_deferred())
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override("font_size", 19)
		if someone.id == _chosen:
			button.add_theme_stylebox_override("normal", MenuPanel._box(Color(0.3, 0.12, 0.1), GOLD, 3, 10))
		_names.add_child(button)
	var chosen := _roster.find(_chosen)
	_show_hero(chosen)
	if chosen == null:
		var empty := _label("Nie masz jeszcze towarzyszy. Zwerbujesz ich u karczmarza w każdej karczmie, a na wyprawę przyjdą,"
				+ " gdy weźmiesz misję w gildii.", 22, PARCHMENT)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_body.add_child(empty)
		return
	_show_details(chosen)


func _show_hero(someone: Companion) -> void:
	if _hero:
		_hero.queue_free()
		_hero = null
	if someone == null:
		return
	_hero = Character.new()
	_hero.portrait = true
	_hero.load_on_ready = false
	_hero.scale = Vector2(0.85, 0.85)
	_hero.position = Vector2(125, 290)
	_stage.add_child(_hero)
	_hero.apply(someone.appearance())
	_hero.wear(Companion.GEAR[someone.progress.class_id])


func _show_details(someone: Companion) -> void:
	_body.add_child(_label(someone.name, 28, GOLD))
	var needed := Progress.xp_to_next(someone.progress.level)
	_body.add_child(_label("%s   Doświadczenie %d z %d   Sytość %d" % [someone.title(), someone.progress.xp, needed,
			int(someone.satiety)], 18, MUTED))
	var paths := HBoxContainer.new()
	paths.add_theme_constant_override("separation", 10)
	for option: Array in Companion.PATHS[someone.progress.class_id]:
		var button := _button(option[1], someone.choose_path.bind(option[0]))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if option[0] == someone.path:
			button.add_theme_stylebox_override("normal", MenuPanel._box(Color(0.3, 0.12, 0.1), GOLD, 3, 10))
		paths.add_child(button)
	_body.add_child(_label("Ścieżka rozwoju", 20, PARCHMENT))
	_body.add_child(paths)
	_body.add_child(_label(someone.path_info()[2], 17, MUTED))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	var free := _label("Punkty do rozdania: %d" % someone.points(), 20, PARCHMENT)
	free.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(free)
	line.add_child(_button("Rozdaje: automat" if someone.auto else "Rozdaję: ja", func() -> void: someone.set_auto(not someone.auto)))
	_body.add_child(line)
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 10)
	for key in Companion.ATTRIBUTES:
		var add := _button("%s %d%s" % [Companion.ATTRIBUTE_NAMES[key], someone.spent[key], "  +" if someone.points() > 0 else ""],
				someone.add_point.bind(key))
		add.disabled = someone.points() == 0
		add.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add.add_theme_font_size_override("font_size", 18)
		stats.add_child(add)
	_body.add_child(stats)
	var pack := HBoxContainer.new()
	pack.add_theme_constant_override("separation", 10)
	var name_ := _label("Plecak %d z %d. Dotknij rzeczy, żeby ją zabrać" % [someone.bag.size(), Companion.BAG_SIZE], 18, PARCHMENT)
	name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pack.add_child(name_)
	pack.add_child(_button("Zbiera łupy: tak" if someone.carries else "Zbiera łupy: nie", func() -> void:
		someone.carries = not someone.carries
		someone.changed.emit()))
	_body.add_child(pack)
	var grid := HBoxContainer.new()
	grid.add_theme_constant_override("separation", 6)
	for i in Companion.BAG_SIZE:
		var cell := ItemCell.new(64.0)
		grid.add_child(cell)
		cell.show_item(someone.bag[i] if i < someone.bag.size() else "")
		cell.pressed.connect(_take.bind(someone, i))
	_body.add_child(grid)
	if _message != "":
		_body.add_child(_label(_message, 18, GOLD))


## Rzecz z plecaka towarzysza wraca do gracza.
func _take(someone: Companion, index: int) -> void:
	if index >= someone.bag.size():
		return
	if Equipment.current().add(someone.bag[index]):
		someone.bag.remove_at(index)
		_message = ""
	else:
		_message = "Twój plecak jest pełny."
	someone.changed.emit()


func _clear(box: Container) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(110, 54)
	button.add_theme_font_size_override("font_size", 20)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		button.add_theme_stylebox_override(state, MenuPanel._box(Color(0.34, 0.1, 0.1) if state == "pressed" else Color(0.2, 0.07, 0.08),
				GOLD if state != "disabled" else Color(0.35, 0.3, 0.25), 2, 10))
	button.add_theme_color_override("font_color", PARCHMENT)
	button.pressed.connect(action)
	return button
