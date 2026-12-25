class_name BoardScreen
extends CanvasLayer
## Tablica zleceń na cały ekran: przypięte kartki do przebierania, filtr kategorii i powiększona kartka z przyciskiem.
## Gra stoi, dopóki tablica jest otwarta.

const COLUMNS := 5
const CARD := Vector2(214, 196)
const FRAME := 26.0
const HEADER := 84.0
const ALL := -1
const HAND := -2

var town := ""

var _state := Adventure.current()
var _tab := ALL
var _tabs := HBoxContainer.new()
var _scroll := ScrollContainer.new()
var _grid := GridContainer.new()
var _empty := Label.new()
var _hand := Label.new()
## Powiększona kartka; null, gdy żadna nie jest otwarta.
var _open: Control


static func open(hud: TalkHud) -> void:
	var screen := BoardScreen.new()
	screen.town = Travel.town
	hud.open_panel(screen)


func _ready() -> void:
	layer = 10
	process_mode = PROCESS_MODE_ALWAYS
	add_to_group(&"modal")
	get_tree().paused = true
	var wood := Control.new()
	wood.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wood.draw.connect(_draw_wood.bind(wood))
	add_child(wood)

	var top := HBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = FRAME + 14.0
	top.offset_right = -FRAME - 14.0
	top.offset_top = 14.0
	top.offset_bottom = HEADER - 8.0
	top.add_theme_constant_override("separation", 14)
	add_child(top)
	var title := _label("Tablica zleceń", 28, MenuPanel.GOLD)
	top.add_child(title)
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	_tabs.add_theme_constant_override("separation", 5)
	top.add_child(_tabs)
	var leave := _button("Zamknij", 20)
	leave.pressed.connect(close)
	top.add_child(leave)

	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scroll.offset_left = FRAME
	_scroll.offset_right = -FRAME
	_scroll.offset_top = HEADER + 6.0
	_scroll.offset_bottom = -FRAME - 26.0
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_grid.columns = COLUMNS
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 0)
	_grid.add_theme_constant_override("v_separation", 14)
	_scroll.add_child(_grid)

	_style(_empty, 24, MenuPanel.PARCHMENT)
	_empty.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_empty.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_empty)
	_style(_hand, 18, MenuPanel.PARCHMENT)
	_hand.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hand.offset_top = -46.0
	_hand.offset_bottom = -20.0
	_hand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_hand)
	_refresh()


func _exit_tree() -> void:
	# następne okno mogło się już otworzyć i trzymać pauzę
	get_tree().paused = get_tree().get_nodes_in_group(&"modal").any(func(other: Node) -> bool: return other != self)


func close() -> void:
	queue_free()


## Wstecz najpierw odkłada powiększoną kartkę, a dopiero potem zamyka tablicę.
func _back() -> void:
	if _open:
		_put_down()
	else:
		close()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()


func _refresh() -> void:
	var notices := NoticeBoard.notices(town)
	# najpierw to, co gracz może wziąć, od najwyższej kategorii; za trudne na końcu
	var mine := Missions.my_grade()
	notices.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ranks := [a, b].map(func(job: Dictionary) -> int: return int(job["grade"]) if job["grade"] <= mine else -int(job["grade"]))
		return ranks[0] > ranks[1] if ranks[0] != ranks[1] else String(a["id"]) < String(b["id"]))
	_clear(_tabs)
	_add_tab("Wszystkie", ALL, notices.size())
	for grade in Missions.GRADES.size():
		_add_tab(Missions.GRADES[grade], grade, notices.filter(func(job: Dictionary) -> bool: return job["grade"] == grade).size())
	_add_tab("Moje %d/%d" % [_state.jobs.size(), Adventure.MAX_JOBS], HAND, 1)
	_clear(_grid)
	var shown: Array = _state.jobs if _tab == HAND else notices.filter(func(job: Dictionary) -> bool: return _tab == ALL or job["grade"] == _tab)
	for job: Dictionary in shown:
		var slot := Control.new()
		slot.custom_minimum_size = CARD + Vector2(0, 10)
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.mouse_filter = Control.MOUSE_FILTER_PASS
		var card := NoticeCard.make(job)
		card.size = CARD
		card.pivot_offset = Vector2(CARD.x * 0.5, 14)
		card.rotation = deg_to_rad(absi(hash(job["id"])) % 9 - 4) * 0.6
		card.dimmed = job["grade"] > mine
		var place := func() -> void: card.position = Vector2((slot.size.x - CARD.x) * 0.5, 8 + absi(hash(job["id"] + "y")) % 7)
		slot.resized.connect(place)
		place.call()
		# przeciągnięcie listy palcem nie ma otwierać kartki
		var from := [0]
		card.button_down.connect(func() -> void: from[0] = _scroll.scroll_vertical)
		card.pressed.connect(func() -> void:
			if absi(_scroll.scroll_vertical - from[0]) < 10:
				_pick_up(job))
		slot.add_child(card)
		_grid.add_child(slot)
	# w niepełnym rzędzie kartki zostają w swoich kolumnach
	for i in maxi(COLUMNS - shown.size(), 0):
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_grid.add_child(gap)
	_empty.visible = shown.is_empty()
	_empty.text = "Nie masz jeszcze żadnej kartki.\nWybierz ogłoszenie i weź je do okienka." if _tab == HAND else "W tej kategorii nic teraz nie wisi.\nZajrzyj później."
	_hand.text = "Twoja kategoria: %s.  Zlecenia: %d z %d.  Co kilka chwil dochodzą nowe ogłoszenia." % [Missions.GRADES[mine], _state.jobs.size(), Adventure.MAX_JOBS]


func _add_tab(text: String, tab: int, count: int) -> void:
	var button := _button(text, 20)
	button.custom_minimum_size = Vector2(56 if tab >= 0 else 0, 56)
	button.disabled = count == 0
	var color: Color = Missions.GRADE_COLORS[tab] if tab >= 0 else Color(0.2, 0.07, 0.08)
	for look: String in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(look, MenuPanel._box(color.darkened(0.15 if tab == _tab else 0.55), MenuPanel.GOLD if tab == _tab else MenuPanel.GOLD.darkened(0.45), 3 if tab == _tab else 1, 8))
	button.pressed.connect(func() -> void:
		_tab = tab
		_scroll.scroll_vertical = 0
		_refresh())
	_tabs.add_child(button)


## Powiększona kartka na środku ekranu.
func _pick_up(job: Dictionary) -> void:
	_put_down()
	_open = Control.new()
	_open.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_open)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.01, 0.01, 0.66)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			_put_down())
	_open.add_child(shade)
	var sheet := NoticeCard.make(job, true)
	sheet.size = Vector2(640, 560)
	sheet.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	_open.add_child(sheet)
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 16)
	line.position = Vector2(30, 482)
	line.size = Vector2(580, 60)
	sheet.add_child(line)
	var away := _button("Odłóż", 22)
	away.pressed.connect(_put_down)
	line.add_child(away)
	var mine := _state.jobs.any(func(other: Dictionary) -> bool: return other["id"] == job["id"])
	var act := _button("", 22)
	act.custom_minimum_size.x = 250
	line.add_child(act)
	if mine:
		act.text = "Oddaj na tablicę"
		act.pressed.connect(func() -> void:
			_state.drop(job)
			_put_down()
			_refresh())
	elif job["grade"] > Missions.my_grade():
		act.text = "Od %d poziomu" % Missions.GRADE_LEVELS[job["grade"]]
		act.disabled = true
	elif _state.jobs.size() >= Adventure.MAX_JOBS:
		act.text = "Masz już %d zlecenia" % Adventure.MAX_JOBS
		act.disabled = true
	else:
		act.text = "Weź kartkę"
		act.pressed.connect(func() -> void:
			_state.take(job)
			_put_down()
			_refresh()
			_hand.text = "Kartka w ręku (%d z %d). Zgłoś ją teraz w okienku." % [_state.jobs.size(), Adventure.MAX_JOBS])


func _put_down() -> void:
	if _open:
		_open.queue_free()
		_open = null


func _clear(box: Node) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


## Deski, słoje i rama.
func _draw_wood(on: Control) -> void:
	var area := on.size
	on.draw_rect(Rect2(Vector2.ZERO, area), Color("3a2417"))
	var random := RandomNumberGenerator.new()
	random.seed = hash(town)
	var y := 0.0
	while y < area.y:
		var tall := random.randf_range(64, 92)
		var tone := Color("5a3a24").lerp(Color("6e4a2e"), random.randf())
		on.draw_rect(Rect2(0, y, area.x, tall - 3), tone)
		on.draw_rect(Rect2(0, y, area.x, 2), tone.lightened(0.12))
		for i in 7:
			var grain := PackedVector2Array()
			var base := y + random.randf_range(6, tall - 8)
			var start := random.randf_range(-100, area.x)
			var bend := random.randf_range(0.004, 0.012)
			for x in range(0, random.randi_range(200, 620), 24):
				grain.append(Vector2(start + x, base + sin(x * bend + i) * 3.0))
			on.draw_polyline(grain, Color(tone.darkened(0.28), 0.55), 1.5, true)
		y += tall
	var dark := Color("26160d")
	var edge := Color("4a2f1c")
	for bar: Rect2 in [Rect2(0, 0, area.x, HEADER), Rect2(0, area.y - FRAME - 24.0, area.x, FRAME + 24.0), Rect2(0, 0, FRAME, area.y), Rect2(area.x - FRAME, 0, FRAME, area.y)]:
		on.draw_rect(bar, dark)
		on.draw_rect(bar.grow(-4), edge.darkened(0.25))
	on.draw_rect(Rect2(FRAME, HEADER, area.x - FRAME * 2.0, area.y - HEADER - FRAME - 24.0), Color(MenuPanel.GOLD, 0.7), false, 2.0)


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	_style(label, size, color)
	return label


func _style(label: Label, size: int, color: Color) -> void:
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _button(text: String, size: int) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(110, 56)
	button.add_theme_font_size_override("font_size", size)
	for look: String in ["normal", "hover", "pressed", "disabled"]:
		var back := Color(0.34, 0.1, 0.1) if look == "pressed" else Color(0.2, 0.07, 0.08)
		button.add_theme_stylebox_override(look, MenuPanel._box(back if look != "disabled" else Color(0.1, 0.08, 0.08),
				MenuPanel.GOLD if look != "disabled" else Color(0.35, 0.3, 0.25), 2, 10))
	button.add_theme_color_override("font_color", MenuPanel.PARCHMENT)
	button.add_theme_color_override("font_disabled_color", Color(0.5, 0.45, 0.4))
	return button
