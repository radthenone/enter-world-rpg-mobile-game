class_name Travel
extends RefCounted
## Przechodzenie między światem a wnętrzami. Pamięta, gdzie postawić postać.

const TOWN_2D := "res://scenes/main.tscn"
const TOWN_3D := "res://scenes/view3d/town.tscn"
const INTERIOR := "res://scenes/interior.tscn"

## Główna scena świata. Wersja 3D to osobny eksport z cechą „three_d” (na komputerze: godot --path . -- --3d).
static var TOWN := TOWN_3D if is_3d() else TOWN_2D
static var CREATOR := "res://scenes/view3d/creator.tscn" if is_3d() else "res://scenes/creator/character_creator.tscn"
static var room := ""
static var place := "Popielny Rynek"
static var return_position := Vector2.INF
## Miasto, w którym jest postać (także wewnątrz budynku).
static var town := ""
## Czy postać schodzi z pokoiku na górze z powrotem do karczmy.
static var from_upstairs := false


static func is_3d() -> bool:
	return OS.has_feature("three_d") or "--3d" in OS.get_cmdline_user_args()


static func enter(tree: SceneTree, room_name: String, display_name: String, back: Vector2) -> void:
	room = room_name
	place = display_name
	return_position = back
	from_upstairs = false
	_change(tree, INTERIOR)


static func leave(tree: SceneTree) -> void:
	_change(tree, TOWN)


## Przejście do dowolnej innej sceny, np. lochu.
static func change(tree: SceneTree, scene: String) -> void:
	_change(tree, scene)


## Z karczmy do wynajętego pokoju i z powrotem.
static func upstairs(tree: SceneTree) -> void:
	room = "pokoik"
	_change(tree, INTERIOR)


static func downstairs(tree: SceneTree) -> void:
	room = "karczma"
	from_upstairs = true
	_change(tree, INTERIOR)


## Przejazd dorożką w inne miejsce świata.
static func ride(tree: SceneTree, to: Vector2) -> void:
	return_position = to
	_change(tree, TOWN)


static func _change(tree: SceneTree, scene: String) -> void:
	for action: StringName in [&"move_left", &"move_right", &"move_up", &"move_down"]:
		Input.action_release(action)
	tree.change_scene_to_file.call_deferred(scene)


## Pozycja na ekranie dla punktu siatki (kafelki).
static func iso(x: float, y: float) -> Vector2:
	return Vector2((x - y) * 64.0, (x + y) * 32.0)


## Niewidzialne pole, które woła action, gdy postać w nie wejdzie.
static func trigger(parent: Node, at: Vector2, radius: float, action: Callable) -> void:
	var area := Area2D.new()
	area.position = at
	area.collision_layer = 0
	area.collision_mask = 2
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	shape.shape = circle
	area.add_child(shape)
	area.body_entered.connect(func(_body: Node2D) -> void: action.call())
	parent.add_child(area)
