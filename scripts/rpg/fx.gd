class_name Fx
extends Node2D
## Efekty walki rysowane kodem: cięcia, wybuchy, ostrzeżenia na ziemi i liczby obrażeń.
## Jak w anime: pełne kolory z ciemną obwódką, bez sumowania świateł, bo na jasnej trawie sumowanie znika.
## Każda scena ma jedną trójkę warstw (ziemia, blask, liczby), więc efekty nie tworzą osobnych węzłów.

enum { GROUND, GLOW, TEXT }

const LIMIT := 90

static var _materials := {}

var _items: Array[Dictionary] = []


## Materiał, którego nie przyciemnia noc. glow = dodaje światło zamiast zasłaniać.
static func unshaded(glow: bool) -> CanvasItemMaterial:
	if not _materials.has(glow):
		var result := CanvasItemMaterial.new()
		result.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		result.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD if glow else CanvasItemMaterial.BLEND_MODE_MIX
		_materials[glow] = result
	return _materials[glow]


static func _layer(node: Node, layer: int) -> Fx:
	if not node.is_inside_tree():
		return null
	var scene := node.get_tree().current_scene
	if scene == null:
		return null
	var name_ := "Fx%d" % layer
	var result := scene.get_node_or_null(NodePath(name_)) as Fx
	if result == null:
		result = Fx.new()
		result.name = name_
		result.top_level = true
		result.z_index = [-1, 30, 31][layer]
		result.material = unshaded(false)
		scene.add_child(result)
	return result


static func _put(node: Node, layer: int, item: Dictionary) -> void:
	var fx := _layer(node, layer)
	if fx == null:
		return
	if fx._items.size() >= LIMIT:
		fx._items.pop_front()
	item["age"] = 0.0
	fx._items.append(item)


static func number(node: Node, at: Vector2, text: String, color: Color, size := 19) -> void:
	_put(node, TEXT, {"kind": "text", "at": at, "time": 0.75, "text": text, "color": color, "size": size,
			"side": randf_range(-14, 14)})


static func hit(node: Node, at: Vector2, color: Color) -> void:
	_put(node, GLOW, {"kind": "hit", "at": at, "time": 0.22, "color": color, "seed": randi() % 100})


static func slash(node: Node, at: Vector2, aim: Vector2, reach: float, arc: float, color: Color, back := false) -> void:
	_put(node, GLOW, {"kind": "slash", "at": at, "time": 0.2, "color": color, "angle": aim.angle(), "reach": reach, "arc": arc,
			"back": back})


static func ring(node: Node, at: Vector2, radius: float, color: Color) -> void:
	_put(node, GROUND, {"kind": "ring", "at": at, "time": 0.45, "color": color, "radius": radius})
	_put(node, GLOW, {"kind": "sparks", "at": at, "time": 0.5, "color": color, "radius": radius, "seed": randi() % 1000})


## Czerwony krąg na ziemi: tu za chwilę uderzy potwór.
static func warning(node: Node, at: Vector2, radius: float, time: float) -> void:
	_put(node, GROUND, {"kind": "warning", "at": at, "time": time, "color": Color("ff3020"), "radius": radius})


## Kałuża na ziemi, która zostaje przez time sekund.
static func pool(node: Node, at: Vector2, radius: float, time: float, color: Color) -> void:
	_put(node, GROUND, {"kind": "pool", "at": at, "time": time, "color": color, "radius": radius, "seed": randi() % 100})


## Pas na ziemi pokazujący kierunek szarży.
static func arrow(node: Node, at: Vector2, aim: Vector2, reach: float, time: float, color: Color) -> void:
	_put(node, GROUND, {"kind": "arrow", "at": at, "time": time, "color": color, "aim": aim, "reach": reach})


## Coś spada z nieba w miejsce uderzenia.
static func falling(node: Node, at: Vector2, radius: float, time: float, color: Color) -> void:
	_put(node, GLOW, {"kind": "falling", "at": at, "time": time, "color": color, "radius": radius})


static func trail(node: Node, at: Vector2, color: Color) -> void:
	_put(node, GLOW, {"kind": "trail", "at": at, "time": 0.3, "color": color})


static func bolt(node: Node, from: Vector2, to: Vector2, color: Color) -> void:
	_put(node, GLOW, {"kind": "bolt", "at": from, "to": to, "time": 0.28, "color": color, "seed": randi() % 1000})


static func aura(node: Node2D, color: Color) -> void:
	_put(node, GLOW, {"kind": "aura", "at": node.global_position, "time": 0.7, "color": color, "node": node})


func _process(delta: float) -> void:
	if _items.is_empty():
		return
	for item in _items:
		item["age"] += delta
	_items = _items.filter(func(item: Dictionary) -> bool: return item["age"] < item["time"])
	queue_redraw()


## Blade kolory skilli dostają nasycenie, żeby odcinały się od jasnego tła.
static func vivid(color: Color) -> Color:
	if color.s < 0.15:
		return color.lerp(Color.WHITE, 0.4)
	return Color.from_hsv(color.h, clampf(color.s * 1.5 + 0.12, 0.0, 0.9), maxf(color.v, 0.95))


static func dark(color: Color, alpha: float) -> Color:
	return Color(color.r * 0.32, color.g * 0.2, color.b * 0.34, alpha)


func _draw() -> void:
	for item in _items:
		var t: float = item["age"] / item["time"]
		var at: Vector2 = item["at"]
		var color: Color = item["color"]
		if item["kind"] != "text":
			color = vivid(color)
		match item["kind"]:
			"text": _draw_text(item, t, at, color)
			"hit":
				for i in 7:
					var way := Vector2.from_angle(i * 0.9 + item["seed"])
					var from := at + way * 24.0 * t
					var to := at + way * (10.0 + 30.0 * sqrt(t))
					draw_line(from, to, dark(color, 0.8 * (1.0 - t)), 6.0 * (1.0 - t) + 1.5)
					draw_line(from, to, Color(color, 1.0 - t * t), 3.5 * (1.0 - t) + 0.5)
				draw_circle(at, 15.0 * (1.0 - t), Color(color, 0.9 * (1.0 - t)))
				draw_circle(at, 8.0 * (1.0 - t), Color(1, 1, 1, 1.0 - t))
			"slash": _draw_slash(item, t, at, color)
			"ring":
				draw_set_transform(at, 0.0, Vector2(1.0, 1.0 / Combat.FLATTEN))
				var r: float = item["radius"] * (0.35 + 0.65 * sqrt(t))
				draw_circle(Vector2.ZERO, r, Color(color, 0.42 * (1.0 - t)))
				draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, dark(color, 0.7 * (1.0 - t)), 13.0 * (1.0 - t) + 2.0)
				draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(color, 1.0 - t * t), 8.0 * (1.0 - t) + 1.0)
				draw_arc(Vector2.ZERO, r - 3.0, 0.0, TAU, 48, Color(1, 1, 1, 0.8 * (1.0 - t)), 2.5 * (1.0 - t))
				draw_set_transform(Vector2.ZERO)
			"sparks":
				for i in 16:
					var angle := i * 2.4 + float(item["seed"])
					var far: float = item["radius"] * (0.3 + 0.7 * fposmod(i * 0.37, 1.0)) * sqrt(t)
					var spot := at + Vector2(cos(angle), sin(angle) / Combat.FLATTEN) * far - Vector2(0, 46.0 * t * (1.4 - t) * (0.5 + fposmod(i * 0.61, 1.0)))
					draw_circle(spot, 6.0 * (1.0 - t), dark(color, 0.7 * (1.0 - t)))
					draw_circle(spot, 4.4 * (1.0 - t), Color(color, 1.0 - t * t))
			"warning":
				draw_set_transform(at, 0.0, Vector2(1.0, 1.0 / Combat.FLATTEN))
				draw_circle(Vector2.ZERO, item["radius"], Color(color, 0.22))
				draw_circle(Vector2.ZERO, item["radius"] * t, Color(color, 0.34))
				draw_arc(Vector2.ZERO, item["radius"], 0.0, TAU, 48, Color(color, 0.9), 3.0)
				draw_set_transform(Vector2.ZERO)
			"pool":
				var alpha := minf(1.0, minf(t * 12.0, (1.0 - t) * 5.0))
				var edge := PackedVector2Array()
				for i in 28:
					var angle := TAU * i / 28.0
					var wave := 0.9 + 0.1 * sin(angle * 3.0 + item["seed"]) + 0.05 * sin(angle * 7.0 + item["seed"] * 2.0)
					edge.append(at + Vector2(cos(angle), sin(angle) / Combat.FLATTEN) * item["radius"] * wave)
				draw_colored_polygon(edge, Color(color.darkened(0.45), 0.6 * alpha))
				edge.append(edge[0])
				draw_polyline(edge, Color(color, 0.9 * alpha), 3.0)
				for i in 7:
					var life := fposmod(t * 6.0 + i * 0.37, 1.0)
					var spot := at + Vector2.from_angle(i * 2.4 + item["seed"]) * float(item["radius"]) * (0.25 + 0.09 * i) * Vector2(1.0, 0.6)
					draw_circle(spot - Vector2(0, 10.0 * life), 5.0 * (1.0 - life) + 1.0, Color(color, 0.85 * alpha * (1.0 - life)))
			"arrow":
				var aim: Vector2 = item["aim"]
				var length: float = item["reach"] / Combat.ground(aim).length()
				var side := aim.orthogonal() * 20.0
				draw_colored_polygon([at + side, at + aim * length + side, at + aim * (length + 26.0), at + aim * length - side, at - side],
						Color(color, 0.3 + 0.25 * t))
				draw_line(at, at + aim * length * t, Color(color, 0.8), 4.0)
			"falling":
				var from := at + Vector2(90, -330) * (1.0 - t)
				draw_line(from + Vector2(28, -100), from, Color(color, 0.6), 18.0)
				draw_line(from + Vector2(20, -70), from, Color(1, 1, 1, 0.7), 7.0)
				draw_circle(from, 18.0, dark(color, 0.9))
				draw_circle(from, 15.5, color)
				draw_circle(from, 8.0, Color.WHITE)
				draw_set_transform(at, 0.0, Vector2(1.0, 1.0 / Combat.FLATTEN))
				draw_arc(Vector2.ZERO, item["radius"], 0.0, TAU, 40, Color(color, 0.5 + 0.5 * t), 3.5)
				draw_set_transform(Vector2.ZERO)
			"trail":
				draw_set_transform(at, 0.0, Vector2(0.55, 1.2))
				draw_circle(Vector2.ZERO, 22.0 * (1.0 - t * 0.5), Color(color, 0.6 * (1.0 - t)))
				draw_set_transform(Vector2.ZERO)
			"bolt": _draw_bolt(item, t, color)
			"aura":
				if is_instance_valid(item["node"]):
					at = item["node"].global_position
				for i in 3:
					var rise := fposmod(t + i / 3.0, 1.0)
					draw_set_transform(at + Vector2(0, -60.0 * rise), 0.0, Vector2(1.0, 0.45))
					draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 28, Color(color, (1.0 - rise) * (1.0 - t * t)), 6.0)
				draw_set_transform(Vector2.ZERO)


func _draw_text(item: Dictionary, t: float, at: Vector2, color: Color) -> void:
	var font := ThemeDB.fallback_font
	var size: int = item["size"]
	var pop := 1.0 + 0.5 * maxf(0.0, 1.0 - t * 6.0)
	var text: String = item["text"]
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_set_transform(at + Vector2(item["side"] * t, -44.0 * sqrt(t)), 0.0, Vector2(pop, pop))
	var alpha := clampf((1.0 - t) * 2.5, 0.0, 1.0)
	draw_string_outline(font, Vector2(-width / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0, 0, 0, alpha))
	draw_string(font, Vector2(-width / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(color, alpha))
	draw_set_transform(Vector2.ZERO)


## Sierp: szeroki pośrodku, zwężony na końcach, wędruje od jednej krawędzi łuku do drugiej.
func _draw_slash(item: Dictionary, t: float, at: Vector2, color: Color) -> void:
	var arc: float = item["arc"]
	var way := -1.0 if item["back"] else 1.0
	var head := -arc / 2.0 + arc * minf(1.0, t * 1.8)
	var tail := maxf(-arc / 2.0, head - arc * 0.75)
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	const STEPS := 12
	for i in STEPS + 1:
		var part := float(i) / STEPS
		var angle: float = item["angle"] + way * lerpf(tail, head, part)
		var dir := Vector2(cos(angle), sin(angle) / 1.25)
		outer.append(at + dir * item["reach"])
		inner.append(at + dir * item["reach"] * (1.0 - 0.34 * sin(part * PI) - 0.01))
	inner.reverse()
	var alpha := 1.0 - t
	for i in STEPS:
		var tone := Color(color, alpha * 0.95 * (0.3 + 0.75 * float(i) / STEPS))
		draw_primitive([outer[i], outer[i + 1], inner[STEPS - i - 1], inner[STEPS - i]], [tone, tone, tone, tone], [])
	draw_polyline(outer, dark(color, alpha * 0.8), 6.0)
	draw_polyline(outer, Color(1, 1, 1, alpha), 3.0)


func _draw_bolt(item: Dictionary, t: float, color: Color) -> void:
	var from: Vector2 = item["at"]
	var to: Vector2 = item["to"]
	var random := RandomNumberGenerator.new()
	random.seed = int(item["seed"]) + int(t * 5.0)
	var steps := maxi(3, int(from.distance_to(to) / 22.0))
	var side := (to - from).normalized().orthogonal()
	var points := PackedVector2Array()
	for i in steps + 1:
		var bend := 0.0 if i == 0 or i == steps else random.randf_range(-11.0, 11.0)
		points.append(from.lerp(to, float(i) / steps) + side * bend)
	draw_polyline(points, dark(color, 0.6 * (1.0 - t)), 11.0)
	draw_polyline(points, Color(color, 1.0 - t * t), 7.0)
	draw_polyline(points, Color(1, 1, 1, 1.0 - t), 2.6)
