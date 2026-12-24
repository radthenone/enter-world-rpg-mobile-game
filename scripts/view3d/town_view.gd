extends Node3D
## Widok 3D Popielnego Rynku i lasu za bramą: town.glb, ziemia, rośliny, niebo i lampy.

const TOWN := preload("res://assets/3d/models/town.glb")
const SURFACE := preload("res://scripts/view3d/surface.gdshader")
const NATURE := preload("res://assets/3d/models/nature.glb")
const FOLIAGE := preload("res://scripts/view3d/foliage.gdshader")
const Effects := preload("effects.gd")
const GROUND := preload("res://scripts/view3d/ground.gdshader")
const MODELS := "res://assets/3d/models/"
const TEX := "res://assets/3d/textures/"
## Materiały z Blendera: [tekstura, barwa, metal, mnożnik szorstkości, świecenie].
const LOOK := {
	"cloth.red": ["cloth", Color(0.42, 0.05, 0.05), 0.0, 1.0, 0.0],
	"cloth.blue": ["cloth", Color(0.08, 0.13, 0.27), 0.0, 1.0, 0.0],
	"cloth.bone": ["cloth", Color(0.75, 0.68, 0.55), 0.0, 1.0, 0.0],
	"cloth.gold": ["cloth", Color(0.75, 0.5, 0.16), 0.0, 0.7, 0.0],
	"cloth.sack": ["cloth", Color(0.52, 0.4, 0.26), 0.0, 1.0, 0.0],
	"iron": ["iron", Color(0.9, 0.9, 0.95), 0.75, 0.95, 0.0],
	"gold": ["iron", Color(3.2, 2.1, 0.8), 0.9, 0.6, 0.0],
	"glass": ["glass", Color(1.0, 0.86, 0.66), 0.0, 1.0, 1.9],
	"glass.red": ["glass", Color(1.0, 0.42, 0.3), 0.0, 1.0, 2.0],
	"nightglass": ["glass", Color(0.12, 0.2, 0.34), 0.0, 1.0, 0.12],
	"glow": ["", Color(1.0, 0.62, 0.26), 0.0, 1.0, 5.0],
	"glow.green": ["", Color(0.3, 1.0, 0.5), 0.0, 1.0, 1.6],
	"glow.blue": ["", Color(0.3, 0.6, 1.0), 0.0, 1.0, 4.0],
	"embers": ["bark", Color(5.0, 1.2, 0.25), 0.0, 1.0, 1.1],
	"wax": ["", Color(0.85, 0.74, 0.55), 0.0, 0.6, 0.12],
	"soot": ["rock", Color(0.12, 0.1, 0.1), 0.0, 1.0, 0.0],
	"hay": ["bark", Color(3.4, 2.5, 1.1), 0.0, 1.0, 0.0],
	"bread": ["rock", Color(1.5, 0.9, 0.45), 0.0, 0.8, 0.0],
	"bottle": ["", Color(0.07, 0.12, 0.07), 0.0, 0.15, 0.0],
	"fruit.red": ["", Color(0.45, 0.06, 0.04), 0.0, 0.4, 0.0],
	"fruit.green": ["", Color(0.2, 0.3, 0.07), 0.0, 0.4, 0.0],
	"fruit.gold": ["", Color(0.6, 0.38, 0.08), 0.0, 0.4, 0.0],
}

var data: Dictionary
var env: Environment
var _time := 0.0
var _lights: Array[OmniLight3D] = []


func _ready() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string(MODELS + "town.json"))
	_build_town()
	_build_ground()
	_build_sky()
	_build_lights()
	_build_plants()
	add_child(Effects.new(data))


func _build_town() -> void:
	var town := TOWN.instantiate()
	add_child(town)
	var parts := {"inn_near": 1, "inn_top": 2}
	for node: MeshInstance3D in town.find_children("*", "MeshInstance3D", true, false):
		var part: int = parts.get(String(node.name), 0)
		for i in node.mesh.get_surface_count():
			node.set_surface_override_material(i, _surface(node.mesh.surface_get_material(i).resource_name, part))
		if part:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# cień karczmy zostaje, gdy dach znika
	var inn: Array = data.inn
	for box: Array in [
		[Vector3(inn[1] - inn[0] + 0.5, 3.0, inn[3] - inn[2] + 0.5), 4.6],
		[Vector3(inn[1] - inn[0] + 0.8, 2.6, 4.2), 7.2], [Vector3(inn[1] - inn[0] + 0.8, 2.2, 1.6), 9.4]]:
		var proxy := MeshInstance3D.new()
		proxy.mesh = BoxMesh.new()
		proxy.mesh.size = box[0]
		proxy.position = Vector3((inn[0] + inn[1]) / 2.0, box[1], -(inn[2] + inn[3]) / 2.0)
		proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		add_child(proxy)


func _surface(id: String, part: int) -> ShaderMaterial:
	var look: Array = LOOK.get(id, [id, Color.WHITE, 0.0, 1.0, 0.0])
	var m := ShaderMaterial.new()
	m.shader = SURFACE
	if look[0]:
		m.set_shader_parameter(&"albedo_tex", load(TEX + look[0] + "_a.png"))
		m.set_shader_parameter(&"detail_tex", load(TEX + look[0] + "_n.png"))
	else:
		m.set_shader_parameter(&"albedo_tex", _flat(Color.WHITE))
		m.set_shader_parameter(&"detail_tex", _flat(Color(0.5, 0.5, 1.0, 1.0)))
	var c: Color = look[1]
	m.set_shader_parameter(&"tint", c)
	m.set_shader_parameter(&"metal", look[2])
	m.set_shader_parameter(&"rough_scale", look[3])
	m.set_shader_parameter(&"glow", look[4])
	m.set_shader_parameter(&"light_range", data.range)
	m.set_shader_parameter(&"part", part)
	return m


func _flat(color: Color) -> ImageTexture:
	var image := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	image.fill(color)
	return ImageTexture.create_from_image(image)


func _build_ground() -> void:
	var m := ShaderMaterial.new()
	m.shader = GROUND
	for pair: Array in [["stone_a", "cobble_a"], ["stone_n", "cobble_n"], ["dirt_a", "dirt_a"], ["dirt_n", "dirt_n"]]:
		m.set_shader_parameter(pair[0], load(TEX + pair[1] + ".png"))
	m.set_shader_parameter(&"light_tex", load(MODELS + "ground_light.png"))
	m.set_shader_parameter(&"light_range", data.range)
	m.set_shader_parameter(&"ground_size", data.ground)
	m.set_shader_parameter(&"inn", Vector4(data.inn[0], data.inn[1], data.inn[2], data.inn[3]))
	# kafle po 8 m, bo liczba lamp na jeden obiekt jest ograniczona
	var tile := PlaneMesh.new()
	tile.size = Vector2.ONE * 8.0
	var half := int(data.ground / 16.0)
	for x in range(-half, half + 1):
		for z in range(-half, half + 1):
			var plane := MeshInstance3D.new()
			plane.mesh = tile
			plane.material_override = m
			plane.position = Vector3(x * 8.0, 0.0, z * 8.0)
			plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(plane)


func _build_sky() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.022, 0.03, 0.055)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.34, 0.45, 0.8)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.25
	env.tonemap_white = 5.0
	env.glow_enabled = true
	env.glow_intensity = 0.75
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.95
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.05, 0.075, 0.14)
	env.fog_density = 0.9
	env.fog_depth_begin = 45.0
	env.fog_depth_end = 78.0
	var holder := WorldEnvironment.new()
	holder.environment = env
	add_child(holder)
	var moon := DirectionalLight3D.new()
	var r: Array = data.moon
	# obrót z układu Blendera (z w górę) do układu Godota (y w górę)
	var b := Basis(Vector3(0, 0, 1), r[2]) * Basis(Vector3(1, 0, 0), r[0])
	var dir: Vector3 = b * Vector3(0, 0, -1)
	moon.look_at_from_position(Vector3.ZERO, Vector3(dir.x, dir.z, -dir.y))
	moon.light_color = Color(0.6, 0.72, 1.0)
	moon.light_energy = 0.62
	moon.shadow_enabled = true
	moon.shadow_blur = 1.4
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	moon.directional_shadow_max_distance = 58.0
	add_child(moon)
	# słabe światło od strony kamery tylko na bohatera, żeby był czytelny w cieniu
	var fill := DirectionalLight3D.new()
	fill.look_at_from_position(Vector3(4.0, 5.0, 9.0), Vector3.ZERO)
	fill.light_color = Color(1.0, 0.86, 0.72)
	fill.light_energy = 0.85
	fill.light_cull_mask = 2
	add_child(fill)


## Lampy z Blendera. Światło na murach jest wypalone, więc tu dodają głównie połysk
## i oświetlają bohatera (osobne lampy na warstwie 2).
func _build_lights() -> void:
	for l: Dictionary in data.lights:
		if l.kind == "window" or (l.kind == "candle" and l.energy < 50.0):
			continue
		for hero_layer: bool in [false, true]:
			if l.kind == "candle" and not hero_layer:
				continue
			var o := OmniLight3D.new()
			o.position = Vector3(l.at[0], l.at[2], -l.at[1])
			o.light_color = Color(l.color[0], l.color[1], l.color[2])
			o.omni_range = l.reach
			o.omni_attenuation = 1.3
			o.light_energy = (l.energy / 42.0) if hero_layer else 0.55
			o.light_specular = 0.6 if hero_layer else 2.2
			o.light_cull_mask = 2 if hero_layer else 1
			o.distance_fade_enabled = true
			o.distance_fade_begin = 22.0
			o.distance_fade_length = 6.0
			o.set_meta(&"energy", o.light_energy)
			add_child(o)
			_lights.append(o)


## Rośliny i głazy: jedna siatka na gatunek w każdym kwadracie, żeby gra rysowała tylko to, co widać.
func _build_plants() -> void:
	const SIDE := 16.0
	var meshes := {}
	var nature := NATURE.instantiate()
	for node: MeshInstance3D in nature.find_children("*", "MeshInstance3D", true, false):
		for i in node.mesh.get_surface_count():
			node.mesh.surface_set_material(i, _plant_material(node.mesh.surface_get_material(i).resource_name))
		meshes[String(node.name)] = node.mesh
	nature.free()
	var groups := {}
	for plant: Array in data.plants:
		var at := Vector3(plant[1], 0.0, -plant[2])
		var key := [plant[0], floori(at.x / SIDE), floori(at.z / SIDE)]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(Transform3D(Basis(Vector3.UP, plant[3]).scaled(Vector3.ONE * plant[4]), at))
	for key: Array in groups:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = meshes[key[0]]
		many.instance_count = groups[key].size()
		for i in many.instance_count:
			many.set_instance_transform(i, groups[key][i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		if key[0] in ["grass", "fern"]:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_to_group(&"small_plants")
		add_child(node)


func _plant_material(id: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.resource_name = id  # siatka zostaje w pamięci podręcznej i przy powrocie do sceny ma już ten materiał
	m.shader = FOLIAGE
	m.set_shader_parameter(&"albedo_tex", load(TEX + {"leaf": "foliage.png", "bark": "bark_a.png", "rock": "rock_a.png"}[id]))
	m.set_shader_parameter(&"cutout", id == "leaf")
	m.set_shader_parameter(&"light_tex", load(MODELS + "ground_light.png"))
	m.set_shader_parameter(&"light_range", data.range)
	m.set_shader_parameter(&"ground_size", data.ground)
	return m


func _process(delta: float) -> void:
	_time += delta
	var f := 1.0 + 0.09 * sin(_time * 9.0) * sin(_time * 5.3) + 0.06 * sin(_time * 17.0 + 1.0)
	RenderingServer.global_shader_parameter_set(&"flicker", f)
	for i in _lights.size():
		_lights[i].light_energy = _lights[i].get_meta(&"energy") * (1.0 + 0.16 * sin(_time * 11.0 + i * 2.4) * sin(_time * 6.1 + i))
