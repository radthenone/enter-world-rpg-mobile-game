class_name Wilds
extends Node2D
## Potwory na dużej mapie: watahy na leśnych polanach (WorldMap.lair) oraz stada na polach i cmentarzach.
##
## Powstają tylko w pobliżu gracza i poza ekranem. Rozbita wataha wraca po RETURN_TIME, a na polach i cmentarzach
## nowe potwory schodzą się na bieżąco, więc zawsze jest ich więcej, niż wymaga zlecenie.
## Im dalej od Popielnego Rynku, tym wyższy poziom; razem z bohaterem rośnie też cały świat (Monsters.world_level).

## Odległości po ziemi w pikselach: bliżej nic się nie pojawia, dalej grupa znika.
const NEAREST := 520.0
const FARTHEST := 1350.0
const FORGET := 1900.0
const LIMIT := 34
const RETURN_TIME := 150000
## Pola i cmentarze: ile potworów naraz, ile ponad to, co zostało do zlecenia, i co ile ms przychodzą dwa nowe.
const HERD := 14
const SPARE := 5
const MOST := 24
const REFILL_TIME := 14000
const TILES_PER_LEVEL := 11.0
const START := Vector2(11, 11)

## Legowisko -> czas (ms), po którym wataha może wrócić. Pamiętane także po wyjściu z budynku.
static var beaten := {}

## Legowisko (Vector2i) albo nazwa pola -> {"at", "monsters", "full" (stado już się zebrało), "next" (kiedy uzupełnić)}.
var _packs := {}
var _tick := 0.0
var _count := 0

@onready var _player: Player = $"../Player"


func _ready() -> void:
	Combat.bus().monster_killed.connect(_on_killed)


func _exit_tree() -> void:
	Combat.bus().monster_killed.disconnect(_on_killed)


## Poziom okolicy bez uwzględnienia bohatera.
static func level_at(cell: Vector2) -> int:
	return clampi(1 + int((cell.distance_to(START) - 12.0) / TILES_PER_LEVEL), 1, 30)


static func in_town(cell: Vector2, margin := 0.0) -> bool:
	for town: Array in WorldMap.TOWNS:
		if (town[1] as Rect2).grow(margin).has_point(cell):
			return true
	return false


func _physics_process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.4
	# w miastach jest bezpiecznie: potwory odpuszczają pościg
	for hero in Fighter.all:
		if hero.team == Fighter.HEROES:
			hero.untouchable = in_town(WorldMap.cell_of(hero.body.global_position), 0.5)
	var here := _player.position
	_count = 0
	for key: Variant in _packs.keys():
		var pack: Array = _packs[key]["monsters"]
		pack.assign(pack.filter(func(node: Variant) -> bool: return is_instance_valid(node) and node.is_in_group(&"monsters")))
		if Combat.distance(here, _packs[key]["at"]) > FORGET:
			for monster: Monster in pack:
				monster.queue_free()
			_packs.erase(key)
		elif key is Vector2i and _is_wrong(pack, _packs[key]["at"]):
			for monster: Monster in pack:
				monster.queue_free()
			_packs.erase(key)
		else:
			_count += pack.size()
	if _count >= LIMIT:
		return
	# najwyżej jedna mała grupa naraz, żeby gra nie szarpała
	for zone: Array in WorldMap.WILDS:
		if _tend_zone(zone):
			return
	var cell := Vector2i((WorldMap.cell_of(here) / WorldMap.LAIR).floor())
	for y in range(cell.y - 2, cell.y + 3):
		for x in range(cell.x - 2, cell.x + 3):
			var key := Vector2i(x, y)
			if _packs.has(key) or int(beaten.get(key, 0)) > Time.get_ticks_msec():
				continue
			var spot := WorldMap.lair(key)
			if spot != Vector2.INF and _in_reach(spot):
				_fill_forest(key, spot)
				return


## Wataha sprzed przyjęcia misji stoi w zaznaczonym miejscu, a nikt z niej się nie liczy: poza ekranem ustępuje właściwej.
func _is_wrong(pack: Array, at: Vector2) -> bool:
	var prey := QuestMarks.prey_at(WorldMap.cell_of(at))
	return not prey.is_empty() and Combat.distance(_player.position, at) > NEAREST + 100.0 and not pack.any(func(monster: Monster) -> bool:
		return is_instance_valid(monster.target) or prey.any(func(kind: String) -> bool: return monster.kind.begins_with(kind)))


func _in_reach(cell: Vector2) -> bool:
	var away := Combat.distance(_player.position, Travel.iso(cell.x, cell.y))
	return away > NEAREST and away < FARTHEST


static func _is_wild(cell: Vector2) -> bool:
	return WorldMap.is_wild(cell)


## Watahy, które mogą mieszkać w tej okolicy.
static func forest_kinds(cell: Vector2) -> Array:
	var level := level_at(cell)
	var result := []
	if WorldMap.snow(cell.x, cell.y) > 0.45:
		result = [["wilk", "wilk", "wilk", "wilk", "wilk"], ["upior", "wilk", "wilk", "wilk"], ["golem", "golem", "upior"], ["troll", "wilk", "wilk"], ["troll", "troll"]]
		if level >= 12:
			result.append(["smok"])
	elif WorldMap.swamp(cell.x, cell.y) > 0.3:
		result = [["pajak", "pajak", "pajak", "pajak"], ["ghul", "ghul", "ghul", "ghul"], ["upior", "ghul", "ghul"],
				["chitynowiec", "chitynowiec", "chitynowiec"], ["plugawiec", "plugawiec", "plugawiec", "plugawiec", "chitynowiec"]]
	elif cell.distance_to(Vector2(-75, -85)) < 55.0:
		result = [["demon", "demon"], ["szkielet", "szkielet", "szkielet", "szkielet_lucznik", "szkielet_lucznik"], ["ghul", "ghul", "ghul", "upior"],
				["lawowiec", "skorpion", "skorpion"], ["lawowiec", "demon"], ["smok"]]
	else:
		result = [["wilk", "wilk", "wilk", "wilk", "wilk"], ["pajak", "pajak", "pajak", "pajak"], ["bandyta", "bandyta", "bandyta_lucznik", "bandyta", "bandyta_lucznik"],
				["goblin", "goblin", "goblin", "goblin", "goblin"], ["plugawiec", "plugawiec", "plugawiec", "plugawiec", "plugawiec"], ["nietoperz", "nietoperz", "nietoperz", "nietoperz"]]
		if level >= 3:
			result.append_array([["dzik", "dzik", "dzik"], ["goblin_szaman", "goblin", "goblin", "goblin", "goblin"]])
		if level >= 7:
			result.append_array([["drzewiec", "drzewiec"], ["skorpion", "skorpion", "skorpion"], ["troll", "goblin", "goblin", "goblin_szaman"]])
	return result


## Małe grupy, z których składa się stado na polu albo cmentarzu.
static func zone_kinds(zone: String, level: int) -> Array:
	if zone == "cmentarz":
		var result := [["szkielet", "szkielet", "szkielet_lucznik"], ["ghul", "szkielet"], ["szkielet", "szkielet", "nietoperz"]]
		if level >= 3:
			result.append_array([["upior", "szkielet"], ["ghul", "ghul"], ["upior", "ghul", "szkielet_lucznik"]])
		return result
	var result := [["wilk", "wilk", "wilk"], ["pajak", "pajak"], ["bandyta", "bandyta_lucznik"], ["goblin", "goblin", "goblin"], ["plugawiec", "plugawiec", "plugawiec"]]
	if level >= 3:
		result.append_array([["dzik", "dzik"], ["bandyta", "bandyta", "bandyta_lucznik"], ["goblin_szaman", "goblin", "goblin"]])
	if level >= 8:
		result.append_array([["skorpion", "skorpion"], ["troll"]])
	return result


## Wybiera grupę, a gdy bohater ma zlecenie na potwora, który tu żyje, zwykle właśnie jego.
## W miejscu zaznaczonym na mapie (prey) zawsze ten, na którego wysyła misja.
static func _choose(choices: Array, prey: Array) -> Array:
	var wanted := prey if not prey.is_empty() else Missions.hunted().keys()
	if not wanted.is_empty() and (not prey.is_empty() or randf() < 0.65):
		var fitting := choices.filter(func(kinds: Array) -> bool:
			return kinds.any(func(kind: String) -> bool: return wanted.any(func(prey: String) -> bool: return kind.begins_with(prey))))
		if not fitting.is_empty():
			choices = fitting
	return choices.pick_random()


func _fill_forest(key: Vector2i, spot: Vector2) -> void:
	var kinds: Array = _choose(forest_kinds(spot), QuestMarks.prey_at(spot)).duplicate()
	var level := _level(spot)
	# na początku watahy są mniejsze
	kinds.resize(mini(kinds.size(), 3 if level < 3 else (4 if level < 6 else 9)))
	_packs[key] = {"at": Travel.iso(spot.x, spot.y), "monsters": _place(spot, kinds, 2.6, "las", 0.16)}


## Zbiera stado na polu albo cmentarzu po jednej grupie, a potem uzupełnia straty. Zwraca true, gdy kogoś dodał.
func _tend_zone(zone: Array) -> bool:
	var area: Rect2 = zone[1]
	var at := Travel.iso(area.get_center().x, area.get_center().y)
	if Combat.distance(_player.position, at) > FARTHEST:
		return false
	if not _packs.has(zone[0]):
		_packs[zone[0]] = {"at": at, "monsters": [] as Array[Monster], "full": false, "next": 0}
	var pack: Dictionary = _packs[zone[0]]
	var now := Time.get_ticks_msec()
	if pack["monsters"].size() >= clampi(Missions.missing_in(zone[2]) + SPARE, HERD, MOST):
		pack["full"] = true
		pack["next"] = now + REFILL_TIME
		return false
	if now < int(pack["next"]):
		return false
	# stado chodzi po całym polu i po otwartym terenie wokół niego
	var wide := area.grow(WorldMap.OPEN_GROUND - 1.5)
	for attempt in 8:
		var spot := Vector2(randf_range(wide.position.x, wide.end.x), randf_range(wide.position.y, wide.end.y))
		if Combat.distance(_player.position, Travel.iso(spot.x, spot.y)) < NEAREST or in_town(spot, 4.0):
			continue
		var kinds: Array = _choose(zone_kinds(zone[2], _level(area.get_center())), QuestMarks.prey_at(area.get_center()))
		var fresh := _place(spot, kinds.slice(0, 2) if pack["full"] else kinds, 1.6, zone[2], 0.08)
		if not fresh.is_empty():
			pack["monsters"].append_array(fresh)
			if pack["full"]:
				pack["next"] = now + REFILL_TIME
			return true
	return false


static func _level(cell: Vector2) -> int:
	return Monsters.world_level(level_at(cell), Hero.current().progress.level)


## Stawia grupę wokół punktu. leader to szansa, że prowadzi ją silniejszy przywódca.
func _place(spot: Vector2, kinds: Array, spread: float, zone: String, leader: float) -> Array[Monster]:
	var monsters: Array[Monster] = []
	var level := _level(spot)
	for i in kinds.size():
		var at := Vector2.INF
		for attempt in 6:
			var cell := spot + Vector2(randf_range(-spread, spread), randf_range(-spread, spread))
			if WorldMap.at(floori(cell.x), floori(cell.y)) != WorldMap.WATER and _is_free(Travel.iso(cell.x, cell.y)):
				at = Travel.iso(cell.x, cell.y)
				break
		if at == Vector2.INF:
			continue
		var options := {"zone": zone}
		if i == 0 and randf() < leader:
			options.merge({"name": "Przywódca: " + Monsters.ALL[kinds[i]]["name"], "size": 1.25, "life": 1.9, "damage": 1.15, "xp": 2.0,
					"rank_up": 2, "tint": "ffb090"})
		monsters.append(Monster.spawn(self, kinds[i], maxi(1, level + randi_range(-1, 1)), at, options))
	return monsters


func _is_free(at: Vector2) -> bool:
	var query := PhysicsShapeQueryParameters2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 22.0
	query.shape = circle
	query.transform = Transform2D(0.0, at)
	query.collision_mask = Combat.WALLS
	return get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func _on_killed(monster: Monster) -> void:
	for key: Variant in _packs:
		var pack: Array = _packs[key]["monsters"]
		if monster in pack:
			pack.erase(monster)
			if key is Vector2i and pack.is_empty():
				beaten[key] = Time.get_ticks_msec() + RETURN_TIME
			return
