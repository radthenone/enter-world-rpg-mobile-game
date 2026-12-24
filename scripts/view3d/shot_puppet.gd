extends "puppet.gd"
## Pocisk w 3D: świecąca kula z ogonem albo strzała.

const Spells := preload("spells.gd")

var _tail: Array[Vector3] = []
var _parts: Array[MeshInstance3D] = []


func _init(shot: Projectile, spells: Spells) -> void:
	follow(shot)
	shot.visible = false
	var color := shot._color
	var size := shot._size
	if shot._skill.get("arrow", false):
		facing = Iso.heading(shot._velocity)
		var shaft := CylinderMesh.new()
		shaft.top_radius = 0.014
		shaft.bottom_radius = 0.014
		shaft.height = 0.8
		var head := CylinderMesh.new()
		head.top_radius = 0.0
		head.bottom_radius = 0.045
		head.height = 0.16
		for item: Array in [[shaft, 0.0, Color("6b4a2c"), 0.0], [head, 0.46, color, 0.8]]:
			var part := MeshInstance3D.new()
			part.mesh = item[0]
			part.rotation = Vector3(PI / 2.0, 0, 0)
			part.position.z = item[1]
			part.layers = 2
			var m := StandardMaterial3D.new()
			m.albedo_color = item[2]
			m.emission_enabled = true
			m.emission = color
			m.emission_energy_multiplier = item[3]
			part.material_override = m
			add_child(part)
	else:
		var light := OmniLight3D.new()
		light.light_color = color
		light.light_energy = 1.4
		light.omni_range = 4.5
		add_child(light)
	for i in 7:
		var arrow: bool = shot._skill.get("arrow", false)
		var part := spells.puff(color, (0.9 - i * 0.1) * size * (0.4 if arrow else 1.0), (0.5 if arrow else 1.9) * (1.0 - i / 8.0))
		part.top_level = true
		add_child(part)
		_parts.append(part)


func _process(_delta: float) -> void:
	if not is_instance_valid(body) or body.is_queued_for_deletion():
		queue_free()
		return
	glide()
	position.y = (body as Projectile)._height / Iso.PIXELS_UP
	rotation.y = facing
	_tail.push_front(position)
	if _tail.size() > 14:
		_tail.pop_back()
	for i in _parts.size():
		_parts[i].position = _tail[mini(i * 2, _tail.size() - 1)]
