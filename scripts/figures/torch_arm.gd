extends SkeletonModifier3D
## Pochodnia w lewej dłoni: unosi rękę po każdej animacji i trzyma pochodnię prosto, więc działa z każdym ruchem.

const LENGTH := 0.52
## Ile trzonka wystaje pod dłonią.
const GRIP := 0.14
## Kierunki w przestrzeni postaci: X w lewo, Y w górę, Z do przodu.
const UPPER := Vector3(0.50, -0.72, 0.48)
const LOWER := Vector3(0.42, 0.42, 0.80)
const STICK := Vector3(0.16, 1.0, 0.14)

## Czubek pochodni w przestrzeni szkieletu.
var tip := Vector3(0.45, 1.6, 0.4)

var _torch := MeshInstance3D.new()


func _init() -> void:
	var paint := ShaderMaterial.new()
	paint.shader = preload("creature.gdshader")
	paint.set_shader_parameter(&"linear_colors", false)
	var line := ShaderMaterial.new()
	line.shader = preload("outline.gdshader")
	line.set_shader_parameter(&"linear_colors", false)
	paint.next_pass = line
	_torch.mesh = _make_mesh()
	_torch.material_override = paint
	_torch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_torch)


func _process_modification_with_delta(_delta: float) -> void:
	var bones := get_skeleton()
	_aim(bones, "upperarm_l", "lowerarm_l", UPPER)
	_aim(bones, "lowerarm_l", "hand_l", LOWER)
	var hand := bones.get_bone_global_pose(bones.find_bone("hand_l"))
	var fist := hand.origin.lerp(bones.get_bone_global_pose(bones.find_bone("middle_01_l")).origin, 0.8)
	var up := STICK.normalized()
	_torch.transform = Transform3D(Basis(Quaternion(Vector3.UP, up)), fist - up * GRIP)
	tip = fist + up * (LENGTH - GRIP)


## Obraca kość tak, żeby następna leżała w kierunku way.
static func _aim(bones: Skeleton3D, bone: String, next: String, way: Vector3) -> void:
	var id := bones.find_bone(bone)
	var pose := bones.get_bone_global_pose(id)
	var now := bones.get_bone_global_pose(bones.find_bone(next)).origin - pose.origin
	pose.basis = Basis(Quaternion(now.normalized(), way.normalized())) * pose.basis
	bones.set_bone_global_pose(id, pose)


static func _make_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# [wysokość dołu, góry, promień dołu, góry, kolor]
	for ring: Array in [
		[0.0, LENGTH * 0.76, 0.017, 0.023, Color("8a5a34")],
		[LENGTH * 0.72, LENGTH, 0.036, 0.048, Color("4a3830")],
		[LENGTH * 0.76, LENGTH * 0.82, 0.043, 0.045, Color("b98b45")],
	]:
		var shape := CylinderMesh.new()
		shape.height = ring[1] - ring[0]
		shape.bottom_radius = ring[2]
		shape.top_radius = ring[3]
		shape.radial_segments = 8
		shape.rings = 1
		var arrays := shape.get_mesh_arrays()
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i: int in arrays[Mesh.ARRAY_INDEX]:
			tool.set_color(Color(ring[4], 0.0))
			tool.set_normal(arrays[Mesh.ARRAY_NORMAL][i])
			tool.add_vertex(points[i] + Vector3.UP * (ring[0] + ring[1]) / 2.0)
	return tool.commit()
