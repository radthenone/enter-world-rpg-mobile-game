class_name InventoryScreen
extends CanvasLayer
## Ekran ekwipunku: postać z miejscami na rzeczy, plecak i opis wybranego przedmiotu.
## Dotknięcie wybiera, drugie dotknięcie lub przycisk zakłada albo zdejmuje. Można też przeciągać.

const GOLD := Color("c9a45c")
const PARCHMENT := Color("e8dcc0")
const MUTED := Color("9a8b72")
const BETTER := Color("7fbf5a")
const WORSE := Color("d0564a")
const LEFT_SLOTS: Array[String] = ["helm", "amulet", "chest", "gloves", "weapon"]
const RIGHT_SLOTS: Array[String] = ["cloak", "belt", "ring", "boots", "shield"]
const SLOT_SIDE := 92.0
const BAG_SIDE := 88.0
const BAG_COLUMNS := 6
## Tyle pikseli przeciągnięcia obraca postać o jeden kierunek.
const TURN_STEP := 45.0

var _equipment := Equipment.current()
## Character w 2D, okienko z postacią (doll_view.gd) w 3D.
var _hero: CanvasItem
var _stage := Control.new()
var _slots := {}
var _bag: Array[ItemCell] = []
var _chosen: ItemCell
var _totals := Label.new()
var _name := Label.new()
var _kind := Label.new()
var _stats := RichTextLabel.new()
var _action := Button.new()
var _sell := Button.new()
var _turn := 0.0


func _ready() -> void:
	layer = 10
	process_mode = PROCESS_MODE_ALWAYS
	get_tree().paused = true
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = _make_theme()
	add_child(root)
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.02, 0.03, 0.88)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 16)
	center.add_child(columns)
	columns.add_child(_make_hero_panel())
	columns.add_child(_make_bag_panel())
	_equipment.changed.connect(_refresh)
	_refresh()


func _exit_tree() -> void:
	get_tree().paused = false


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		queue_free()


func _make_hero_panel() -> Control:
	var panel := PanelContainer.new()
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	panel.add_child(rows)
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(columns)
	columns.add_child(_make_slots(LEFT_SLOTS))
	_stage.custom_minimum_size = Vector2(340, 0)
	_stage.mouse_filter = Control.MOUSE_FILTER_STOP
	_stage.gui_input.connect(_on_stage_input)
	_stage.draw.connect(_draw_stage)
	_stage.resized.connect(_place_hero)
	if Travel.is_3d():
		_hero = (load("res://scripts/view3d/doll_view.gd") as GDScript).new()
		_hero.call(&"apply", CharacterAppearance.load_saved())
		_hero.call(&"wear", _equipment.worn)
		_equipment.changed.connect(func() -> void: _hero.call(&"wear", _equipment.worn))
	else:
		_hero = Character.new()
		_hero.set(&"portrait", true)
	_stage.add_child(_hero)
	columns.add_child(_stage)
	columns.add_child(_make_slots(RIGHT_SLOTS))
	_totals.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_totals.add_theme_font_size_override("font_size", 21)
	rows.add_child(_totals)
	return panel


func _make_slots(names: Array[String]) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	for slot in names:
		var cell := _make_cell(SLOT_SIDE)
		cell.slot = slot
		_slots[slot] = cell
		column.add_child(cell)
	return column


func _make_bag_panel() -> Control:
	var panel := PanelContainer.new()
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 12)
	panel.add_child(rows)

	var top := HBoxContainer.new()
	var title := Label.new()
	title.text = "Plecak"
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var close := Button.new()
	close.text = "Zamknij"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(150, 60)
	close.pressed.connect(queue_free)
	top.add_child(close)
	rows.add_child(top)

	var grid := GridContainer.new()
	grid.columns = BAG_COLUMNS
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	for i in Equipment.BAG_SIZE:
		var cell := _make_cell(BAG_SIDE)
		cell.index = i
		_bag.append(cell)
		grid.add_child(cell)
	rows.add_child(grid)

	var details := HBoxContainer.new()
	details.custom_minimum_size.y = 140
	details.add_theme_constant_override("separation", 12)
	rows.add_child(details)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 2)
	details.add_child(texts)
	_name.add_theme_font_size_override("font_size", 26)
	_kind.add_theme_font_size_override("font_size", 18)
	_kind.add_theme_color_override("font_color", MUTED)
	_stats.bbcode_enabled = true
	_stats.scroll_active = false
	_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats.size_flags_vertical = Control.SIZE_EXPAND_FILL
	texts.add_child(_name)
	texts.add_child(_kind)
	texts.add_child(_stats)
	_action.focus_mode = Control.FOCUS_NONE
	_action.custom_minimum_size = Vector2(160, 84)
	_action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_action.pressed.connect(func() -> void: _use(_chosen))
	_sell.focus_mode = Control.FOCUS_NONE
	_sell.custom_minimum_size = Vector2(130, 84)
	_sell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sell.add_theme_font_size_override("font_size", 20)
	_sell.pressed.connect(_break_up)
	details.add_child(_sell)
	details.add_child(_action)
	return panel


func _make_cell(side: float) -> ItemCell:
	var cell := ItemCell.new(side)
	cell.pressed.connect(_on_cell_pressed.bind(cell))
	cell.dropped.connect(_on_dropped)
	return cell


func _on_cell_pressed(cell: ItemCell) -> void:
	if cell == _chosen and not cell.item.is_empty():
		_use(cell)
		return
	_chosen = cell if not cell.item.is_empty() else null
	_refresh()


## Zakłada rzecz z plecaka albo zdejmuje ją z postaci. Wybór idzie za przedmiotem.
func _use(cell: ItemCell) -> void:
	if cell == null or cell.item.is_empty():
		return
	if cell.slot.is_empty():
		_chosen = _slots[Items.slot_of(cell.item)]
		_equipment.equip(cell.index)
	else:
		_take_off(cell, -1)


## Rozbija przedmiot z plecaka na złoto.
func _break_up() -> void:
	if _chosen == null or _chosen.item.is_empty() or not _chosen.slot.is_empty():
		return
	Adventure.current().earn(Items.price(_chosen.item))
	var index := _chosen.index
	_chosen = null
	_equipment.remove(index)


func _take_off(cell: ItemCell, index: int) -> void:
	_chosen = null
	var at := _equipment.unequip(cell.slot, index)
	if at >= 0:
		_chosen = _bag[at]
	_refresh()
	if at < 0:
		_kind.text = "Plecak jest pełny."


func _on_dropped(from: ItemCell, to: ItemCell) -> void:
	if from == to:
		return
	if from.slot.is_empty() and to.slot.is_empty():
		_chosen = to
		_equipment.move(from.index, to.index)
	elif from.slot.is_empty():
		_use(from)
	elif to.item.is_empty():
		_take_off(from, to.index)
	elif Items.slot_of(to.item) == from.slot:
		_use(to)
	else:
		_take_off(from, -1)


func _refresh() -> void:
	for slot: String in _slots:
		(_slots[slot] as ItemCell).show_item(_equipment.worn.get(slot, ""))
	for cell in _bag:
		cell.show_item(_equipment.bag[cell.index])
	var target := ""
	if _chosen != null and not _chosen.item.is_empty():
		target = Items.slot_of(_chosen.item)
	for cell: ItemCell in _slots.values() + _bag:
		cell.chosen = cell == _chosen
		cell.hinted = cell != _chosen and not target.is_empty() and cell.slot == target
	var parts := PackedStringArray()
	for stat in Items.STATS:
		parts.append("%s %d" % [Items.STAT_NAMES[stat], _equipment.total(stat)])
	_totals.text = "   ".join(parts)
	_show_details()


func _show_details() -> void:
	var id := _chosen.item if _chosen != null else ""
	_action.visible = not id.is_empty()
	_sell.visible = _action.visible and _chosen.slot.is_empty()
	if id.is_empty():
		_name.text = ""
		_kind.text = "Dotknij przedmiotu, żeby go obejrzeć."
		_stats.text = ""
		return
	var data: Dictionary = Items.data(id)
	var from_bag := _chosen.slot.is_empty()
	_name.text = data["name"]
	_name.add_theme_color_override("font_color", Items.RARITY_COLORS[data["rarity"]])
	_kind.text = "%s, jakość %s" % [Items.SLOT_NAMES[data["slot"]], Items.RARITY_NAMES[data["rarity"]]]
	if data.has("level"):
		_kind.text += ", poziom %d" % data["level"]
	_action.text = "Załóż" if from_bag else "Zdejmij"
	_sell.text = "Rozbij\n+%d złota" % Items.price(id)
	if from_bag and not _equipment.can_wear(id):
		_action.visible = false
		_kind.text += ". Nie dla tej postaci."
	var worn: String = _equipment.worn.get(data["slot"], "") if from_bag else ""
	var worn_stats: Dictionary = Items.data(worn)["stats"] if not worn.is_empty() else {}
	var parts := PackedStringArray()
	for stat in Items.STATS:
		var value: int = data["stats"].get(stat, 0)
		var change: int = value - int(worn_stats.get(stat, 0))
		if value == 0 and (change == 0 or not from_bag):
			continue
		var text := "%s %d" % [Items.STAT_NAMES[stat], value]
		if from_bag and change != 0:
			text += " [color=#%s](%+d)[/color]" % [(BETTER if change > 0 else WORSE).to_html(false), change]
		parts.append(text)
	_stats.text = "   ".join(parts)


func _on_stage_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_turn += event.relative.x
		var steps := int(_turn / TURN_STEP)
		if steps != 0:
			_turn -= steps * TURN_STEP
			_hero.set(&"direction", _hero.get(&"direction") - steps)
	elif event is InputEventMouseButton:
		_turn = 0.0


func _place_hero() -> void:
	if _hero is Control:
		(_hero as Control).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return
	var factor := _stage.size.y / 660.0
	(_hero as Node2D).scale = Vector2(factor, factor)
	(_hero as Node2D).position = Vector2(_stage.size.x / 2.0, _stage.size.y - 292.0 * factor)


func _draw_stage() -> void:
	var foot := Vector2(_stage.size.x / 2.0, _stage.size.y - 34.0)
	_stage.draw_set_transform(foot, 0.0, Vector2(1.0, 0.24))
	_stage.draw_circle(Vector2.ZERO, 150.0, Color(0.16, 0.09, 0.08))
	_stage.draw_arc(Vector2.ZERO, 150.0, 0.0, TAU, 64, Color(GOLD, 0.6), 4.0, true)
	_stage.draw_arc(Vector2.ZERO, 126.0, 0.0, TAU, 64, Color(GOLD, 0.25), 3.0, true)


func _box(fill: Color, border: Color, margin: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(3)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(margin)
	return style


func _make_theme() -> Theme:
	var result := Theme.new()
	result.default_font_size = 24
	result.set_color("font_color", "Label", PARCHMENT)
	result.set_color("default_color", "RichTextLabel", PARCHMENT)
	result.set_font_size("normal_font_size", "RichTextLabel", 21)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		result.set_color(state, "Button", PARCHMENT)
	result.set_stylebox("normal", "Button", _box(Color("2a1c20"), Color("7a6238"), 8))
	result.set_stylebox("hover", "Button", _box(Color("3a252a"), GOLD, 8))
	result.set_stylebox("pressed", "Button", _box(Color("5a1c1e"), GOLD, 8))
	result.set_stylebox("panel", "PanelContainer", _box(Color(0.075, 0.05, 0.07, 0.97), Color("7a6238"), 16))
	return result
