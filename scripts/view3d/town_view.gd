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
const LIGHT := preload("res://assets/3d/models/ground_light.png")
## Materiały z Blendera: [tekstura, barwa, świecenie, połysk]. Bez wpisu: tekstura o nazwie materiału.
const LOOK := {
	"cloth.red": ["cloth", Color("e0554f"), 0.0, 0.0],
	"cloth.blue": ["cloth", Color("5b8fd6"), 0.0, 0.0],
	"cloth.bone": ["cloth", Color("f3e8d0"), 0.0, 0.0],
	"cloth.gold": ["cloth", Color("f0c050"), 0.0, 0.0],
	"cloth.sack": ["cloth", Color("d2b283"), 0.0, 0.0],
	"slate": ["slate", Color("e08a66"), 0.0, 0.0],
	"slate.blue": ["slate", Color("7ea4d8"), 0.0, 0.0],
	"dirt": ["path", Color.WHITE, 0.0, 0.0],
	"iron": ["iron", Color.WHITE, 0.0, 0.35],
	"gold": ["", Color("f2c04a"), 0.0, 0.5],
	"glass": ["glass", Color("ffe6a8"), 0.7, 0.0],
	"glass.red": ["glass", Color("ff9a86"), 0.7, 0.0],
	"nightglass": ["glass", Color.WHITE, 0.15, 0.5],
	"glow": ["", Color("ffd36b"), 1.1, 0.0],
	"glow.green": ["", Color("8dffb0"), 1.1, 0.0],
	"glow.blue": ["", Color("8fd0ff"), 1.1, 0.0],
	"embers": ["", Color("ff8a3c"), 1.0, 0.0],
	"wax": ["", Color("fff0cc"), 0.3, 0.0],
	"soot": ["rock", Color("5a5266"), 0.0, 0.0],
	"hay": ["cloth", Color("eccb6c"), 0.0, 0.0],
	"bread": ["", Color("dda15e"), 0.0, 0.0],
	"bottle": ["", Color("4f9a6a"), 0.0, 0.6],
	"fruit.red": ["", Color("e8504a"), 0.0, 0.3],
	"fruit.green": ["", Color("9ccf52"), 0.0, 0.3],
	"fruit.gold": ["", Color("f5b83d"), 0.0, 0.3],
}

var data: Dictionary
var _time := 0.0


func _ready() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string(MODELS + "town.json"))
	_build_town()
	_build_ground()
	_build_sky()
	_build_plants()
	add_child(Effects.new(data))


func _build_town() -> void:
	var town := TOWN.instantiate()
	add_child(town)
	var parts := {"inn_near": 1, "inn_top": 2}
	var made := {}
	for node: MeshInstance3D in town.find_children("*", "MeshInstance3D", true, false):
		var part: int = parts.get(String(node.name), 0)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in node.mesh.get_surface_count():
			var id: String = node.mesh.surface_get_material(i).resource_name
			if not made.has([id, part]):
				made[[id, part]] = _surface(id, part)
			node.set_surface_override_material(i, made[[id, part]])


func _surface(id: String, part: int) -> ShaderMaterial:
	var look: Array = LOOK.get(id, [id, Color.WHITE, 0.0, 0.0])
	var m := ShaderMaterial.new()
	m.shader = SURFACE
	m.set_shader_parameter(&"albedo_tex", load(TEX + look[0] + ".png") if look[0] else _flat(Color.WHITE))
	m.set_shader_parameter(&"tint", look[1])
	m.set_shader_parameter(&"glow", look[2])
	m.set_shader_parameter(&"shine", look[3])
	m.set_shader_parameter(&"part", part)
	m.set_shader_parameter(&"light_tex", LIGHT)
	return m


func _flat(color: Color) -> ImageTexture:
	var image := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	image.fill(color)
	return ImageTexture.create_from_image(image)


func _build_ground() -> void:
	var m := ShaderMaterial.new()
	m.shader = GROUND
	for id: String in ["grass", "path", "cobble"]:
		m.set_shader_parameter({"cobble": "stone_tex"}.get(id, id + "_tex"), load(TEX + id + ".png"))
	m.set_shader_parameter(&"light_tex", LIGHT)
	m.set_shader_parameter(&"inn", Vector4(data.inn[0], data.inn[1], data.inn[2], data.inn[3]))
	var clear := PackedVector3Array()
	for c: Array in data.clear:
		clear.append(Vector3(c[0], c[1], c[2]))
	m.set_shader_parameter(&"clear_count", clear.size())
	clear.resize(8)
	m.set_shader_parameter(&"clear", clear)
	var plane := MeshInstance3D.new()
	plane.mesh = PlaneMesh.new()
	plane.mesh.size = Vector2.ONE * data.ground
	plane.material_override = m
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plane)


## Wszystkie materiały są bez oświetlenia, więc wystarczy kolor tła.
func _build_sky() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("8fc4a0")
	var holder := WorldEnvironment.new()
	holder.environment = env
	add_child(holder)


## Rośliny i głazy: jedna siatka na gatunek w każdym kwadracie, żeby gra rysowała tylko to, co widać.
func _build_plants() -> void:
	const SIDE := 16.0
	const LOW_PLANTS := ["grass", "grass_dark", "fern", "flower_a", "flower_b", "mushroom", "bush", "stump"]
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
		var low: bool = key[0] in LOW_PLANTS
		var custom := Color(1.0 if low else 0.0, 1.0 if low and key[0] not in ["bush", "stump"] else 0.0, 0.0)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true      # bez tego sama dodatkowa dana zeruje kolor wierzchołków
		many.use_custom_data = true
		many.mesh = meshes[key[0]]
		many.instance_count = groups[key].size()
		for i in many.instance_count:
			many.set_instance_transform(i, groups[key][i])
			many.set_instance_color(i, Color.WHITE)
			many.set_instance_custom_data(i, custom)
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if key[0] in ["grass", "grass_dark", "fern", "mushroom"]:
			node.add_to_group(&"small_plants")
		add_child(node)


func _plant_material(id: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.resource_name = id  # siatka zostaje w pamięci podręcznej i przy powrocie do sceny ma już ten materiał
	m.shader = FOLIAGE
	m.set_shader_parameter(&"light_tex", LIGHT)
	return m


func _process(delta: float) -> void:
	_time += delta
	var f := 1.0 + 0.09 * sin(_time * 9.0) * sin(_time * 5.3) + 0.06 * sin(_time * 17.0 + 1.0)
	RenderingServer.global_shader_parameter_set(&"flicker", f)
