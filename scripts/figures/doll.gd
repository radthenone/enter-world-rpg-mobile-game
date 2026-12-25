extends Node3D
## Postać anime złożona z części: ciało w stroju roli, twarz, fryzura i to, co trzyma w dłoniach.
## Wszystkie części są sklejone w jedną siatkę, więc postać to dwa wywołania rysowania. Kolory z kreatora to parametry
## materiału, dlatego ich zmiana nic nie kosztuje; od nowa skleja się tylko przy innej części albo sylwetce.
## Modele robi tools/blender3d/people.py.

const CREATURE := preload("creature.gdshader")
const OUTLINE := preload("outline.gdshader")
const TorchArm := preload("torch_arm.gd")
const DIR := "res://assets/3d/models/hero/"
## Fryzura z kreatora -> części modelu.
const HAIR := {
	"short": ["hair_short"], "long": ["hair_long"], "ponytail": ["hair_short", "tail_high"], "bun": ["hair_bob", "hair_bun"],
	"curly": ["hair_fluffy"], "mohawk": ["hair_mohawk"], "none": [], "bob": ["hair_bob"], "tails": ["hair_tails", "cap"], "braid": ["hair_bob", "braid"],
}
const EMBER := {"knight": Color("ff8a2a"), "mage": Color("8fd8ff"), "ranger": Color("6fe07a"), "traveler": Color("ffb43a")}
## Którym zestawem animacji rusza się postać z tą bronią.
const STYLES := {"stick": "staff_", "staff": "staff_", "bow_simple": "bow_", "bow": "bow_"}

## Grupa barwienia z modelu -> numer w dye.gdshaderinc.
const DYES := {"cloth": 1, "skin": 2, "hair": 3, "iris": 4, "c1": 5, "c2": 6, "c3": 7}

static var _library := {}
static var _made := {}
static var _info := {}
static var _rigs := {}

var skeleton: Skeleton3D
var anim: AnimationPlayer
var skin := ShaderMaterial.new()
var line := ShaderMaterial.new()
## Przedrostek animacji: "", "staff_" albo "bow_".
var style := ""
var weapon := ""
## Punkty broni z modelu: „blade”, „staff”, „string”.
var info := {}

## W grze postać jest mała, więc bierze rzadsze siatki („_lo”). Kreator i portret pokazują gęste.
var fine := true
## Bez broni i tarczy: na stołku, przy ognisku i w siodle.
var bare_hands := false
## Pochodnia w lewej ręce; tarcza wędruje wtedy na plecy.
var torch := false

var _mesh := MeshInstance3D.new()
var _arm: TorchArm
var _rig: Node
var _sex := ""


func _init() -> void:
	skin.shader = CREATURE
	line.shader = OUTLINE
	skin.next_pass = line
	paint(&"atlas", load(DIR + "heads.png"))
	paint(&"linear_colors", false)
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.extra_cull_margin = 1.5
	_mesh.material_override = skin


## Ustawia parametr postaci i jej konturu.
func paint(id: StringName, value: Variant) -> void:
	skin.set_shader_parameter(id, value)
	line.set_shader_parameter(id, value)


## Ubiera postać. look to CharacterAppearance.values, worn: miejsce -> id przedmiotu.
## only_head zostawia samą głowę, na miniaturki w kreatorze.
func dress(look: Dictionary, worn: Dictionary, only_head := false) -> void:
	_take_rig("f" if look["sex"] == 0 else "m")
	var role: String = CharacterAppearance.OUTFITS[look["outfit"]]
	var dyes := {
		&"dye_cloth": lively(CharacterAppearance.PRIMARY_COLORS[look["primary"]]), &"dye_skin": CharacterAppearance.SKIN_TONES[look["skin"]],
		&"dye_hair": CharacterAppearance.HAIR_TONES[look["hair_color"]], &"dye_iris": CharacterAppearance.EYE_COLORS[look["eye_color"]],
	}
	for id: StringName in dyes:
		var color: Color = dyes[id]
		paint(id, Vector3(color.r, color.g, color.b))
	var shift: Array = info["iris"][look["eyes"]]
	paint(&"iris_shift", Vector2(shift[0], shift[1]))
	var parts := ["face_%d" % look["face"]]
	# pod hełmem i kapturem fryzury nie ma, one mają własną grzywkę
	if only_head or not worn.has("helm") or _item(worn["helm"]).has("keeps_hair"):
		parts.append_array(HAIR[CharacterAppearance.HAIR_STYLES[look["hair"]]])
	if not only_head:
		parts.append(role)
	style = ""
	weapon = ""
	if not only_head:
		for slot: String in worn:
			var item := _item(worn[slot])
			var part: String = item.get("model3d", item["model"])
			if slot in ["weapon", "shield"]:
				if bare_hands:
					continue
				if slot == "weapon":
					weapon = part
					style = STYLES.get(part, "")
			parts.append([part] + _item_colors(item))
	paint(&"ember", EMBER[role])
	_hold_torch(torch and not bare_hands and not only_head)
	var bust: int = look["bust"] - 2
	var sliders := {"build": (look["build"] - 2) / 2.0, "bust": bust / (2.0 if bust > 0 else 2.8)}
	if look["mouth"] > 0:
		sliders["mouth_%d" % look["mouth"]] = 1.0
	_mesh.mesh = _join(parts, sliders)


## Kolory z kreatora są zrobione pod mroczną wersję 2D. Tu dostają jasność i nasycenie jak w rysunku.
static func lively(color: Color, top := 0.84, boost := 1.18) -> Color:
	return Color.from_hsv(color.h, clampf(color.s * boost, 0.0, 0.82), clampf(0.34 + color.v * 1.15, 0.0, top))


## Mieszkańcy noszą rzeczy spoza spisu, więc zamiast id mogą mieć gotowy opis.
static func _item(worn: Variant) -> Dictionary:
	return worn if worn is Dictionary else Items.data(worn)


## Trzy kolory przedmiotu ze spisu, rozjaśnione do rysunkowej palety.
static func _item_colors(item: Dictionary) -> Array:
	return item["colors"].map(func(code: String) -> Color: 
		return Color(code) if item.has("plain") else lively(Color(code), 0.92, 1.1))


func _take_rig(sex: String) -> void:
	if sex == _sex:
		return
	_sex = sex
	if _rig:
		_hold_torch(false)
		_mesh.get_parent().remove_child(_mesh)
		_rig.free()
	if not _rigs.has(sex):
		_prepare_rig(sex)
	_rig = (_rigs[sex] as PackedScene).instantiate()
	add_child(_rig)
	skeleton = _rig.find_children("*", "Skeleton3D", true, false)[0]
	anim = _rig.find_children("*", "AnimationPlayer", true, false)[0]
	info = _info[sex]
	skeleton.add_child(_mesh)
	_mesh.skeleton = NodePath("..")


## Raz na płeć: części modelu trafiają do biblioteki, a zostaje sam szkielet z animacjami.
static func _prepare_rig(sex: String) -> void:
	_info[sex] = JSON.parse_string(FileAccess.get_file_as_string(DIR + sex + ".json"))
	var rig := (load(DIR + sex + ".glb") as PackedScene).instantiate()
	_library[sex] = _read_parts(rig, rig.find_children("*", "Skeleton3D", true, false)[0])
	for part: Node in rig.find_children("*", "MeshInstance3D", true, false):
		part.free()
	var player: AnimationPlayer = rig.find_children("*", "AnimationPlayer", true, false)[0]
	for id: String in player.get_animation_list():
		if id.get_slice("_", id.get_slice_count("_") - 1) in ["idle", "walk", "run", "sit", "ride"]:
			player.get_animation(id).loop_mode = Animation.LOOP_LINEAR
	_rigs[sex] = PackedScene.new()
	(_rigs[sex] as PackedScene).pack(rig)
	rig.free()


## Część -> [[tablice siatki gotowe do sklejania, przesunięcia dla suwaków]].
static func _read_parts(rig: Node, bones: Skeleton3D) -> Dictionary:
	var parts := {}
	for node: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		var map := PackedInt32Array()
		for i in node.skin.get_bind_count():
			map.append(bones.find_bone(node.skin.get_bind_name(i)))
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
			_prepare(arrays, mesh.surface_get_material(i).resource_name.trim_prefix("="), map)
			pieces.append([arrays, sliders])
		parts[String(node.name)] = pieces
	return parts


static func _prepare(arrays: Array, group: String, map: PackedInt32Array) -> void:
	var tints: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i in tints.size():
		var color := tints[i].linear_to_srgb()
		if group == "ember":
			color.a = 0.6
		elif color.a > 0.15 and color.a < 0.3 and group != "skin":
			color.a = 0.35
		tints[i] = color
	arrays[Mesh.ARRAY_COLOR] = tints
	var ids: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	for i in ids.size():
		ids[i] = map[ids[i]]
	arrays[Mesh.ARRAY_BONES] = ids
	var groups := PackedVector2Array()
	groups.resize(tints.size())
	groups.fill(Vector2(DYES.get(group, 0), 0.0))
	arrays[Mesh.ARRAY_TEX_UV2] = groups
	if arrays[Mesh.ARRAY_TEX_UV] == null:
		var blank := PackedVector2Array()
		blank.resize(tints.size())
		blank.fill(Vector2.ONE * 0.002)       # biały róg tekstury
		arrays[Mesh.ARRAY_TEX_UV] = blank


## Zdejmuje albo zakłada pochodnię w lewej dłoni.
func _hold_torch(on: bool) -> void:
	if on and _arm == null:
		_arm = TorchArm.new()
		skeleton.add_child(_arm)
	elif not on and _arm:
		_arm.free()
		_arm = null


## Czubek pochodni w metrach względem stóp.
func torch_tip() -> Vector3:
	return _arm.tip if _arm else Vector3.ZERO


## Tarcza leży w modelu na lewym przedramieniu przodem do góry. Tu staje na plecach przodem do tyłu.
func _to_back(spots: PackedVector3Array) -> Transform3D:
	var box := AABB(spots[0], Vector3.ZERO)
	for spot in spots:
		box = box.expand(spot)
	var turn := Basis(Vector3.RIGHT, -PI / 2.0)
	var back := skeleton.get_bone_global_rest(skeleton.find_bone("spine_03")).origin + Vector3(0.0, 0.0, -0.24)
	return Transform3D(turn, back - turn * box.get_center())


static func _dyed(tints: PackedColorArray, by: Color) -> PackedColorArray:
	var result := tints.duplicate()
	for i in result.size():
		var tint := result[i]
		result[i] = Color(tint.r * by.r, tint.g * by.g, tint.b * by.b, tint.a)
	return result


func _join(parts: Array, size: Dictionary) -> ArrayMesh:
	var on_back := _arm != null
	var key := var_to_str([_sex, parts, size, fine, on_back])
	if _made.has(key):
		return _made[key]
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tints := PackedColorArray()
	var uvs := PackedVector2Array()
	var groups := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var order := PackedInt32Array()
	for part: Variant in parts:
		# przedmiot to [część, kolor 1, kolor 2, kolor 3], a jego barwy trafiają od razu do wierzchołków
		var id: String = part[0] if part is Array else part
		var pieces: Array = _library[_sex].get(id, [])
		if not fine:
			pieces = _library[_sex].get(id + "_lo", pieces)
		for piece: Array in pieces:
			var from: Array = piece[0]
			var start := points.size()
			var spots: PackedVector3Array = from[Mesh.ARRAY_VERTEX]
			for slider: String in piece[1]:
				var by: float = size.get(slider, 0.0)
				if by != 0.0:
					spots = spots.duplicate()
					var moved: PackedVector3Array = piece[1][slider]
					for v in spots.size():
						spots[v] += moved[v] * by
			var ways: PackedVector3Array = from[Mesh.ARRAY_NORMAL]
			var joints: PackedInt32Array = from[Mesh.ARRAY_BONES]
			var shares: PackedFloat32Array = from[Mesh.ARRAY_WEIGHTS]
			if on_back and id.begins_with("shield"):
				var turn := _to_back(spots)
				spots = turn * spots
				ways = Transform3D(turn.basis) * ways
				joints = joints.duplicate()
				joints.fill(skeleton.find_bone("spine_03"))
			points.append_array(spots)
			normals.append_array(ways)
			var paint_group := int(from[Mesh.ARRAY_TEX_UV2][0].x)
			if part is Array and paint_group >= 5:
				tints.append_array(_dyed(from[Mesh.ARRAY_COLOR], part[paint_group - 4]))
				var plain := PackedVector2Array()
				plain.resize(spots.size())
				groups.append_array(plain)
			else:
				tints.append_array(from[Mesh.ARRAY_COLOR])
				groups.append_array(from[Mesh.ARRAY_TEX_UV2])
			uvs.append_array(from[Mesh.ARRAY_TEX_UV])
			bones.append_array(joints)
			weights.append_array(shares)
			var begin := order.size()
			order.append_array(from[Mesh.ARRAY_INDEX])
			for i in range(begin, order.size()):
				order[i] += start
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = tints
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = groups
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if _made.size() > 40:
		_made.clear()       # w kreatorze każda nowa kombinacja to nowa siatka
	_made[key] = mesh
	return mesh
