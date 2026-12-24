class_name DungeonHud
extends CanvasLayer
## Interfejs lochu: odkrywana mapka (dotknięcie ją powiększa), napis z poziomem i pasek życia bossa.

const GOLD := Color("c9a45c")
const DARK := Color(0.06, 0.04, 0.06, 0.82)
const PARCHMENT := Color("e8dcc0")
const RADIUS := 100.0
const SMALL_SCALE := 5.0
const BIG_SCALE := 11.0
## Tyle kroków wokół bohatera odsłania się na mapce.
const SIGHT := 8

var dungeon: Dungeon

var _map := Control.new()
var _big := Control.new()
var _boss_bar := Control.new()
var _boss: Monster
var _title := Label.new()
var _note := Label.new()
var _image: Image
var _picture: ImageTexture
var _last := Vector2i(-1, -1)
var _tween: Tween


func _ready() -> void:
	var run := DungeonRun.current()
	_image = run.explored.get(dungeon.level.depth)
	if _image == null:
		_image = Image.create_empty(dungeon.level.size, dungeon.level.size, false, Image.FORMAT_RGBA8)
		run.explored[dungeon.level.depth] = _image
	_picture = ImageTexture.create_from_image(_image)
	_add_vignette()
	_map.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_map.offset_left = -224.0
	_map.offset_top = 20.0
	_map.offset_right = -24.0
	_map.offset_bottom = 220.0
	_map.draw.connect(_draw_small)
	_map.gui_input.connect(_on_map_input)
	add_child(_map)
	_big.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_big.visible = false
	_big.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_big.draw.connect(_draw_big)
	add_child(_big)
	_boss_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss_bar.offset_left = -230.0
	_boss_bar.offset_right = 230.0
	_boss_bar.offset_top = 22.0
	_boss_bar.offset_bottom = 82.0
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar.visible = false
	_boss_bar.draw.connect(_draw_boss)
	add_child(_boss_bar)
	_prepare_label(_title, 130.0, 46, GOLD)
	_prepare_label(_note, 190.0, 24, PARCHMENT)
	var timer := Timer.new()
	timer.wait_time = 0.1
	timer.autostart = true
	timer.timeout.connect(_refresh)
	add_child(timer)
	_refresh()
	_greet()


func watch_boss(boss: Monster) -> void:
	_boss = boss


## Duży napis na środku, który po chwili znika.
func announce(title: String, note: String) -> void:
	_title.text = title
	_note.text = note
	if _tween:
		_tween.kill()
	_tween = create_tween()
	for label: Label in [_title, _note]:
		_tween.parallel().tween_property(label, "modulate:a", 1.0, 0.5)
	_tween.tween_interval(2.6)
	_tween.tween_property(_title, "modulate:a", 0.0, 0.8)
	_tween.parallel().tween_property(_note, "modulate:a", 0.0, 0.8)


func _greet() -> void:
	var run := DungeonRun.current()
	var depth := dungeon.level.depth
	var look: String = DungeonThemes.ALL[dungeon.level.theme]["title"]
	if DungeonLevel.is_rest(depth):
		announce("Poziom %d: strefa spokoju" % depth, "Ogień leczy rany. Jeśli zginiesz niżej, obudzisz się tutaj.")
	elif depth == DungeonLevel.LAST:
		announce("Komnata bossa", run.active["boss"])
	else:
		announce("Poziom %d z %d" % [depth, DungeonLevel.LAST], "%s, potwory na poziomie %d" % [look, run.monster_level()])


func _prepare_label(label: Label, top: float, font_size: int, color: Color) -> void:
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = top
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.modulate.a = 0.0
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 10)
	add_child(label)


func _add_vignette() -> void:
	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = Atmosphere.VIGNETTE
	var look := ShaderMaterial.new()
	look.shader = shader
	rect.material = look
	var layer_ := CanvasLayer.new()
	layer_.layer = 0
	layer_.add_child(rect)
	add_child(layer_)


func _hero() -> Vector2:
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	return WorldMap.cell_of(player.global_position) if player else Vector2.ZERO


func _refresh() -> void:
	var cell := Vector2i(_hero().floor())
	if cell != _last:
		_last = cell
		_reveal(cell)
	_map.queue_redraw()
	if _big.visible:
		_big.queue_redraw()
	var fighting := is_instance_valid(_boss) and _boss.fighter.is_alive() and (_boss.target != null or _boss.fighter.life < _boss.fighter.max_life)
	_boss_bar.visible = fighting
	if fighting:
		_boss_bar.queue_redraw()


## Odsłania okolicę: rozchodzi się po podłodze, więc nie zagląda za ściany.
func _reveal(from: Vector2i) -> void:
	var level := dungeon.level
	var steps := {from: 0}
	var queue: Array[Vector2i] = [from]
	var index := 0
	while index < queue.size():
		var cell := queue[index]
		index += 1
		for step in DungeonLevel.RING:
			var next := cell + step
			var kind := level.at(next)
			if next.x < 0 or next.y < 0 or next.x >= level.size or next.y >= level.size:
				continue
			if kind == DungeonLevel.VOID:
				_image.set_pixelv(next, Color("a58a5c"))
			elif not steps.has(next) and steps[cell] < SIGHT:
				steps[next] = steps[cell] + 1
				_image.set_pixelv(next, Color("4a4048") if kind == DungeonLevel.FLOOR else Color(DungeonThemes.ALL[level.theme]["liquid"][1], 1.0))
				queue.append(next)
	_picture.update(_image)


func _on_map_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_big.visible = not _big.visible
		_map.accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		_big.visible = not _big.visible


func _draw_small() -> void:
	var middle := _map.size / 2.0
	var hero := _hero()
	var to_screen := MapView._projection(SMALL_SCALE, hero, middle)
	var back := to_screen.affine_inverse()
	_map.draw_circle(middle, RADIUS, Color("0d0a11"))
	var points := PackedVector2Array()
	for i in 48:
		points.append(middle + Vector2.from_angle(TAU * i / 48.0) * RADIUS)
	# obraz mapki przycięty do koła
	var side := float(dungeon.level.size)
	var area := to_screen * PackedVector2Array([Vector2.ZERO, Vector2(side, 0), Vector2(side, side), Vector2(0, side)])
	for piece in Geometry2D.intersect_polygons(points, area):
		var uvs := PackedVector2Array()
		for point in piece:
			uvs.append(back * point / side)
		_map.draw_colored_polygon(piece, Color.WHITE, uvs, _picture)
	_draw_marks(_map, to_screen, 5.0, func(at: Vector2) -> bool: return at.distance_to(middle) < RADIUS - 6.0)
	_map.draw_arc(middle, RADIUS, 0, TAU, 64, GOLD, 5.0, true)
	_text(_map, middle + Vector2(0, RADIUS - 12), "%d / %d" % [dungeon.level.depth, DungeonLevel.LAST], 20, PARCHMENT)


## Duża, przejrzysta mapa rysowana nad grą, jak w klasycznych RPG akcji.
func _draw_big() -> void:
	var to_screen := MapView._projection(BIG_SCALE, _hero(), _big.size / 2.0)
	_big.draw_set_transform_matrix(to_screen)
	_big.draw_texture_rect(_picture, Rect2(Vector2.ZERO, Vector2.ONE * dungeon.level.size), false, Color(1, 1, 1, 0.5))
	_big.draw_set_transform_matrix(Transform2D.IDENTITY)
	_draw_marks(_big, to_screen, 9.0, func(_at: Vector2) -> bool: return true)


func _draw_marks(on: Control, to_screen: Transform2D, size: float, fits: Callable) -> void:
	var level := dungeon.level
	var marks := [[level.up, Color("8fc0ff")]]
	if level.depth != DungeonLevel.LAST:
		marks.append([level.down, Color("ff7a4a")])
	if DungeonLevel.is_rest(level.depth):
		marks.append([level.campfire, Color("ffb040")])
	for mark: Array in marks:
		var at := to_screen * (Vector2(mark[0]) + Vector2(1, 1))
		if _image.get_pixelv(mark[0]).a > 0.0 and fits.call(at):
			on.draw_circle(at, size + 2.0, Color.BLACK)
			on.draw_circle(at, size, mark[1])
	var here := to_screen * _hero()
	on.draw_circle(here, size + 2.0, Color.BLACK)
	on.draw_circle(here, size, Color("ffcf5a"))


func _draw_boss() -> void:
	var width := _boss_bar.size.x
	var bar := Rect2(0, 32, width, 20)
	_boss_bar.draw_rect(bar.grow(4), DARK)
	_boss_bar.draw_rect(Rect2(bar.position, Vector2(width * _boss.fighter.life / float(_boss.fighter.max_life), bar.size.y)), Color("a3161c"))
	_boss_bar.draw_rect(Rect2(bar.position, Vector2(width, 6)), Color(1, 1, 1, 0.12))
	_boss_bar.draw_rect(bar.grow(4), GOLD, false, 2.0)
	_text(_boss_bar, Vector2(width / 2.0, 20), "%s  •  %d" % [_boss.title, _boss.level], 22, Color("ffb09a"))


func _text(on: Control, at: Vector2, text: String, font_size: int, color: Color) -> void:
	var font := on.get_theme_default_font()
	var left := at - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x / 2.0, 0)
	on.draw_string_outline(font, left, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 8, Color.BLACK)
	on.draw_string(font, left, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
