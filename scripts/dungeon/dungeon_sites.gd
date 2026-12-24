class_name DungeonSites
extends Node2D
## Wejścia do lochów na mapie świata. Podejście do otworu otwiera okno z opisem lochu.


func _ready() -> void:
	y_sort_enabled = true
	WorldMap.build()
	for site in DungeonRun.current().sites:
		_add(site)


func _add(site: Dictionary) -> void:
	var cell: Vector2 = site["cell"]
	# drzewa i skały nie zasłaniają wejścia
	WorldMap._reserve(Rect2(cell - Vector2(2, 2), Vector2(4, 6)))
	var cave: bool = DungeonThemes.ALL[site["upper"]]["layout"] == "cave"
	var name_ := "wejscie_jaskinia" if cave else "wejscie_brama"
	var gate := Building.new()
	gate.position = Travel.iso(cell.x, cell.y)
	gate.add_child(DungeonArt.sprite(name_))
	gate.add_child(World._collision(World._box(Vector2.ZERO, DungeonArt.SIZE[name_])))
	add_child(gate)
	var glow: Color = DungeonThemes.ALL[site["upper"]]["motes"]
	Atmosphere.light(gate, Vector2(-32, 0), Color(glow, 1.0), 0.8, 1.0)
	for side: float in [-1.0, 1.0]:
		Atmosphere.light(gate, Travel.iso(side, 0.8) + Vector2(0, -78), DungeonArt.FIRE, 0.9, 0.9).add_to_group(&"flame")
	var back := Travel.iso(cell.x, cell.y + 2.4)
	Travel.trigger(self, Travel.iso(cell.x, cell.y + 0.95), 20.0, _ask.bind(site, back))


func _ask(site: Dictionary, back: Vector2) -> void:
	var run := DungeonRun.current()
	var upper: String = DungeonThemes.ALL[site["upper"]]["title"]
	var lower: String = DungeonThemes.ALL[site["lower"]]["title"]
	var text := "%s, a głębiej: %s.\n11 poziomów, potwory od poziomu %d.\nNa dnie czeka %s." % [upper, lower.to_lower(), site["level"], site["boss"]]
	var options := [["Wejdź na poziom 1", run.enter.bind(get_tree(), site, 1, back)]]
	for rest in DungeonLevel.REST:
		if run.checkpoint(site["id"]) >= rest:
			options.push_front(["Wróć do obozu na poziomie %d" % rest, run.enter.bind(get_tree(), site, rest, back)])
	DungeonPanel.open(get_tree().current_scene, site["title"], text, options)
