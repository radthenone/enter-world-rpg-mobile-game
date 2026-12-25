class_name Camp
extends Node2D
## Obozowisko w trasie: ognisko z kociołkiem, dwie kłody, namiot i śpiwory.
## Drużyna siada przy ogniu, a na noc kładzie się w namiocie i w śpiworach.

const SPACE := 118.0
const GONE := 900.0
const ART := "res://assets/world/%s.png"
## Miejsca przy ogniu w kafelkach od środka obozu i strona, w którą się patrzy.
const SEATS := [[Vector2(-0.3, 1.2), Vector2(0, -1)], [Vector2(0.34, 1.2), Vector2(0, -1)],
	[Vector2(-0.3, -1.2), Vector2(0, 1)], [Vector2(0.34, -1.2), Vector2(0, 1)]]
const TENT := Vector2(-2.0, 0.1)
## Tu staje gracz, gdy wstanie od ognia albo się obudzi.
const STAND := Vector2(1.0, 1.25)
const ROLLS := [Vector2(1.75, 0.45), Vector2(1.75, -0.45)]

static var active: Camp

var player: Player
var sleeping := false

var _rolls: Array[Sprite2D] = []


## Szuka równego, pustego miejsca przy graczu. Vector2.INF, gdy takiego nie ma.
static func find_space(player_: Player) -> Vector2:
	var space := player_.get_world_2d().direct_space_state
	var query := PhysicsShapeQueryParameters2D.new()
	var circle := CircleShape2D.new()
	circle.radius = SPACE
	query.shape = circle
	query.collision_mask = 1
	for ring: float in [0.0, 70.0, 140.0, 210.0]:
		for i in (1 if ring == 0.0 else 8):
			var at := player_.position + Vector2.from_angle(i * TAU / 8.0) * Vector2(ring, ring * 0.6)
			# w pionie ekranu obóz jest o połowę niższy
			query.transform = Transform2D(0.0, Vector2(1.0, 0.62), 0.0, at)
			if _dry(at) and space.intersect_shape(query, 1).is_empty():
				return at
	return Vector2.INF


static func _dry(at: Vector2) -> bool:
	var cell := WorldMap.cell_of(at)
	for y in range(-2, 3):
		for x in range(-2, 3):
			var kind := WorldMap.at(floori(cell.x) + x, floori(cell.y) + y)
			if kind == WorldMap.WATER or kind == WorldMap.COBBLE:
				return false
	return true


## Powód, dla którego nie można tu obozować, albo pusty napis.
static func refusal(player_: Player) -> String:
	if player_.get_parent() is Dungeon:
		return "W lochu odpoczniesz tylko przy ognisku w strefie spokoju: na poziomie 6 i 10."
	if not Routes.town_at(WorldMap.cell_of(player_.position), 2.0).is_empty():
		return "W mieście nie rozbijemy obozu. Lepiej poszukać karczmy."
	if Fighter.nearest(Fighter.MONSTERS, player_.global_position, 420.0) != null:
		return "Za blisko potworów. Najpierw trzeba się ich pozbyć."
	return ""


static func pitch(player_: Player, at: Vector2) -> Camp:
	if is_instance_valid(active):
		active.strike()
	var camp := Camp.new()
	camp.player = player_
	camp.position = at
	camp.y_sort_enabled = true
	player_.add_sibling(camp)
	active = camp
	return camp


func _ready() -> void:
	_prop("ognisko", Vector2.ZERO, Vector2(0.35, 0.35))
	add_child(Flame.new(true))
	_prop("kociol", Vector2(0.02, 0.02))
	_prop("kloda", Vector2(0, -1.2), Vector2(0.62, 0.14))
	_prop("kloda", Vector2(0, 1.2), Vector2(0.62, 0.14))
	_prop("namiot", TENT, Vector2(0.65, 0.55))
	for i in maxi(_crew().size() - 1, 0):
		_rolls.append(_prop("spiwor", ROLLS[i]))
	Atmosphere.light(self, Vector2(0, -12), Color(1.0, 0.55, 0.22), 1.6, 2.2).add_to_group(&"flame")
	var spot := TalkSpot.make("Obóz", CampMenu.open)
	add_child(spot)
	_seat_crew()


func _process(_delta: float) -> void:
	if position.distance_to(player.position) > GONE:
		strike()
	elif not sleeping and Fighter.nearest(Fighter.MONSTERS, global_position, 230.0) != null:
		strike()
		var hud := get_tree().get_first_node_in_group(&"talk_hud") as TalkHud
		if hud:
			hud.say("Drużyna", "Do broni! Potwory przy obozie!")


func _crew() -> Array[CompanionBody]:
	var crew := get_parent().get_node_or_null(^"PartyCrew") as PartyCrew
	var nobody: Array[CompanionBody] = []
	return crew.bodies if crew else nobody


func _seat_crew() -> void:
	var bodies := _crew()
	for i in bodies.size():
		var direction := _facing(i + 1)
		bodies[i].camping = true
		bodies[i].revive(1.0)
		bodies[i].jump(position + _iso(SEATS[i + 1][0]) + Player.SEAT_FRONT)
		bodies[i].visual.position = Player.seat_offset(direction)
		bodies[i].visual.set_motion(Vector2.ZERO)
		bodies[i].visual.seated = true
		bodies[i].visual.direction = direction


func seat_player() -> void:
	player.stand()
	player.position = position + _iso(STAND)
	player.sit(position + _iso(SEATS[0][0]), _facing(0))


func _facing(seat: int) -> int:
	var way: Vector2 = SEATS[seat][1]
	return NpcSheet.towards(_iso(way))


## Zwija obóz. Towarzysze wstają i idą dalej.
func strike() -> void:
	for body in _crew():
		body.camping = false
		body.visual.seated = false
		body.visual.position = Vector2.ZERO
	if player.seated:
		player.stand()
	if active == self:
		active = null
	queue_free()


## Noc: wszyscy znikają w namiocie i śpiworach, ekran ciemnieje, a rano drużyna jest wyleczona.
func sleep(hud: TalkHud) -> void:
	if sleeping:
		return
	sleeping = true
	player.stand()
	player.position = position + _iso(STAND)
	player.reset_physics_interpolation()
	player.visible = false
	player.set_physics_process(false)
	for body in _crew():
		body.visible = false
	for roll in _rolls:
		_show(roll, "spiwor_zajety")
	var night := ColorRect.new()
	night.color = Color(0.01, 0.01, 0.05, 0.0)
	night.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(night)
	var tween := night.create_tween()
	tween.tween_property(night, "color:a", 0.45, 1.2)
	tween.tween_interval(1.6)
	tween.tween_property(night, "color:a", 1.0, 0.8)
	tween.tween_callback(func() -> void: _wake(hud))
	tween.tween_interval(0.5)
	tween.tween_property(night, "color:a", 0.0, 1.0)
	tween.tween_callback(night.queue_free)


func _wake(hud: TalkHud) -> void:
	sleeping = false
	player.visible = true
	player.set_physics_process(true)
	for roll in _rolls:
		_show(roll, "spiwor")
	for body in _crew():
		body.visible = true
	_seat_crew()
	CampMenu.rest(hud)
	save()


func save() -> bool:
	return SavePoint.save("", player.position)


func _iso(cell: Vector2) -> Vector2:
	return Travel.iso(cell.x, cell.y)


func _prop(kind: String, cell: Vector2, half := Vector2.ZERO) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.position = _iso(cell)
	sprite.centered = false
	sprite.scale = Vector2(0.5, 0.5)
	_show(sprite, kind)
	add_child(sprite)
	if half != Vector2.ZERO:
		var body := StaticBody2D.new()
		body.position = sprite.position
		body.add_child(World._collision(World._box(Vector2.ZERO, half)))
		add_child(body)
	return sprite


func _show(sprite: Sprite2D, kind: String) -> void:
	sprite.texture = load(ART % kind)
	sprite.offset = World.art_offset(kind)
