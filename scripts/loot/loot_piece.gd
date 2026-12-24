class_name LootPiece
extends Node2D
## Złoto albo przedmiot na ziemi. Bohater podnosi go, gdy podejdzie; przy pełnym plecaku pomagają towarzysze.

const SHADER := preload("res://scripts/character/character.gdshader")
const REACH := 40.0
const GOLD_REACH := 80.0
const SIDE := 34.0
const COIN := Color("f2c14e")

var item := ""
var gold := 0
var landing := Vector2.ZERO

var _wait := 0.55
var _full_note := 0.0
var _color := COIN


func _ready() -> void:
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	if not item.is_empty():
		_show_item()
	var tween := create_tween()
	tween.tween_property(self, "position", landing, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	scale = Vector2(0.4, 0.4)
	tween.parallel().tween_property(self, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _show_item() -> void:
	var data := Items.data(item)
	_color = Items.RARITY_COLORS[data["rarity"]]
	var icon := Sprite2D.new()
	icon.texture = Items.icon(item)
	icon.scale = Vector2.ONE * SIDE / maxf(icon.texture.get_width(), icon.texture.get_height())
	icon.position.y = -12.0
	var look := ShaderMaterial.new()
	look.shader = SHADER
	Items.tint(look, item)
	icon.material = look
	add_child(icon)
	if int(data["rarity"]) > 0:
		Atmosphere.light(self, Vector2(0, -10), _color, 0.8, 0.35 + 0.12 * int(data["rarity"]))
	var label := Label.new()
	label.text = data["name"]
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", _color.lightened(0.25))
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 5)
	label.material = Fx.unshaded(false)
	label.size = Vector2(220, 18)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = Vector2(-110, 6)
	add_child(label)


func _draw() -> void:
	if item.is_empty():
		for coin: Vector2 in [Vector2(-7, 1), Vector2(6, 2), Vector2(0, 5), Vector2(-1, -3), Vector2(9, -2)]:
			draw_circle(coin + Vector2(0, 1.5), 4.0, Color("5a3a10"))
			draw_circle(coin, 4.0, COIN)
			draw_circle(coin + Vector2(-1, -1), 1.6, Color("fff0b0"))
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 17.0, Color(_color, 0.22))
	draw_arc(Vector2.ZERO, 17.0, 0.0, TAU, 28, Color(_color, 0.8), 1.6, true)


func _process(delta: float) -> void:
	_wait -= delta
	_full_note -= delta
	if _wait > 0.0:
		return
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or not player.fighter.is_alive():
		return
	if Combat.distance(global_position, player.global_position) < (GOLD_REACH if item.is_empty() else REACH):
		_pick_up(player)


func _pick_up(player: Player) -> void:
	var over := player.global_position + Vector2(0, -74)
	if item.is_empty():
		Adventure.current().earn(gold)
		Fx.number(player, over, "+%d złota" % gold, COIN)
		queue_free()
		return
	var name_: String = Items.data(item)["name"]
	if Equipment.current().add(item):
		Fx.number(player, over, name_, _color)
		queue_free()
		return
	for carrier in get_tree().get_nodes_in_group(&"loot_carriers"):
		if carrier.call(&"take_loot", item):
			Fx.number(player, over, "%s (towarzysz)" % name_, _color)
			queue_free()
			return
	if _full_note <= 0.0:
		_full_note = 3.0
		Fx.number(player, over, "Plecak jest pełny", Color("d0564a"))
