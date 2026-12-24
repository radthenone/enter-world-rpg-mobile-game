class_name SkillPad
extends Control
## Prostokąt ośmiu kwadratowych skilli (2 rzędy po 4). Dolny rząd to kratki 1–4, górny 5–8.
## Na komputerze działają klawisze 1–8 oraz spacja jako podstawowy atak.

const SIDE := 114.0
const GAP := 6.0
const COLUMNS := 4

var fighter: HeroFighter

var _buttons: Array[PadButton] = []


func _init() -> void:
	custom_minimum_size = Vector2(COLUMNS * SIDE + (COLUMNS - 1) * GAP, 2 * SIDE + GAP)
	size = custom_minimum_size
	mouse_filter = MOUSE_FILTER_IGNORE
	for i in 8:
		var button := PadButton.new(SIDE)
		button.position = Vector2(i % COLUMNS, 1 - i / COLUMNS) * (SIDE + GAP)
		button.repeats = true
		button.pressed.connect(func() -> void: fighter.use_slot(i))
		_buttons.append(button)
		add_child(button)


func _ready() -> void:
	fighter.hero.changed.connect(refresh)
	refresh()


func refresh() -> void:
	var hero := fighter.hero
	for i in 8:
		var id := hero.slots[i]
		_buttons[i].icon = Skills.icon(id)
		_buttons[i].locked = "" if hero.is_unlocked(id) \
				else "poz. %d" % Classes.UNLOCKS[Classes.skills(hero.progress.class_id).find(id)]
		_buttons[i].queue_redraw()


func _process(_delta: float) -> void:
	for i in 8:
		var id := fighter.hero.slots[i]
		var button := _buttons[i]
		var part := fighter.cooldown_part(id)
		# bardzo krótkie przerwy podstawowego ataku tylko by migotały
		if float(Skills.ALL[id]["cooldown"]) < 1.0:
			part = 0.0
		var dim := fighter.mana < float(Skills.ALL[id].get("mana", 0))
		if part != button.cooldown or dim != button.dimmed:
			button.cooldown = part
			button.seconds = fighter.cooldown_left(id) if part > 0.0 else 0.0
			button.dimmed = dim
			button.queue_redraw()


func _physics_process(_delta: float) -> void:
	for i in 8:
		if Input.is_physical_key_pressed(KEY_1 + i) or (i == 0 and Input.is_physical_key_pressed(KEY_SPACE)):
			fighter.use_slot(i)
