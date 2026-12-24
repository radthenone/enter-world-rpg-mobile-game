class_name ItemCell
extends Button
## Kratka na przedmiot: dotknięcie wybiera, przeciągnięcie przenosi.

signal dropped(from: ItemCell, to: ItemCell)

const SHADER := preload("res://scripts/character/character.gdshader")
const EDGE := Color("5a4630")

## Miejsce na postaci albo pusty napis, gdy to kratka plecaka.
var slot := ""
## Numer kratki plecaka.
var index := -1
var item := ""
var chosen := false
## Podświetlenie miejsca, do którego pasuje wybrany przedmiot.
var hinted := false

var _icon := TextureRect.new()
var _label := Label.new()


func _init(side: float) -> void:
	custom_minimum_size = Vector2(side, side)
	focus_mode = FOCUS_NONE
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.mouse_filter = MOUSE_FILTER_IGNORE
	_icon.material = ShaderMaterial.new()
	(_icon.material as ShaderMaterial).shader = SHADER
	_icon.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 7)
	add_child(_icon)
	_label.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_color", Color("85765f"))
	add_child(_label)


func show_item(id: String) -> void:
	item = id
	_icon.visible = not id.is_empty()
	_label.text = "" if _icon.visible or slot.is_empty() else String(Items.SLOT_NAMES[slot])
	if _icon.visible:
		_icon.texture = Items.icon(id)
		Items.tint(_icon.material as ShaderMaterial, id)
	queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	var edge := EDGE
	draw_rect(rect, Color(0.045, 0.03, 0.045, 0.95))
	if not item.is_empty():
		edge = Items.RARITY_COLORS[Items.data(item)["rarity"]]
		for ring in 5:
			draw_rect(rect.grow(-ring * 5.0), Color(edge, 0.05))
	draw_rect(rect.grow(-1.5), edge.darkened(0.15), false, 3.0)
	if hinted:
		draw_rect(rect.grow(-5.0), Color("c9a45c", 0.8), false, 2.0)
	if chosen:
		draw_rect(rect.grow(-2.0), Color("ffe2a0"), false, 5.0)


func _get_drag_data(_at: Vector2) -> Variant:
	if item.is_empty():
		return null
	var ghost := TextureRect.new()
	ghost.texture = _icon.texture
	ghost.material = _icon.material
	ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ghost.size = size * 1.15
	ghost.position = -ghost.size / 2.0
	var holder := Control.new()
	holder.add_child(ghost)
	set_drag_preview(holder)
	return self


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	if not data is ItemCell:
		return false
	return slot.is_empty() or Items.slot_of(data.item) == slot


func _drop_data(_at: Vector2, data: Variant) -> void:
	dropped.emit(data, self)
