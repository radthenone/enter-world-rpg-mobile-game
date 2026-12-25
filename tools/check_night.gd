extends SceneTree
## Sprawdza noc mieszkańców: drogi do drzwi, wieczorny powrót i poranne wyjście, dzwonki przy straganach oraz to, czy we wnętrzach
## zostaje nocą każdy, kto może mieć misję albo czekać na przesyłkę.
## Użycie: godot --headless --fixed-fps 30 --path . -s tools/check_night.gd (godzina gracza wraca na koniec)

const CITY := "Królewska Skała"

var _errors := 0


func _init() -> void:
	_run.call_deferred()


func _expect(right: bool, what: String) -> void:
	if not right:
		_errors += 1
		print("BŁĄD: ", what)


func _run() -> void:
	WorldMap.build()
	var before := DayTime.hour()
	await _outside()
	await _inside()
	DayTime.set_hour(before)
	print("Noc mieszkańców: %s" % ("ok" if _errors == 0 else "%d błędów" % _errors))
	quit(mini(_errors, 1))


func _outside() -> void:
	DayTime._hour = 12.0
	var city: Rect2 = Routes.town_named(CITY)[1]
	Travel.return_position = Travel.iso(city.get_center().x, city.get_center().y + 4.0)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	var crowd: Crowd = main.get_node(^"Crowd")
	for town: Array in WorldMap.TOWNS:
		_roads(town, main.get_node(^"Town"))
	await _wait(5)
	var full := crowd._residents.size()
	_expect(full > 20, "za dnia tylko %d osób" % full)
	var stalls := crowd._posts.values().filter(func(post: Node) -> bool: return post is StallPost)
	_expect(not stalls.is_empty(), "brak straganów")
	for post: StallPost in stalls:
		_expect(post._merchant != null and post._bell == null, "za dnia stragan bez kupca")
	# wieczór: tłum rusza do domów i po chwili znika
	Engine.time_scale = 10.0
	DayTime._hour = 21.0
	await _wait(5)
	_expect(crowd._residents.size() < full, "wieczorem nikt nie wraca")
	_expect(crowd._leaving.any(func(someone: Variant) -> bool: return is_instance_valid(someone) and someone._path.size() > 3), "nikt nie idzie do drzwi")
	DayTime._hour = 23.0
	await _wait(700)
	_expect(crowd._residents.all(func(someone: Resident) -> bool: return someone.look == "straznik"), "nocą na ulicy jest ktoś poza strażą")
	_expect(crowd._leaving.is_empty(), "%d osób nie doszło do domu" % crowd._leaving.size())
	print("Na ulicy w dzień: %d, w nocy: %d" % [full, crowd._residents.size()])
	var hud: TalkHud = get_first_node_in_group(&"talk_hud")
	for post: StallPost in stalls:
		_expect(post._merchant == null and post._bell != null, "nocą kupiec nie śpi")
		post._ring(hud)
		_expect(post._merchant.shop == post.kind and Errands.id_of(post._merchant.giver) == Errands.id_of(post.who), "obudzony kupiec nie handluje")
	await _wait(900)
	DayTime._hour = 6.9
	await _wait(700)
	_expect(crowd._residents.size() > full / 2, "rano na ulicy tylko %d osób" % crowd._residents.size())
	for post: StallPost in stalls:
		_expect(post._merchant != null and post._bell == null and post._merchant.position.distance_to(Travel.iso(post._place().x, post._place().y)) < 2.0, "rano kupiec nie wrócił do straganu")
	Engine.time_scale = 1.0
	main.queue_free()
	await process_frame


func _wait(frames: int) -> void:
	var crowd: Crowd = current_scene.get_node(^"Crowd")
	for i in frames:
		var hour := DayTime._hour
		await process_frame
		crowd._tick = minf(crowd._tick, 0.05)
		DayTime._hour = hour


## Z prawie każdej ulicy i od każdego straganu da się dojść do jakichś drzwi.
func _roads(town: Array, home: Node2D) -> void:
	var ways := HomeWays.make(town, home)
	_expect(not ways.doors.is_empty(), "%s: brak drzwi" % town[0])
	var grid := Routes.walk_grid(town, home)
	var lost := 0
	var tried := 0
	for y in range(grid.region.position.y, grid.region.end.y, 5):
		for x in range(grid.region.position.x, grid.region.end.x, 5):
			if not grid.is_point_solid(Vector2i(x, y)):
				tried += 1
				lost += int(ways.to_door(Vector2(x + 0.5, y + 0.5)).is_empty())
	_expect(lost <= tried * 0.1, "%s: %d z %d miejsc bez drogi do domu" % [town[0], lost, tried])
	for stall in Shops.stalls():
		if stall["town"] == town[0]:
			_expect(not ways.from_door(stall["cell"] + Vector2(0.95, 0.25)).is_empty(), "%s: kupiec nie ma drogi do straganu" % town[0])


func _inside() -> void:
	DayTime._hour = 1.0
	var seen := {}
	var asleep := 0
	var beds := 0
	for house in Household.buildings():
		var plan := FloorPlans.pick(house["room"], house["place"], house["back"])
		if seen.get(plan["id"], 0) >= 2:
			continue
		seen[plan["id"]] = seen.get(plan["id"], 0) + 1
		Travel.room = house["room"]
		Travel.place = house["place"]
		Travel.return_position = house["back"]
		var room: Node2D = load("res://scenes/interior.tscn").instantiate()
		root.add_child(room)
		current_scene = room
		var people := Household.of(house["room"], house["place"], house["back"])
		for level in (plan["levels"] as Array).size():
			if level > 0:
				room._show_level(level)
			var here := {}
			for someone: Resident in room._floor.find_children("*", "Resident", true, false):
				if not someone.giver.is_empty():
					here[someone.role] = true
				if someone.asleep:
					asleep += 1
					beds += int(someone._head != null)
					_expect(someone.talk_label() == "Obudź", "śpiącego nie da się obudzić")
			for role: String in people:
				if people[role]["level"] == level and role not in Household.HOSTS:
					_expect(here.has(role), "%s: nocą brakuje: %s" % [house["place"], role])
		DayTime._hour = 9.0
		room._change_shift()
		for someone: Node in room._floor.find_children("*", "Resident", true, false):
			_expect(someone.is_queued_for_deletion() or not someone.asleep, "%s: rano ktoś śpi" % house["place"])
		DayTime._hour = 1.0
		room.queue_free()
		await process_frame
	Travel.return_position = Vector2.INF
	_expect(beds > 0, "nikt nie śpi w łóżku")
	print("Śpiący: %d, w łóżkach: %d" % [asleep, beds])
