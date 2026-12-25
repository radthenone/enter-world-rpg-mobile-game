class_name Household
extends RefCounted
## Spis budynków z całego świata i ludzi, którzy w nich mieszkają. Z niego misje wiedzą, kto może je zlecić i komu zanieść przesyłkę.
##
## Budynek: {room, place, kind (jak w FloorPlans), town, cell (próg), back (gdzie staje postać po wyjściu, w pikselach)}.

## Czynności z RoomDecor.spots, za którymi stoi konkretna osoba.
const HOSTS: Array[String] = ["karczmarz", "mistrz", "szambelan", "krol", "krolowa"]

static var _buildings: Array[Dictionary] = []
static var _people := {}


static func buildings() -> Array[Dictionary]:
	if _buildings.is_empty():
		WorldMap.build()
		var doors: Dictionary = preload("res://scripts/town/doors.gd").DOORS
		var names := {"ratusz": "Ratusz", "karczma": "Karczma", "kuznia": "Kuznia"}
		for item: Array in WorldMap.HOME_MARKS:
			var door: Array = doors[names[item[0]]]
			_add(Vector2(item[1], item[2]), door, door[2], door[3])
		for item: Array in WorldMap.BUILDINGS:
			_add(Vector2(item[1], item[2]), WorldMap.DOORS[item[0]], item[3], item[4])
	return _buildings


static func _add(centre: Vector2, door: Array, room: String, place: String) -> void:
	var step: Vector2 = centre + door[0] + door[1] * 0.65
	var town := Routes.town_at(step, 1.0)
	_buildings.append({"room": room, "place": place, "kind": "zamek" if room == "warownia" and place.begins_with("Zamek") else room,
			"town": "" if town.is_empty() else town[0], "cell": step, "back": Travel.iso(step.x, step.y)})


## Kto jest w budynku w miejscu, do którego da się dojść bez klucza: rola -> {level, id (pokój), room (nazwa pokoju)}.
## Gdy tę samą rolę ma kilka osób, liczy się pierwsza.
static func of(room: String, place: String, back: Vector2) -> Dictionary:
	var key := "%s|%s|%s" % [room, place, Vector2i(back) if room == "dom" else Vector2i.ZERO]
	if _people.has(key):
		return _people[key]
	var plan := FloorPlans.pick(room, place, back)
	var open := _open_rooms(plan)
	var result := {}
	for index in (plan["levels"] as Array).size():
		var level: Dictionary = plan["levels"][index]
		var doors: Array = FloorPlans.arcade(plan, level) if index == 0 else level["doors"]
		for id: String in level["rooms"]:
			if not open.has("%d%s" % [index, id]):
				continue
			var decor := RoomDecor.make(plan, id, level["rooms"][id], doors, level.get("stairs", []), plan["exit"] if index == 0 else null)
			var roles := decor.people.map(func(someone: Array) -> String: return someone[1])
			for spot: Array in decor.spots:
				if spot[2] in HOSTS:
					roles.append(spot[2])
			for role: String in roles:
				if role != "" and not result.has(role):
					result[role] = {"level": index, "id": id, "room": level["rooms"][id][5]}
	_people[key] = result
	return result


## Pokoje dostępne od wejścia bez otwierania zamków: "piętro+pokój".
static func _open_rooms(plan: Dictionary) -> Dictionary:
	var owner_of := {}
	for index in (plan["levels"] as Array).size():
		var rooms: Dictionary = plan["levels"][index]["rooms"]
		for id: String in rooms:
			for x in range(rooms[id][0], rooms[id][0] + rooms[id][2]):
				for y in range(rooms[id][1], rooms[id][1] + rooms[id][3]):
					owner_of[Vector3i(x, y, index)] = "%d%s" % [index, id]
	var ways: Array = []
	for index in (plan["levels"] as Array).size():
		var level: Dictionary = plan["levels"][index]
		for door: Array in level["doors"]:
			if door[3] != "okienko" and (door.size() < 5 or door[4] == ""):
				var cell := Vector3i(door[0], door[1], index)
				ways.append([owner_of.get(cell), owner_of.get(cell + (Vector3i(0, -1, 0) if door[2] == "n" else Vector3i(-1, 0, 0)))])
		if index == 0 and plan.has("arcade"):
			for id: String in ["polnoc", "poludnie", "zachod", "wschod"]:
				if level["rooms"].has(id):
					ways.append(["0" + plan["arcade"], "0" + id])
		for stair: Array in level.get("stairs", []):
			for other: Array in plan["levels"][stair[3]].get("stairs", []):
				if other[3] == index:
					ways.append([owner_of.get(Vector3i(stair[0], stair[1], index)), owner_of.get(Vector3i(other[0], other[1], stair[3]))])
	var result := {owner_of[Vector3i(plan["exit"][0], plan["exit"][1], 0)]: true}
	var grown := true
	while grown:
		grown = false
		for way: Array in ways:
			if way[0] != null and way[1] != null and result.has(way[0]) != result.has(way[1]):
				result[way[0]] = true
				result[way[1]] = true
				grown = true
	return result
