extends Figure
## Model potwora albo bandyty. Ruchy dobiera do tego, co robi Monster.

const Doll := preload("doll.gd")
const CREATURE := preload("creature.gdshader")
const OUTLINE := preload("outline.gdshader")
const MODELS := "res://assets/3d/models/monsters/"
## Bandyci to te same postacie co w kreatorze: [płeć, strój, twarz, fryzura, kolor włosów, cera, budowa, usta].
const BANDITS := [[1, 0, 2, 0, 0, 2, 4, 6], [0, 3, 3, 9, 4, 1, 1, 3], [1, 2, 4, 5, 9, 1, 3, 3], [1, 3, 0, 2, 1, 3, 2, 6], [0, 0, 1, 2, 6, 3, 2, 6], [1, 0, 3, 4, 2, 0, 1, 3]]

static var _glow := {}
static var _next_bandit := 0

var _monster: Monster
var _anim: AnimationPlayer
var _skin: ShaderMaterial
var _doll: Doll
var _facing := randf() * TAU
var _last_attack := 0.0
var _dying := false


func _init(monster: Monster) -> void:
	super()
	_monster = monster
	grow = monster._size
	var art: String = Monsters.ALL[monster.kind]["art"]
	if art == "bandyta":
		_add_bandit()
	else:
		_add_model(art)
	_paint(&"tint", Vector3(monster._tint.r, monster._tint.g, monster._tint.b))
	_play(&"idle", 0.0)
	_anim.seek(randf())


func _add_model(art: String) -> void:
	if _glow.is_empty():
		_glow = JSON.parse_string(FileAccess.get_file_as_string(MODELS + "glow.json"))
	var model: Node3D = (load(MODELS + art + ".glb") as PackedScene).instantiate()
	holder.add_child(model)
	var mesh: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
	mesh.extra_cull_margin = 2.0
	_skin = ShaderMaterial.new()
	_skin.shader = CREATURE
	var line := ShaderMaterial.new()
	line.shader = OUTLINE
	_skin.next_pass = line
	_paint(&"atlas", load(MODELS + art + ".png"))
	_skin.set_shader_parameter(&"painted", true)
	mesh.set_surface_override_material(0, _skin)
	if mesh.mesh.get_surface_count() > 1:
		var light := StandardMaterial3D.new()
		light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		light.albedo_color = Color(str(_glow[art]))
		mesh.set_surface_override_material(1, light)
	_anim = model.find_children("*", "AnimationPlayer", true, false)[0]
	for id: StringName in [&"idle", &"walk"]:
		_anim.get_animation(id).loop_mode = Animation.LOOP_LINEAR


func _add_bandit() -> void:
	var pick: Array = BANDITS[_next_bandit % BANDITS.size()]
	_next_bandit += 1
	var shoots := _monster.kind == "bandyta_lucznik"
	_doll = Doll.new()
	_doll.fine = false
	holder.add_child(_doll)
	var outfit: int = 3 if shoots else pick[1] if pick[1] != 3 else 0
	var look := {"sex": pick[0], "outfit": outfit, "face": pick[2], "eyes": 2, "eye_color": 3, "mouth": pick[7], "hair": pick[3], "hair_color": pick[4],
		"skin": pick[5], "build": pick[6], "bust": 2, "primary": [6, 5, 7][_next_bandit % 3], "secondary": 0}
	var worn := {"weapon": "bow_plain", "helm": "hood_forest"} if shoots else {"weapon": "knife_old", "helm": "bandana_road"}
	if grow > 1.05:       # herszt
		worn = {"weapon": "axe_headsman", "chest": "chest_leather", "cloak": "cloak_wolf", "gloves": "gloves_leather"}
	_doll.dress(look, worn)
	_anim = _doll.anim
	_skin = _doll.skin


## Ustawia parametr postaci i jej konturu.
func _paint(id: StringName, value: Variant) -> void:
	_skin.set_shader_parameter(id, value)
	(_skin.next_pass as ShaderMaterial).set_shader_parameter(id, value)


## Strzelec ma własne ruchy z łukiem.
func _play(id: StringName, blend: float, pace := 1.0, from := -1.0) -> void:
	if _doll and _anim.has_animation(_doll.style + id):
		id = _doll.style + id
	if from >= 0.0:
		_anim.stop(true)
		_anim.play(id, blend)
		_anim.seek(from)
	elif _anim.current_animation != id:
		_anim.play(id, blend)
	_anim.speed_scale = pace


func _process(delta: float) -> void:
	super(delta)
	if not is_shown():
		return
	var fighter := _monster.fighter
	_skin.set_shader_parameter(&"flash", _monster._flash)
	_skin.set_shader_parameter(&"frost", 1.0 if fighter.has_effect("slow") else 0.0)
	if _monster._death_time >= 0.0:
		if not _dying:
			_dying = true
			_play(&"death", 0.08, 1.35, 0.0)
		_paint(&"fade", clampf((_monster._death_time - 1.9) / 1.2, 0.0, 1.0))
		return
	if _dying:       # szkielet wstał
		_dying = false
		_play(&"idle", 0.4)
	var speed := _monster.velocity.length()
	var attack := _monster._attack_left
	if attack > _last_attack:
		_play(&"attack", 0.08, 0.75 / maxf(0.25, _monster._attack_time), 0.25)
	_last_attack = attack
	var way := _monster.velocity
	if (speed <= 8.0 or attack > 0.0) and is_instance_valid(_monster.target):
		way = _monster.target.body.global_position - _monster.global_position
	if way.length() > 8.0:
		_facing = lerp_angle(_facing, heading(way), 1.0 - exp(-12.0 * delta))
	yaw = _facing
	if attack <= 0.0:
		if speed > 8.0:
			_play(&"walk", 0.15, clampf(speed / (Monster.PIXELS_PER_CYCLE * grow), 0.35, 2.6))
		else:
			_play(&"idle", 0.25, 0.7)
	elif fighter.is_stunned():
		_anim.speed_scale = 0.0
