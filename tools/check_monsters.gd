extends SceneTree
## Sprawdza potwory bez rysowania: modele i ruchy, skille, klasy, liczebność przy zleceniach i otwarte polany.
## Uruchamianie: godot --headless --path . -s tools/check_monsters.gd (ok. 10 s)

const MODELS := "res://assets/3d/models/monsters/"

var _bad := 0


func _initialize() -> void:
	WorldMap.build()
	var known := {}
	for kind: String in Monsters.ALL:
		var data: Dictionary = Monsters.ALL[kind]
		for id: String in data["skills"] + ([data["burst"]] if data.has("burst") else []):
			_expect(Skills.ALL.has(id), "%s: nie ma skilla %s" % [kind, id])
		if data["art"] != "bandyta" and not known.has(data["art"]):
			known[data["art"]] = true
			var model: Node = (load(MODELS + data["art"] + ".glb") as PackedScene).instantiate()
			var anim: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
			for id: StringName in [&"idle", &"walk", &"attack", &"death"]:
				_expect(anim.has_animation(id), "%s: brak ruchu %s" % [data["art"], id])
			_expect(ResourceLoader.exists(MODELS + data["art"] + ".png"), "%s: brak tekstury" % data["art"])
			model.free()
	var ranks := []
	ranks.resize(Monsters.RANKS.size())
	ranks.fill(0)
	for i in 20000:
		var rank := Monsters.roll_rank("wilk", 1 + i % 40)
		ranks[rank] += 1
		_expect(Monsters.roll_traits(rank).size() <= 3, "za dużo cech")
	print("Klasy wilków z poziomów 1-40: ", ranks)
	# stado musi być większe niż najtrudniejsze zlecenie na danym terenie pozwala wybić naraz
	_expect(Wilds.HERD > Wilds.SPARE and Wilds.MOST <= Wilds.LIMIT, "złe liczby stada")
	for base in [1, 10, 30]:
		for hero in [1, 10, 25, 60]:
			var level := Monsters.world_level(base, hero)
			_expect(level >= base and level >= hero - 2 and level <= Monsters.MAX_LEVEL, "zły poziom świata %d/%d: %d" % [base, hero, level])
	_glades()
	print("Potwory: %d, modele: %d, problemy: %d" % [Monsters.ALL.size(), known.size(), _bad])
	quit(1 if _bad else 0)


## Na polanach i wokół pól nie może być drzew ani krzaków.
func _glades() -> void:
	var lairs := 0
	var keys := {}
	var size := WorldMap.LAIR
	for y in range(WorldMap.RECT.position.y / size, WorldMap.RECT.end.y / size + 1):
		for x in range(WorldMap.RECT.position.x / size, WorldMap.RECT.end.x / size + 1):
			var spot := WorldMap.lair(Vector2i(x, y))
			if spot != Vector2.INF:
				lairs += 1
				keys[spot] = true
	var crowded := 0
	for spot: Vector2 in keys:
		var plants := 0
		for y in range(floori((spot.y - 4) / WorldMap.CHUNK), floori((spot.y + 4) / WorldMap.CHUNK) + 1):
			for x in range(floori((spot.x - 4) / WorldMap.CHUNK), floori((spot.x + 4) / WorldMap.CHUNK) + 1):
				for item: Array in WorldMap.items(Vector2i(x, y)):
					var thing: String = item[0]
					if (thing.begins_with("drzewo") or thing.begins_with("sosna") or thing == "krzak") and Vector2(item[1], item[2]).distance_to(spot) < 4.0:
						plants += 1
		crowded += int(plants > 1)
	_expect(lairs > 80, "za mało legowisk: %d" % lairs)
	_expect(crowded == 0, "zarośnięte polany: %d" % crowded)
	print("Legowiska w lasach: %d" % lairs)


func _expect(fine: bool, problem: String) -> void:
	if not fine:
		_bad += 1
		print("ERROR " + problem)
