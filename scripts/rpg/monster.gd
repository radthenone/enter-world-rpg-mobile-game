class_name Monster
extends CharacterBody2D
## Potwór: czeka, goni gracza i jego drużynę, atakuje skillami ze spisu, a po śmierci daje doświadczenie i łup.
##
## Tworzy go Monster.spawn(). Opcje: boss, name, size, tint, skills, life i damage (mnożniki), xp (mnożnik),
## zone, summons (rodzaj pomocników), aggro (z jakiej odległości zauważa), loot (false = bez łupu).

signal died(monster: Monster)

## Arkusz: 5 kierunków w wierszach (dół, dół-lewo, lewo, góra-lewo, góra), pozostałe 3 to odbicia.
const IDLE := 3
const WALK := 8
const ATTACK := 5
const DEATH := 4
const COLUMNS := IDLE + WALK + ATTACK + DEATH
const ROWS := 5
## Tyle pikseli arkusza ma jeden piksel świata.
const DENSITY := 1.7
## Tyle pikseli arkusza jest od dołu klatki do stóp.
const FEET := 34.0

const NOTICE := 250.0
const LEASH := 620.0
const PIXELS_PER_CYCLE := 70.0

var kind := ""
var zone := ""
var boss := false
var options := {}
var title := ""
var fighter := Fighter.new()
var target: Fighter
var helpers := []
var level: int:
	get: return fighter.level

var _home := Vector2.ZERO
var _sprite := Sprite2D.new()
var _bar := Node2D.new()
var _speed := 100.0
var _skills: Array = []
var _direction := 0
var _phase := 0.0
var _attack_left := 0.0
var _attack_time := 0.4
var _death_time := -1.0
var _flash := 0.0
var _think := 0.0
var _angry := false
var _wander := Vector2.ZERO
var _wander_left := 0.0
var _path := PackedVector2Array()
var _path_left := 0.0
var _detour := 0.0
var _detour_side := 1.0
var _tint := Color.WHITE
var _size := 1.0


## Stawia potwora w miejscu at (we współrzędnych rodzica). Rodzic powinien sortować po Y.
static func spawn(parent: Node, kind_: String, level_: int, at: Vector2, options_ := {}) -> Monster:
	var monster := Monster.new()
	monster._setup(kind_, level_, options_)
	monster.position = at
	parent.add_child(monster)
	monster.reset_physics_interpolation()
	return monster


func _setup(kind_: String, level_: int, options_: Dictionary) -> void:
	kind = kind_ if Monsters.ALL.has(kind_) else "szkielet"
	options = options_
	boss = options.get("boss", false)
	zone = options.get("zone", "")
	var data: Dictionary = Monsters.ALL[kind]
	title = options.get("name", data["name"])
	_skills = options.get("skills", data["skills"])
	_size = options.get("size", 1.7 if boss else 1.0)
	_speed = data["speed"] * randf_range(0.92, 1.08)
	_tint = Color(options.get("tint", data.get("tint", "ffffff")))
	fighter.name = "Fighter"
	fighter.team = Fighter.MONSTERS
	fighter.level = maxi(1, level_)
	fighter.radius = data["radius"] * _size
	fighter.chest = data["chest"] * _size
	fighter.crit = 0.04
	fighter.mana_regen = 0.0
	fighter.life_regen = 0.0
	fighter.visual = self
	add_child(fighter)
	fighter.apply_stats(Monsters.stats(kind, fighter.level, options), true)
	fighter.hurt.connect(_on_hurt)
	fighter.died.connect(_on_died)


func _ready() -> void:
	add_to_group(&"monsters")
	motion_mode = MOTION_MODE_FLOATING
	collision_layer = Combat.MONSTERS
	collision_mask = Combat.WALLS
	_home = position
	_wander_left = randf_range(0.5, 4.0)
	_direction = randi() % 8
	_phase = randf()
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = minf(fighter.radius, 20.0)
	shape.shape = circle
	add_child(shape)
	var path: String = Monsters.ART % Monsters.ALL[kind]["art"]
	if ResourceLoader.exists(path):
		_sprite.texture = load(path)
		_sprite.hframes = COLUMNS
		_sprite.vframes = ROWS
		_sprite.scale = Vector2(_size, _size) / float(Monsters.ALL[kind].get("density", DENSITY))
		_sprite.offset.y = FEET - _sprite.texture.get_height() / float(ROWS) / 2.0
	add_child(_sprite)
	_bar.material = Fx.unshaded(false)
	_bar.z_index = 6
	_bar.draw.connect(_draw_bar)
	add_child(_bar)
	fighter.changed.connect(_bar.queue_redraw)
	_update_frame()


## Zaczyna gonić wskazany cel, nawet gdy go jeszcze nie widzi.
func alert(enemy: Fighter) -> void:
	if is_instance_valid(enemy) and fighter.is_alive():
		target = enemy
		_angry = true


func _physics_process(delta: float) -> void:
	if not fighter.is_alive():
		return
	_think -= delta
	if _think <= 0.0:
		_think = randf_range(0.15, 0.25)
		_look_around()
	_path_left -= delta
	_attack_left -= delta
	var wanted := Vector2.ZERO
	if is_instance_valid(target):
		wanted = _hunt()
	else:
		wanted = _roam(delta)
	velocity = fighter.motion(wanted + _spread())
	var before := position
	move_and_slide()
	# gdy ściana blokuje drogę, obchodzi ją bokiem
	_detour -= delta
	if _detour <= 0.0 and wanted.length() > 30.0 and position.distance_to(before) < wanted.length() * delta * 0.3 and not fighter.is_busy():
		_detour = 0.6
		_detour_side = -_detour_side
	if wanted.length() > 5.0 and _attack_left <= 0.0:
		_face(wanted)


func _look_around() -> void:
	var here := global_position
	if is_instance_valid(target) and (not target.is_alive() or target.untouchable):
		target = null
		_angry = false
	if is_instance_valid(target):
		if not boss and Combat.distance(position, _home) > LEASH:
			target = null   # za daleko od legowiska
			_angry = false
			fighter.heal(fighter.max_life)
		return
	if Combat.distance(position, _home) > LEASH * 0.6:
		return
	var reach: float = options.get("aggro", NOTICE * (1.5 if boss else 1.0))
	var seen := Fighter.nearest(Fighter.HEROES, here, reach)
	if seen and Combat.clear_line(self, here, seen.body.global_position):
		alert(seen)
		# wataha rusza razem
		for friend in Fighter.in_circle(Fighter.MONSTERS, here, 170.0):
			var other := friend.body as Monster
			if other and other.target == null and Combat.clear_line(self, here, other.global_position):
				other.alert(seen)


## Goni cel i używa skilli, gdy jest w zasięgu. Zwraca prędkość.
func _hunt() -> Vector2:
	var here := global_position
	var there := target.body.global_position
	var away := Combat.distance(here, there) - target.radius
	var sees := away < 60.0 or Combat.clear_line(self, here, there)
	var closest := Skills.reach(_skills[0])
	if sees and not fighter.is_busy():
		for i in range(_skills.size() - 1, -1, -1):
			var id: String = _skills[i]
			# mocniejsze ataki mają pierwszeństwo, ale nie padają wszystkie naraz
			if fighter.can_use(id) and away <= Skills.reach(id) and (i == 0 or randf() < 0.08):
				if fighter.use(id, there - here, target):
					_path_left = 0.0
				break
	if fighter.is_busy():
		return Vector2.ZERO
	var ranged: bool = Skills.ALL[_skills[0]]["kind"] == "shot"
	if ranged and sees and away < 110.0:
		return (here - there).normalized() * _speed * 0.8
	if sees and away <= closest * (0.75 if ranged else 0.8):
		return Vector2.ZERO
	return _way_to(there, sees) * _speed


## Kierunek marszu: prosto albo ścieżką z siatki sceny (grupa „nav_grid”).
func _way_to(there: Vector2, sees: bool) -> Vector2:
	var here := global_position
	if not sees:
		if _path_left <= 0.0:
			_path_left = 0.7
			var grid := get_tree().get_first_node_in_group(&"nav_grid")
			_path = grid.call(&"path_between", here, there) if grid else PackedVector2Array()
		while not _path.is_empty() and here.distance_to(_path[0]) < 20.0:
			_path.remove_at(0)
		if not _path.is_empty():
			return (_path[0] - here).normalized()
	var way := (there - here).normalized()
	return way.rotated(_detour_side * 1.3) if _detour > 0.0 else way


## Bez celu kręci się przy legowisku.
func _roam(delta: float) -> Vector2:
	var back := _home - position
	if back.length() > 130.0:
		return _way_to(global_position + back, true) * _speed * 0.8
	_wander_left -= delta
	if _wander_left <= 0.0:
		_wander = Vector2.ZERO if _wander != Vector2.ZERO else Vector2.from_angle(randf() * TAU) * Vector2(1, 0.7)
		_wander_left = randf_range(1.0, 2.2) if _wander != Vector2.ZERO else randf_range(2.0, 5.0)
	return _wander * _speed * 0.35


## Potwory nie stoją jeden w drugim.
func _spread() -> Vector2:
	var result := Vector2.ZERO
	for other in Fighter.all:
		if other != fighter and other.team == Fighter.MONSTERS and other.is_alive():
			var away := Combat.ground(global_position - other.body.global_position)
			var gap := fighter.radius + other.radius + 4.0
			if absf(away.x) < gap and absf(away.y) < gap and away.length() < gap:
				result += (away.normalized() if away.length() > 0.5 else Vector2.from_angle(randf() * TAU)) * (gap - away.length()) * 4.0
	return result.limit_length(90.0)


## Wołane przez Fighter przy każdym ciosie.
func attack(aim: Vector2, time: float) -> void:
	_face(aim)
	_attack_time = time
	_attack_left = time


func _face(way: Vector2) -> void:
	_direction = posmod(roundi((way.angle() - PI / 2.0) / (TAU / 8.0)), 8)


func _process(delta: float) -> void:
	if _death_time >= 0.0:
		_death_time += delta
		_sprite.modulate.a = clampf((3.2 - _death_time) / 1.2, 0.0, 1.0)
		if _death_time > 3.2:
			queue_free()
	elif velocity.length() > 8.0:
		_phase = fposmod(_phase + delta * velocity.length() / (PIXELS_PER_CYCLE * _size), 1.0)
	else:
		_phase = fposmod(_phase + delta * 0.7, 1.0)
	_flash = maxf(0.0, _flash - delta * 6.0)
	var tint := _tint
	if fighter.has_effect("slow"):
		tint *= Color(0.65, 0.85, 1.25)
	tint = tint.lerp(Color(3.0, 2.6, 2.4), _flash)
	_sprite.modulate = Color(tint, _sprite.modulate.a)
	_update_frame()


func _update_frame() -> void:
	if _sprite.texture == null:
		return
	var column := 0
	if _death_time >= 0.0:
		column = IDLE + WALK + ATTACK + mini(int(_death_time * 9.0), DEATH - 1)
	elif _attack_left > 0.0:
		column = IDLE + WALK + mini(int((1.0 - _attack_left / _attack_time) * ATTACK), ATTACK - 1)
	elif velocity.length() > 8.0:
		column = IDLE + int(_phase * WALK)
	else:
		column = [0, 1, 2, 1][int(_phase * 4.0)]
	var row := _direction if _direction <= 4 else 8 - _direction
	_sprite.flip_h = _direction > 4
	_sprite.frame_coords = Vector2i(column, row)


func _on_hurt(_amount: int, from: Fighter) -> void:
	_flash = 1.0
	if from and target == null:
		alert(from)


func _on_died(from: Fighter) -> void:
	_death_time = 0.0
	velocity = Vector2.ZERO
	collision_layer = 0
	collision_mask = 0
	_bar.hide()
	z_index = -1
	remove_from_group(&"monsters")
	# doświadczenie tylko za potwory pokonane przez gracza lub drużynę
	if from == null or from.team == Fighter.HEROES:
		var worth: float = Monsters.ALL[kind]["xp"] * options.get("xp", 1.0) * (8.0 if boss else 1.0)
		var xp := Combat.xp_for(fighter.level, Hero.current().progress.level, worth)
		Combat.award_xp(xp)
		Fx.number(self, fighter.centre() + Vector2(0, -58), "+%d dośw." % xp, Color("e0c070"), 16)
		if options.get("loot", true) and ResourceLoader.exists("res://scripts/loot/loot.gd"):
			load("res://scripts/loot/loot.gd").call(&"drop", get_parent(), position, fighter.level, boss)
	died.emit(self)
	Combat.bus().monster_killed.emit(self)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, fighter.radius * 1.25, Color(0.03, 0.01, 0.05, 0.4), true, -1.0, true)
	if _sprite.texture == null:
		# brak grafiki: prosta sylwetka, żeby było widać, gdzie stoi
		draw_set_transform(Vector2(0, -fighter.chest), 0.0, Vector2(0.6, 1.0))
		draw_circle(Vector2.ZERO, fighter.chest, _tint.darkened(0.3))


func _draw_bar() -> void:
	if fighter.life >= fighter.max_life and not _angry:
		return
	var top := -fighter.chest * 2.0 - 14.0
	var width := 74.0 if boss else 38.0
	var rect := Rect2(-width / 2.0, top, width, 6.0 if boss else 4.0)
	_bar.draw_rect(rect.grow(1.5), Color(0.03, 0.02, 0.03, 0.85))
	_bar.draw_rect(Rect2(rect.position, Vector2(width * fighter.life / fighter.max_life, rect.size.y)), Color("c22a2a"))
	if fighter.is_stunned():
		_bar.draw_circle(Vector2(0, top - 7), 3.5, Color("ffe07a"))
