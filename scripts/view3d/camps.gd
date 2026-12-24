extends Node
## Grupy potworów na cmentarzu i w lesie za bramą. Powstają poza ekranem, a pokonane wracają po chwili.

const Iso := preload("iso.gd")
## Miejsce (metry jak w town.py), poziom, rodzaje potworów i opcje pierwszego z nich.
## Potwory stoją w mrocznych strefach (gloom w tools/blender3d/town.py), a bandyci w jasnym lesie.
const CAMPS := [
	[Vector2(14.5, -13.4), 1, ["szkielet", "szkielet", "szkielet"], {}],
	[Vector2(20.5, -17.0), 2, ["ghul", "ghul", "szkielet", "szkielet_lucznik"], {}],
	[Vector2(27.8, -16.6), 3, ["upior", "szkielet", "szkielet"], {"name": "Strażnik grobowca", "size": 1.25, "life": 2.6, "damage": 1.3, "xp": 3.0}],
	[Vector2(-5.5, -25.0), 1, ["bandyta", "bandyta"], {}],
	[Vector2(0.5, -34.5), 2, ["bandyta", "bandyta_lucznik", "bandyta"], {}],
	[Vector2(16.0, -27.5), 3, ["pajak", "pajak", "pajak"], {}],
	[Vector2(-16.5, -31.0), 4, ["bandyta", "bandyta", "bandyta_lucznik", "bandyta"], {"name": "Herszt bandytów", "size": 1.15, "life": 2.2, "damage": 1.2, "xp": 2.5}],
	[Vector2(-1.0, -43.0), 4, ["wilk", "wilk", "wilk", "wilk"], {"name": "Przywódca watahy", "size": 1.3, "life": 2.6, "damage": 1.3, "xp": 3.0, "tint": "ffb090"}],
	[Vector2(30.0, -29.0), 4, ["wilk", "wilk", "wilk"], {}],
	[Vector2(-24.0, -44.5), 5, ["golem"], {}],
	[Vector2(20.0, -36.5), 6, ["demon"], {"name": "Pan Kamiennego Kręgu", "boss": true, "size": 1.35, "life": 0.45}],
]
const NEAREST := 520.0
const FARTHEST := 1150.0
const FORGET := 1700.0
const RETURN_TIME := 90000

var player: Player
var units: Node2D

var _groups := {}
var _beaten := {}
var _tick := 0.0


func _physics_process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.3
	for i in CAMPS.size():
		var at := Iso.town(CAMPS[i][0].x, CAMPS[i][0].y)
		var away := Combat.distance(player.position, at)
		if _groups.has(i):
			var group: Array = _groups[i]
			group.assign(group.filter(func(node: Variant) -> bool: return is_instance_valid(node) and node.fighter.is_alive()))
			if group.is_empty():
				_groups.erase(i)
				_beaten[i] = Time.get_ticks_msec() + RETURN_TIME
			elif away > FORGET:
				for monster: Monster in group:
					monster.queue_free()
				_groups.erase(i)
		elif away > NEAREST and away < FARTHEST and int(_beaten.get(i, 0)) < Time.get_ticks_msec():
			_fill(i, at)
			return   # jedna grupa naraz, żeby gra nie szarpała


func _fill(i: int, at: Vector2) -> void:
	var kinds: Array = CAMPS[i][2]
	var group := []
	for k in kinds.size():
		var spot := at
		if k > 0:
			for attempt in 8:
				var way := at + Vector2.from_angle(TAU * (k + randf_range(-0.3, 0.3)) / (kinds.size() - 1.0)) * Vector2(1.0, 0.55) * randf_range(60.0, 115.0)
				if _is_free(way) and Combat.clear_line(units, at, way):
					spot = way
					break
		var options: Dictionary = CAMPS[i][3].duplicate() if k == 0 else {}
		options["zone"] = "cmentarz" if CAMPS[i][0].y > -22.0 else "las"
		group.append(Monster.spawn(units, kinds[k], CAMPS[i][1], spot, options))
	_groups[i] = group


func _is_free(at: Vector2) -> bool:
	var query := PhysicsShapeQueryParameters2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 20.0
	query.shape = circle
	query.transform = Transform2D(0.0, at)
	query.collision_mask = Combat.WALLS
	return units.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()
