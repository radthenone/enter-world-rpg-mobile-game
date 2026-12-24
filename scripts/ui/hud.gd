extends CanvasLayer
## Interfejs w stylu mobilnego ARPG: portret z życiem, mapka, stały joystick i prostokąt skilli.
##
## Inne systemy dodają swoje pozycje do menu przez add_menu_button().

const GOLD := Color("c9a45c")
const DARK := Color(0.06, 0.04, 0.06, 0.82)
const PARCHMENT := Color("e8dcc0")
const BLOOD := Color("a3222a")
const MANA := Color("2c50a8")
const EXPERIENCE := Color("b08a2c")

@onready var _player: Player = $"../Player"

var _dash: PadButton
var _title: Label
var _portrait := Control.new()
var _boss_bar := Control.new()
var _boss: Monster
var _toast := Label.new()
var _toast_tween: Tween
var _hero_button: Button
## Elementy, które można przesuwać w ustawieniach.
var _movable := {}
## Dodatkowe pozycje menu: [nazwa, opis, działanie].
var _extra_menu := []
var _tick := 0.0


func _ready() -> void:
	_add_portrait()
	if has_node(^"../Town/Buildings"):
		_add_minimap()
	_fade_in()
	_add_pad()
	_hero_button = _side_button("Postać", 236.0, open_hero)
	_side_button("Ekwipunek", 302.0, open_inventory)
	_side_button("Menu", 368.0, open_menu)
	_add_boss_bar()
	_add_toast()
	var hero := _player.fighter.hero
	_player.fighter.changed.connect(_portrait.queue_redraw)
	hero.progress.leveled.connect(_on_leveled)
	hero.changed.connect(_show_points)
	_show_points()


func _process(delta: float) -> void:
	var part := _player.dash_cooldown_part()
	if part != _dash.cooldown:
		_dash.cooldown = part
		_dash.queue_redraw()
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.1
	_portrait.queue_redraw()   # mana rośnie cały czas
	var text := "Poziom %d  •  %s" % [_player.fighter.level, Travel.place]
	if _title.text != text:
		_title.text = text
	_boss = null
	for monster: Monster in get_tree().get_nodes_in_group(&"monsters"):
		if monster.boss and is_instance_valid(monster.target):
			_boss = monster
	_boss_bar.visible = _boss != null
	_boss_bar.queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_I: open_inventory()
			KEY_K: open_hero()
			KEY_SHIFT: _player.dash()


## Dodaje pozycję do menu, np. „Drużyna” albo „Obóz”.
func add_menu_button(text: String, action: Callable, about := "") -> void:
	_extra_menu.append([text, about, action])


func open_inventory() -> void:
	_open(InventoryScreen.new())


func open_hero() -> void:
	_open(HeroScreen.new())


func open_layout() -> void:
	var layout := PadLayout.new()
	layout.parts = _movable
	_open(layout)


func open_menu() -> void:
	var panel := MenuPanel.new()
	panel.title = "Menu"
	panel.rows = func() -> Array:
		var rows := []
		for item: Array in [["Postać i skille", "Statystyki, skille i umiejętności za punkty.", open_hero],
				["Ekwipunek", "Rzeczy na postaci i plecak.", open_inventory]] + _extra_menu + [
				["Układ przycisków", "Przesuń joystick, skille i pozostałe przyciski, zmień ich wielkość.", open_layout],
				["Wygląd i rola", "Kreator postaci. Każda rola ma własny poziom i ekwipunek.", _open_creator]]:
			# następne okno otwiera się dopiero, gdy menu zniknie i odda pauzę
			rows.append([item[0], item[1], "Otwórz", true, func() -> void:
				panel.tree_exited.connect(item[2], CONNECT_DEFERRED | CONNECT_ONE_SHOT)
				panel.close()])
		return rows
	_open(panel)


func _open(screen: CanvasLayer) -> void:
	for action: StringName in [&"move_left", &"move_right", &"move_up", &"move_down"]:
		Input.action_release(action)
	add_child(screen)


func _open_creator() -> void:
	if has_node(^"../World"):
		Travel.return_position = _player.position
	get_tree().change_scene_to_file(Travel.CREATOR)


func _add_pad() -> void:
	var skills := SkillPad.new()
	skills.fighter = _player.fighter
	_corner(skills, Vector2(-20, -20))
	_dash = PadButton.new(124.0)
	_dash.text = "Zryw"
	_dash.pressed.connect(func() -> void: _player.dash())
	var lantern := PadButton.new(104.0)
	lantern.text = "Latarnia"
	lantern.pressed.connect(_toggle_lantern)
	for item: Array in [[_dash, Vector2(-370, -264)], [lantern, Vector2(-256, -264)]]:
		(item[0] as PadButton).round_shape = true
		_corner(item[0], item[1])
	var talk := TalkHud.new()
	talk.player = _player
	talk.button = _round_button("Rozmawiaj", 118.0, Vector2.ZERO)
	talk.button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_KEEP_SIZE, 20)
	add_child(talk)
	add_menu_button("Drużyna", func() -> void: TeamScreen.open(talk), "Towarzysze, ich rozwój, plecaki i prowiant.")
	if has_node(^"../World"):
		add_menu_button("Obóz", func() -> void: CampMenu.start(talk), "Namiot i ognisko: jedzenie, sen i zapis gry w trasie.")
	_movable = {"Joystick": $Joystick, "Skille": skills, "Zryw": _dash, "Latarnia": lantern, "Rozmawiaj": talk.button}
	_fit_pad()
	# po obróceniu telefonu albo zmianie okna przyciski mają zostać na ekranie
	get_viewport().size_changed.connect(_fit_pad, CONNECT_DEFERRED)


func _fit_pad() -> void:
	PadLayout.apply(_movable)


## Przypina element do prawego dolnego rogu; at to odległość jego rogu od rogu ekranu.
func _corner(part: Control, at: Vector2) -> void:
	var side := part.size
	add_child(part)
	part.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	part.offset_left = at.x - side.x
	part.offset_top = at.y - side.y
	part.offset_right = at.x
	part.offset_bottom = at.y


func _side_button(text: String, top: float, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 25)
	_style(button, 12)
	button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	button.offset_left = -204.0
	button.offset_right = -24.0
	button.offset_top = top
	button.offset_bottom = top + 58.0
	button.pressed.connect(action)
	add_child(button)
	return button


func _show_points() -> void:
	var points := _player.fighter.hero.free_points()
	_hero_button.text = "Postać (+%d)" % points if points > 0 else "Postać"


func _on_leveled(level: int) -> void:
	_show_points()
	var text := "Poziom %d! Masz punkt umiejętności." % level
	var index := Classes.UNLOCKS.find(level)
	if index >= 0:
		text += "\nNowy skill: " + Skills.ALL[Classes.skills(_player.fighter.hero.progress.class_id)[index]]["name"]
	toast(text)


## Duży napis pośrodku, który sam znika.
func toast(text: String) -> void:
	_toast.text = text
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = _toast.create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.3)
	_toast_tween.tween_interval(3.0)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.8)


func _add_toast() -> void:
	_toast.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_toast.offset_top = 205.0
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.modulate.a = 0.0
	_toast.add_theme_font_size_override("font_size", 28)
	_toast.add_theme_color_override("font_color", Color("ffe2a0"))
	_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast.add_theme_constant_override("outline_size", 10)
	add_child(_toast)


func _add_boss_bar() -> void:
	_boss_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_boss_bar.offset_top = 24.0
	_boss_bar.offset_bottom = 84.0
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar.visible = false
	_boss_bar.draw.connect(func() -> void:
		if not is_instance_valid(_boss):
			return
		var rect := Rect2(_boss_bar.size.x / 2.0 - 190.0, 30, 380, 18)
		_bar(_boss_bar, rect, float(_boss.fighter.life) / _boss.fighter.max_life, BLOOD)
		_text_on(_boss_bar, Vector2(rect.get_center().x, 20), "%s  (poz. %d)" % [_boss.title, _boss.level], 22, GOLD))
	add_child(_boss_bar)


func _bar(on: Control, rect: Rect2, part: float, color: Color) -> void:
	on.draw_rect(rect.grow(3), DARK)
	var filled := Rect2(rect.position, Vector2(rect.size.x * clampf(part, 0.0, 1.0), rect.size.y))
	on.draw_rect(filled, color)
	on.draw_rect(Rect2(filled.position, Vector2(filled.size.x, filled.size.y * 0.35)), Color(1, 1, 1, 0.16))
	on.draw_rect(rect.grow(3), GOLD, false, 2.0)


func _text_on(on: Control, at: Vector2, text: String, font_size: int, color: Color) -> void:
	var font := on.get_theme_default_font()
	var left := at - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x / 2.0, 0)
	on.draw_string_outline(font, left, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color.BLACK)
	on.draw_string(font, left, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _toggle_lantern() -> void:
	var light := _player.get_node_or_null(^"HeroLight") as PointLight2D
	if light:
		var bright := light.texture_scale < 2.0
		light.texture_scale = 2.8 if bright else 1.6
		light.energy = 1.0 if bright else 0.75


func _style(button: Button, radius: int) -> void:
	for state: String in ["normal", "hover", "pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.28, 0.08, 0.08, 0.95) if state == "pressed" else DARK
		box.border_color = GOLD
		box.set_border_width_all(4)
		box.set_corner_radius_all(radius)
		box.shadow_color = Color(0, 0, 0, 0.6)
		box.shadow_size = 8
		button.add_theme_stylebox_override(state, box)
	for item: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(item, PARCHMENT)


func _round_button(text: String, size: float, from_corner: Vector2) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 26 if size > 120.0 else 19)
	_style(button, int(size / 2.0))
	button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	button.offset_left = from_corner.x
	button.offset_top = from_corner.y
	button.offset_right = from_corner.x + size
	button.offset_bottom = from_corner.y + size
	add_child(button)
	return button


func _fade_in() -> void:
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)
	var tween := black.create_tween()
	tween.tween_property(black, "color:a", 0.0, 0.5)
	tween.tween_callback(black.queue_free)


func _add_portrait() -> void:
	var panel := _portrait
	panel.position = Vector2(24, 20)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.draw.connect(func() -> void:
		var fighter := _player.fighter
		var progress := fighter.hero.progress
		_bar(panel, Rect2(70, 14, 260, 22), float(fighter.life) / fighter.max_life, BLOOD)
		_bar(panel, Rect2(70, 42, 220, 15), fighter.mana / maxf(1.0, fighter.max_mana), MANA)
		_bar(panel, Rect2(70, 63, 180, 6), float(progress.xp) / Progress.xp_to_next(progress.level), EXPERIENCE)
		_text_on(panel, Vector2(214, 32), "%d / %d" % [fighter.life, fighter.max_life], 18, PARCHMENT)
		_text_on(panel, Vector2(196, 55), "%d / %d" % [int(fighter.mana), fighter.max_mana], 14, PARCHMENT)
		panel.draw_circle(Vector2(48, 48), 48.0, DARK)
		panel.draw_arc(Vector2(48, 48), 48.0, 0, TAU, 48, GOLD, 5.0, true))
	add_child(panel)
	var clip := Control.new()
	clip.position = Vector2(8, 8)
	clip.size = Vector2(80, 80)
	clip.clip_contents = true
	panel.add_child(clip)
	clip.add_child(_face())
	var title := Label.new()
	title.position = Vector2(106, 74)
	title.add_theme_color_override("font_color", PARCHMENT)
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.add_theme_constant_override("outline_size", 6)
	title.add_theme_font_size_override("font_size", 20)
	panel.add_child(title)
	_title = title


func _face() -> CanvasItem:
	if Travel.is_3d():
		# load, bo wersja 2D nie ma skryptów 3D
		var view: Control = (load("res://scripts/view3d/doll_view.gd") as GDScript).new(true)
		view.set(&"only_head", true)
		view.size = Vector2(80, 80)
		view.set(&"frame", [1.55, 0.44, 3.0])
		view.call(&"apply", CharacterAppearance.load_saved())
		return view
	var face := Character.new()
	face.portrait = true
	face.position = Vector2(40, 156)
	face.scale = Vector2(0.55, 0.55)
	return face


func _add_minimap() -> void:
	var map := MapView.new()
	map.player = _player
	add_child(map)
