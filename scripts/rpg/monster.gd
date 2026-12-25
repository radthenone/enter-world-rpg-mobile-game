class_name Monster
extends CharacterBody2D
## Potwór: czeka, goni gracza i jego drużynę, atakuje skillami ze spisu, a po śmierci daje doświadczenie i łup.
##
## Tworzy go Monster.spawn(). Opcje: boss, name, size, tint, skills, life i damage (mnożniki), xp (mnożnik),
## zone, summons (rodzaj pomocników), aggro (z jakiej odległości zauważa), loot (false = bez łupu),
## rank (numer klasy; bez niego losowany), rank_up (o ile lepsza klasa), small (młode: słabsze i bez nawyków po śmierci).

signal died(monster: Monster)

const MonsterFigure := preload("res://scripts/figures/monster_figure.gd")
const NOTICE := 250.0
const LEASH := 620.0
const PIXELS_PER_CYCLE := 70.0
## Po tylu sekundach szkielet zbiera się do kupy.
const RISE_TIME := 1.8
const FLEE_TIME := 2.6
## Tylu wrogów naraz tłucze jeden cel wręcz. Reszta stada krąży i czeka na wolne miejsce.
const CROWD := 3

var kind := ""
var zone := ""
var boss := false
var options := {}
var title := ""
## Klasa: numer w Monsters.RANKS.
var rank := 0
## Cechy lepszych okazów, klucze z Monsters.TRAITS.
var traits: Array = []
var fighter := Fighter.new()
var target: Fighter
var helpers := []
var level: int:
	get: return fighter.level

var _home := Vector2.ZERO
var _figure: MonsterFigure
var _bar := Node2D.new()
var _speed := 100.0
var _skills: Array = []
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
var _data := {}
var _risen := false
var _flee_left := 0.0
var _waiting := false
var _fled := false
var _side := 1.0
var _time := randf() * 10.0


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
	_data = data
	_side = -1.0 if randf() < 0.5 else 1.0
	if boss:
		rank = Monsters.boss_rank(level_)
	else:
		rank = options.get("rank", Monsters.roll_rank(kind, level_, options.get("rank_up", 0)))
		traits = Monsters.roll_traits(rank)
	options = options.merged({"rank": rank})
	title = options.get("name", data["name"])
	_skills = options.get("skills", data["skills"])
	_size = options.get("size", 1.7 if boss else 1.0 + 0.04 * maxi(0, rank - data["rank"])) * data.get("size", 1.0)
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
	for id: String in traits:
		var quality: Dictionary = Monsters.TRAITS[id]
		_speed *= quality.get("speed", 1.0)
		fighter.armor = roundi(fighter.armor * quality.get("armor", 1.0))
		fighter.edge.merge(quality.get("edge", {}))
	fighter.life_regen = fighter.max_life * float(data.get("regen", 0.0)) / 4.0   # poza walką goi się cztery razy szybciej
	fighter.hurt.connect(_on_hurt)
	fighter.died.connect(_on_died)


func _ready() -> void:
	add_to_group(&"monsters")
	motion_mode = MOTION_MODE_FLOATING
	collision_layer = Combat.MONSTERS
	collision_mask = Combat.WALLS
	_home = position
	_wander_left = randf_range(0.5, 4.0)
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = minf(fighter.radius, 20.0)
	shape.shape = circle
	add_child(shape)
	_figure = MonsterFigure.new(self)
	add_child(_figure)
	_bar.material = Fx.unshaded(false)
	_bar.z_index = 6
	_bar.draw.connect(_draw_bar)
	add_child(_bar)
	fighter.changed.connect(_bar.queue_redraw)


## Zaczyna gonić wskazany cel, nawet gdy go jeszcze nie widzi.
func alert(enemy: Fighter) -> void:
	if is_instance_valid(enemy) and fighter.is_alive():
		target = enemy
		_angry = true
		_bar.queue_redraw()


func _physics_process(delta: float) -> void:
	if not fighter.is_alive():
		return
	_think -= delta
	if _think <= 0.0:
		_think = randf_range(0.15, 0.25)
		_look_around()
	_path_left -= delta
	_attack_left -= delta
	_flee_left -= delta
	_time += delta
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


func _look_around() -> void:
	var here := global_position
	if is_instance_valid(target) and (not target.is_alive() or target.untouchable):
		target = null
		_angry = false
	if is_instance_valid(target):
		if not boss and Combat.distance(position, _home) > LEASH:
			target = null   # za daleko od legowiska
			_angry = false
			_fled = false
			fighter.heal(fighter.max_life)
		else:
			_waiting = _is_crowded()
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


func _is_crowded() -> bool:
	if boss or Skills.ALL[_skills[0]]["kind"] == "shot":
		return false
	var mine := Combat.distance(global_position, target.body.global_position)
	var closer := 0
	for other in Fighter.all:
		var rival := other.body as Monster
		if rival and rival != self and rival.target == target and other.is_alive() and Skills.ALL[rival._skills[0]]["kind"] != "shot":
			# kto już stoi przy celu, nie oddaje miejsca za lada krok
			closer += int(Combat.distance(rival.global_position, target.body.global_position) < mine - (18.0 if not _waiting else 0.0))
	return closer >= CROWD


## Goni cel i używa skilli, gdy jest w zasięgu. Zwraca prędkość.
func _hunt() -> Vector2:
	var here := global_position
	var there := target.body.global_position
	var away := Combat.distance(here, there) - target.radius
	var sees := away < 60.0 or Combat.clear_line(self, here, there)
	var closest := Skills.reach(_skills[0])
	if _flee_left > 0.0:
		return _way_to(here * 2.0 - there, true) * _speed * 1.15
	if sees and not fighter.is_busy():
		for i in range(_skills.size() - 1, -1, -1):
			var id: String = _skills[i]
			# mocniejsze ataki mają pierwszeństwo, ale nie padają wszystkie naraz
			if fighter.can_use(id) and _fits(id, away) and (randf() < 0.08 if i > 0 else not _waiting):
				if fighter.use(id, there - here, target):
					_path_left = 0.0
				break
	if fighter.is_busy():
		return Vector2.ZERO
	var ranged: bool = Skills.ALL[_skills[0]]["kind"] == "shot"
	if ranged and sees and away < 110.0:
		return (here - there).normalized() * _speed * 0.8
	if sees and not ranged:
		var dance := _dance(here, there, away, closest)
		if dance != Vector2.INF:
			return dance
	if sees and away <= closest * (0.75 if ranged else 0.8):
		return Vector2.ZERO
	var way := _way_to(there, sees)
	if _data.get("weave", false):
		way = way.rotated(sin(_time * 5.0) * 0.7)
	return way * _speed


## Czy ta odległość pasuje do skilla.
func _fits(id: String, away: float) -> bool:
	var skill: Dictionary = Skills.ALL[id]
	if id == "mon_mend" and fighter.life >= fighter.max_life:
		# szaman leczy stado, dopiero gdy ktoś jest ranny
		if not Fighter.in_circle(Fighter.MONSTERS, global_position, skill["radius"]).any(func(friend: Fighter) -> bool: return friend.life < friend.max_life * 0.7):
			return false
	return away <= Skills.reach(id) and away >= float(skill.get("least", 0.0)) and away <= float(skill.get("most", INF))


## Ruch między ciosami: krążenie wokół celu albo odskok po ataku. Vector2.INF, gdy pora podejść.
func _dance(here: Vector2, there: Vector2, away: float, closest: float) -> Vector2:
	var style: String = _data.get("move", "")
	if _waiting:
		style = "wait"
	if style == "" or boss or away > closest + 130.0 or (not _waiting and fighter.cooldown_left(_skills[0]) < 0.35):
		return Vector2.INF
	var out := (here - there).normalized()
	if style == "skirmish":
		return out.rotated(_side * 0.5) * _speed * 0.95
	# krążenie: bokiem, trzymając odstęp
	var gap := closest + (75.0 if _waiting else 34.0)
	var pull := clampf((gap - away) / 40.0, -0.8, 0.8)
	return (out.orthogonal() * _side + out * pull).normalized() * _speed * 0.6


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
func attack(_aim: Vector2, time: float) -> void:
	_attack_time = time
	_attack_left = time


func _process(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta * 6.0)
	if _death_time >= 0.0:
		_death_time += delta
		queue_redraw()
		if _death_time > 3.2:
			queue_free()


func _on_hurt(_amount: int, from: Fighter) -> void:
	_flash = 1.0
	if from and target == null:
		alert(from)
	if _data.get("coward", false) and not _fled and not boss and fighter.is_alive() and fighter.life < fighter.max_life * 0.3:
		_fled = true
		_flee_left = FLEE_TIME
		Fx.number(self, fighter.centre() + Vector2(0, -40), "ucieka!", Color("d8e0a0"), 15)


func _on_died(from: Fighter) -> void:
	_death_time = 0.0
	velocity = Vector2.ZERO
	collision_layer = 0
	collision_mask = 0
	_bar.hide()
	z_index = -1
	visible = true
	fighter.untouchable = false
	if not _risen and not boss and randf() < float(_data.get("rise", 0.0)):
		_rise_again()
		return
	remove_from_group(&"monsters")
	if not boss and not options.get("small", false):
		if _data.has("burst"):
			Skills.last_breath(_data["burst"], fighter)
		if _data.has("split") and randf() < float(_data["split"][2]):
			_split.call_deferred(_data["split"][0], _data["split"][1])
	# doświadczenie tylko za potwory pokonane przez gracza lub drużynę
	if from == null or from.team == Fighter.HEROES:
		var xp := Combat.xp_for(fighter.level, Hero.current().progress.level, Monsters.worth(kind, options))
		Combat.award_xp(xp)
		Fx.number(self, fighter.centre() + Vector2(0, -58), "+%d dośw." % xp, Color("e0c070"), 16)
		if options.get("loot", true) and ResourceLoader.exists("res://scripts/loot/loot.gd"):
			load("res://scripts/loot/loot.gd").call(&"drop", get_parent(), position, fighter.level, boss, 0 if boss else rank)
	died.emit(self)
	Combat.bus().monster_killed.emit(self)


## Szkielet raz składa się z powrotem i walczy dalej z częścią życia.
func _rise_again() -> void:
	_risen = true
	await get_tree().create_timer(RISE_TIME, false).timeout
	if not is_inside_tree():
		return
	fighter.revive()
	fighter.life = maxi(1, roundi(fighter.max_life * 0.4))
	_death_time = -1.0
	collision_layer = Combat.MONSTERS
	collision_mask = Combat.WALLS
	z_index = 0
	_bar.show()
	queue_redraw()
	fighter.changed.emit()
	Fx.ring(self, global_position, 45, Color("c8b0ff"))
	Fx.number(self, fighter.centre() + Vector2(0, -40), "powstaje!", Color("d8c8ff"), 16)


## Z pokonanego wychodzą młode.
func _split(young: String, count: int) -> void:
	if not is_inside_tree():
		return
	for i in count:
		var baby := Monster.spawn(get_parent(), young, fighter.level, position + Vector2.from_angle(TAU * i / count) * Vector2(26, 16),
				{"small": true, "rank": Monsters.ALL[young]["rank"], "size": 0.6, "life": 0.3, "damage": 0.5, "xp": 0.2, "loot": false, "zone": zone})
		baby.alert(target)


func _draw() -> void:
	if _death_time < 2.0:
		Figure.shade(self, fighter.radius * 1.1)


func _draw_bar() -> void:
	var top := -fighter.chest * 2.0 - 14.0
	if not boss and not options.get("small", false):
		_draw_badge(top - 5.0)
	if fighter.life >= fighter.max_life and not _angry:
		return
	var width := 74.0 if boss else 38.0
	var rect := Rect2(-width / 2.0, top, width, 6.0 if boss else 4.0)
	_bar.draw_rect(rect.grow(1.5), Color(0.03, 0.02, 0.03, 0.85))
	_bar.draw_rect(Rect2(rect.position, Vector2(width * fighter.life / fighter.max_life, rect.size.y)), Color("c22a2a"))
	if fighter.is_stunned():
		_bar.draw_circle(Vector2(0, top - 7), 3.5, Color("ffe07a"))


## Klasa i poziom nad głową, a u groźnych okazów także nazwa z cechami.
func _draw_badge(top: float) -> void:
	var font := ThemeDB.fallback_font
	var color := Monsters.RANK_COLORS[rank]
	var size := 13 + mini(3, rank / 2)
	var letter := Monsters.RANKS[rank]
	var number := " %d" % fighter.level
	var first := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, size + 2).x
	var width := first + font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_text(font, Vector2(-width / 2.0, top), letter, size + 2, color)
	_text(font, Vector2(-width / 2.0 + first, top), number, size, Color("f0e8dc"))
	if rank >= Monsters.FIRST_TRAIT or options.has("name"):
		var words := title
		for id: String in traits:
			words += ", " + String(Monsters.TRAITS[id]["name"]).to_lower()
		var long := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		_text(font, Vector2(-long / 2.0, top - size - 4.0), words, 13, color)


func _text(font: Font, at: Vector2, text: String, size: int, color: Color) -> void:
	_bar.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0.04, 0.02, 0.04, 0.85))
	_bar.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
