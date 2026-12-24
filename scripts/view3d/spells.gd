extends Node3D
## Efekty walki w 3D: cięcia, fale uderzeniowe, ostrzeżenia na ziemi, spadające ognie, błyskawice i aury.
## Dostaje te same opisy, które Fx rysuje w wersji 2D.

const Iso := preload("iso.gd")
## Płaskie efekty na ziemi i cięcia: jeden shader, kształt wybiera „shape”.
const DISC := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
uniform int shape = 0;
uniform vec3 color : source_color = vec3(1.0);
uniform float t = 0.0;
uniform float arc = 2.0;
uniform float side = 1.0;
varying vec2 p;
float hash(vec2 q) { return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5); }
float vnoise(vec2 q) {
	vec2 i = floor(q), f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { p = VERTEX.xz; }
void fragment() {
	float r = length(p);
	float a = atan(p.x, p.y);
	float glow = 0.0;
	if (shape == 0) {
		// fala uderzeniowa
		float front = 0.25 + 0.75 * sqrt(t);
		float n = vnoise(vec2(a * 5.0, t * 6.0)) * 0.6 + vnoise(p * 9.0) * 0.4;
		glow = exp(-pow((r - front * 0.96) / 0.05, 2.0)) * (0.7 + n) * 1.5;
		glow += smoothstep(front, front * 0.35, r) * 0.3 * n + smoothstep(front - 0.4, front, r) * step(r, front) * 0.45 * n;
		glow *= pow(1.0 - t, 1.3);
	} else if (shape == 1) {
		// ostrzeżenie przed ciosem
		float inside = 1.0 - smoothstep(0.97, 1.0, r);
		glow = inside * (0.16 + 0.3 * smoothstep(t + 0.02, t - 0.12, r)) * (0.75 + 0.5 * vnoise(p * 7.0 + t * 2.0));
		glow += exp(-pow((r - 0.96) / 0.025, 2.0)) * 1.3 + exp(-pow((r - t) / 0.03, 2.0)) * 0.5 * inside;
	} else if (shape == 2) {
		// cięcie: sierp od ogona do głowy
		float way = a * side;
		float head = -arc * 0.5 + arc * min(1.0, t * 1.9);
		float behind = (head - way) / (arc * 0.8);
		float body = step(0.0, behind) * step(behind, 1.0) * pow(1.0 - behind, 1.6);
		float inner = 1.0 - 0.42 * sin(clamp(behind, 0.0, 1.0) * 3.1416 * 0.5 + 0.6);
		glow = body * smoothstep(inner, 0.96, r) * (1.0 - smoothstep(0.97, 1.0, r));
		glow = glow * (0.8 + 0.7 * vnoise(vec2(r * 26.0, a * 2.0))) * (1.0 - t * t) * 1.5;
	} else {
		// pas szarży, p.y od 0 do 1
		float edge = smoothstep(1.0, 0.86, abs(p.x) );
		glow = edge * (0.2 + 0.5 * step(fract(p.y * 5.0 - t * 4.0 + abs(p.x) * 0.35), 0.4)) * step(0.0, p.y) * (0.4 + 0.6 * t);
	}
	vec3 hot = mix(color, vec3(1.0), clamp(glow - 1.1, 0.0, 0.45));
	ALBEDO = hot * glow * 0.85;
}"""
## Miękkie, zawsze zwrócone do kamery światełko.
const PUFF := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
uniform vec3 color : source_color = vec3(1.0);
uniform float power = 1.0;
uniform float rays = 0.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = length(q);
	float a = atan(q.y, q.x);
	float g = pow(max(0.0, 1.0 - d), 2.4);
	g += rays * pow(max(0.0, 1.0 - d), 1.2) * pow(abs(sin(a * 3.5 + 1.0) * cos(a * 2.0)), 6.0) * 1.6;
	ALBEDO = mix(color, vec3(1.0), clamp(g * power - 0.75, 0.0, 0.6)) * g * power * 0.8;
}"""

## Kierunek do kamery: przesunięcie w tę stronę nie zmienia miejsca na ekranie.
var toward := Vector3(1, 1, 1)

var _disc := Shader.new()
var _puff := Shader.new()
var _plane := PlaneMesh.new()
var _quad := QuadMesh.new()
var _spark := QuadMesh.new()
## Działające efekty: [węzeł, wiek, czas, funkcja(część czasu)].
var _live: Array[Array] = []


func _ready() -> void:
	_disc.code = DISC
	_puff.code = PUFF
	_plane.size = Vector2.ONE * 2.0
	_spark.size = Vector2.ONE * 0.085
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.disable_fog = true
	var dot := GradientTexture2D.new()
	dot.width = 32
	dot.height = 32
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)
	dot.gradient = Gradient.new()
	dot.gradient.set_color(0, Color.WHITE)
	dot.gradient.set_color(1, Color.BLACK)
	m.albedo_texture = dot
	_spark.material = m


func _process(delta: float) -> void:
	for effect in _live:
		effect[1] += delta
		if effect[1] >= effect[2]:
			(effect[0] as Node3D).queue_free()
		else:
			(effect[3] as Callable).call(effect[1] / effect[2])
	_live = _live.filter(func(effect: Array) -> bool: return effect[1] < effect[2])


## Raz na początku pokazuje każdy rodzaj efektu, żeby przeglądarka przygotowała shadery przed walką.
func warm_up(at: Vector2) -> void:
	for item: Dictionary in [{"kind": "ring", "radius": 1.0}, {"kind": "sparks", "radius": 1.0}, {"kind": "hit"},
			{"kind": "slash", "angle": 0.0, "reach": 1.0, "arc": 1.0, "back": false}, {"kind": "bolt", "to": at + Vector2(3, 0)}]:
		item.merge({"at": at, "time": 0.1, "color": Color(0.02, 0.02, 0.02)})
		cast(item)


func cast(item: Dictionary) -> void:
	var at: Vector2 = item["at"]
	var color: Color = item["color"]
	var time: float = item["time"]
	match item["kind"]:
		"hit":
			var spot := Iso.lifted(at, 1.0) + toward * 0.9
			_glow(spot, color, 1.3, time, 1.2, 0.8)
			_sparks(spot, color, 9, 2.6, 0.32)
			_flash(spot, color, 0.9, 0.16)
		"slash":
			var reach: float = item["reach"] / Iso.PIXELS
			var plate := _disc_at(Iso.lifted(at, 1.0), reach, 2, color, maxf(time, 0.24))
			var m: ShaderMaterial = plate.material_override
			m.set_shader_parameter(&"arc", item["arc"])
			m.set_shader_parameter(&"side", 1.0 if item["back"] else -1.0)
			plate.rotation.y = Iso.heading(Vector2.from_angle(item["angle"]))
		"ring":
			_disc_at(Iso.ground(at, 0.07), item["radius"] / Iso.PIXELS, 0, color, time * 1.35)
			_flash(Iso.ground(at, 1.0), color, 1.6, 0.4)
		"sparks":
			_sparks(Iso.ground(at, 0.2), color, 26, item["radius"] / Iso.PIXELS * 2.2, 0.6)
			_glow(Iso.ground(at, 0.5) + toward, color, item["radius"] / Iso.PIXELS * 1.4, 0.3, 0.9, 0.0)
		"warning":
			_disc_at(Iso.ground(at, 0.06), item["radius"] / Iso.PIXELS, 1, color, time)
		"arrow":
			var aim: Vector2 = item["aim"]
			var plate := _disc_at(Iso.ground(at, 0.06), 1.0, 3, color, time)
			plate.rotation.y = Iso.heading(aim)
			plate.scale = Vector3(0.45, 1.0, item["reach"] / Iso.PIXELS)
		"falling": _falling(at, item["radius"] / Iso.PIXELS, time, color)
		"trail": _glow(Iso.lifted(at, 1.0), color, 1.1, time, 0.55, 0.0)
		"bolt": _bolt(Iso.lifted(at, 1.0) + toward, Iso.lifted(item["to"], 1.0) + toward, time, color)
		"aura": _aura(item["node"] as Node2D, time, color)


func _add(node: Node3D, time: float, step: Callable) -> void:
	add_child(node)
	step.call(0.0)
	_live.append([node, 0.0, time, step])


func _disc_at(at: Vector3, radius: float, shape: int, color: Color, time: float) -> MeshInstance3D:
	var plate := MeshInstance3D.new()
	plate.mesh = _plane
	var m := ShaderMaterial.new()
	m.shader = _disc
	m.set_shader_parameter(&"shape", shape)
	m.set_shader_parameter(&"color", color)
	plate.material_override = m
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plate.position = at
	plate.scale = Vector3(radius, 1.0, radius)
	_add(plate, time, func(t: float) -> void: m.set_shader_parameter(&"t", t))
	return plate


func puff(color: Color, size: float, power: float, rays := 0.0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = _quad
	var m := ShaderMaterial.new()
	m.shader = _puff
	m.set_shader_parameter(&"color", color)
	m.set_shader_parameter(&"power", power)
	m.set_shader_parameter(&"rays", rays)
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.scale = Vector3.ONE * size
	return node


func _glow(at: Vector3, color: Color, size: float, time: float, power: float, rays: float) -> void:
	var node := puff(color, size, power, rays)
	node.position = at
	_add(node, time, func(t: float) -> void:
		node.scale = Vector3.ONE * size * (0.6 + 0.6 * sqrt(t))
		(node.material_override as ShaderMaterial).set_shader_parameter(&"power", power * (1.0 - t)))


func _flash(at: Vector3, color: Color, energy: float, time: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.omni_range = 5.5
	_add(light, time, func(t: float) -> void: light.light_energy = energy * (1.0 - t))


func _sparks(at: Vector3, color: Color, count: int, speed: float, time: float) -> void:
	var node := CPUParticles3D.new()
	node.position = at
	node.mesh = _spark
	node.amount = count
	node.lifetime = time
	node.one_shot = true
	node.explosiveness = 0.95
	node.direction = Vector3.UP
	node.spread = 75.0
	node.initial_velocity_min = speed * 0.4
	node.initial_velocity_max = speed
	node.gravity = Vector3(0, -5.0, 0)
	node.color = color.lerp(Color.WHITE, 0.2) * 1.3
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0))
	node.scale_amount_curve = shrink
	node.emitting = true
	_add(node, time * 2.0, func(_t: float) -> void: pass)


func _falling(at: Vector2, radius: float, time: float, color: Color) -> void:
	_disc_at(Iso.ground(at, 0.06), radius, 1, color, time)
	var end := Iso.ground(at, 0.2)
	var start := end + Vector3(1.5, 9.0, -3.5)
	var fire := Node3D.new()
	for i in 6:
		var part := puff(color.lerp(Color.WHITE, 0.5 - i * 0.1) if i < 5 else color, 1.5 - i * 0.18, 1.8 - i * 0.24)
		part.position = (start - end).normalized() * i * 0.42
		fire.add_child(part)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 2.0
	light.omni_range = 7.0
	fire.add_child(light)
	_add(fire, time, func(t: float) -> void: fire.position = start.lerp(end, t * t))


## Błyskawica: wstęga zwrócona do kamery, co chwilę o innym kształcie.
func _bolt(from: Vector3, to: Vector3, time: float, color: Color) -> void:
	var mesh := ImmediateMesh.new()
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _spark.material.duplicate()
	(node.material_override as StandardMaterial3D).albedo_texture = null
	(node.material_override as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	(node.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var side := (to - from).cross(toward).normalized()
	var steps := maxi(4, int(from.distance_to(to) / 0.4))
	_flash(to, color, 1.6, time)
	_glow(to, color, 1.6, time, 1.6, 0.6)
	_add(node, time, func(t: float) -> void:
		mesh.clear_surfaces()
		for layer: Array in [[0.11, color, 0.22], [0.03, color.lerp(Color.WHITE, 0.6), 1.2]]:
			var random := RandomNumberGenerator.new()
			random.seed = int(from.x * 100.0) + int(t * 5.0)
			mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
			for i in steps + 1:
				var bend := 0.0 if i == 0 or i == steps else random.randf_range(-0.28, 0.28)
				var spot := from.lerp(to, float(i) / steps) + side * bend
				mesh.surface_set_color((layer[1] as Color) * float(layer[2]) * (1.0 - t))
				mesh.surface_add_vertex(spot - side * float(layer[0]))
				mesh.surface_set_color((layer[1] as Color) * float(layer[2]) * (1.0 - t))
				mesh.surface_add_vertex(spot + side * float(layer[0]))
			mesh.surface_end())


func _aura(owner_: Node2D, time: float, color: Color) -> void:
	if not is_instance_valid(owner_):
		return
	var root := Node3D.new()
	var light := OmniLight3D.new()
	light.light_color = color
	light.omni_range = 4.0
	light.position.y = 1.0
	root.add_child(light)
	var rings: Array[MeshInstance3D] = []
	for i in 3:
		var plate := MeshInstance3D.new()
		plate.mesh = _plane
		var m := ShaderMaterial.new()
		m.shader = _disc
		m.set_shader_parameter(&"color", color)
		m.set_shader_parameter(&"t", 0.45)
		plate.material_override = m
		plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(plate)
		rings.append(plate)
	_add(root, time * 1.2, func(t: float) -> void:
		if is_instance_valid(owner_):
			root.position = Iso.ground(owner_.global_position)
		light.light_energy = 2.2 * (1.0 - t)
		for i in 3:
			var rise := fposmod(t * 1.4 + i / 3.0, 1.0)
			rings[i].position.y = 0.1 + 2.0 * rise
			rings[i].scale = Vector3.ONE * (1.05 - 0.35 * rise)
			(rings[i].material_override as ShaderMaterial).set_shader_parameter(&"color", color * (1.0 - rise) * (1.0 - t)))
	_sparks(Iso.ground(owner_.global_position, 0.3), color, 16, 3.0, 0.7)
