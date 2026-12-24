extends CanvasLayer
## Interfejs w stylu mobilnego ARPG: portret z życiem, mapka i okrągłe przyciski.
## Życie i mana są na razie ozdobą, bo w grze nie ma jeszcze walki.

const GOLD := Color("c9a45c")
const DARK := Color(0.06, 0.04, 0.06, 0.82)
const PARCHMENT := Color("e8dcc0")
const BLOOD := Color("8f1d22")
const MANA := Color("24428a")

@onready var _player: Player = $"../Player"

var _dash: Button
var _title: Label
var _menu_buttons := 0


func _ready() -> void:
	_add_portrait()
	if has_node(^"../Town/Buildings"):
		_add_minimap()
	_fade_in()
	_dash = _round_button("Zryw", 150.0, Vector2(-190, -190))
	_dash.button_down.connect(func() -> void: _player.dash())
	var lantern := _round_button("Latarnia", 104.0, Vector2(-318, -130))
	lantern.pressed.connect(_toggle_lantern)
	var talk := TalkHud.new()
	talk.player = _player
	talk.button = _round_button("Rozmawiaj", 118.0, Vector2.ZERO)
	talk.button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_KEEP_SIZE, 20)
	add_child(talk)
	add_menu_button("Drużyna", func() -> void: TeamScreen.open(talk))
	if has_node(^"../World"):
		add_menu_button("Obóz", func() -> void: CampMenu.start(talk))
	var look: Button = $Wardrobe
	_style(look, 12)
	look.offset_left = -204.0
	look.offset_top = 252.0
	look.offset_right = -24.0
	look.offset_bottom = 316.0
	var gear: Button = $Gear
	_style(gear, 12)
	gear.pressed.connect(open_inventory)


func _process(_delta: float) -> void:
	_dash.modulate.a = 1.0 if _player.can_dash() else 0.45


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_I:
		open_inventory()


func open_inventory() -> void:
	for action: StringName in [&"move_left", &"move_right", &"move_up", &"move_down"]:
		Input.action_release(action)
	add_child(InventoryScreen.new())


## Przycisk w prawej kolumnie menu, na lewo od „Wygląd” i „Ekwipunek”.
func add_menu_button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 24)
	_style(button, 12)
	button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	button.offset_left = -364.0
	button.offset_right = -218.0
	button.offset_top = 252.0 + 76.0 * _menu_buttons
	button.offset_bottom = button.offset_top + 64.0
	button.pressed.connect(action)
	add_child(button)
	_menu_buttons += 1
	return button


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
	var panel := Control.new()
	panel.position = Vector2(24, 20)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.draw.connect(func() -> void:
		for bar: Array in [[18.0, 24.0, 260.0, BLOOD], [48.0, 16.0, 210.0, MANA]]:
			var rect := Rect2(70, bar[0], bar[2], bar[1])
			panel.draw_rect(rect.grow(3), DARK)
			panel.draw_rect(rect, bar[3])
			panel.draw_rect(Rect2(rect.position, Vector2(rect.size.x, rect.size.y * 0.35)), Color(1, 1, 1, 0.16))
			panel.draw_rect(rect.grow(3), GOLD, false, 2.0)
		panel.draw_circle(Vector2(48, 48), 48.0, DARK)
		panel.draw_arc(Vector2(48, 48), 48.0, 0, TAU, 48, GOLD, 5.0, true))
	add_child(panel)
	var clip := Control.new()
	clip.position = Vector2(8, 8)
	clip.size = Vector2(80, 80)
	clip.clip_contents = true
	panel.add_child(clip)
	var face := Character.new()
	face.portrait = true
	face.position = Vector2(40, 156)
	face.scale = Vector2(0.55, 0.55)
	clip.add_child(face)
	var title := Label.new()
	title.text = "Poziom 1  •  " + Travel.place
	title.position = Vector2(106, 72)
	title.add_theme_color_override("font_color", PARCHMENT)
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.add_theme_constant_override("outline_size", 6)
	title.add_theme_font_size_override("font_size", 20)
	panel.add_child(title)
	_title = title


func _add_minimap() -> void:
	var map := MapView.new()
	map.player = _player
	map.title = _title
	add_child(map)
