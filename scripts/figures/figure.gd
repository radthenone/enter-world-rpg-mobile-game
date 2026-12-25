class_name Figure
extends Sprite2D
## Duszek w świecie 2D, który pokazuje model 3D ze sceny Figures. Punkt (0,0) jest między stopami.
## Model rusza się tylko wtedy, gdy postać jest na ekranie.

## Tyle pikseli za ekranem postać już się rusza, żeby nie wyskakiwała na krawędzi.
const MARGIN := 90.0

static var _blend: CanvasItemMaterial

## Tu trafia model. Patrzy w stronę kamery, gdy yaw to PI / 4.
var holder := Node3D.new()
var yaw := 0.0:
	set(value):
		yaw = value
		holder.rotation.y = value
## Powiększenie w świecie, np. bossa. Model w kratce zostaje na tyle mały, żeby się w niej zmieścić.
var grow := 1.0
var _cell := -1
var _stage: Figures


func _init() -> void:
	centered = false
	region_enabled = true
	offset = -Figures.FEET * Figures.SIDE
	if _blend == null:
		_blend = CanvasItemMaterial.new()
		_blend.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	material = _blend
	visible = false
	holder.process_mode = Node.PROCESS_MODE_DISABLED
	holder.visible = false


func _enter_tree() -> void:
	_stage = Figures.shared(get_tree())
	_stage.add_child.call_deferred(holder)
	texture = _stage.get_texture()
	set_process(true)


func _exit_tree() -> void:
	_leave_cell()
	if holder.get_parent():
		holder.get_parent().remove_child(holder)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(holder):
		holder.free()


func is_shown() -> bool:
	return _cell >= 0


func _process(_delta: float) -> void:
	var seen := _on_screen()
	if seen and _cell < 0 and holder.is_inside_tree():
		_cell = _stage.take(self)
		if _cell >= 0:
			settle()
			holder.visible = true
			holder.process_mode = Node.PROCESS_MODE_INHERIT
			# obrazek kratki jest gotowy dopiero po narysowaniu klatki
			_show_later()
	elif not seen and _cell >= 0:
		_leave_cell()


func _show_later() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	visible = _cell >= 0


func _on_screen() -> bool:
	var parent := get_parent() as CanvasItem
	if parent == null or not parent.is_visible_in_tree():
		return false
	var at := get_global_transform_with_canvas().origin
	var margin := MARGIN * 2.0 * grow
	return Rect2(Vector2.ZERO, get_viewport_rect().size).grow_individual(margin, margin * 0.6, margin, margin * 1.4).has_point(at)


func _leave_cell() -> void:
	if _cell >= 0:
		_stage.release(_cell)
	_cell = -1
	visible = false
	holder.visible = false
	holder.process_mode = Node.PROCESS_MODE_DISABLED


## Ustawia model w kratce.
func settle() -> void:
	var fit := minf(1.0, 1.25 / grow)
	holder.position = _stage.spot(_cell)
	holder.scale = Vector3.ONE * grow * fit
	region_rect = _stage.region(_cell)
	scale = Vector2.ONE * Figures.SPAN * Figures.PIXELS / Figures.SIDE / fit


## Obrót modelu dla kierunku na ekranie.
static func heading(way: Vector2) -> float:
	return atan2(way.x / 128.0 + way.y / 64.0, way.y / 64.0 - way.x / 128.0)


## Obrót dla jednego z ośmiu kierunków (0 w dół ekranu, dalej zgodnie z ruchem wskazówek zegara).
static func heading_of(direction: int) -> float:
	var angle := direction * TAU / 8.0
	return heading(Vector2(-sin(angle), cos(angle) * 0.5))


## Prędkość na ekranie w metrach na sekundę po ziemi.
static func speed(velocity: Vector2) -> float:
	return Vector2(velocity.x, velocity.y * 2.0).length() / Figures.PIXELS


## Cień pod nogami, rysowany przez właściciela w _draw. Słońce świeci z lewej strony.
static func shade(on: CanvasItem, radius: float) -> void:
	on.draw_set_transform(Vector2(radius * 0.55, 1.0), 0.0, Vector2(1.55, 0.5))
	on.draw_circle(Vector2.ZERO, radius, Color(0.08, 0.06, 0.2, 0.3), true, -1.0, true)
	on.draw_set_transform(Vector2.ZERO)
