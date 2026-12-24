class_name Character
extends Node2D
## Wygląd postaci z warstw: ciało, strój, włosy. Punkt (0,0) jest między stopami.
##
## Ruch i kolizje należą do rodzica, który co klatkę woła set_motion(velocity).

const ART := "res://assets/characters/"
const SHADER := preload("character.gdshader")
const DIRECTIONS := 8
const IDLE_FRAMES := 4
const WALK_FRAMES := 8
const IDLE_FPS := 4.0
## Tyle pikseli świata przechodzi postać w jednym cyklu kroku.
const PIXELS_PER_CYCLE := 90.0
const LINEN := Color("efe2c8")
const LEATHER := Color("b98552")
## Środek klatki leży tyle pikseli świata nad stopami.
const CENTER_HEIGHT := 46.0

## Duża wersja do kreatora: bez animacji i cienia, w skali 5x.
@export var portrait := false
## Czy w _ready wczytać zapisany wygląd gracza.
@export var load_on_ready := true

## 0 patrzy w dół ekranu, kolejne kierunki idą zgodnie z ruchem wskazówek zegara.
var direction := 0:
	set(value):
		direction = posmod(value, DIRECTIONS)
		_update_frame()

var _walking := false
var _speed := 0.0
var _phase := 0.0
var _body := Sprite2D.new()
var _outfit := Sprite2D.new()
var _hair := Sprite2D.new()


func _ready() -> void:
	for sprite: Sprite2D in [_body, _outfit, _hair]:
		sprite.hframes = 4 if portrait else IDLE_FRAMES + WALK_FRAMES
		sprite.vframes = 2 if portrait else DIRECTIONS
		if not portrait:
			sprite.scale = Vector2(0.5, 0.5)
			sprite.position.y = -CENTER_HEIGHT
		var material := ShaderMaterial.new()
		material.shader = SHADER
		sprite.material = material
		add_child(sprite)
	apply(CharacterAppearance.load_saved() if load_on_ready else CharacterAppearance.new())
	set_process(not portrait)
	_update_frame()


func apply(appearance: CharacterAppearance) -> void:
	var v := appearance.values
	var skin: Color = CharacterAppearance.SKIN_COLORS[v["skin"]]
	var hair_color: Color = CharacterAppearance.HAIR_COLORS[v["hair_color"]]
	var hair: String = CharacterAppearance.HAIR_STYLES[v["hair"]]
	_dress(_body, "body", skin, skin, LINEN)
	_dress(_outfit, "outfit_" + CharacterAppearance.OUTFITS[v["outfit"]],
			CharacterAppearance.PRIMARY_COLORS[v["primary"]],
			CharacterAppearance.SECONDARY_COLORS[v["secondary"]], LEATHER)
	_hair.visible = hair != "none"
	if _hair.visible:
		_dress(_hair, "hair_" + hair, hair_color, hair_color, hair_color)


## velocity w pikselach świata na sekundę, zero oznacza postój.
func set_motion(velocity: Vector2) -> void:
	_speed = velocity.length()
	var walking := _speed > 5.0
	if walking != _walking:
		_walking = walking
		_phase = 0.0
	if walking:
		direction = roundi((velocity.angle() - PI / 2.0) / (TAU / DIRECTIONS))


func _process(delta: float) -> void:
	if _walking:
		_phase = fposmod(_phase + delta * _speed / PIXELS_PER_CYCLE, 1.0)
	else:
		_phase = fposmod(_phase + delta * IDLE_FPS / IDLE_FRAMES, 1.0)
	_update_frame()


func _update_frame() -> void:
	if not is_node_ready():
		return
	var coords := Vector2i(direction % 4, direction / 4)
	if not portrait:
		var frame := IDLE_FRAMES + int(_phase * WALK_FRAMES) if _walking else int(_phase * IDLE_FRAMES)
		coords = Vector2i(frame, direction)
	for sprite: Sprite2D in [_body, _outfit, _hair]:
		sprite.frame_coords = coords


func _dress(sprite: Sprite2D, layer: String, color_1: Color, color_2: Color, fixed: Color) -> void:
	sprite.texture = load(ART + ("portrait/" if portrait else "world/") + layer + ".png")
	var material := sprite.material as ShaderMaterial
	material.set_shader_parameter("color_1", color_1)
	material.set_shader_parameter("color_2", color_2)
	material.set_shader_parameter("color_fixed", fixed)


func _draw() -> void:
	if portrait:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 20.0, Color(0.17, 0.13, 0.25, 0.28), true, -1.0, true)
