class_name Play
extends Node3D
## Bohater, kamera i wejście do karczmy.

const WALK := 1.75
const RUN := 4.7
const DASH := 11.0
## Kamera dokładnie jak w grze 2D: rzut izometryczny 2:1, czyli równoległy, 30 stopni nad ziemią.
const YAW := deg_to_rad(45.0)
const PITCH := deg_to_rad(30.0)
## Wysokość kadru w metrach. W 2D bohater zajmuje 109 z 720 pikseli, tu wychodzi tyle samo.
const VIEW := 9.74
## Wnętrza są w 2D powiększone 2,0 zamiast 1,7.
const VIEW_INSIDE := VIEW * 1.7 / 2.0
## Środek kadru nad stopami bohatera (28 pikseli świata w 2D).
const AIM := 0.74
## Przy rzucie równoległym odległość nie zmienia obrazu, musi tylko objąć budynki.
const DISTANCE := 40.0

var data: Dictionary
var body := CharacterBody3D.new()
var camera := Camera3D.new()
var hud := Hud.new()
var zoom := 1.0

var _model: Node3D
var _anim: AnimationPlayer
var _skeleton: Skeleton3D
var _hand := -1
var _blade: Array[Vector3] = []
var _trail := ImmediateMesh.new()
var _trail_points: Array = []
var _facing := PI * 0.25
var _busy := 0.0
var _dash := 0.0
var _combo := 0
var _open := 0.0
var _inside := false
var _size := VIEW
var _look := Vector3.ZERO


func _init(town: Dictionary) -> void:
	data = town


func _ready() -> void:
	body.position = Vector3(1.2, 0.05, 6.6)
	body.collision_mask = 1
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = 0.34
	shape.shape.height = 1.7
	shape.position.y = 0.86
	body.add_child(shape)
	add_child(body)
	_build_model()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = VIEW
	camera.near = 8.0
	camera.far = 90.0
	add_child(camera)
	camera.make_current()
	_look = body.position
	add_child(hud)
	hud.attack_pressed.connect(attack)
	hud.dash_pressed.connect(dash)
	hud.zoomed.connect(func(k: float) -> void: zoom = clampf(zoom * k, 0.5, 1.35))
	hud.announce("Popielny Rynek")


func _build_model() -> void:
	_model = preload("res://assets/models/hero.glb").instantiate()
	body.add_child(_model)
	var mesh: MeshInstance3D = _model.find_children("*", "MeshInstance3D", true, false)[0]
	mesh.layers = 2
	mesh.extra_cull_margin = 2.0
	var armor := ShaderMaterial.new()
	armor.shader = preload("res://scripts/hero.gdshader")
	armor.set_shader_parameter(&"color_tex", preload("res://assets/models/hero_a.png"))
	armor.set_shader_parameter(&"detail_tex", preload("res://assets/models/hero_n.png"))
	mesh.set_surface_override_material(0, armor)
	mesh.set_surface_override_material(1, glowing(Color(1.0, 0.2, 0.03), 1.5))
	_anim = _model.find_children("*", "AnimationPlayer", true, false)[0]
	for id: String in ["idle", "walk", "run"]:
		_anim.get_animation(id).loop_mode = Animation.LOOP_LINEAR
	_anim.play(&"idle")
	_skeleton = _model.find_children("*", "Skeleton3D", true, false)[0]
	_hand = _skeleton.find_bone("hand_r")
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/hero.json"))
	var rest := _skeleton.get_bone_global_rest(_hand).affine_inverse()
	for p: Array in info.blade:
		_blade.append(rest * Vector3(p[0], p[1], p[2]))
	# światło latarenki przy pasie
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.3, 1.5, 0.7)
	lamp.light_color = Color(1.0, 0.68, 0.38)
	lamp.light_energy = 0.75
	lamp.omni_range = 4.5
	lamp.light_specular = 0.5
	body.add_child(lamp)
	var ribbon := MeshInstance3D.new()
	ribbon.mesh = _trail
	ribbon.top_level = true
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow.vertex_color_use_as_albedo = true
	ribbon.material_override = glow
	add_child(ribbon)


static func glowing(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.BLACK
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


func attack() -> void:
	if _busy > 0.18 or _dash > 0.0:
		return
	var second := _busy > 0.0 or _combo == 1
	_combo = 0 if second else 1
	_anim.play(&"attack2" if second else &"attack", 0.07)
	_anim.seek(0.0)
	_busy = 0.62


func dash() -> void:
	if _dash <= -0.45:
		_dash = 0.26
		_busy = 0.0
		_anim.play(&"dash", 0.05)
		_anim.seek(0.0)


func _physics_process(delta: float) -> void:
	var stick := hud.direction()
	var wanted := Vector3(stick.x, 0.0, stick.y).rotated(Vector3.UP, YAW)
	var force := stick.length()
	_busy -= delta
	_dash -= delta
	if _busy <= -0.35:
		_combo = 0
	if force > 0.08:
		var turn := 5.0 if _busy > 0.0 else 13.0
		_facing = lerp_angle(_facing, atan2(wanted.x, wanted.z), 1.0 - exp(-turn * delta))
	var forward := Vector3(sin(_facing), 0.0, cos(_facing))
	var target := Vector3.ZERO
	if _dash > 0.0:
		target = forward * DASH
	elif _busy > 0.0:
		target = forward * (2.6 if _busy > 0.3 and _busy < 0.5 else 0.0)
	elif force > 0.08:
		target = wanted.normalized() * (WALK if force < 0.55 else RUN)
	var flat := Vector3(body.velocity.x, 0.0, body.velocity.z).lerp(target, 1.0 - exp(-(24.0 if _dash > 0.0 else 12.0) * delta))
	body.velocity = Vector3(flat.x, 0.0, flat.z)
	body.move_and_slide()
	_model.rotation.y = _facing
	if _busy <= 0.0 and _dash <= -0.05:
		var speed := flat.length()
		var id := &"idle" if speed < 0.35 else (&"walk" if speed < 2.9 else &"run")
		if _anim.current_animation != id:
			_anim.play(id, 0.2)
		_anim.speed_scale = 1.0 if id == &"idle" else clampf(speed / (WALK if id == &"walk" else RUN), 0.6, 1.25)
	else:
		_anim.speed_scale = 1.0


func _process(delta: float) -> void:
	var p := body.position
	var inn: Array = data.inn
	var inside: bool = p.x > inn[0] and p.x < inn[1] and -p.z > inn[2] + 0.25 and -p.z < inn[3]
	if inside != _inside:
		_inside = inside
		hud.announce("Karczma „Pod Złotym Kuflem”" if inside else "Popielny Rynek")
	_open = move_toward(_open, 1.0 if inside else 0.0, delta * 2.2)
	var smooth := smoothstep(0.0, 1.0, _open)
	_model.position.y = 0.1 * smoothstep(0.0, 1.0, clampf((-p.z - inn[2] + 0.9) / 0.6, 0.0, 1.0)) if p.x > inn[0] and p.x < inn[1] and -p.z < inn[3] else 0.0
	_look = _look.lerp(p, 1.0 - exp(-12.0 * delta))
	_size = lerpf(_size, zoom * lerpf(VIEW, VIEW_INSIDE, smooth), 1.0 - exp(-5.0 * delta))
	camera.size = _size
	var aim := _look + Vector3.UP * AIM
	camera.position = aim + Vector3(sin(YAW) * cos(PITCH), sin(PITCH), cos(YAW) * cos(PITCH)) * DISTANCE
	camera.look_at(aim)
	RenderingServer.global_shader_parameter_set(&"hero_pos", p)
	RenderingServer.global_shader_parameter_set(&"cam_pos", camera.position)
	RenderingServer.global_shader_parameter_set(&"inn_open", smooth)
	_draw_trail()


## Świetlna smuga za mieczem podczas ciosu.
func _draw_trail() -> void:
	var on := _busy > 0.2 and _busy < 0.52
	if on:
		var hand := _skeleton.global_transform * _skeleton.get_bone_global_pose(_hand)
		_trail_points.push_front([hand * _blade[0], hand * _blade[1]])
	if _trail_points.size() > (11 if on else 0):
		_trail_points.pop_back()
	_trail.clear_surfaces()
	if _trail_points.size() < 2:
		return
	_trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var last := _trail_points.size() - 1
	for step in last * 5 + 1:
		# łagodny łuk między klatkami
		var i := mini(step / 5, last - 1)
		var t := (step - i * 5) / 5.0
		var fade := 1.0 - step / float(last * 5)
		for side in 2:
			var a: Vector3 = _trail_points[maxi(i - 1, 0)][side]
			var b: Vector3 = _trail_points[i][side]
			var c: Vector3 = _trail_points[i + 1][side]
			var d: Vector3 = _trail_points[mini(i + 2, last)][side]
			_trail.surface_set_color(Color(1.0, 0.55, 0.22, fade * 0.55) if side else Color(1.0, 0.25, 0.04, 0.0))
			_trail.surface_add_vertex(b.cubic_interpolate(c, a, d, t))
	_trail.surface_end()
