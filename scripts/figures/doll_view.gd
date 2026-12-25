class_name DollView
extends SubViewportContainer
## Okienko z postacią 3D do kreatora, ekwipunku i portretu.

const Doll := preload("doll.gd")
## Kadr: [wysokość środka, ile metrów mieści się w pionie, pochylenie kamery w stopniach].
const FULL := [0.90, 2.12, 9.0]
const BUST := [1.44, 0.86, 5.0]
const FACE := [1.55, 0.50, 3.0]
const THUMB := [1.57, 0.38, 3.0]
const EYES := [1.545, 0.125, 2.0]
const MOUTH := [1.473, 0.110, 2.0]
const HAIR := [1.585, 0.60, 8.0]

var doll := Doll.new()
## Obrót postaci w stopniach.
var yaw := 18.0
var frame: Array = FULL:
	set(value):
		frame = value
		if not is_inside_tree() or still:
			_place(1.0)
		_render()
## Nieruchomy obrazek, rysowany tylko po zmianie: miniaturki i portret.
var still := false
var only_head := false
## Zgodność z Character: osiem kierunków.
var direction := 0:
	set(value):
		yaw += (value - direction) * -45.0
		direction = value

## Ile klatek jeszcze odświeżać nieruchomy obrazek: kości i rozmiar okienka ustalają się dopiero po chwili.
var _waiting := 3
var _look := {}
var _worn := {}
var _screen := SubViewport.new()
var _camera := Camera3D.new()
var _shown: Array = FULL.duplicate()


func _init(is_still := false) -> void:
	still = is_still
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.own_world_3d = true
	_screen.transparent_bg = true
	_screen.msaa_3d = Viewport.MSAA_4X
	_screen.gui_disable_input = true
	add_child(_screen)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.near = 0.5
	_camera.far = 12.0
	_screen.add_child(_camera)
	_screen.add_child(doll)


func _ready() -> void:
	_place(1.0)
	_render()
	resized.connect(_render)


func apply(appearance: CharacterAppearance) -> void:
	show_look(appearance.values)


func show_look(look: Dictionary) -> void:
	_look = look.duplicate()
	_dress()


func wear(worn: Dictionary) -> void:
	_worn = worn.duplicate()
	_dress()


func _dress() -> void:
	if _look.is_empty():
		return
	doll.dress(_look, _worn, only_head)
	var id := doll.style + "idle"
	if doll.anim.current_animation != id:
		doll.anim.play(id, 0.0 if still else 0.2)
	if still:
		doll.anim.seek(0.4, true)
		doll.anim.pause()
		_place(1.0)
	_render()


func _render() -> void:
	_waiting = 3
	_screen.render_target_update_mode = SubViewport.UPDATE_ONCE if still else SubViewport.UPDATE_WHEN_VISIBLE


func _process(delta: float) -> void:
	if still and _waiting > 0 and is_visible_in_tree():
		_waiting -= 1
		_screen.render_target_update_mode = SubViewport.UPDATE_ONCE
	doll.rotation.y = deg_to_rad(yaw)
	if not still:
		_place(1.0 - exp(-9.0 * delta))


func _place(part: float) -> void:
	doll.rotation.y = deg_to_rad(yaw)
	# kobieta jest trochę niższa, więc twarz trzeba kadrować niżej
	var lower := 0.05 if _look.get("sex", 1) == 0 and frame != FULL else 0.0
	for i in 3:
		_shown[i] = lerpf(_shown[i], frame[i] - (lower if i == 0 else 0.0), part)
	var tilt := deg_to_rad(_shown[2])
	_camera.size = _shown[1]
	# twarz obróconej postaci wystaje w bok
	var aside := sin(deg_to_rad(yaw)) * 0.085 if frame[1] < 0.2 else 0.0
	_camera.position = Vector3(aside, _shown[0], 0.0) + Vector3(0.0, sin(tilt), cos(tilt)) * 5.0
	_camera.rotation.x = -tilt
