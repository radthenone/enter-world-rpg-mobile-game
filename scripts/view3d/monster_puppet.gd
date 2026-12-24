extends "puppet.gd"
## Potwór albo bandyta w 3D. Pasek życia nadal rysuje Monster, a jego obrazek i cień 2D są ukryte.

const Doll := preload("doll.gd")
const MODELS := "res://assets/3d/models/monsters/"
## Bandyci to te same postacie co w kreatorze: [płeć, strój, twarz, fryzura, kolor włosów, cera, budowa, usta].
const BANDITS := [[1, 0, 2, 0, 0, 2, 4, 6], [0, 3, 3, 9, 4, 1, 1, 3], [1, 2, 4, 5, 9, 1, 3, 3], [1, 3, 0, 2, 1, 3, 2, 6], [0, 0, 1, 2, 6, 3, 2, 6], [1, 0, 3, 4, 2, 0, 1, 3]]

static var _glow := {}
static var _next_bandit := 0

var _monster: Monster
var _last_attack := 0.0
var _dying := false
var _doll: Doll


func _init(monster: Monster) -> void:
	_monster = monster
	follow(monster)
	if _glow.is_empty():
		_glow = JSON.parse_string(FileAccess.get_file_as_string(MODELS + "glow.json"))
	var art: String = Monsters.ALL[monster.kind]["art"]
	if art == "bandyta":
		_add_bandit()
	else:
		add_model(load(MODELS + art + ".glb"), load(MODELS + art + ".png"), Color(str(_glow[art])))
		paint(&"tint", Vector3(monster._tint.r, monster._tint.g, monster._tint.b))
	model.scale = Vector3.ONE * monster._size
	add_shade(monster._size * (1.6 if art in ["golem", "pajak", "wilk"] else 1.0))
	if _doll == null:
		loop([&"idle", &"walk"])
	play(&"idle", 0.0)
	anim.seek(randf())
	facing = randf() * TAU
	monster._sprite.visible = false
	monster.self_modulate.a = 0.0
	# poza ekranem animacja stoi
	var seen := VisibleOnScreenNotifier3D.new()
	seen.aabb = AABB(Vector3(-1.5, 0, -1.5), Vector3(3, 3, 3))
	seen.screen_entered.connect(func() -> void: anim.active = true)
	seen.screen_exited.connect(func() -> void: anim.active = false)
	add_child(seen)


func _add_bandit() -> void:
	var pick: Array = BANDITS[_next_bandit % BANDITS.size()]
	_next_bandit += 1
	var shoots := _monster.kind == "bandyta_lucznik"
	_doll = Doll.new()
	_doll.fine = false
	add_child(_doll)
	var outfit: int = 3 if shoots else pick[1] if pick[1] != 3 else 0
	_doll.dress({"sex": pick[0], "outfit": outfit, "face": pick[2], "eyes": 2, "eye_color": 3, "mouth": pick[7], "hair": pick[3], "hair_color": pick[4],
		"skin": pick[5], "build": pick[6], "bust": 2, "primary": [6, 5, 7][_next_bandit % 3], "secondary": 0},
		{"weapon": "bow_plain"} if shoots else {"weapon": "sword_guard"} if _monster._size > 1.05 else {"weapon": "knife_old"})
	model = _doll
	anim = _doll.anim
	skin = _doll.skin
	paint(&"light_tex", LIGHT)


## Strzelec ma własne ruchy z łukiem.
func play(id: StringName, blend: float, speed := 1.0, from := -1.0) -> void:
	if _doll and anim.has_animation(_doll.style + id):
		id = _doll.style + id
	super.play(id, blend, speed, from)


func _process(delta: float) -> void:
	if not is_instance_valid(_monster) or _monster.is_queued_for_deletion():
		queue_free()
		return
	glide()
	var fighter := _monster.fighter
	skin.set_shader_parameter(&"flash", _monster._flash)
	skin.set_shader_parameter(&"frost", 1.0 if fighter.has_effect("slow") else 0.0)
	if _monster._death_time >= 0.0:
		if not _dying:
			_dying = true
			play(&"death", 0.08, 1.35, 0.0)
		paint(&"fade", clampf((_monster._death_time - 1.9) / 1.2, 0.0, 1.0))
		return
	var speed := _monster.velocity.length()
	var attack := _monster._attack_left
	if attack > _last_attack:
		play(&"attack", 0.08, 0.75 / maxf(0.25, _monster._attack_time), 0.25)
	_last_attack = attack
	if speed > 8.0 and attack <= 0.0:
		turn(Iso.heading(_monster.velocity), 12.0, delta)
	elif is_instance_valid(_monster.target):
		turn(Iso.heading(_monster.target.body.global_position - _monster.global_position), 12.0, delta)
	model.rotation.y = facing
	if attack <= 0.0:
		if speed > 8.0:
			play(&"walk", 0.15, clampf(speed / (Monster.PIXELS_PER_CYCLE * _monster._size), 0.35, 2.6))
		else:
			play(&"idle", 0.25, 0.7)
	elif fighter.is_stunned():
		anim.speed_scale = 0.0
