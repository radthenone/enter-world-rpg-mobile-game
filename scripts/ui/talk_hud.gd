class_name TalkHud
extends Control
## Rozmowy i stan przygody: przycisk działania przy NPC, okienko z kwestią, złoto, zlecenie i samopoczucie.

const GOLD := Color("c9a45c")
const PARCHMENT := Color("e8dcc0")
const RANGE := 62.0
## Tyle misji naraz widać na ekranie gry.
const SHOWN := 4

var player: Player
var button: Button

var _state := Adventure.current()
var _near: Node2D
var _tick := 0.0
var _box := PanelContainer.new()
var _who := Label.new()
var _what := Label.new()
var _box_left := 0.0
var _status := Label.new()
var _unsaved := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group(&"talk_hud")
	button.visible = false
	button.pressed.connect(use)
	_status.position = Vector2(26, 124)
	_status.add_theme_font_size_override("font_size", 19)
	_status.add_theme_color_override("font_color", GOLD)
	_status.add_theme_color_override("font_outline_color", Color.BLACK)
	_status.add_theme_constant_override("outline_size", 6)
	# dotknięcie listy otwiera dziennik
	_status.mouse_filter = Control.MOUSE_FILTER_STOP
	_status.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			Journal.open(self))
	add_child(_status)
	var party := PartyHud.new()
	party.talk = self
	party.above = _status
	add_child(party)
	_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_box.offset_bottom = -152.0
	_box.offset_top = -152.0
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_stylebox_override("panel", MenuPanel._box(Color(0.06, 0.04, 0.06, 0.9), GOLD, 2, 14))
	_box.visible = false
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(column)
	_who.add_theme_font_size_override("font_size", 19)
	_who.add_theme_color_override("font_color", GOLD)
	column.add_child(_who)
	_what.custom_minimum_size.x = 440
	_what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_what.add_theme_font_size_override("font_size", 22)
	_what.add_theme_color_override("font_color", PARCHMENT)
	column.add_child(_what)
	add_child(_box)


func _exit_tree() -> void:
	_state.save()


func _process(delta: float) -> void:
	_state.tick(delta)
	DayTime.tick(delta)
	_unsaved += delta
	if _unsaved > 20.0:
		_unsaved = 0.0
		_state.save()
	if _box.visible:
		_box_left -= delta
		_box.visible = _box_left > 0.0
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.15
	if get_parent().get_parent().has_node(^"World"):
		var here := Routes.town_at(WorldMap.cell_of(player.position), 8.0)
		Travel.town = "" if here.is_empty() else here[0]
		Errands.seen(WorldMap.cell_of(player.position))
	_find_near()
	_show_status()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
		use()


func use() -> void:
	if is_instance_valid(_near):
		_near.call(&"talk", self)


func say(who: String, text: String) -> void:
	_who.text = who
	_what.text = text
	_box.reset_size()
	_box.visible = true
	_box_left = 3.5 + text.length() * 0.05


## Ściemnia ekran, woła działanie i rozjaśnia.
func blink(action: Callable) -> void:
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 0)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	var tween := black.create_tween()
	tween.tween_property(black, "color:a", 1.0, 0.7)
	tween.tween_callback(action)
	tween.tween_interval(0.8)
	tween.tween_property(black, "color:a", 0.0, 0.9)
	tween.tween_callback(black.queue_free)


## MenuPanel albo inne okno z grupy „modal”, np. BoardScreen.
func open_panel(panel: CanvasLayer) -> void:
	for action: StringName in [&"move_left", &"move_right", &"move_up", &"move_down"]:
		Input.action_release(action)
	_box.visible = false
	get_parent().add_child(panel)


func _find_near() -> void:
	_near = null
	var closest := RANGE
	for node: Node2D in get_tree().get_nodes_in_group(&"talk"):
		var away := node.global_position.distance_to(player.global_position)
		# miejsca z własnym działaniem mają pierwszeństwo przed przechodniami
		if node is TalkSpot and away < RANGE * 1.6:
			away *= (node as TalkSpot).weight
		elif node is Resident and not (node as Resident).giver.is_empty() and away < RANGE * 1.3:
			away *= 0.7
		if away < closest:
			closest = away
			_near = node
	button.visible = _near != null
	if _near:
		button.text = _near.call(&"talk_label")


func _show_status() -> void:
	var lines: Array[String] = ["Złoto: %d" % _state.gold]
	for mood: Array in [["Najedzony", _state.fed], ["Wypoczęty", _state.rested]]:
		if mood[1] > 0.0:
			lines.append("%s  %d:%02d" % [mood[0], int(mood[1]) / 60, int(mood[1]) % 60])
	# śledzona misja na górze, reszta w dzienniku
	var tracked := _state.tracked_quest()
	var quests: Array[String] = []
	for job: Dictionary in _state.jobs:
		_list_quest(quests, "[%s] %s" % [Missions.GRADES[job["grade"]], Missions.short(job)], job["id"] == tracked)
	for errand: Dictionary in _state.errands:
		_list_quest(quests, Errands.short(errand), errand["id"] == tracked)
	lines.append_array(quests.slice(0, SHOWN))
	if quests.size() > SHOWN:
		lines.append("i jeszcze %d w dzienniku" % (quests.size() - SHOWN))
	_status.text = "\n".join(lines)
	_status.reset_size()


static func _list_quest(quests: Array[String], text: String, tracked: bool) -> void:
	if text.length() > 58:
		text = text.left(56) + "…"
	if tracked:
		quests.push_front("» " + text)
	else:
		quests.append(text)
