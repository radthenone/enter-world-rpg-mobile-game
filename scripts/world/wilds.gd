class_name Wilds
extends Node2D
## Potwory na dużej mapie: watahy w lasach oraz grupy na polach i cmentarzach.
##
## Powstają tylko w pobliżu gracza i poza ekranem. Rozbita grupa wraca po kilku minutach.
## Im dalej od Popielnego Rynku, tym wyższy poziom.

## Bok kwadratu lasu, w którym może mieszkać jedna wataha (kafelki).
const CELL := 13
## Odległości po ziemi w pikselach: bliżej nic się nie pojawia, dalej grupa znika.
const NEAREST := 430.0
const FARTHEST := 1050.0
const FORGET := 1600.0
const LIMIT := 24
const RETURN_TIME := 240000
## Pola i cmentarze szybciej wracają do życia, bo wysyła tam gildia.
const ZONE_RETURN_TIME := 120000
const TILES_PER_LEVEL := 11.0
const START := Vector2(11, 11)

## Grupa -> czas (ms), po którym może wrócić. Pamiętane także po wyjściu z budynku.
static var _beaten := {}

var _packs := {}
var _tick := 0.0
var _count := 0

@onready var _player: Player = $"../Player"


func _ready() -> void:
	Combat.bus().monster_killed.connect(_on_killed)


func _exit_tree() -> void:
	Combat.bus().monster_killed.disconnect(_on_killed)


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
	for key: Variant in _packs.keys():
		var pack: Array = _packs[key]["monsters"]
		pack.assign(pack.filter(func(node: Variant) -> bool: return is_instance_valid(node) and node.fighter.is_alive()))
		if Combat.distance(here, _packs[key]["at"]) > FORGET:
			for monster: Monster in pack:
				monster.queue_free()
			_packs.erase(key)
	_count = 0
	for pack: Dictionary in _packs.values():
		_count += pack["monsters"].size()
	if _count >= LIMIT:
		return
	for zone: Array in WorldMap.WILDS:
		var area: Rect2 = zone[1]
		if _wanted(zone[0], area.get_center()):
			_fill_zone(zone)
			return   # najwyżej jedna grupa naraz, żeby gra nie szarpała
	var cell := Vector2i((WorldMap.cell_of(here) / CELL).floor())
	for y in range(cell.y - 3, cell.y + 4):
		for x in range(cell.x - 3, cell.x + 4):
			var key := Vector2i(x, y)
			var random := RandomNumberGenerator.new()
			random.seed = hash(key) + 17
			var spot := (Vector2(key) + Vector2(random.randf_range(0.25, 0.75), random.randf_range(0.25, 0.75))) * CELL
			if random.randf() < 0.72 and _wanted(key, spot) and _is_wild(spot):
				_fill_forest(key, spot, random)
				return


func _wanted(key: Variant, cell: Vector2) -> bool:
	if _packs.has(key) or int(_beaten.get(key, 0)) > Time.get_ticks_msec():
		return false
	var away := Combat.distance(_player.position, Travel.iso(cell.x, cell.y))
	return away > NEAREST and away < FARTHEST


static func _is_wild(cell: Vector2) -> bool:
	if not Rect2(WorldMap.RECT).grow(-4).has_point(cell) or in_town(cell, 6.0):
		return false
	for zone: Array in WorldMap.WILDS:
		if (zone[1] as Rect2).grow(4.0).has_point(cell):
			return false
	return WorldMap.at(floori(cell.x), floori(cell.y)) == WorldMap.SOIL


## Kto mieszka w tej okolicy.
static func _forest_kinds(cell: Vector2) -> Array:
	if WorldMap.snow(cell.x, cell.y) > 0.45:
		return [["wilk", "wilk", "wilk"], ["upior", "wilk", "wilk"], ["golem"]]
	if WorldMap.swamp(cell.x, cell.y) > 0.3:
		return [["pajak", "pajak", "pajak"], ["ghul", "ghul"], ["upior", "ghul"]]
	if cell.distance_to(Vector2(-75, -85)) < 55.0:
		return [["demon"], ["szkielet", "szkielet", "szkielet_lucznik"], ["ghul", "ghul", "upior"]]
	return [["wilk", "wilk", "wilk"], ["wilk", "wilk"], ["pajak", "pajak"], ["bandyta", "bandyta", "bandyta_lucznik"], ["pajak", "pajak", "pajak"]]


func _fill_forest(key: Vector2i, spot: Vector2, random: RandomNumberGenerator) -> void:
	var choices := _forest_kinds(spot)
	var kinds: Array = choices[random.randi() % choices.size()]
	_place(key, spot, kinds, 1.4, "las", random)


func _fill_zone(zone: Array) -> void:
	var random := RandomNumberGenerator.new()
	random.randomize()
	var area: Rect2 = zone[1]
	var level := level_at(area.get_center())
	var kinds := ["wilk", "wilk", "wilk", "pajak", "pajak"] if random.randf() < 0.5 else ["bandyta", "bandyta", "bandyta_lucznik", "bandyta"]
	if zone[2] == "cmentarz":
		kinds = ["szkielet", "szkielet", "ghul", "szkielet", "szkielet_lucznik", "szkielet", "ghul", "szkielet_lucznik"]
		if level >= 3:
			kinds[1] = "upior"
			kinds[7] = "upior"
	_place(zone[0], area.get_center() + Vector2(0, 1.0), kinds, 3.4, zone[2], random)


func _place(key: Variant, spot: Vector2, kinds: Array, spread: float, zone: String, random: RandomNumberGenerator) -> void:
	var monsters: Array[Monster] = []
	var level := level_at(spot)
	for i in kinds.size():
		var at := Vector2.INF
		for attempt in 6:
			var cell := spot + Vector2(random.randf_range(-spread, spread), random.randf_range(-spread, spread))
			if WorldMap.at(floori(cell.x), floori(cell.y)) != WorldMap.WATER and _is_free(Travel.iso(cell.x, cell.y)):
				at = Travel.iso(cell.x, cell.y)
				break
		if at == Vector2.INF:
			continue
		var options := {"zone": zone}
		# czasem grupę prowadzi silniejszy przywódca
		if i == 0 and random.randf() < 0.14:
			options.merge({"name": "Przywódca: " + Monsters.ALL[kinds[i]]["name"], "size": 1.3, "life": 2.6, "damage": 1.3, "xp": 3.0, "tint": "ffb090"})
		monsters.append(Monster.spawn(self, kinds[i], maxi(1, level + random.randi_range(-1, 1)), at, options))
	_packs[key] = {"at": Travel.iso(spot.x, spot.y), "monsters": monsters}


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
			if pack.is_empty():
				_beaten[key] = Time.get_ticks_msec() + (ZONE_RETURN_TIME if key is String else RETURN_TIME)
			return
