extends Node3D
## Kukiełka 3D: chodzi za węzłem 2D z logiki gry i wygładza ruch między krokami fizyki.

const Iso := preload("iso.gd")
const CREATURE := preload("creature.gdshader")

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


func add_model(scene: PackedScene, textures: String, glow: Color, energy: float) -> MeshInstance3D:
	model = scene.instantiate()
	add_child(model)
	var mesh: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
	mesh.layers = 2
	mesh.extra_cull_margin = 2.0
	skin = ShaderMaterial.new()
	skin.shader = CREATURE
	skin.set_shader_parameter(&"color_tex", load(textures + "_a.png"))
	skin.set_shader_parameter(&"detail_tex", load(textures + "_n.png"))
	mesh.set_surface_override_material(0, skin)
	if mesh.mesh.get_surface_count() > 1:
		var light := StandardMaterial3D.new()
		light.albedo_color = Color.BLACK
		light.emission_enabled = true
		light.emission = glow
		light.emission_energy_multiplier = energy
		mesh.set_surface_override_material(1, light)
	anim = model.find_children("*", "AnimationPlayer", true, false)[0]
	return mesh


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
