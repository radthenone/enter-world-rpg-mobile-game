class_name Atmosphere
extends Node2D
## Nastrój świata: pory dnia (DayTime), a na cmentarzach i bagnach mrok o każdej porze. Po ciemku świecą okna, lampy i ogniska.

## Rysunki budynków są jasne, więc światła z opisów osłabiamy.
const GLOW := 0.6
## Mrok złych miejsc w dzień; nocą są tak ciemne jak reszta świata.
const GLOOM := Color(0.50, 0.52, 0.80)
const FIRE := Color(1.0, 0.55, 0.22)
const LAMP := Color(1.0, 0.7, 0.38)

const VIGNETTE := """
shader_type canvas_item;
uniform float strength = 0.88;
void fragment() {
	float d = distance(UV, vec2(0.5));
	COLOR = vec4(0.02, 0.0, 0.03, smoothstep(0.3, 0.78, d) * strength);
}
"""

static var _light_texture: GradientTexture2D

## Ile mroku jest wokół gracza: 0 dzień, 1 noc lub złe miejsce. Od tego zależy siła wszystkich świateł.
static var dark := 1.0

var _time := 0.0
var _sky := CanvasModulate.new()
var _edges: ColorRect
var _gloomy := 0.0
var _is_night := false


func _ready() -> void:
	_gloomy = _gloom()
	dark = maxf(_gloomy, DayTime.night())
	($"../Player" as Player).lamp.dark = dark
	($"../Town/Ground" as TileMapLayer).rendering_quadrant_size = 5
	add_child(_sky)
	for prop in $"../Town/Props".get_children():
		if prop.name.begins_with("Latarnia"):
			light(self, prop.global_position + Vector2(0, -98), LAMP, 1.1, 1.5).add_to_group(&"flame")
			NightGlow.attach(prop.find_children("*", "Sprite2D", true, false)[0], "latarnia")
	for building in $"../Town/Buildings".get_children():
		var forge: bool = building.name == "Kuznia"
		var offset := Vector2(-134, 30) if forge else Vector2(0, 40)
		var glow := light(self, building.global_position + offset, FIRE if forge else LAMP,
				1.5 if forge else 0.55, 1.3 if forge else 1.5)
		if forge:
			glow.add_to_group(&"flame")
		var sprite: Sprite2D = building.get_node(^"Sprite")
		NightGlow.attach(sprite, sprite.texture.resource_path.get_file().get_basename())
	_add_embers.call_deferred()
	_add_vignette()


func _gloom() -> float:
	var cell := WorldMap.cell_of(($"../Player" as Node2D).position)
	return smoothstep(0.1, 0.8, WorldMap.gloom(cell.x, cell.y))


func _process(delta: float) -> void:
	_time += delta
	_gloomy = move_toward(_gloomy, _gloom(), delta * 0.5)
	dark = move_toward(dark, maxf(_gloomy, DayTime.night()), delta * 0.5)
	($"../Player" as Player).lamp.dark = dark
	_sky.color = DayTime.sky().lerp(GLOOM.lerp(DayTime.NIGHT, DayTime.night()), _gloomy)
	NightGlow.update(get_tree(), dark)
	(_edges.material as ShaderMaterial).set_shader_parameter(&"strength", lerpf(0.34, 0.8, dark))
	flicker(get_tree(), _time)


## Światła migoczą, a w dzień gasną. Zgaszone nic nie kosztują.
static func flicker(tree: SceneTree, time: float) -> void:
	var lamps := tree.get_nodes_in_group(&"lamp")
	for i in lamps.size():
		var lamp: PointLight2D = lamps[i]
		var base: float = lamp.get_meta(&"energy") * dark
		lamp.enabled = base > 0.02
		if lamp.is_in_group(&"flame"):
			base *= 1.0 + 0.09 * sin(time * 7.0 + i * 2.1) + 0.05 * sin(time * 17.0 + i)
		lamp.energy = base


## Okrągłe miękkie światło; dodane do parent, jeśli podany.
static func light(parent: Node, at: Vector2, color: Color, energy: float, size: float) -> PointLight2D:
	var result := PointLight2D.new()
	result.texture = light_texture()
	result.color = color
	energy *= GLOW
	result.energy = energy
	result.texture_scale = size
	result.position = at
	result.set_meta(&"energy", energy)
	result.add_to_group(&"lamp")
	if parent:
		parent.add_child(result)
	return result


## Jedna tekstura dla wszystkich świateł: mniej pamięci i szybsze rysowanie.
static func light_texture() -> GradientTexture2D:
	if _light_texture:
		return _light_texture
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 256
	texture.height = 256
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	_light_texture = texture
	return texture


## W mroku iskry, nocą świetliki, w dzień płatki kwiatów, w górach śnieg.
func _add_embers() -> void:
	var embers := CPUParticles2D.new()
	embers.amount = 70
	embers.lifetime = 6.0
	embers.preprocess = 6.0
	embers.local_coords = false
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = Vector2(800, 480)
	embers.spread = 30.0
	embers.gravity = Vector2.ZERO
	embers.scale_amount_min = 1.5
	embers.scale_amount_max = 3.5
	var glow := CanvasItemMaterial.new()
	glow.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	embers.material = glow
	embers.z_index = 5
	$"../Player".add_child(embers)
	var world: World = $"../World"
	world.place_changed.connect(func(_place: String) -> void: _set_weather(embers, world.is_snowy()))
	_set_weather(embers, world.is_snowy())
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.autostart = true
	timer.timeout.connect(func() -> void:
		if _is_night != (DayTime.night() > 0.5):
			_is_night = not _is_night
			_set_weather(embers, world.is_snowy()))
	add_child(timer)


func _set_weather(embers: CPUParticles2D, snowy: bool) -> void:
	var night := _gloom() > 0.4 and not snowy
	var flies := _is_night and not night and not snowy
	embers.color = Color(1.0, 0.5, 0.2, 0.8) if night else Color(0.86, 1.0, 0.45, 0.8) if flies else Color(1, 1, 1, 0.9) if snowy else Color(1.0, 0.78, 0.86, 0.85)
	embers.amount = 70 if night or snowy else 18
	embers.direction = Vector2(0.3, -1) if night or flies else Vector2(-0.4, 1)
	embers.initial_velocity_min = 8.0 if night or flies else 25.0
	embers.initial_velocity_max = 30.0 if night or flies else 60.0


func _add_vignette() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = VIGNETTE
	var material := ShaderMaterial.new()
	material.shader = shader
	rect.material = material
	_edges = rect
	layer.add_child(rect)
