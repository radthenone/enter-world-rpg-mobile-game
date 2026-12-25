extends SceneTree
## Sprawdza układy lochów bez rysowania: czy każdy poziom się układa, ma sale z bramami i czy wszędzie da się dojść.
## Uruchamianie: godot --headless --path . -s tools/check_dungeons.gd [-- KRAINA POZIOM] (z argumentami rysuje plan w konsoli)

const SEEDS := 6
const SIGNS := {"up": "<", "down": ">", "chest": "$", "pack": "M", "gate": "+", "fire": "*", "prop": "o"}


func _initialize() -> void:
	var wanted := OS.get_cmdline_user_args()
	if wanted.size() == 2:
		_draw(DungeonLevel.make(7, int(wanted[1]), wanted[0]))
		quit()
		return
	var bad := 0
	var totals := {}
	var slowest := 0
	for theme in DungeonThemes.KINDS:
		for depth in range(1, DungeonLevel.LAST + 1):
			for i in SEEDS:
				var from := Time.get_ticks_msec()
				var level := DungeonLevel.make(1000 + i * 77, depth, theme)
				slowest = maxi(slowest, Time.get_ticks_msec() - from)
				var problem := _problem(level)
				if not problem.is_empty():
					bad += 1
					print("ERROR %s, poziom %d, ziarno %d: %s" % [theme, depth, i, problem])
				elif depth < DungeonLevel.LAST and not DungeonLevel.is_rest(depth):
					for pair: Array in [["sale", level.rooms.size()], ["bramy", level.gates.size()], ["grupy", level.packs.size()], ["skrzynie", level.chests.size()], ["poziomy", 1]]:
						totals[pair[0]] = totals.get(pair[0], 0) + pair[1]
	print("Problemy: %d, najdłuższe układanie: %d ms, razem: %s" % [bad, slowest, totals])
	quit(1 if bad else 0)


func _problem(level: DungeonLevel) -> String:
	if level == null:
		return "nie ułożył się"
	var steps := level.distances(level.start)
	if level.depth == DungeonLevel.LAST:
		return "" if steps.has(level.boss) else "nie ma dojścia do bossa"
	if not steps.has(level.down + Vector2i(-1, 0)):
		return "nie ma dojścia do schodów"
	if DungeonLevel.is_rest(level.depth):
		var fires := level.props.filter(func(prop: Array) -> bool: return prop[0] == "kosz_ognia").size()
		return "" if fires >= 4 else "w obozie jest tylko %d koszy z ogniem" % fires
	if level.gates.size() < 2:
		return "tylko %d bram" % level.gates.size()
	if level.packs.size() < 5:
		return "tylko %d grup potworów" % level.packs.size()
	return ""


func _draw(level: DungeonLevel) -> void:
	var marks := {level.up: "up", level.down: "down"}
	for item: Array in level.props:
		marks[item[1]] = "fire" if item[0] in ["kosz_ognia", "lampa_gornicza"] else "prop"
	for cell in level.chests:
		marks[cell] = "chest"
	for pack in level.packs:
		marks[pack["cell"]] = "pack"
	for gate in level.gates:
		marks[gate["cell"]] = "gate"
	for y in level.size:
		var line := ""
		for x in level.size:
			var cell := Vector2i(x, y)
			line += SIGNS[marks[cell]] if marks.has(cell) else ["#" if level.is_wall(cell) else " ", ".", "~"][level.at(cell)]
		print(line)
