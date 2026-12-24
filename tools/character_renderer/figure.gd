extends Node3D
## Trójwymiarowy model postaci złożony z prostych brył. Służy tylko do
## wygenerowania grafiki 2D (render.gd), nie trafia do gry.
## Przód postaci patrzy w stronę +Z, jednostka to w przybliżeniu metr.

const PART_SHADER := preload("part.gdshader")
const HIP_Y := 0.70
const SHOULDER_Y := 1.12
const HEAD_Y := 1.47

# Obszary koloru zapisywane w teksturze: kolor 1, kolor 2 i kolor stały.
const C1 := Vector2(1, 0)
const C2 := Vector2(0, 1)
const FIXED := Vector2(0, 0)

var _joints := {}
var _parts: Array[MeshInstance3D] = []


func _init() -> void:
	var root := _joint("root", self, Vector3.ZERO)
	var torso := _joint("torso", root, Vector3(0, HIP_Y, 0))
	_joint("head", torso, Vector3(0, HEAD_Y - HIP_Y, 0.01))
	for side: String in ["l", "r"]:
		var s := 1.0 if side == "l" else -1.0
		var arm := _joint("arm_" + side, torso, Vector3(0.185 * s, SHOULDER_Y - HIP_Y, 0))
		_joint("fore_" + side, arm, Vector3(0.03 * s, -0.23, 0))
		var leg := _joint("leg_" + side, root, Vector3(0.085 * s, HIP_Y, 0))
		_joint("shin_" + side, leg, Vector3(0, -0.33, 0))
	_build_body()
	_build_outfits()
	_build_hair()


## Ustawia pozę. walk: faza kroku 0..1 albo -1 dla postoju, breath: faza oddechu 0..1.
func pose(walk: float, breath: float) -> void:
	var root: Node3D = _joints["root"]
	var torso: Node3D = _joints["torso"]
	var head: Node3D = _joints["head"]
	var walking := walk >= 0.0
	var a := walk * TAU
	var b := sin(breath * TAU)
	root.position.y = absf(cos(a)) * 0.022 - 0.022 if walking else 0.0
	torso.rotation = Vector3(0.05, sin(a) * 0.10, 0) if walking else Vector3.ZERO
	torso.scale = Vector3.ONE if walking else Vector3(1, 1.0 + b * 0.007, 1)
	head.rotation = Vector3(-0.03, -sin(a) * 0.08, 0) if walking else Vector3(b * 0.012, 0, 0)
	for side: String in ["l", "r"]:
		var s := 1.0 if side == "l" else -1.0
		var p := a if side == "l" else a + PI
		var swing := sin(p) * 0.55 if walking else 0.0
		var bend := maxf(0.0, cos(p)) * 0.75 + 0.08 if walking else 0.0
		(_joints["leg_" + side] as Node3D).rotation = Vector3(-swing, 0, 0.015 * s)
		(_joints["shin_" + side] as Node3D).rotation = Vector3(bend, 0, 0)
		(_joints["arm_" + side] as Node3D).rotation = Vector3(swing * 0.85, 0, (0.13 + (b * 0.012 if not walking else 0.0)) * s)
		(_joints["fore_" + side] as Node3D).rotation = Vector3(-0.35 if walking else -0.12, 0, -0.06 * s)


## Pokazuje warstwę do narysowania, a części z listy occluders rysuje jako wycięcie.
func show_layer(layer: String, occluders: PackedStringArray) -> void:
	for part in _parts:
		var owner_layer: String = part.get_meta("layer")
		var cut := owner_layer in occluders
		part.visible = owner_layer == layer or cut
		(part.material_override as ShaderMaterial).set_shader_parameter("holdout", cut and owner_layer != layer)


func update_occluders() -> void:
	var head: Vector3 = (_joints["head"] as Node3D).global_position
	var torso: Transform3D = (_joints["torso"] as Node3D).global_transform
	var list: Array[Vector4] = [
		Vector4(head.x, head.y, head.z, 0.17),
		_occluder(torso * Vector3(0, 0.30, 0), 0.13),
		_occluder(torso * Vector3(0, 0.05, 0), 0.13),
		Vector4(0, -0.25, 0, 0.2),
	]
	for part in _parts:
		(part.material_override as ShaderMaterial).set_shader_parameter("occluders", list)


func _occluder(p: Vector3, r: float) -> Vector4:
	return Vector4(p.x, p.y, p.z, r)


func _build_body() -> void:
	var l := "body"
	# Głowa i twarz.
	_ball(l, "head", Vector3.ZERO, Vector3(0.185, 0.205, 0.185), C1)
	_ball(l, "head", Vector3(0, -0.10, 0.035), Vector3(0.135, 0.11, 0.135), C1)
	_ball(l, "head", Vector3(0, -0.045, 0.19), Vector3(0.022, 0.024, 0.026), C1)
	for s: float in [-1.0, 1.0]:
		_ball(l, "head", Vector3(0.185 * s, -0.03, 0), Vector3(0.03, 0.05, 0.035), C1)
		_ball(l, "head", Vector3(0.072 * s, -0.005, 0.166), Vector3(0.027, 0.040, 0.018), FIXED, 0.16, true)
		_ball(l, "head", Vector3(0.072 * s - 0.008, 0.012, 0.183), Vector3(0.009, 0.011, 0.006), FIXED, 1.0, true)
		_ball(l, "head", Vector3(0.075 * s, 0.062, 0.166), Vector3(0.034, 0.008, 0.012), FIXED, 0.28, true)
	_ball(l, "head", Vector3(0, -0.105, 0.160), Vector3(0.030, 0.007, 0.014), FIXED, 0.36, true)
	_lathe(l, "torso", Vector3(0, 0.40, 0), [[0.0, 0.07], [0.22, 0.06]], C1)
	# Lniana bielizna: widać ją tam, gdzie nie sięga strój.
	_lathe(l, "torso", Vector3(0, -0.06, 0), [[0.0, 0.0], [0.02, 0.12], [0.10, 0.145], [0.24, 0.125], [0.40, 0.16], [0.48, 0.13], [0.52, 0.06]], FIXED, 1.0, 0.68)
	for side: String in ["l", "r"]:
		_ball(l, "arm_" + side, Vector3.ZERO, Vector3(0.062, 0.062, 0.062), C1)
		_limb(l, "arm_" + side, 0.055, 0.045, 0.23, C1)
		_limb(l, "fore_" + side, 0.045, 0.034, 0.20, C1)
		_ball(l, "fore_" + side, Vector3(0, -0.235, 0.005), Vector3(0.040, 0.052, 0.045), C1)
		_limb(l, "leg_" + side, 0.082, 0.062, 0.33, FIXED)
		_limb(l, "shin_" + side, 0.060, 0.042, 0.30, C1)
		_ball(l, "shin_" + side, Vector3(0, -0.335, 0.045), Vector3(0.050, 0.038, 0.095), C1)


func _build_outfits() -> void:
	_outfit_traveler("outfit_traveler")
	_outfit_mage("outfit_mage")
	_outfit_knight("outfit_knight")
	_outfit_ranger("outfit_ranger")


## Podróżnik: tunika z paskiem, szalik, wysokie buty.
func _outfit_traveler(l: String) -> void:
	_lathe(l, "torso", Vector3(0, -0.17, 0), [[0.0, 0.205], [0.012, 0.21], [0.18, 0.165], [0.34, 0.155], [0.50, 0.185], [0.58, 0.16], [0.625, 0.085]], C1, 1.0, 0.72)
	_lathe(l, "torso", Vector3(0, -0.18, 0), [[0.0, 0.208], [0.0, 0.214], [0.035, 0.210], [0.035, 0.2]], C2, 1.0, 0.72)
	_belt(l, 0.035, 0.175)
	_ring(l, "torso", Vector3(0, 0.435, 0.01), 0.085, 0.042, C2)
	_ball(l, "torso", Vector3(0.05, 0.36, 0.125), Vector3(0.036, 0.085, 0.022), C2)
	_pouch(l, Vector3(-0.165, -0.02, 0.05))
	for side: String in ["l", "r"]:
		_sleeve(l, side, C1, true)
		_ring(l, "fore_" + side, Vector3(0, -0.165, 0), 0.040, 0.014, C2)
		_trousers(l, side, FIXED, 0.62)
		_boots(l, side, 0.21, 0.42)


## Mag: długa szata z lamówką, szerokie rękawy, krótka peleryna.
func _outfit_mage(l: String) -> void:
	_lathe(l, "torso", Vector3(0, -0.62, 0), [[0.0, 0.255], [0.02, 0.265], [0.30, 0.215], [0.60, 0.165], [0.78, 0.158], [0.95, 0.18], [1.03, 0.15], [1.07, 0.08]], C1, 1.0, 0.86)
	_lathe(l, "torso", Vector3(0, -0.63, 0), [[0.0, 0.25], [0.0, 0.274], [0.06, 0.264], [0.06, 0.25]], C2, 1.0, 0.86)
	_box(l, "torso", Vector3(0, -0.28, 0.186), Vector3(0.085, 0.64, 0.012), C2, Vector3(-0.115, 0, 0))
	_lathe(l, "torso", Vector3(0, 0.29, 0), [[0.0, 0.245], [0.012, 0.25], [0.10, 0.205], [0.16, 0.12], [0.185, 0.085]], C2, 1.0, 0.80)
	_ring(l, "torso", Vector3(0, 0.475, 0.0), 0.078, 0.026, C1)
	_belt(l, 0.035, 0.172)
	_ball(l, "torso", Vector3(0, 0.36, 0.178), Vector3(0.026, 0.026, 0.016), FIXED, 1.0)
	for side: String in ["l", "r"]:
		_limb(l, "arm_" + side, 0.072, 0.066, 0.23, C1)
		_lathe(l, "fore_" + side, Vector3(0, -0.19, 0), [[0.0, 0.092], [0.01, 0.096], [0.19, 0.066], [0.22, 0.0]], C1)
		_lathe(l, "fore_" + side, Vector3(0, -0.195, 0), [[0.0, 0.085], [0.0, 0.102], [0.03, 0.098], [0.03, 0.085]], C2)
		_trousers(l, side, C1, 0.6)
		_boots(l, side, 0.10, 0.42)


## Rycerz: napierśnik i naramienniki na przeszywanicy.
func _outfit_knight(l: String) -> void:
	_lathe(l, "torso", Vector3(0, -0.20, 0), [[0.0, 0.205], [0.012, 0.21], [0.20, 0.168], [0.36, 0.15], [0.60, 0.13]], C1, 1.0, 0.74)
	_lathe(l, "torso", Vector3(0, 0.06, 0), [[0.0, 0.165], [0.01, 0.172], [0.12, 0.178], [0.26, 0.20], [0.34, 0.175], [0.385, 0.10]], C2, 1.0, 0.80)
	_box(l, "torso", Vector3(0, 0.215, 0.150), Vector3(0.018, 0.25, 0.016), C2, Vector3(0.05, 0, 0), 0.72)
	_ring(l, "torso", Vector3(0, 0.445, 0), 0.080, 0.030, C2)
	_belt(l, 0.030, 0.178)
	_box(l, "torso", Vector3(0, -0.105, 0.148), Vector3(0.13, 0.21, 0.014), C1, Vector3(-0.12, 0, 0), 0.82)
	for side: String in ["l", "r"]:
		var s := 1.0 if side == "l" else -1.0
		_sleeve(l, side, C1, true)
		_ball(l, "arm_" + side, Vector3(0.012 * s, 0.022, 0), Vector3(0.098, 0.075, 0.098), C2)
		_ball(l, "arm_" + side, Vector3(0.022 * s, -0.045, 0), Vector3(0.082, 0.055, 0.085), C2, 0.86)
		_limb(l, "fore_" + side, 0.056, 0.048, 0.15, C2, 1.0, -0.03)
		_ball(l, "fore_" + side, Vector3(0, -0.235, 0.005), Vector3(0.047, 0.056, 0.050), FIXED, 0.5)
		_trousers(l, side, FIXED, 0.5)
		_ball(l, "shin_" + side, Vector3(0, 0.0, 0.035), Vector3(0.062, 0.062, 0.055), C2)
		_limb(l, "shin_" + side, 0.070, 0.055, 0.28, C2)
		_ball(l, "shin_" + side, Vector3(0, -0.332, 0.045), Vector3(0.061, 0.048, 0.108), C2, 0.9)


## Łowca: kamizelka, kaptur opuszczony na plecy i peleryna.
func _outfit_ranger(l: String) -> void:
	_lathe(l, "torso", Vector3(0, -0.13, 0), [[0.0, 0.195], [0.012, 0.20], [0.16, 0.162], [0.32, 0.152], [0.46, 0.178], [0.54, 0.15], [0.585, 0.08]], C1, 1.0, 0.73)
	_box(l, "torso", Vector3(0, 0.20, 0.118), Vector3(0.030, 0.36, 0.014), FIXED, Vector3(0.05, 0, 0), 0.55)
	_belt(l, 0.035, 0.172)
	_ring(l, "torso", Vector3(0, 0.43, 0.0), 0.098, 0.048, C2)
	_ball(l, "torso", Vector3(0, 0.40, -0.135), Vector3(0.115, 0.10, 0.075), C2)
	_cape(l, C2)
	_ball(l, "torso", Vector3(0, 0.385, 0.135), Vector3(0.024, 0.024, 0.014), FIXED, 1.0)
	_pouch(l, Vector3(0.165, -0.03, 0.05))
	for side: String in ["l", "r"]:
		_sleeve(l, side, FIXED, false, 0.95)
		_limb(l, "fore_" + side, 0.052, 0.044, 0.15, FIXED, 0.5, -0.03)
		_trousers(l, side, C1, 0.7)
		_boots(l, side, 0.25, 0.5)


func _build_hair() -> void:
	var l := "hair_short"
	_cap(l)
	for i in 7:
		var t := (i - 3) / 3.0
		_ball(l, "head", Vector3(0.125 * t - 0.015, 0.125 - 0.035 * absf(t), 0.140 - 0.035 * t * t), Vector3(0.045, 0.058, 0.04), C1, 1.0, false, Vector3(0.3, 0, 0.35))
	_ball(l, "head", Vector3(0.0, 0.19, -0.03), Vector3(0.12, 0.05, 0.12), C1)

	l = "hair_long"
	_cap(l)
	_fringe(l)
	_lathe(l, "head", Vector3(0, -0.37, -0.075), [[0.0, 0.0], [0.03, 0.10], [0.10, 0.155], [0.25, 0.185], [0.42, 0.195], [0.55, 0.12]], C1, 1.0, 0.66)
	for s: float in [-1.0, 1.0]:
		_limb(l, "head", 0.052, 0.030, 0.30, C1, 1.0, 0.02, Vector3(0.172 * s, 0, 0.055))

	l = "hair_ponytail"
	_cap(l)
	_fringe(l)
	_ball(l, "head", Vector3(0, 0.10, -0.215), Vector3(0.045, 0.045, 0.045), C1, 0.62)
	_ball(l, "head", Vector3(0, 0.05, -0.285), Vector3(0.075, 0.095, 0.075), C1)
	_ball(l, "head", Vector3(0, -0.08, -0.305), Vector3(0.068, 0.13, 0.062), C1)
	_ball(l, "head", Vector3(0, -0.21, -0.285), Vector3(0.042, 0.11, 0.040), C1)

	l = "hair_bun"
	_cap(l)
	_fringe(l)
	_ball(l, "head", Vector3(0, 0.235, -0.09), Vector3(0.095, 0.085, 0.095), C1)
	_ring(l, "head", Vector3(0, 0.185, -0.075), 0.062, 0.020, C1, 0.62)

	l = "hair_curly"
	_cap(l)
	for i in 46:
		# Równomierny rozkład punktów na sferze (spirala Fibonacciego).
		var y := 1.0 - (i + 0.5) / 46.0 * 1.45
		var r := sqrt(maxf(0.0, 1.0 - y * y))
		var ang := i * 2.39996
		var dir := Vector3(cos(ang) * r, y, sin(ang) * r)
		if dir.z > 0.25 and dir.y < 0.42:
			continue
		var size := 0.062 + 0.012 * sin(i * 5.3)
		_ball(l, "head", dir * Vector3(0.195, 0.205, 0.195) + Vector3(0, 0.015, -0.01), Vector3.ONE * size, C1, 0.94 + 0.06 * sin(i * 3.1))

	l = "hair_mohawk"
	for i in 9:
		var ang := lerpf(-0.75, 2.35, i / 8.0)
		var dir := Vector3(0, cos(ang), -sin(ang))
		_ball(l, "head", dir * 0.225, Vector3(0.036, 0.095 - 0.004 * absf(i - 3), 0.060), C1, 1.0, false, Vector3(-ang - 0.25, 0, 0))


# --- Części wspólne ---

func _cap(l: String) -> void:
	# Czepiec włosów: kula cofnięta tak, by odsłaniała twarz.
	_ball(l, "head", Vector3(0, 0.040, -0.032), Vector3(0.203, 0.195, 0.193), C1)
	for s: float in [-1.0, 1.0]:
		_ball(l, "head", Vector3(0.172 * s, 0.045, 0.055), Vector3(0.034, 0.085, 0.052), C1)


func _fringe(l: String) -> void:
	for s: float in [-1.0, 1.0]:
		_ball(l, "head", Vector3(0.085 * s + 0.01, 0.125, 0.125), Vector3(0.105, 0.052, 0.055), C1, 1.0, false, Vector3(0.45, 0, -0.55 * s))


func _belt(l: String, y: float, radius: float) -> void:
	_lathe(l, "torso", Vector3(0, y - 0.025, 0), [[0.0, radius - 0.02], [0.0, radius], [0.05, radius - 0.003], [0.05, radius - 0.02]], FIXED, 0.45, 0.76)
	_box(l, "torso", Vector3(0, y, radius * 0.76 + 0.002), Vector3(0.056, 0.056, 0.016), FIXED, Vector3.ZERO, 1.0)


func _pouch(l: String, at: Vector3) -> void:
	_ball(l, "torso", at, Vector3(0.036, 0.055, 0.050), FIXED, 0.6)
	_ball(l, "torso", at + Vector3(0, 0.028, 0), Vector3(0.039, 0.030, 0.053), FIXED, 0.48)


func _sleeve(l: String, side: String, region: Vector2, long: bool, tone := 1.0) -> void:
	_ball(l, "arm_" + side, Vector3(0, 0.005, 0), Vector3(0.076, 0.072, 0.076), region, tone)
	_limb(l, "arm_" + side, 0.069, 0.060, 0.23, region, tone)
	if long:
		_limb(l, "fore_" + side, 0.059, 0.048, 0.16, region, tone)


func _trousers(l: String, side: String, region: Vector2, tone: float) -> void:
	_limb(l, "leg_" + side, 0.094, 0.074, 0.33, region, tone)
	_limb(l, "shin_" + side, 0.073, 0.052, 0.26, region, tone)


func _boots(l: String, side: String, height: float, tone: float) -> void:
	var top := -0.31 + height
	_limb(l, "shin_" + side, 0.076, 0.058, height, FIXED, tone, top)
	_ring(l, "shin_" + side, Vector3(0, top, 0), 0.066, 0.017, FIXED, tone * 1.3)
	_ball(l, "shin_" + side, Vector3(0, -0.330, 0.045), Vector3(0.062, 0.050, 0.110), FIXED, tone)


func _cape(l: String, region: Vector2) -> void:
	# Płat materiału za plecami, lekko pofalowany.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var cols := 24
	var rows := 12
	for y in rows:
		for x in cols:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var u := float(x + c.x) / cols * 2.0 - 1.0
				var v := float(y + c.y) / rows
				var ang := u * lerpf(1.55, 1.25, v)
				var r := lerpf(0.15, 0.27, v) + 0.012 * v * cos(u * 13.0)
				st.add_vertex(Vector3(sin(ang) * r * 1.05, 0.42 - v * 0.86, -cos(ang) * r * 0.85 - 0.02))
	st.generate_normals()
	_add(l, "torso", st.commit(), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, region, 1.0, false)


# --- Bryły ---

func _joint(id: String, parent: Node3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = at
	parent.add_child(node)
	_joints[id] = node
	return node


func _ball(l: String, joint: String, at: Vector3, radii: Vector3, region: Vector2, tone := 1.0, flat := false, rot := Vector3.ZERO) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 40
	mesh.rings = 20
	_add(l, joint, mesh, at, rot, radii, region, tone, flat)


func _box(l: String, joint: String, at: Vector3, size: Vector3, region: Vector2, rot := Vector3.ZERO, tone := 1.0) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_add(l, joint, mesh, at, rot, Vector3.ONE, region, tone, false)


func _ring(l: String, joint: String, at: Vector3, radius: float, thickness: float, region: Vector2, tone := 1.0) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - thickness
	mesh.outer_radius = radius + thickness
	mesh.rings = 40
	mesh.ring_segments = 16
	_add(l, joint, mesh, at, Vector3.ZERO, Vector3.ONE, region, tone, false)


## Zaokrąglony, zwężający się walec biegnący w dół od punktu top.
func _limb(l: String, joint: String, r_top: float, r_bottom: float, length: float, region: Vector2, tone := 1.0, top := 0.0, offset := Vector3.ZERO) -> void:
	var profile := []
	for i in 7:
		var a := (i / 6.0 - 1.0) * PI / 2.0
		profile.append([sin(a) * r_bottom, cos(a) * r_bottom])
	for i in 7:
		var a := i / 6.0 * PI / 2.0
		profile.append([length + sin(a) * r_top, cos(a) * r_top])
	_lathe(l, joint, offset + Vector3(0, top - length, 0), profile, region, tone)


## Bryła obrotowa z profilu [wysokość, promień]; depth spłaszcza ją przód-tył.
func _lathe(l: String, joint: String, at: Vector3, profile: Array, region: Vector2, tone := 1.0, depth := 1.0) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var segments := 40
	for i in profile.size() - 1:
		for s in segments:
			var a0 := TAU * s / segments
			var a1 := TAU * ((s + 1) % segments) / segments
			var p00 := _lathe_point(profile[i], a0)
			var p01 := _lathe_point(profile[i], a1)
			var p10 := _lathe_point(profile[i + 1], a0)
			var p11 := _lathe_point(profile[i + 1], a1)
			for p: Vector3 in [p00, p11, p10, p00, p01, p11]:
				st.add_vertex(p)
	st.generate_normals()
	_add(l, joint, st.commit(), at, Vector3.ZERO, Vector3(1, 1, depth), region, tone, false)


func _lathe_point(entry: Array, angle: float) -> Vector3:
	return Vector3(sin(angle) * entry[1], entry[0], cos(angle) * entry[1])


func _add(l: String, joint: String, mesh: Mesh, at: Vector3, rot: Vector3, size: Vector3, region: Vector2, tone: float, flat: bool) -> void:
	var material := ShaderMaterial.new()
	material.shader = PART_SHADER
	material.set_shader_parameter("region", region)
	material.set_shader_parameter("tone", tone)
	material.set_shader_parameter("flat_tone", flat)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = at
	part.rotation = rot
	part.scale = size
	part.set_meta("layer", l)
	(_joints[joint] as Node3D).add_child(part)
	_parts.append(part)
