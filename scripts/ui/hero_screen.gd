class_name HeroScreen
extends CanvasLayer
## Karta postaci: poziom i statystyki, osiem skilli z poziomami odblokowania i umiejętności za punkty.
## Dotknięcie dwóch skilli po kolei zamienia je miejscami na padzie.

const GOLD := Color("c9a45c")
const PARCHMENT := Color("e8dcc0")
const MUTED := Color("9a8b72")

var _hero := Hero.current()
var _chosen := -1
var _left := VBoxContainer.new()
var _skills := VBoxContainer.new()
var _abilities := VBoxContainer.new()


func _ready() -> void:
	layer = 10
	process_mode = PROCESS_MODE_ALWAYS
	get_tree().paused = true
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.02, 0.03, 0.88)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 14)
	center.add_child(columns)
	for item: Array in [[_left, 300.0], [_skills, 460.0], [_abilities, 420.0]]:
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(item[1], 672)
		panel.add_theme_stylebox_override("panel", MenuPanel._box(Color(0.075, 0.05, 0.07, 0.97), Color("7a6238"), 3, 14))
		(item[0] as VBoxContainer).add_theme_constant_override("separation", 6)
		panel.add_child(item[0])
		columns.add_child(panel)
	_hero.changed.connect(_refresh)
	_refresh()


func _exit_tree() -> void:
	get_tree().paused = false


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		queue_free()


func _refresh() -> void:
	for column: VBoxContainer in [_left, _skills, _abilities]:
		for child in column.get_children():
			column.remove_child(child)
			child.queue_free()
	_fill_left()
	_fill_skills()
	_fill_abilities()


func _fill_left() -> void:
	var progress := _hero.progress
	var data: Dictionary = Classes.ALL[progress.class_id]
	_left.add_child(_label(data["name"], 34, GOLD))
	_left.add_child(_label("Poziom %d" % progress.level, 26, PARCHMENT))
	var bar := ProgressBar.new()
	bar.max_value = Progress.xp_to_next(progress.level)
	bar.value = progress.xp
	bar.show_percentage = false
	bar.custom_minimum_size.y = 16
	bar.add_theme_stylebox_override("background", MenuPanel._box(Color(0.04, 0.03, 0.04), Color("5a4630"), 2, 0))
	bar.add_theme_stylebox_override("fill", MenuPanel._box(Color("b08a2c"), Color("5a4630"), 2, 0))
	_left.add_child(bar)
	_left.add_child(_label("Doświadczenie %d / %d" % [progress.xp, Progress.xp_to_next(progress.level)], 17, MUTED))
	var stats := _hero.stats()
	for item: Array in [["Życie", "life"], ["Mana", "mana"], ["Obrażenia", "damage"], ["Pancerz", "armor"]]:
		var row := HBoxContainer.new()
		var name_ := _label(item[0], 23, PARCHMENT)
		name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_)
		row.add_child(_label(str(stats[item[1]]), 23, GOLD))
		_left.add_child(row)
	var about := _label(data["about"], 19, MUTED)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_left.add_child(about)
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_left.add_child(space)
	var close := _button("Zamknij", true)
	close.custom_minimum_size.y = 64
	close.pressed.connect(queue_free)
	_left.add_child(close)


func _fill_skills() -> void:
	_skills.add_child(_label("Skille", 28, GOLD))
	_skills.add_child(_label("Dotknij dwóch, żeby zamienić je na padzie.", 17, MUTED))
	for i in 8:
		var id := _hero.slots[i]
		var skill: Dictionary = Skills.ALL[id]
		var open := _hero.is_unlocked(id)
		var row := _button("", true)
		row.custom_minimum_size.y = 68
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if i == _chosen:
			row.add_theme_stylebox_override("normal", MenuPanel._box(Color(0.34, 0.16, 0.08), Color("ffe2a0"), 3, 4))
		row.pressed.connect(_on_skill.bind(i))
		var line := HBoxContainer.new()
		line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_theme_constant_override("separation", 10)
		row.add_child(line)
		var icon := TextureRect.new()
		icon.texture = Skills.icon(id)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(56, 56)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.modulate = Color.WHITE if open else Color(0.4, 0.4, 0.42)
		line.add_child(icon)
		var texts := VBoxContainer.new()
		texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
		texts.alignment = BoxContainer.ALIGNMENT_CENTER
		texts.add_theme_constant_override("separation", -3)
		line.add_child(texts)
		var facts := "od poziomu %d" % Classes.UNLOCKS[Classes.skills(_hero.progress.class_id).find(id)]
		if open:
			facts = "co %s s" % String.num(skill["cooldown"], 1)
			if skill.get("mana", 0) > 0:
				facts = "%d many, %s" % [skill["mana"], facts]
		texts.add_child(_label("%d. %s  (%s)" % [i + 1, skill["name"], facts], 18, PARCHMENT if open else MUTED))
		texts.add_child(_label(skill["about"], 16, MUTED))
		_skills.add_child(row)


func _on_skill(index: int) -> void:
	if _chosen < 0:
		_chosen = index
		_refresh()
		return
	var other := _chosen
	_chosen = -1
	if other == index:
		_refresh()
	else:
		_hero.swap_slots(other, index)


func _fill_abilities() -> void:
	var points := _hero.free_points()
	_abilities.add_child(_label("Umiejętności", 28, GOLD))
	_abilities.add_child(_label("Wolne punkty: %d (jeden za każdy poziom)" % points, 17, PARCHMENT if points > 0 else MUTED))
	for id: String in Hero.ABILITIES:
		var data: Dictionary = Hero.ABILITIES[id]
		var row := HBoxContainer.new()
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 10)
		var texts := VBoxContainer.new()
		texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		texts.alignment = BoxContainer.ALIGNMENT_CENTER
		texts.add_theme_constant_override("separation", -3)
		var rank := _hero.rank(id)
		texts.add_child(_label("%s  %d/%d" % [data["name"], rank, data["max"]], 20, GOLD if rank > 0 else PARCHMENT))
		var about := _label(data["about"], 16, MUTED)
		about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texts.add_child(about)
		row.add_child(texts)
		var plus := _button("+", points > 0 and rank < int(data["max"]))
		plus.custom_minimum_size = Vector2(64, 60)
		plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		plus.pressed.connect(_hero.learn.bind(id))
		row.add_child(plus)
		_abilities.add_child(row)


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _button(text: String, active: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.disabled = not active
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 26)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var fill := Color(0.34, 0.1, 0.1) if state == "pressed" else Color(0.15, 0.09, 0.1)
		button.add_theme_stylebox_override(state, MenuPanel._box(fill if state != "disabled" else Color(0.09, 0.07, 0.08),
				Color("7a6238") if state != "disabled" else Color(0.25, 0.21, 0.18), 2, 4))
	button.add_theme_color_override("font_color", PARCHMENT)
	button.add_theme_color_override("font_disabled_color", Color(0.4, 0.36, 0.32))
	return button
