extends SceneTree
## Sprawdza pory dnia: przebieg doby, zapis godziny, płomienie, blask okien i liczbę świateł na jednym płacie ziemi.
## Użycie: godot --headless --path . -s tools/check_day.gd

## Tyle świateł naraz rysuje silnik na jednej rzeczy.
const LIMIT := 16

var _errors := 0


func _init() -> void:
	_run.call_deferred()


func _expect(right: bool, what: String) -> void:
	if not right:
		_errors += 1
		print("BŁĄD: ", what)


func _run() -> void:
	var before := DayTime.hour()
	var jump := 0.0
	for minute in 24 * 60:
		DayTime._hour = minute / 60.0
		var sky := DayTime.sky()
		DayTime._hour = fposmod((minute + 1) / 60.0, 24.0)
		var next := DayTime.sky()
		jump = maxf(jump, absf(sky.r - next.r) + absf(sky.g - next.g) + absf(sky.b - next.b))
	_expect(jump < 0.03, "kolor nieba skacze o %.2f" % jump)
	DayTime._hour = 12.0
	_expect(DayTime.night() == 0.0 and DayTime.sky() == Color.WHITE, "południe nie jest jasne")
	DayTime._hour = 23.99
	DayTime.tick(1.0)
	_expect(DayTime.hour() < 1.0, "doba nie przechodzi przez północ")
	DayTime.set_hour(22.5)
	DayTime._hour = -1.0
	_expect(is_equal_approx(DayTime.hour(), 22.5), "godzina się nie zapisała")
	DayTime.sleep()
	_expect(DayTime.night() == 0.0, "po śnie nie jest dzień")
	DayTime.set_hour(22.5)
	Atmosphere.dark = 1.0

	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	var player: Player = main.get_node(^"Player")
	var world: World = main.get_node(^"World")
	var most := 0
	var where := ""
	for town: Array in WorldMap.TOWNS:
		var centre := (town[1] as Rect2).get_center()
		player.position = Travel.iso(centre.x, centre.y)
		world._refresh(true)
		await process_frame
		_expect(get_nodes_in_group(&"glow").size() > 0, "%s: brak świecących okien" % town[0])
		var lamps := get_nodes_in_group(&"lamp")
		for y in range(-12, 13):
			for x in range(-12, 13):
				var cell := centre.floor() + Vector2(x, y) * 2.0
				var patch := Rect2(Travel.iso(cell.x, cell.y) - Vector2(320, 0), Vector2(640, 320))
				var count := 1      # światło gracza
				for lamp: PointLight2D in lamps:
					var reach := 128.0 * lamp.texture_scale
					if patch.intersects(Rect2(lamp.global_position - Vector2.ONE * reach, Vector2.ONE * reach * 2.0)):
						count += 1
				if count > most:
					most = count
					where = town[0]
	_expect(most <= LIMIT, "%s: %d świateł na jednym płacie ziemi, silnik rysuje %d" % [where, most, LIMIT])
	print("Najwięcej świateł na płacie: %d (%s)" % [most, where])
	DayTime.set_hour(before)
	print("Pory dnia: %s" % ("ok" if _errors == 0 else "%d błędów" % _errors))
	quit(mini(_errors, 1))
