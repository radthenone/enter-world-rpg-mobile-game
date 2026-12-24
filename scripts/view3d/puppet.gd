extends Node3D
## Kukiełka 3D: chodzi za węzłem 2D z logiki gry i wygładza ruch między krokami fizyki.

const Iso := preload("iso.gd")
const CREATURE := preload("creature.gdshader")
const OUTLINE := preload("outline.gdshader")
const SHADE := preload("shade.gdshader")
const LIGHT := preload("res://assets/3d/models/ground_light.png")

static var _shade: ShaderMaterial

var body: Node2D
var facing := 0.0
var model: Node3D
var anim: AnimationPlayer
var skin: ShaderMaterial

var _from := Vector3.ZERO
var _to := Vector3.ZERO


func follow(node: Node2D) -> void:
	body = node
	process_physics_priority = 10   # po ruchu postaci
	_to = Iso.ground(node.global_position)
	_from = _to
	position = _to


## Potwór: siatka z teksturą, a za nią kontur.
func add_model(scene: PackedScene, atlas: Texture2D, glow: Color) -> void:
	model = scene.instantiate()
	add_child(model)
	var mesh: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
	mesh.extra_cull_margin = 2.0
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skin = ShaderMaterial.new()
	skin.shader = CREATURE
	var line := ShaderMaterial.new()
	line.shader = OUTLINE
	skin.next_pass = line
	paint(&"atlas", atlas)
	paint(&"painted", true)
	paint(&"light_tex", LIGHT)
	mesh.set_surface_override_material(0, skin)
	if mesh.mesh.get_surface_count() > 1:
		var light := StandardMaterial3D.new()
		light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		light.albedo_color = glow
		mesh.set_surface_override_material(1, light)
	anim = model.find_children("*", "AnimationPlayer", true, false)[0]


## Ustawia parametr postaci i jej konturu.
func paint(id: StringName, value: Variant) -> void:
	skin.set_shader_parameter(id, value)
	(skin.next_pass as ShaderMaterial).set_shader_parameter(id, value)


## Plama cienia pod nogami zamiast prawdziwych cieni.
func add_shade(size: float) -> void:
	if _shade == null:
		_shade = ShaderMaterial.new()
		_shade.shader = SHADE
		_shade.set_shader_parameter(&"light_tex", LIGHT)
	var plate := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.35, 0.8) * size
	plate.mesh = plane
	plate.material_override = _shade
	# słońce świeci z północnego zachodu, więc cień leży po drugiej stronie
	plate.rotation.y = -0.9756
	plate.position = Vector3(0.21, 0.035, -0.31) * Vector3(size, 1.0, size)
	add_child(plate)


func loop(names: Array[StringName]) -> void:
	for id in names:
		anim.get_animation(id).loop_mode = Animation.LOOP_LINEAR


func play(id: StringName, blend: float, speed := 1.0, from := -1.0) -> void:
	if from >= 0.0 or anim.current_animation != id:
		if from >= 0.0:
			anim.stop(true)
		anim.play(id, blend)
		if from >= 0.0:
			anim.seek(from)
	anim.speed_scale = speed


func turn(target: float, rate: float, delta: float) -> void:
	facing = lerp_angle(facing, target, 1.0 - exp(-rate * delta))


func _physics_process(_delta: float) -> void:
	if is_instance_valid(body):
		_from = _to
		_to = Iso.ground(body.global_position)
		if _from.distance_to(_to) > 2.0:   # przeniesienie, a nie krok
			_from = _to


func glide() -> void:
	position = _from.lerp(_to, Engine.get_physics_interpolation_fraction())
