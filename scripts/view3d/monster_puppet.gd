extends "puppet.gd"
## Potwór w 3D. Pasek życia nadal rysuje Monster, a jego obrazek i cień 2D są ukryte.

const MODELS := "res://assets/3d/models/monsters/"

static var _glow := {}

var _monster: Monster
var _last_attack := 0.0
var _dying := false
var _eye: OmniLight3D


func _init(monster: Monster) -> void:
	_monster = monster
	follow(monster)
	if _glow.is_empty():
		_glow = JSON.parse_string(FileAccess.get_file_as_string(MODELS + "glow.json"))
	var art: String = Monsters.ALL[monster.kind]["art"]
	var glow := Color(str(_glow[art]))
	add_model(load(MODELS + art + ".glb"), MODELS + art, glow, 4.0)
	model.scale = Vector3.ONE * monster._size
	skin.set_shader_parameter(&"tint", Vector3(monster._tint.r, monster._tint.g, monster._tint.b))
	loop([&"idle", &"walk"])
	play(&"idle", 0.0)
	anim.seek(randf())
	facing = randf() * TAU
	monster._sprite.visible = false
	monster.self_modulate.a = 0.0
	if art in ["upior", "demon", "golem"]:
		_eye = OmniLight3D.new()
		_eye.light_color = glow
		_eye.light_energy = 0.7
		_eye.omni_range = 3.2
		_eye.position = Vector3(0, 1.6, 0.8) * monster._size
		add_child(_eye)
	# poza ekranem animacja stoi
	var seen := VisibleOnScreenNotifier3D.new()
	seen.aabb = AABB(Vector3(-1.5, 0, -1.5), Vector3(3, 3, 3))
	seen.screen_entered.connect(func() -> void: anim.active = true)
	seen.screen_exited.connect(func() -> void: anim.active = false)
	add_child(seen)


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
			if _eye:
				_eye.queue_free()
		skin.set_shader_parameter(&"fade", clampf((_monster._death_time - 1.9) / 1.2, 0.0, 1.0))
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
