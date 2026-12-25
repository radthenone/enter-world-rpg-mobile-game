class_name Fighter
extends Node
## Zdolność do walki. Dodaj jako dziecko ciała (gracz, towarzysz, potwór), które jest Node2D.
##
## Ciało w _physics_process przepuszcza swoją prędkość przez motion(), a wygląd może mieć
## metodę attack(kierunek, czas), którą wołamy przy każdym ciosie.

signal hurt(amount: int, from: Fighter)
signal healed(amount: int)
signal died(from: Fighter)
## Zmieniło się życie, mana albo statystyki.
signal changed
signal skill_used(id: String)

enum { HEROES, MONSTERS }

## Wszyscy walczący w bieżącej scenie.
static var all: Array[Fighter] = []

var team := HEROES
var level := 1
var max_life := 100
var life := 100
var max_mana := 50
var mana := 50.0
var damage := 10
var armor := 0
## Promień ciała na ziemi, w pikselach świata.
var radius := 14.0
## Wysokość środka ciała nad stopami: stąd lecą pociski i tam pojawiają się trafienia.
var chest := 30.0
var mana_regen := 2.0
var life_regen := 0.0
## Ile razy szybciej wracają skille.
var haste := 1.0
var crit := 0.08
## Nietykalny, np. w bezpiecznej strefie.
var untouchable := false

## Dodatek do każdego trafienia, np. {"burn": 0.3}. Mają go potwory z cechami.
var edge := {}

var body: Node2D
## Węzeł z metodą attack(kierunek, czas); może zostać pusty.
var visual: Node2D

var _cooldowns := {}
## Nazwa -> [pozostały czas, {cecha: wartość}]. Cechy: speed, damage, guard, haste, crit, stun, shield.
var _effects := {}
## Trucizna i ogień: [[pozostały czas, obrażenia na sekundę, od kogo, kolor], ...].
var _burns := []
var _burn_tick := 0.0
var _push := Vector2.ZERO
var _rush := Vector2.ZERO
var _rush_left := 0.0
var _busy_left := 0.0
var _calm := 0.0


func _enter_tree() -> void:
	body = get_parent() as Node2D
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)


## Ustawia statystyki ze słownika (life, mana, damage, armor). Zachowuje część życia i many.
func apply_stats(stats: Dictionary, refill := false) -> void:
	var life_part := 1.0 if refill or max_life <= 0 else float(life) / max_life
	var mana_part := 1.0 if refill or max_mana <= 0 else mana / max_mana
	max_life = int(stats["life"])
	max_mana = int(stats.get("mana", 0))
	damage = int(stats["damage"])
	armor = int(stats.get("armor", 0))
	life = clampi(roundi(max_life * life_part), 0, max_life)
	mana = max_mana * mana_part
	changed.emit()


func is_alive() -> bool:
	return life > 0


func centre() -> Vector2:
	return body.global_position + Vector2(0, -chest)


## Mnożnik lub suma cechy ze wszystkich działających efektów.
func factor(trait_: String) -> float:
	var result := 1.0
	for effect: Array in _effects.values():
		result *= float(effect[1].get(trait_, 1.0))
	return result


func has_effect(name_: String) -> bool:
	return _effects.has(name_)


func is_stunned() -> bool:
	return _effects.has("stun")


func is_busy() -> bool:
	return _busy_left > 0.0 or _rush_left > 0.0


## Zryw skilla: ciało leci w linii prostej.
func is_rushing() -> bool:
	return _rush_left > 0.0


func add_effect(name_: String, time: float, traits := {}) -> void:
	if name_ == "stun" and body is Monster and (body as Monster).boss:
		time *= 0.35   # bossów nie da się trzymać w miejscu bez końca
	_effects[name_] = [maxf(time, _effects[name_][0] if _effects.has(name_) else 0.0), traits]
	changed.emit()


func burn(time: float, per_second: float, from: Fighter, color := Color("ff8a3c")) -> void:
	_burns.append([time, per_second, from, color])


## Zadaje obrażenia. Zwraca, ile życia ubyło.
func take(amount: float, from: Fighter = null, critical := false, color := Color.WHITE) -> int:
	if not is_alive() or untouchable:
		return 0
	var attacker_level := from.level if is_instance_valid(from) else level
	var loss := Combat.reduced(amount * factor("guard"), armor, attacker_level)
	if _effects.has("shield"):
		var left: float = _effects["shield"][1]["amount"] - loss
		if left > 0.0:
			_effects["shield"][1]["amount"] = left
			Fx.number(body, centre(), "tarcza", Color("8fb8ff"), 15)
			return 0
		loss = maxi(1, roundi(-left))
		_effects.erase("shield")
	loss = mini(loss, life)
	life -= loss
	_calm = 0.0
	var shown := Color("ff6a55") if team == HEROES else (Color("ffd75a") if critical else color)
	Fx.number(body, centre() + Vector2(randf_range(-10, 10), -14), str(loss), shown, 26 if critical else 19)
	hurt.emit(loss, from if is_instance_valid(from) else null)
	changed.emit()
	if life <= 0:
		_effects.clear()
		_burns.clear()
		died.emit(from if is_instance_valid(from) else null)
	return loss


func heal(amount: float) -> void:
	if not is_alive():
		return
	var gained := mini(roundi(amount), max_life - life)
	if gained > 0:
		life += gained
		healed.emit(gained)
		changed.emit()


func revive() -> void:
	life = max_life
	mana = max_mana
	_cooldowns.clear()
	changed.emit()


func push(velocity: Vector2) -> void:
	_push += velocity


## Zryw w linii prostej; na ten czas ciało nie słucha sterowania.
func rush(velocity: Vector2, time: float) -> void:
	_rush = velocity
	_rush_left = time


## Prędkość ciała po uwzględnieniu ogłuszenia, spowolnień, zrywów i odrzutu.
func motion(wanted: Vector2) -> Vector2:
	if not is_alive():
		return Vector2.ZERO
	if _rush_left > 0.0:
		return _rush
	if is_stunned():
		return _push
	var result := wanted * factor("speed")
	if _busy_left > 0.0:
		result *= 0.35
	return result + _push


# ---------- skille ----------

## Pozostała część odnowienia skilla: 0 gotowy, 1 właśnie użyty.
func cooldown_part(id: String) -> float:
	if not _cooldowns.has(id):
		return 0.0
	return clampf(_cooldowns[id][0] / _cooldowns[id][1], 0.0, 1.0)


func cooldown_left(id: String) -> float:
	return _cooldowns[id][0] if _cooldowns.has(id) else 0.0


func can_use(id: String) -> bool:
	return is_alive() and not is_stunned() and not is_busy() and not _cooldowns.has(id) \
			and mana >= float(Skills.ALL[id].get("mana", 0))


## Mnożnik czasu odnawiania skilli po wypoczynku.
func rest_factor() -> float:
	return 1.0


## Używa skilla w podanym kierunku. target to wskazany wróg; bez niego skill leci w kierunku aim.
func use(id: String, aim: Vector2, target: Fighter = null) -> bool:
	if not can_use(id):
		return false
	var skill: Dictionary = Skills.ALL[id]
	mana -= float(skill.get("mana", 0))
	var wait := float(skill["cooldown"]) / (haste * factor("haste")) * rest_factor()
	_cooldowns[id] = [wait, wait]
	_busy_left = float(skill.get("busy", 0.3))
	if aim.is_zero_approx():
		aim = Vector2.DOWN
	aim = aim.normalized()
	if is_instance_valid(visual) and visual.has_method(&"attack") and not skill.get("still", false):
		visual.call(&"attack", aim, maxf(_busy_left, 0.25))
	Skills.cast(id, self, aim, target)
	skill_used.emit(id)
	changed.emit()
	return true


## Jedno trafienie: siła razy obrażenia, krytyki, trucizna z ostrza i efekty uboczne skilla.
func strike(enemy: Fighter, power: float, skill := {}) -> void:
	if not is_instance_valid(enemy) or not enemy.is_alive():
		return
	if not edge.is_empty():
		skill = edge.merged(skill, true)
	var critical := randf() < crit * factor("crit") + float(skill.get("crit", 0.0))
	var amount := damage * power * factor("damage") * randf_range(0.9, 1.1) * (1.8 if critical else 1.0)
	if skill.has("execute") and enemy.life < enemy.max_life * 0.35:
		amount *= float(skill["execute"])
	var color: Color = Color(skill.get("color", "ffffff")).lerp(Color.WHITE, 0.35)
	var loss := enemy.take(amount, self, critical, color)
	if skill.has("steal"):
		heal(loss * float(skill["steal"]))
	Fx.hit(enemy.body, enemy.centre(), color)
	if not enemy.is_alive():
		return
	if skill.has("stun"):
		enemy.add_effect("stun", skill["stun"])
	if skill.has("slow"):
		enemy.add_effect("slow", skill["slow"], {"speed": 0.45})
	if skill.has("burn"):
		enemy.burn(3.0, damage * float(skill["burn"]), self, color)
	if _effects.has("venom"):
		enemy.burn(3.0, damage * 0.3, self, Color("8fd14a"))
	if skill.has("knock"):
		var away := (enemy.body.global_position - body.global_position).normalized()
		enemy.push(away * float(skill["knock"]))


func _physics_process(delta: float) -> void:
	_push = _push.move_toward(Vector2.ZERO, 900.0 * delta)
	_rush_left -= delta
	_busy_left -= delta
	for id: String in _cooldowns.keys():
		_cooldowns[id][0] -= delta
		if _cooldowns[id][0] <= 0.0:
			_cooldowns.erase(id)
	for name_: String in _effects.keys():
		_effects[name_][0] -= delta
		if _effects[name_][0] <= 0.0:
			_effects.erase(name_)
			changed.emit()
	if not is_alive():
		return
	_calm += delta
	mana = minf(max_mana, mana + mana_regen * delta)
	# poza walką rany goją się dużo szybciej
	if life < max_life and life_regen > 0.0:
		_heal_part += life_regen * (4.0 if _calm > 6.0 else 1.0) * delta
		if _heal_part >= 1.0:
			life = mini(max_life, life + int(_heal_part))
			_heal_part -= int(_heal_part)
			changed.emit()
	if not _burns.is_empty():
		_burn_tick += delta
		if _burn_tick >= 0.5:
			_burn_tick = 0.0
			_tick_burns()


var _heal_part := 0.0


func _tick_burns() -> void:
	var sum := 0.0
	var from: Fighter
	var color := Color.WHITE
	for item: Array in _burns:
		sum += float(item[1]) * 0.5
		if is_instance_valid(item[2]):
			from = item[2]
		color = item[3]
		item[0] -= 0.5
	_burns = _burns.filter(func(item: Array) -> bool: return item[0] > 0.0)
	take(sum, from, false, color)


# ---------- wyszukiwanie ----------

static func of(node: Node) -> Fighter:
	for child in node.get_children():
		if child is Fighter:
			return child
	return null


## Najbliższy żywy członek drużyny team w zasięgu od punktu, albo null.
static func nearest(team_: int, at: Vector2, reach: float) -> Fighter:
	var best: Fighter = null
	var best_distance := reach
	for fighter in all:
		if fighter.team == team_ and fighter.is_alive() and not fighter.untouchable:
			var away := Combat.distance(at, fighter.body.global_position) - fighter.radius
			if away < best_distance:
				best = fighter
				best_distance = away
	return best


static func in_circle(team_: int, at: Vector2, reach: float) -> Array[Fighter]:
	var result: Array[Fighter] = []
	for fighter in all:
		if fighter.team == team_ and fighter.is_alive() \
				and Combat.distance(at, fighter.body.global_position) <= reach + fighter.radius:
			result.append(fighter)
	return result


func enemy_team() -> int:
	return MONSTERS if team == HEROES else HEROES
