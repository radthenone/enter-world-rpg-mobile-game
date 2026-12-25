class_name HeroFighter
extends Fighter
## Gracz w walce: statystyki z poziomu i ekwipunku, celowanie w najbliższego wroga, śmierć i powrót.

## Z tej odległości skille same wybierają cel.
const AIM_RANGE := 340.0
## Część doświadczenia z bieżącego poziomu, którą zabiera śmierć.
const DEATH_COST := 0.1

var hero := Hero.current()

var _facing := Vector2.DOWN
var _unsaved := 0.0


func _ready() -> void:
	name = "Fighter"
	radius = 12.0
	chest = 30.0
	hero.progress.leveled.connect(_on_leveled)
	hero.progress.changed.connect(changed.emit)
	hero.changed.connect(_refresh)
	Equipment.current().changed.connect(_refresh)
	died.connect(_on_died)
	_refresh()
	life = maxi(1, roundi(max_life * hero.life_part))
	mana = max_mana * hero.mana_part


func _exit_tree() -> void:
	super()
	hero.life_part = float(life) / max_life if life > 0 else 1.0
	hero.mana_part = mana / maxf(1.0, max_mana)
	hero.save()


func _process(delta: float) -> void:
	# doświadczenie zapisuje się co jakiś czas, a nie po każdym potworze
	_unsaved += delta
	if _unsaved > 15.0:
		_unsaved = 0.0
		hero.save()


func rest_factor() -> float:
	return Adventure.current().cooldown_factor()


func _refresh() -> void:
	level = hero.progress.level
	mana_regen = (2.0 + 0.12 * level) * (1.0 + 0.2 * hero.rank("medytacja"))
	life_regen = (0.6 + 0.08 * level) * (1.0 + 0.4 * hero.rank("zielarz"))
	apply_stats(hero.stats())


func _on_leveled(_level: int) -> void:
	_refresh()
	life = max_life
	mana = max_mana
	changed.emit()
	Fx.aura(body, Color("ffd75a"))
	Fx.ring(body, body.global_position, 110, Color("ffd75a"))


## Ruch gracza ustala, dokąd lecą skille, gdy nie ma wroga w pobliżu.
func look(way: Vector2) -> void:
	if not way.is_zero_approx():
		_facing = way.normalized()


## Używa skilla z kratki. Celuje w najbliższego wroga, a bez niego w stronę, w którą patrzy postać.
func use_slot(index: int) -> bool:
	var id := hero.slots[index]
	if not hero.is_unlocked(id):
		return false
	if body.get(&"seated"):
		body.call(&"stand")
	var skill: Dictionary = Skills.ALL[id]
	var target := Fighter.nearest(MONSTERS, body.global_position, maxf(AIM_RANGE, float(skill.get("range", 0.0))))
	if target and not Combat.clear_line(body, body.global_position, target.body.global_position):
		target = null
	var aim := _facing
	if target:
		aim = target.body.global_position - body.global_position
		# zryw bez obrażeń (ucieczka) idzie tam, gdzie kieruje joystick
		if skill["kind"] == "dash" and float(skill["power"]) <= 0.0 and not skill.get("back", false):
			aim = _facing
	return use(id, aim, target)


func _on_died(_from: Fighter) -> void:
	hero.progress.xp = roundi(hero.progress.xp * (1.0 - DEATH_COST))
	hero.commit()
	Combat.bus().hero_died.emit()
	var layer := CanvasLayer.new()
	layer.layer = 20
	var shade := ColorRect.new()
	shade.color = Color(0.12, 0.0, 0.01, 0.0)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(shade)
	var label := Label.new()
	label.text = "Poległeś"
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 72)
	label.add_theme_color_override("font_color", Color("c22a2a"))
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 16)
	layer.add_child(label)
	add_child(layer)
	var tween := create_tween()
	tween.tween_property(shade, "color:a", 0.8, 1.6)
	tween.tween_interval(1.0)
	tween.tween_callback(func() -> void:
		if Combat.on_hero_death.is_valid():
			layer.queue_free()
			Combat.on_hero_death.call()
		else:
			_wake_in_town())


## Budzi się na rynku najbliższego miasta.
func _wake_in_town() -> void:
	WorldMap.build()
	var here := WorldMap.cell_of(body.global_position)
	var best := Vector2(11, 13)
	for square: Rect2 in WorldMap.SQUARES.values():
		var at := Vector2(square.get_center().x, square.end.y - 0.7)
		if at.distance_to(here) < best.distance_to(here):
			best = at
	Travel.return_position = Travel.iso(best.x, best.y)
	Travel.leave(get_tree())
