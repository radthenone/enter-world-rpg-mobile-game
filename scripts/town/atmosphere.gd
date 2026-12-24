class_name Atmosphere
extends Node2D
## Mroczny nastrój świata: przyciemnienie, ciepłe światła, żar w powietrzu i winieta.

const NIGHT := Color(0.72, 0.7, 0.86)
const FIRE := Color(1.0, 0.55, 0.22)
const LAMP := Color(1.0, 0.7, 0.38)

const VIGNETTE := """
shader_type canvas_item;
void fragment() {
	float d = distance(UV, vec2(0.5));
	COLOR = vec4(0.02, 0.0, 0.03, smoothstep(0.3, 0.78, d) * 0.88);
}
"""

static var _light_texture: GradientTexture2D

var _time := 0.0


func _ready() -> void:
	var night := CanvasModulate.new()
	night.color = NIGHT
	add_child(night)
	for prop in $"../Town/Props".get_children():
		if prop.name.begins_with("Latarnia"):
			light(self, prop.global_position + Vector2(0, -98), LAMP, 1.1, 1.5).add_to_group(&"flame")
	for building in $"../Town/Buildings".get_children():
		var forge: bool = building.name == "Kuznia"
		var offset := Vector2(-134, 30) if forge else Vector2(0, 40)
		var glow := light(self, building.global_position + offset, FIRE if forge else LAMP,
				1.5 if forge else 0.55, 1.3 if forge else 1.5)
		if forge:
			glow.add_to_group(&"flame")
	var hero := light(null, Vector2(0, -28), Color(0.85, 0.8, 1.0), 0.55, 1.6)
	hero.name = "HeroLight"
	$"../Player".add_child.call_deferred(hero)
	_add_embers.call_deferred()
	_add_vignette()


func _process(delta: float) -> void:
	_time += delta
	var flames := get_tree().get_nodes_in_group(&"flame")
	for i in flames.size():
		var flame: PointLight2D = flames[i]
		var base: float = flame.get_meta(&"energy")
		flame.energy = base * (1.0 + 0.09 * sin(_time * 7.0 + i * 2.1) + 0.05 * sin(_time * 17.0 + i))


## Okrągłe miękkie światło; dodane do parent, jeśli podany.
static func light(parent: Node, at: Vector2, color: Color, energy: float, size: float) -> PointLight2D:
	var result := PointLight2D.new()
	result.texture = _make_light_texture()
	result.color = color
	result.energy = energy
	result.texture_scale = size
	result.position = at
	result.set_meta(&"energy", energy)
	if parent:
		parent.add_child(result)
	return result


## Jedna tekstura dla wszystkich świateł: mniej pamięci i szybsze rysowanie.
static func _make_light_texture() -> GradientTexture2D:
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


## Iskry i popiół unoszące się wokół postaci.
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


## W górach zamiast iskier pada śnieg.
func _set_weather(embers: CPUParticles2D, snowy: bool) -> void:
	embers.color = Color(0.85, 0.9, 1.0, 0.75) if snowy else Color(1.0, 0.5, 0.2, 0.8)
	embers.direction = Vector2(-0.4, 1) if snowy else Vector2(0.3, -1)
	embers.initial_velocity_min = 40.0 if snowy else 8.0
	embers.initial_velocity_max = 90.0 if snowy else 30.0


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
	layer.add_child(rect)
