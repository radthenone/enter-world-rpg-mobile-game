extends Node2D
## Scena gry w 3D. Ruch, walka, potwory i interfejs to te same węzły 2D co w głównej grze, ale zamiast
## obrazków widać kukiełki i świat 3D. Kamera 3D ma ten sam rzut, więc paski życia i liczby obrażeń
## rysowane w 2D trafiają dokładnie nad głowy.

const Iso := preload("iso.gd")
const TownView := preload("town_view.gd")
const Spells := preload("spells.gd")
const FxBridge := preload("fx_bridge.gd")
const HeroPuppet := preload("hero_puppet.gd")
const MonsterPuppet := preload("monster_puppet.gd")
const ShotPuppet := preload("shot_puppet.gd")
const LootPuppet := preload("loot_puppet.gd")
const Camps := preload("camps.gd")
const Nav := preload("nav.gd")
const PLAYER := preload("res://scenes/player.tscn")
const HUD := preload("res://scenes/hud.tscn")

const YAW := PI / 4.0
const PITCH := PI / 6.0
## Zbliżenie jak w wersji 2D: na dworze i we wnętrzach.
const ZOOM := 1.7
const ZOOM_INSIDE := 2.0
## Środek kadru nad stopami bohatera, w metrach (28 pikseli świata w 2D).
const AIM := 0.74
## Przy rzucie równoległym odległość nie zmienia obrazu, musi tylko objąć budynki.
const DISTANCE := 40.0
const START := Vector2(1.2, -6.6)

var player: Player

var _town := TownView.new()
var _view := Node3D.new()
var _spells := Spells.new()
var _camera := Camera3D.new()
var _hero: HeroPuppet
var _hud: CanvasLayer
var _look := Vector3.ZERO
var _toward := Vector3(sin(YAW) * cos(PITCH), sin(PITCH), cos(YAW) * cos(PITCH))
var _open := 0.0
var _place := ""
var _pinch := 1.0
var _touches := {}
## Światło z przycisku „Latarnia”: interfejs zmienia ten węzeł, a widok 3D odczytuje jego zasięg.
var _lantern := PointLight2D.new()


func _enter_tree() -> void:
	# kukiełki same wygładzają ruch między krokami fizyki
	get_tree().physics_interpolation = false


func _exit_tree() -> void:
	get_tree().physics_interpolation = true
	get_viewport().canvas_transform = Transform2D.IDENTITY


func _ready() -> void:
	Travel.place = "Popielny Rynek"
	Travel.town = "Popielny Rynek"
	Travel.return_position = Vector2.INF
	get_viewport().msaa_3d = Viewport.MSAA_2X
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	_view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_view)
	_view.add_child(_town)
	_spells.toward = _toward
	_view.add_child(_spells)
	for i in 2:
		var bridge := FxBridge.new()
		bridge.name = "Fx%d" % i
		bridge.spells = _spells
		add_child(bridge)
	_build_walls()
	child_entered_tree.connect(_on_unit)
	player = PLAYER.instantiate()
	player.name = "Player"
	player.position = Iso.town(START.x, START.y)
	(player.get_node(^"Camera") as Camera2D).enabled = false
	_lantern.name = "HeroLight"
	_lantern.enabled = false
	_lantern.texture_scale = 1.6
	player.add_child(_lantern)
	add_child(player)
	(player.get_node(^"Visual") as Node2D).visible = false
	_hero = HeroPuppet.new(player)
	_view.add_child(_hero)
	_build_camera()
	_hud = HUD.instantiate()
	add_child(_hud)
	add_child(Nav.new(_town.data.cols))
	var camps := Camps.new()
	camps.player = player
	camps.units = self
	add_child(camps)
	_spells.warm_up(player.position)


func _build_camera() -> void:
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.near = 8.0
	_camera.far = 90.0
	_view.add_child(_camera)
	_camera.make_current()
	_look = Iso.ground(player.position)
	# lekkie przyciemnienie brzegów, pod interfejsem
	var layer := CanvasLayer.new()
	layer.layer = -1
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = "shader_type canvas_item; void fragment() { vec2 p = UV * 2.0 - 1.0; COLOR = vec4(0.01, 0.01, 0.03, smoothstep(0.55, 1.75, dot(p, p)) * 0.8); }"
	shade.material = m
	layer.add_child(shade)
	add_child(layer)


func _build_walls() -> void:
	var walls := StaticBody2D.new()
	walls.collision_layer = Combat.WALLS
	add_child(walls)
	for c: Dictionary in _town.data.cols:
		var corners := PackedVector2Array()
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var p := (corner * Vector2(c.size[0], c.size[1]) / 2.0).rotated(c.rz) + Vector2(c.at[0], c.at[1])
			corners.append(Iso.town(p.x, p.y))
		var shape := CollisionShape2D.new()
		shape.shape = ConvexPolygonShape2D.new()
		(shape.shape as ConvexPolygonShape2D).points = corners
		walls.add_child(shape)


## Każdy potwór, pocisk i łup dostaje swoją kukiełkę.
func _on_unit(node: Node) -> void:
	var puppet: Node3D
	if node is Monster:
		puppet = MonsterPuppet.new(node)
	elif node is Projectile:
		# miejsce startu jest ustawiane tuż po dodaniu
		_add_shot.call_deferred(node)
	elif node is LootPiece:
		puppet = LootPuppet.new(node)
	if puppet:
		_view.add_child(puppet)


func _add_shot(shot: Node) -> void:
	if is_instance_valid(shot) and not shot.is_queued_for_deletion():
		_view.add_child(ShotPuppet.new(shot, _spells))


func _process(delta: float) -> void:
	var p := Vector2(_hero.position.x, -_hero.position.z)
	var inn: Array = _town.data.inn
	var inside: bool = p.x > inn[0] and p.x < inn[1] and p.y > inn[2] + 0.25 and p.y < inn[3]
	_open = move_toward(_open, 1.0 if inside else 0.0, delta * 2.2)
	var smooth := smoothstep(0.0, 1.0, _open)
	var at_door: bool = p.x > inn[0] and p.x < inn[1] and p.y < inn[3]
	_hero.floor_height = 0.1 * smoothstep(0.0, 1.0, clampf((p.y - inn[2] + 0.9) / 0.6, 0.0, 1.0)) if at_door else 0.0
	player.fighter.untouchable = inside
	_name_place(p, inside)
	var bright := _lantern.texture_scale > 2.0
	_hero.lamp.light_energy = lerpf(_hero.lamp.light_energy, 2.2 if bright else 1.0, 1.0 - exp(-6.0 * delta))
	_hero.lamp.omni_range = lerpf(_hero.lamp.omni_range, 9.0 if bright else 5.5, 1.0 - exp(-6.0 * delta))
	var flat := Vector3(_hero.position.x, 0.0, _hero.position.z)
	_look = _look.lerp(flat, 1.0 - exp(-12.0 * delta))
	var zoom := lerpf(ZOOM, ZOOM_INSIDE, smooth) * _pinch
	var screen := get_viewport().get_visible_rect().size
	_camera.size = screen.y / zoom / Iso.PIXELS
	var aim := _look + Vector3.UP * AIM
	_camera.position = aim + _toward * DISTANCE
	_camera.look_at(aim)
	# rysunki 2D (paski życia, liczby) dostają dokładnie ten sam kadr
	get_viewport().canvas_transform = Transform2D(0.0, Vector2.ONE * zoom, 0.0, screen / 2.0 - Iso.screen(aim) * zoom)
	RenderingServer.global_shader_parameter_set(&"hero_pos", _hero.position)
	RenderingServer.global_shader_parameter_set(&"cam_pos", _camera.position)
	RenderingServer.global_shader_parameter_set(&"inn_open", smooth)


func _name_place(p: Vector2, inside: bool) -> void:
	var here := "Popielny Rynek"
	if inside:
		here = "Karczma „Pod Złotym Kuflem”"
	elif p.x > 9.0 and p.y < -4.0 and p.y > -22.0:
		here = "Stary cmentarz"
	elif p.y < -16.0:
		here = "Las za bramą"
	if here != _place:
		_place = here
		Travel.place = here
		_hud.call(&"toast", here)


## Dwa palce poza przyciskami albo kółko myszy zmieniają zbliżenie.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
	elif event is InputEventScreenDrag and _touches.has(event.index):
		if _touches.size() == 2:
			var other: Vector2 = _touches[_touches.keys().filter(func(id: int) -> bool: return id != event.index)[0]]
			var before := (_touches[event.index] as Vector2).distance_to(other)
			_zoom_by(event.position.distance_to(other) / maxf(before, 1.0))
		_touches[event.index] = event.position
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_by(1.08)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_by(1.0 / 1.08)


func _zoom_by(factor: float) -> void:
	_pinch = clampf(_pinch * factor, 0.75, 1.8)
