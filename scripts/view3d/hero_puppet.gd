extends "puppet.gd"
## Bohater w 3D: postać z kreatora z bronią w dłoni, animacje dobierane do ruchu i skilli, smuga miecza.

const Doll := preload("doll.gd")
const WALK := 1.75
const RUN := 4.7
## Rodzaj skilla: [animacja, od której sekundy, szybkość, ile sekund trwa].
const MOVES := {
	"nova": [&"spin", 0.05, 1.25, 0.5],
	"blast": [&"cast", 0.12, 1.3, 0.5],
	"rain": [&"cast", 0.12, 1.3, 0.5],
	"buff": [&"cast", 0.0, 1.1, 0.55],
	"chain": [&"cast", 0.2, 1.5, 0.38],
	"shot": [&"attack2", 0.12, 1.7, 0.3],
}

## Wysokość podłogi pod stopami.
var floor_height := 0.0
var doll := Doll.new()

var _player: Player
var _equipment := Equipment.current()
var _busy := 0.0
var _second := false
var _slashing := 0.0
var _spin := 0.0
var _aim := 0.0
var _dead := false
var _hand := -1
var _blade: Array[Vector3] = []
var _trail := ImmediateMesh.new()
var _trail_points: Array = []


func _init(player: Player) -> void:
	_player = player
	follow(player)
	doll.fine = false
	add_child(doll)
	model = doll
	skin = doll.skin
	paint(&"light_tex", LIGHT)
	add_shade(1.0)
	_dress()
	_equipment.changed.connect(_dress)
	facing = PI * 0.25
	var ribbon := MeshInstance3D.new()
	ribbon.mesh = _trail
	ribbon.top_level = true
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow.vertex_color_use_as_albedo = true
	ribbon.material_override = glow
	add_child(ribbon)
	player.fighter.skill_used.connect(_on_skill)
	player.fighter.hurt.connect(func(_amount: int, _from: Fighter) -> void: _flash = 1.0)
	player.fighter.died.connect(func(_from: Fighter) -> void:
		_dead = true
		play(&"death", 0.12, 1.0, 0.0))


func _dress() -> void:
	doll.dress(CharacterAppearance.load_saved().values, _equipment.worn)
	anim = doll.anim
	play(_styled(&"idle"), 0.0)
	_hand = doll.skeleton.find_bone("hand_r")
	var rest := doll.skeleton.get_bone_global_rest(_hand).affine_inverse()
	_blade.clear()
	for p: Array in doll.info["blade"]:
		_blade.append(rest * Vector3(p[0], p[1], p[2]))


## Kostur i łuk mają własne ruchy tam, gdzie się różnią.
func _styled(id: StringName) -> StringName:
	var own := doll.style + String(id).trim_suffix("2")
	return StringName(own) if doll.style and doll.anim.has_animation(own) else id


var _flash := 0.0


func _on_skill(id: String) -> void:
	var skill: Dictionary = Skills.ALL[id]
	var kind: String = skill["kind"]
	var visual := _player.get_node(^"Visual") as Character
	_aim = Iso.heading(visual._blow_aim)
	if kind == "melee":
		_second = not _second
		var hits: int = skill.get("hits", 1)
		play(_styled(&"attack2" if _second else &"attack"), 0.06, 1.55 if hits == 1 else 2.4, 0.1)
		_busy = 0.36
		_slashing = 0.3 if doll.style.is_empty() else 0.0
	elif kind == "dash":
		play(&"dash", 0.05, 1.0, 0.04)
		_busy = 0.24
	else:
		if skill.get("follow", false):
			kind = "nova"
		var move: Array = MOVES[kind]
		play(_styled(move[0]), 0.08, move[2], move[1])
		_busy = move[3]
		if kind == "nova":
			_spin = 1.0
			_slashing = 0.45 if doll.style.is_empty() else 0.0


func _process(delta: float) -> void:
	glide()
	position.y = floor_height
	_busy -= delta
	_slashing -= delta
	_flash = maxf(0.0, _flash - delta * 5.0)
	skin.set_shader_parameter(&"flash", _flash * 0.35)
	if not _dead:
		_animate(delta)
	_spin = maxf(0.0, _spin - delta / 0.42)
	model.rotation.y = facing - TAU * _spin * _spin
	_draw_trail()


func _animate(delta: float) -> void:
	var fighter := _player.fighter
	var speed := Iso.speed(_player.velocity)
	var rushing := fighter._rush_left > 0.0 or _player._dash_left > 0.0
	if _busy > 0.0 and not rushing:
		turn(_aim, 22.0, delta)
	elif speed > 0.3:
		turn(Iso.heading(_player.velocity), 14.0, delta)
	if rushing:
		if anim.current_animation != &"dash":
			play(&"dash", 0.05, 1.0, 0.04)
		_busy = maxf(_busy, 0.05)
	elif _busy <= 0.0:
		if speed < 0.35:
			play(_styled(&"idle"), 0.2)
		elif speed < 2.9:
			play(_styled(&"walk"), 0.2, clampf(speed / WALK, 0.6, 1.5))
		else:
			play(_styled(&"run"), 0.2, clampf(speed / RUN, 0.7, 1.4))


## Świetlna smuga za mieczem podczas ciosu.
func _draw_trail() -> void:
	var on := _slashing > 0.0
	if on:
		var hand := doll.skeleton.global_transform * doll.skeleton.get_bone_global_pose(_hand)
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
			_trail.surface_set_color(Color(1.0, 1.0, 0.94, fade * 0.85) if side else Color(0.75, 0.88, 1.0, 0.0))
			_trail.surface_add_vertex(b.cubic_interpolate(c, a, d, t))
	_trail.surface_end()
