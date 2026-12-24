class_name PartyHud
extends VBoxContainer
## Lewa strona ekranu pod stanem przygody: sytość bohatera i drużyna z paskami życia i sytości.
## Dotknięcie portretu otwiera ekran drużyny. Tu też płynie głód.

const GOLD := Color("c9a45c")
const PARCHMENT := Color("e8dcc0")
const DARK := Color(0.06, 0.04, 0.06, 0.82)
const FOOD := Color("b9812f")
const BLOOD := Color("8f1d22")
const FACE := 54.0

var talk: TalkHud
var above: Control

var _roster := Roster.current()
var _survival := Survival.current()
var _hunger := Control.new()
var _cards := {}
var _unsaved := 0.0
var _warned := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 6)
	_hunger.custom_minimum_size = Vector2(190, 22)
	_hunger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hunger.draw.connect(_draw_hunger)
	add_child(_hunger)
	_roster.changed.connect(_rebuild)
	Missions.listen()
	Survival.listen()
	_rebuild()


func _exit_tree() -> void:
	_survival.save()
	_roster.save()


func _process(delta: float) -> void:
	position = Vector2(26, above.position.y + above.size.y + 8.0)
	for name_ in _survival.tick(delta):
		talk.say(name_, "Nie obraź się, ale zgłodniałem w drodze. Zjadłem coś z worka.")
	if _survival.satiety < Survival.HUNGRY and not _warned:
		talk.say("Głód", "Burczy ci w brzuchu. Zjedz coś z zapasów (Drużyna, Prowiant), w karczmie albo przy ognisku.")
	_warned = _survival.satiety < Survival.HUNGRY
	_unsaved += delta
	if _unsaved > 25.0:
		_unsaved = 0.0
		_survival.save()
		_roster.save()
	_hunger.queue_redraw()
	for card: Control in _cards.values():
		card.queue_redraw()


func _rebuild() -> void:
	for card: Control in _cards.values():
		card.queue_free()
	_cards.clear()
	if _roster.state == Roster.APART:
		return
	for someone in _roster.chosen():
		var card := _make_card(someone)
		_cards[someone.id] = card
		add_child(card)


func _make_card(someone: Companion) -> Control:
	var card := Button.new()
	card.flat = true
	card.focus_mode = Control.FOCUS_NONE
	card.custom_minimum_size = Vector2(190, FACE + 4)
	for state: String in ["normal", "hover", "pressed"]:
		card.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	card.pressed.connect(func() -> void: TeamScreen.open(talk, someone.id))
	card.draw.connect(_draw_card.bind(card, someone))
	var clip := Control.new()
	clip.position = Vector2(4, 4)
	clip.size = Vector2(FACE - 8, FACE - 8)
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(clip)
	var face := Character.new()
	face.portrait = true
	face.load_on_ready = false
	face.position = Vector2(23, 92)
	face.scale = Vector2(0.33, 0.33)
	face.ready.connect(func() -> void: face.apply(someone.appearance()))
	clip.add_child(face)
	return card


func _draw_card(card: Control, someone: Companion) -> void:
	card.draw_rect(Rect2(0, 0, FACE, FACE), DARK, true)
	card.draw_rect(Rect2(0, 0, FACE, FACE), GOLD, false, 2.0)
	var font := get_theme_default_font()
	var note := "%s  %d" % [someone.name, someone.progress.level]
	card.draw_string_outline(font, Vector2(FACE + 8, 16), note, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color.BLACK)
	card.draw_string(font, Vector2(FACE + 8, 16), note, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PARCHMENT)
	if _roster.state == Roster.COMING:
		var wait := "idzie, %d s" % ceili(_roster.arrive_left)
		card.draw_string_outline(font, Vector2(FACE + 8, 38), wait, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color.BLACK)
		card.draw_string(font, Vector2(FACE + 8, 38), wait, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, GOLD)
		return
	var life := 1.0
	for body: CompanionBody in get_tree().get_nodes_in_group(&"companions"):
		if body.companion == someone:
			life = float(body.fighter.life) / maxi(body.fighter.max_life, 1)
	_bar(card, Rect2(FACE + 8, 24, 112, 9), life, BLOOD)
	_bar(card, Rect2(FACE + 8, 39, 112, 6), someone.satiety / 100.0, FOOD)


func _draw_hunger() -> void:
	var font := get_theme_default_font()
	var text := "Sytość"
	var color := Color("d0564a") if _survival.satiety < Survival.HUNGRY else PARCHMENT
	_hunger.draw_string_outline(font, Vector2(0, 16), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 5, Color.BLACK)
	_hunger.draw_string(font, Vector2(0, 16), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, color)
	_bar(_hunger, Rect2(FACE + 8, 5, 112, 11), _survival.satiety / 100.0, FOOD)


func _bar(on: Control, rect: Rect2, share: float, color: Color) -> void:
	on.draw_rect(rect.grow(2), DARK)
	on.draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(share, 0.0, 1.0), rect.size.y)), color)
	on.draw_rect(rect.grow(2), Color(GOLD, 0.7), false, 1.0)
