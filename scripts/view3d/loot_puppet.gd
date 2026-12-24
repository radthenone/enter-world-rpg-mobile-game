extends "puppet.gd"
## Łup na ziemi: kupka złotych monet albo świecący krąg w kolorze rzadkości przedmiotu (ikonę i nazwę rysuje LootPiece).

const RING := """shader_type spatial;
render_mode unshaded, blend_mix, shadows_disabled, depth_draw_never;
uniform vec3 color : source_color;
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float beat = 0.86 + 0.06 * sin(TIME * 4.0);
	ALBEDO = mix(color, vec3(1.0), 0.25);
	ALPHA = smoothstep(beat, beat - 0.05, r) * (0.28 + 0.65 * smoothstep(beat - 0.18, beat - 0.12, r));
}"""

static var _coin: CylinderMesh

var _ring: ShaderMaterial


func _init(piece: LootPiece) -> void:
	follow(piece)
	var color := LootPiece.COIN if piece.item.is_empty() else (Items.RARITY_COLORS[Items.data(piece.item)["rarity"]] as Color)
	if not piece.item.is_empty():
		var plate := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE * 1.1
		plate.mesh = plane
		plate.position.y = 0.04
		_ring = ShaderMaterial.new()
		_ring.shader = Shader.new()
		_ring.shader.code = RING
		_ring.set_shader_parameter(&"color", color)
		plate.material_override = _ring
		add_child(plate)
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
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color("ffd34d")
		var edge := StandardMaterial3D.new()
		edge.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		edge.albedo_color = Color("8a5a1e")
		edge.cull_mode = BaseMaterial3D.CULL_FRONT
		edge.grow = true
		edge.grow_amount = 0.012
		m.next_pass = edge
		_coin.material = m
	for i in 11:
		var coin := MeshInstance3D.new()
		coin.mesh = _coin
		var far := 0.24 * sqrt(randf())
		coin.position = Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * far + Vector3.UP * (0.02 + 0.09 * (1.0 - far / 0.24) * randf())
		coin.rotation = Vector3(randf_range(-0.35, 0.35), 0, randf_range(-0.35, 0.35))
		add_child(coin)


func _process(_delta: float) -> void:
	if not is_instance_valid(body) or body.is_queued_for_deletion():
		queue_free()
		return
	position = Iso.ground(body.global_position)
