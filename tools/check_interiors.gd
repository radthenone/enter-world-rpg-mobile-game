extends SceneTree
## Sprawdza wnętrza bez rysowania: czy przejścia leżą na granicy pokoi i czy do każdego pokoju, drzwi i miejsca rozmowy da się dojść.
## Uruchamianie: godot --headless --path . -s tools/check_interiors.gd

const STEP := 0.1
## Promień postaci w kafelkach z małym zapasem.
const BODY := 0.17


func _initialize() -> void:
	WorldMap.build()
	var places := {}
	for door: Array in preload("res://scripts/town/doors.gd").DOORS.values():
		places[[door[2], door[3], Vector2.ZERO]] = true
	for item: Array in WorldMap.BUILDINGS:
		places[[item[3], item[4], Vector2(item[1], item[2]) * 70.0 if item[3] == "dom" else Vector2.ZERO]] = true
	var used := {}
	var bad := 0
	for place: Array in places:
		var plan := FloorPlans.pick(place[0], place[1], place[2])
		used[plan["id"]] = used.get(plan["id"], 0) + 1
		for i in plan["levels"].size():
			for problem in _check(plan, i):
				bad += 1
				print("ERROR %s, %s, piętro %d: %s" % [place[1], plan["id"], i, problem])
	print("Budynki: %d, problemy: %d, użyte plany: %s" % [places.size(), bad, used])
	quit(1 if bad else 0)


func _check(plan: Dictionary, index: int) -> Array[String]:
	var problems: Array[String] = []
	var level: Dictionary = plan["levels"][index]
	var doors: Array = FloorPlans.arcade(plan, level) if index == 0 else level["doors"]
	var stairs: Array = level.get("stairs", [])
	var way_out: Variant = plan["exit"] if index == 0 else null
	var owner_of := {}
	for id: String in level["rooms"]:
		var room: Array = level["rooms"][id]
		for x in range(room[0], room[0] + room[2]):
			for y in range(room[1], room[1] + room[3]):
				if owner_of.has(Vector2i(x, y)):
					problems.append("pokoje %s i %s nachodzą na siebie" % [id, owner_of[Vector2i(x, y)]])
				owner_of[Vector2i(x, y)] = id
	var open := {}
	for door: Array in doors:
		var cell := Vector2i(door[0], door[1])
		var other := cell + (Vector2i.UP if door[2] == "n" else Vector2i.LEFT)
		if not owner_of.has(cell) or not owner_of.has(other) or owner_of.get(cell) == owner_of.get(other):
			problems.append("przejście %s nie leży między pokojami" % [door])
		for stair: Array in stairs:
			var steps := Rect2i(stair[0], stair[1], 1, 2) if stair[2] == "gora" else Rect2i(stair[0], stair[1] + 1, 1, 2)
			if steps.has_point(cell) or steps.has_point(other):
				problems.append("schody zasłaniają przejście %s" % [door])
		if door[3] != "okienko":
			open["%d,%d,%s" % [door[0], door[1], door[2]]] = true
	var solid: Array[Rect2] = []
	var goals: Array = []
	for id: String in level["rooms"]:
		var room: Array = level["rooms"][id]
		var decor := RoomDecor.make(plan, id, room, doors, stairs, way_out)
		if decor.items.size() < 3 and decor.theme not in ["cela", "galeria", "korytarz"]:
			problems.append("pokój %s jest pusty" % id)
		for item: Array in decor.items:
			var half := RoomDecor.half(item[0])
			if half != Vector2.ZERO:
				solid.append(Rect2(item[1] - half, half * 2.0))
		for spot: Array in decor.spots:
			goals.append([spot[0], spot[1], 0.55])
		if decor.theme == "pokoj_gracza" and decor._bed == Vector2.ZERO:
			problems.append("pokój gracza bez łóżka")
		goals.append(["pokój " + id, decor.area.get_center(), 1.6])
	for stair: Array in stairs:
		var up: bool = stair[2] == "gora"
		solid.append(Rect2(stair[0] + 0.98, stair[1] + (0.0 if up else 1.0), 0.12, 2.2))
		goals.append(["schody", Vector2(stair[0] + 0.5, stair[1] + (2.6 if up else 0.6)), 0.3])
	for cell: Vector2i in owner_of:
		for side: Array in [["n", Vector2i.UP], ["w", Vector2i.LEFT]]:
			var beyond: Variant = owner_of.get(cell + side[1])
			if beyond != owner_of[cell]:
				var n: bool = side[0] == "n"
				for span: Array in ([[0.0, 0.08], [0.92, 1.0]] if open.has("%d,%d,%s" % [cell.x, cell.y, side[0]]) else [[0.0, 1.0]]):
					solid.append(Rect2(cell.x + span[0], cell.y - 0.12, span[1] - span[0], 0.16) if n else Rect2(cell.x - 0.12, cell.y + span[0], 0.16, span[1] - span[0]))
	var blocked := {}
	for mark in solid:
		var wide := mark.grow(BODY)
		for x in range(ceili(wide.position.x / STEP), floori(wide.end.x / STEP) + 1):
			for y in range(ceili(wide.position.y / STEP), floori(wide.end.y / STEP) + 1):
				blocked[Vector2i(x, y)] = true
	var start := Vector2(way_out[0] + 0.5, way_out[1] + 0.25) if way_out else Vector2(stairs[0][0] + 0.5, stairs[0][1] + (2.85 if stairs[0][2] == "gora" else 0.5))
	var queue: Array[Vector2i] = [Vector2i((start / STEP).round())]
	var reached := {queue[0]: true}
	if blocked.has(queue[0]):
		problems.append("start jest zastawiony")
	while not queue.is_empty():
		var here: Vector2i = queue.pop_back()
		for way: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next := here + way
			if not reached.has(next) and not blocked.has(next) and owner_of.has(Vector2i((Vector2(next) * STEP).floor())):
				reached[next] = true
				queue.append(next)
	for goal: Array in goals:
		var near := false
		for point: Vector2i in reached:
			if (Vector2(point) * STEP).distance_to(goal[1]) < goal[2]:
				near = true
				break
		if not near:
			problems.append("nie da się dojść: %s" % goal[0])
	return problems
