class_name NightGlow
extends RefCounted
## Zapalone okna i latarnie: dodatkowy obrazek na budynku (assets/glow, robi go tools/blender/glow.py), niewidoczny w dzień.
##
## Kolor obrazka to szyby razem z odblaskiem na ścianach, więc okna nie potrzebują osobnych świateł.
## Alfa mówi, jak późno gaśnie okno; najwyższa to ogień i latarnie, które świecą do rana.

const ART := "res://assets/glow/%s.png"
const SHADER := """
shader_type canvas_item;
render_mode blend_add, unshaded;
uniform float power = 0.0;
uniform float asleep = 0.0;
varying flat float habit;
void vertex() {
	// w każdym domu chodzą spać o trochę innej porze
	vec2 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	habit = (fract(sin(dot(floor(at), vec2(12.99, 78.23))) * 437.58) - 0.5) * 0.35;
}
void fragment() {
	vec4 light = texture(TEXTURE, UV);
	float awake = max(smoothstep(-0.03, 0.03, light.a - asleep - habit * step(0.01, asleep)), step(0.96, light.a));
	COLOR = vec4(light.rgb * power * awake, 1.0);
}
"""

static var _places := {}
static var _material: ShaderMaterial


## Dokłada blask do rysunku stojącego swoim początkiem na ziemi. Rzeczy bez świateł pomija.
static func attach(sprite: Sprite2D, name_: String) -> void:
	if _places.is_empty():
		_places = JSON.parse_string(FileAccess.get_file_as_string("res://assets/glow/offsets.json"))
	if not _places.has(name_):
		return
	var place: Array = _places[name_]
	var glow := Sprite2D.new()
	glow.texture = load(ART % name_)
	glow.centered = false
	glow.position = Vector2(place[0], place[1]) / sprite.scale
	glow.scale = Vector2(place[2], place[3]) / glow.texture.get_size() / sprite.scale
	glow.material = material()
	glow.add_to_group(&"glow")
	glow.visible = Atmosphere.dark > 0.01
	sprite.add_child(glow)


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = Shader.new()
		_material.shader.code = SHADER
	return _material


## Jeden materiał na wszystkie okna, a w dzień obrazki są schowane i nic nie kosztują.
static func update(tree: SceneTree, dark: float) -> void:
	material().set_shader_parameter(&"power", dark)
	material().set_shader_parameter(&"asleep", DayTime.asleep())
	tree.set_group(&"glow", &"visible", dark > 0.01)
