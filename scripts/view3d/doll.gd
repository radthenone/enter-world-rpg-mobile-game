extends Node3D
## Postać anime złożona z części: ciało w stroju roli, twarz, fryzura i to, co trzyma w dłoniach.
## Wszystkie części są sklejone w jedną siatkę z kolorami w wierzchołkach, więc postać to dwa wywołania rysowania.
## Modele robi tools/blender3d/people.py.

const CREATURE := preload("creature.gdshader")
const OUTLINE := preload("outline.gdshader")
const DIR := "res://assets/3d/models/hero/"
## Fryzura z kreatora -> części modelu.
const HAIR := {
	"short": ["hair_short"], "long": ["hair_long"], "ponytail": ["hair_short", "tail_high"], "bun": ["hair_bob", "hair_bun"],
	"curly": ["hair_fluffy"], "mohawk": ["hair_mohawk"], "none": [], "bob": ["hair_bob"], "tails": ["hair_tails", "cap"], "braid": ["hair_bob", "braid"],
}
const EMBER := {"knight": Color("ff8a2a"), "mage": Color("8fd8ff"), "ranger": Color("6fe07a"), "traveler": Color("ffb43a")}
## Model przedmiotu -> część w dłoni. Reszta przedmiotów nie jest jeszcze widoczna na postaci.
const HELD := {"sword_wood": "sword_wood", "knife": "knife", "stick": "stick", "shield_wood": "shield_wood", "bow_simple": "bow_simple",
	"sword": "sword_wood", "axe": "sword_wood", "staff": "stick", "shield_round": "shield_wood", "shield_kite": "shield_wood", "bow": "bow_simple"}
## Którym zestawem animacji rusza się postać z tą bronią.
const STYLES := {"stick": "staff_", "bow_simple": "bow_"}

static var _library := {}
static var _made := {}
static var _info := {}

var skeleton: Skeleton3D
var anim: AnimationPlayer
var skin := ShaderMaterial.new()
var line := ShaderMaterial.new()
## Przedrostek animacji: "", "staff_" albo "bow_".
var style := ""
var weapon := ""
## Punkty broni z modelu: „blade”, „staff”, „string”.
var info := {}

var _mesh := MeshInstance3D.new()
var _rig: Node
var _sex := ""


func _init() -> void:
	skin.shader = CREATURE
	line.shader = OUTLINE
	skin.next_pass = line
	var atlas: Texture2D = load(DIR + "heads.png")
	skin.set_shader_parameter(&"atlas", atlas)
	skin.set_shader_parameter(&"linear_colors", false)
	line.set_shader_parameter(&"linear_colors", false)
	line.set_shader_parameter(&"atlas", atlas)
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.extra_cull_margin = 1.5
	_mesh.material_override = skin


## Ubiera postać. look to CharacterAppearance.values, worn: miejsce -> id przedmiotu.
func dress(look: Dictionary, worn: Dictionary) -> void:
	_take_rig("f" if look["sex"] == 0 else "m")
	var role: String = CharacterAppearance.OUTFITS[look["outfit"]]
	var colors := {
		"cloth": lively(CharacterAppearance.PRIMARY_COLORS[look["primary"]]),
		"skin": CharacterAppearance.SKIN_TONES[look["skin"]],
		"hair": CharacterAppearance.HAIR_TONES[look["hair_color"]],
		"iris": CharacterAppearance.EYE_COLORS[look["eye_color"]],
	}
	var shift: Array = info["iris"][look["eyes"]]
	var parts := [role, "face_%d" % look["face"]]
	parts.append_array(HAIR[CharacterAppearance.HAIR_STYLES[look["hair"]]])
	style = ""
	weapon = ""
	for slot: String in ["weapon", "shield"]:
		if worn.has(slot):
			var item := Items.data(worn[slot])
			var part: String = HELD.get(item.get("model3d", item["model"]), "")
			parts.append(part)
			if slot == "weapon":
				weapon = part
				style = STYLES.get(part, "")
	skin.set_shader_parameter(&"ember", EMBER[role])
	var size := {"build": (look["build"] - 2) / 2.0, "bust": (look["bust"] - 2) / (2.0 if look["bust"] > 2 else 2.8)}
	_mesh.mesh = _join(parts, colors, size, Vector2(shift[0], shift[1]))


## Kolory z kreatora są zrobione pod mroczną wersję 2D. Tu dostają jasność i nasycenie jak w rysunku.
static func lively(color: Color, top := 0.84, boost := 1.18) -> Color:
	return Color.from_hsv(color.h, clampf(color.s * boost, 0.0, 0.82), clampf(0.34 + color.v * 1.15, 0.0, top))


func _take_rig(sex: String) -> void:
	if sex == _sex:
		return
	_sex = sex
	if _rig:
		_mesh.get_parent().remove_child(_mesh)
		_rig.free()
	_rig = (load(DIR + sex + ".glb") as PackedScene).instantiate()
	add_child(_rig)
	skeleton = _rig.find_children("*", "Skeleton3D", true, false)[0]
	anim = _rig.find_children("*", "AnimationPlayer", true, false)[0]
	if not _info.has(sex):
		_info[sex] = JSON.parse_string(FileAccess.get_file_as_string(DIR + sex + ".json"))
		_library[sex] = _read_parts(_rig)
	info = _info[sex]
	for part: Node in _rig.find_children("*", "MeshInstance3D", true, false):
		part.free()
	skeleton.add_child(_mesh)
	_mesh.skeleton = NodePath("..")


## Część -> [nazwy kości, [[grupa barwienia, tablice siatki, przesunięcia dla suwaków]]].
static func _read_parts(rig: Node) -> Dictionary:
	var parts := {}
	for node: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		var names := PackedStringArray()
		for i in node.skin.get_bind_count():
			names.append(node.skin.get_bind_name(i))
		var mesh: ArrayMesh = node.mesh
		var pieces := []
		for i in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(i)
			var sliders := {}
			var shapes := mesh.surface_get_blend_shape_arrays(i)
			for k in shapes.size():
				var moved: PackedVector3Array = shapes[k][Mesh.ARRAY_VERTEX]
				if mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED:
					var rest: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
					for v in moved.size():
						moved[v] -= rest[v]
				sliders[String(mesh.get_blend_shape_name(k))] = moved
			pieces.append([mesh.surface_get_material(i).resource_name.trim_prefix("="), arrays, sliders])
		parts[String(node.name)] = [names, pieces]
	return parts


func _join(parts: Array, colors: Dictionary, size: Dictionary, iris: Vector2) -> ArrayMesh:
	var key := var_to_str([_sex, parts, colors, size, iris])
	if _made.has(key):
		return _made[key]
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tints := PackedColorArray()
	var uvs := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var order := PackedInt32Array()
	for id: String in parts:
		if not _library[_sex].has(id):
			continue
		var part: Array = _library[_sex][id]
		var map := PackedInt32Array()
		for bone: String in part[0]:
			map.append(skeleton.find_bone(bone))
		for piece: Array in part[1]:
			var group: String = piece[0]
			var from: Array = piece[1]
			var color := (colors.get(group, Color.WHITE) as Color)
			var start := points.size()
			var spots: PackedVector3Array = from[Mesh.ARRAY_VERTEX].duplicate()
			for slider: String in piece[2]:
				var by: float = size[slider]
				if by != 0.0:
					var moved: PackedVector3Array = piece[2][slider]
					for v in spots.size():
						spots[v] += moved[v] * by
			points.append_array(spots)
			normals.append_array(from[Mesh.ARRAY_NORMAL])
			for c: Color in from[Mesh.ARRAY_COLOR]:
				var kind := c.a
				if group == "ember":
					kind = 0.6
				elif kind > 0.15 and kind < 0.3 and group != "skin":
					kind = 0.35
				var plain := c.linear_to_srgb()
				tints.append(Color(plain.r * color.r, plain.g * color.g, plain.b * color.b, kind))
			if from[Mesh.ARRAY_TEX_UV] != null:
				var given: PackedVector2Array = from[Mesh.ARRAY_TEX_UV].duplicate()
				if group == "iris":
					for v in given.size():
						given[v] += iris
				uvs.append_array(given)
			else:
				var blank := PackedVector2Array()
				blank.resize(spots.size())
				blank.fill(Vector2.ONE * 0.002)       # biały róg tekstury
				uvs.append_array(blank)
			for bone: int in from[Mesh.ARRAY_BONES]:
				bones.append(map[bone])
			weights.append_array(from[Mesh.ARRAY_WEIGHTS])
			for index: int in from[Mesh.ARRAY_INDEX]:
				order.append(index + start)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = tints
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if _made.size() > 24:
		_made.clear()       # w kreatorze każde kliknięcie to nowa siatka
	_made[key] = mesh
	return mesh
