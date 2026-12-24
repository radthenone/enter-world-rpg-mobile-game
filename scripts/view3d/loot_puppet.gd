extends "puppet.gd"
## Łup na ziemi: kupka złotych monet albo słup światła w kolorze rzadkości przedmiotu (ikonę i nazwę rysuje LootPiece).

static var _coin: CylinderMesh

var _light := OmniLight3D.new()
var _age := randf() * 5.0


func _init(piece: LootPiece) -> void:
	follow(piece)
	var color := LootPiece.COIN if piece.item.is_empty() else (Items.RARITY_COLORS[Items.data(piece.item)["rarity"]] as Color)
	_light.light_color = color
	_light.omni_range = 2.2
	_light.position.y = 0.6
	add_child(_light)
	if not piece.item.is_empty():
		return
	piece.self_modulate.a = 0.0
	if _coin == null:
		_coin = CylinderMesh.new()
		_coin.top_radius = 0.085
		_coin.bottom_radius = 0.09
		_coin.height = 0.022
		_coin.radial_segments = 12
		_coin.rings = 1
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("e0a83a")
		m.metallic = 0.6
		m.roughness = 0.3
		m.emission_enabled = true
		m.emission = Color("8a5a10")
		m.emission_energy_multiplier = 0.6
		_coin.material = m
	for i in 11:
		var coin := MeshInstance3D.new()
		coin.mesh = _coin
		coin.layers = 2
		var far := 0.24 * sqrt(randf())
		coin.position = Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * far + Vector3.UP * (0.02 + 0.09 * (1.0 - far / 0.24) * randf())
		coin.rotation = Vector3(randf_range(-0.35, 0.35), 0, randf_range(-0.35, 0.35))
		add_child(coin)


func _process(delta: float) -> void:
	if not is_instance_valid(body) or body.is_queued_for_deletion():
		queue_free()
		return
	_age += delta
	position = Iso.ground(body.global_position)
	_light.light_energy = 0.8 + 0.3 * sin(_age * 4.0)
