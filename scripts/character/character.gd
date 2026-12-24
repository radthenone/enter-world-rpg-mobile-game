class_name Character
extends Node2D
## Wygląd postaci z warstw: ciało, strój, włosy i założone przedmioty. Punkt (0,0) jest między stopami.
##
## Ruch i kolizje należą do rodzica, który co klatkę woła set_motion(velocity).

const ART := "res://assets/characters/"
const SHADER := preload("character.gdshader")
const DIRECTIONS := 8
const IDLE_FRAMES := 4
const WALK_FRAMES := 12
const IDLE_FPS := 4.0
## Tyle pikseli świata przechodzi postać w jednym cyklu kroku.
const PIXELS_PER_CYCLE := 100.0
const LINEN := Color("efe2c8")
const LEATHER := Color("6e4a34")
## Środek klatki leży tyle pikseli świata nad stopami.
const CENTER_HEIGHT := 46.0
## Wielkość w świecie względem budynków: arkusz ma ok. 100 px wzrostu, a drzwi domu ok. 90 px.
const WORLD_SCALE := 0.64
## Kolejność rysowania od spodu. Puste miejsce to włosy.
const GEAR_ORDER: Array[String] = ["boots", "chest", "amulet", "belt", "gloves", "cloak", "", "helm"]
## Kierunki, w których ręka z przedmiotem jest po drugiej stronie ciała.
const FAR_SIDE := {"weapon": [1, 2, 3, 4], "shield": [4, 5, 6, 7]}

## Duża wersja do kreatora: bez animacji i cienia, w skali 5x.
@export var portrait := false
## Czy w _ready wczytać zapisany wygląd i ekwipunek gracza.
@export var load_on_ready := true

## 0 patrzy w dół ekranu, kolejne kierunki idą zgodnie z ruchem wskazówek zegara.
var direction := 0:
	set(value):
		direction = posmod(value, DIRECTIONS)
		_sort_gear()
		_update_frame()

## Siedząca poza z osobnych arkuszy (tools/blender/poses.py). Broń i tarcza są wtedy odłożone.
var seated := false:
	set(value):
		if value != seated:
			seated = value
			_swap_sheets()

var _walking := false
var _speed := 0.0
var _phase := 0.0
var _body := Sprite2D.new()
var _outfit := Sprite2D.new()
var _hair := Sprite2D.new()
var _has_hair := true
var _helm := ""
var _worn := {}
## Miejsce na postaci -> warstwa założonego przedmiotu.
var _gear := {}
var _blow_left := 0.0
var _blow_time := 1.0
var _blow_aim := Vector2.DOWN


func _ready() -> void:
	for sprite: Sprite2D in [_body, _outfit, _hair]:
		_add_layer(sprite)
	if not portrait:
		scale = Vector2(WORLD_SCALE, WORLD_SCALE)
		# mała postać z dużego arkusza: bez mipmap migotałaby w ruchu
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	apply(CharacterAppearance.load_saved() if load_on_ready else CharacterAppearance.new())
	if load_on_ready:
		Equipment.current().changed.connect(_wear_current)
		_wear_current()
	set_process(not portrait)
	_update_frame()


## W 3D postać pokazuje Doll, a paczka 3D nie ma arkuszy 2D.
func _only_logic() -> bool:
	return not portrait and Travel.is_3d()


func apply(appearance: CharacterAppearance) -> void:
	if _only_logic():
		return
	var v := appearance.values
	var skin: Color = CharacterAppearance.SKIN_COLORS[v["skin"]]
	var hair_color: Color = CharacterAppearance.HAIR_COLORS[CharacterAppearance.FLAT_HAIR_COLOR.get(v["hair_color"], v["hair_color"])]
	var hair: String = CharacterAppearance.HAIR_STYLES[v["hair"]]
	hair = CharacterAppearance.FLAT_HAIR.get(hair, hair)
	_dress(_body, "body", skin, skin, LINEN)
	_dress(_outfit, "outfit_" + CharacterAppearance.OUTFITS[v["outfit"]],
			CharacterAppearance.PRIMARY_COLORS[v["primary"]],
			CharacterAppearance.SECONDARY_COLORS[v["secondary"]], LEATHER)
	_has_hair = hair != "none"
	_show_hair()
	if _has_hair:
		_dress(_hair, "hair_" + hair, hair_color, hair_color, hair_color)


## Pokazuje założone przedmioty: miejsce na postaci -> id przedmiotu.
func wear(worn: Dictionary) -> void:
	if _only_logic():
		return
	_worn = worn
	for slot: String in _gear.keys():
		if not worn.has(slot):
			(_gear[slot] as Sprite2D).queue_free()
			_gear.erase(slot)
	var kind := _sheet_kind().trim_suffix("/")
	for slot: String in worn:
		var model: String = Items.data(worn[slot])["model"]
		var path := Items.ART + kind + "/" + model + ".png"
		if not ResourceLoader.exists(path):
			# np. pierścień, za mały, żeby było go widać, albo broń odłożona przy siadaniu
			if _gear.has(slot):
				(_gear[slot] as Sprite2D).queue_free()
				_gear.erase(slot)
			continue
		if not _gear.has(slot):
			_gear[slot] = Sprite2D.new()
			_add_layer(_gear[slot])
		var sprite: Sprite2D = _gear[slot]
		sprite.texture = load(path)
		_split(sprite)
		# Arkusz jest przycięty: box to położenie wycinka w pełnej klatce. Arkusze siedzące są pełne.
		var box: Array = [0, 0] if seated else JSON.parse_string(FileAccess.get_file_as_string(Items.ART + model + ".json"))[kind]
		var frame := Vector2(480, 600) if portrait else Vector2(192, 240)
		sprite.centered = false
		sprite.offset = Vector2(box[0], box[1]) - frame / 2.0
		Items.tint(sprite.material as ShaderMaterial, worn[slot])
	_helm = worn.get("helm", "")
	_show_hair()
	_sort_gear()
	_update_frame()


func _wear_current() -> void:
	wear(Equipment.current().worn)


func _show_hair() -> void:
	_hair.visible = _has_hair and (_helm.is_empty() or Items.data(_helm).has("keeps_hair"))


## Broń i tarcza są na wierzchu albo pod resztą rzeczy, zależnie od kierunku.
func _sort_gear() -> void:
	var order: Array[Node] = [_body, _outfit]
	var near: Array[Node] = []
	for slot: String in FAR_SIDE:
		if _gear.has(slot):
			(order if direction in FAR_SIDE[slot] else near).append(_gear[slot])
	for slot in GEAR_ORDER:
		if slot.is_empty():
			order.append(_hair)
		elif _gear.has(slot):
			order.append(_gear[slot])
	order.append_array(near)
	for i in order.size():
		if order[i].get_parent() == self:
			move_child(order[i], i)


## velocity w pikselach świata na sekundę, zero oznacza postój.
func set_motion(velocity: Vector2) -> void:
	_speed = velocity.length()
	var walking := _speed > 5.0
	if walking != _walking:
		_walking = walking
		_phase = 0.0
	if walking and _blow_left <= 0.0:
		_face(velocity)


## Cios albo rzucenie czaru w stronę aim, trwa time sekund.
func attack(aim: Vector2, time: float) -> void:
	if seated:
		return
	_blow_time = maxf(time, 0.1)
	_blow_left = _blow_time
	_blow_aim = aim.normalized()
	_face(aim)


func _face(way: Vector2) -> void:
	direction = roundi((way.angle() - PI / 2.0) / (TAU / DIRECTIONS))


func _process(delta: float) -> void:
	if _walking:
		_phase = fposmod(_phase + delta * _speed / PIXELS_PER_CYCLE, 1.0)
	else:
		_phase = fposmod(_phase + delta * IDLE_FPS / IDLE_FRAMES, 1.0)
	if _blow_left > 0.0:
		_blow_left -= delta
		_swing()
	_update_frame()


## Zamach do tyłu, szybki wypad w stronę wroga i powrót. Obraca się wokół stóp.
func _swing() -> void:
	var part := 1.0 - clampf(_blow_left / _blow_time, 0.0, 1.0)
	var push := 0.0
	if part < 0.25:
		push = -0.4 * part / 0.25
	elif part < 0.5:
		push = lerpf(-0.4, 1.0, (part - 0.25) / 0.25)
	else:
		push = 1.0 - (part - 0.5) / 0.5
	var lean := push * 0.2 * _blow_aim.x
	for sprite: Sprite2D in [_body, _outfit, _hair] + _gear.values():
		sprite.rotation = lean
		sprite.position = Vector2(0.0, -CENTER_HEIGHT).rotated(lean) + _blow_aim * push * 12.0


func _update_frame() -> void:
	if not is_node_ready():
		return
	var coords := Vector2i(direction % 4, direction / 4)
	if not portrait and not seated:
		var frame := IDLE_FRAMES + int(_phase * WALK_FRAMES) if _walking else int(_phase * IDLE_FRAMES)
		coords = Vector2i(frame, direction)
	for sprite: Sprite2D in [_body, _outfit, _hair] + _gear.values():
		sprite.frame_coords = coords


func _add_layer(sprite: Sprite2D) -> void:
	_split(sprite)
	if not portrait:
		sprite.scale = Vector2(0.5, 0.5)
		sprite.position.y = -CENTER_HEIGHT
	var material := ShaderMaterial.new()
	material.shader = SHADER
	sprite.material = material
	add_child(sprite)


func _split(sprite: Sprite2D) -> void:
	sprite.frame = 0
	var one_pose := portrait or seated
	sprite.hframes = 4 if one_pose else IDLE_FRAMES + WALK_FRAMES
	sprite.vframes = 2 if one_pose else DIRECTIONS


func _sheet_kind() -> String:
	return "portrait/" if portrait else "sit/" if seated else "world/"


## Zmiana pozy: te same warstwy i kolory, inne arkusze.
func _swap_sheets() -> void:
	if not is_node_ready():
		return
	for sprite: Sprite2D in [_body, _outfit, _hair]:
		if sprite.texture:
			sprite.texture = load(ART + _sheet_kind() + sprite.texture.resource_path.get_file())
		_split(sprite)
	wear(_worn)


func _dress(sprite: Sprite2D, layer: String, color_1: Color, color_2: Color, fixed: Color) -> void:
	sprite.texture = load(ART + _sheet_kind() + layer + ".png")
	var material := sprite.material as ShaderMaterial
	material.set_shader_parameter("color_1", color_1)
	material.set_shader_parameter("color_2", color_2)
	material.set_shader_parameter("color_fixed", fixed)


func _draw() -> void:
	if portrait:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 20.0, Color(0.17, 0.13, 0.25, 0.28), true, -1.0, true)
