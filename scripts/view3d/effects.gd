extends Node3D
## Płomienie, iskry, poświata lamp, mgła przy ziemi i dopasowanie jakości do telefonu.

const LIGHT := preload("res://assets/3d/models/ground_light.png")
const FLAME := """shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;
uniform float seed = 0.0;
uniform sampler2D noise_tex : repeat_enable;
void vertex() {
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(side * length(MODEL_MATRIX[0].xyz), 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(INV_VIEW_MATRIX[2].xyz, 0.0), MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float n = texture(noise_tex, vec2(UV.x * 0.5 + seed, UV.y * 0.55 + TIME * 0.75 + seed)).r;
	float n2 = texture(noise_tex, vec2(UV.x * 1.1 - seed, UV.y * 1.2 + TIME * 1.3)).r;
	p.x += (n - 0.5) * 1.1 * p.y;
	float body = 1.0 - smoothstep(0.0, 1.0, abs(p.x) / max(0.02, 0.75 * sqrt(max(p.y, 0.0) + 0.05) * (1.0 - p.y) * 1.5));
	float f = clamp(body * 1.7 - p.y * 0.9 - (1.0 - n2) * 1.1 * p.y - 0.05, 0.0, 1.0) * smoothstep(0.0, 0.12, p.y);
	ALBEDO = mix(mix(vec3(0.93, 0.32, 0.16), vec3(1.0, 0.62, 0.20), smoothstep(0.28, 0.33, f)), vec3(1.0, 0.93, 0.55), smoothstep(0.58, 0.63, f));
	ALPHA = smoothstep(0.10, 0.15, f);
}"""
const HALO := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
global uniform float flicker;
uniform sampler2D light_tex : filter_linear, repeat_disable;
varying float gloom;
void vertex() {
	gloom = textureLod(light_tex, MODEL_MATRIX[3].xz / 132.0 + 0.5, 0.0).a;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= INSTANCE_CUSTOM.x;
}
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	// za dnia prawie niewidoczna, w mroku pełna
	ALBEDO = COLOR.rgb * pow(max(0.0, 1.0 - d), 2.2) * mix(0.12, 0.5, gloom) * flicker;
}"""
const MIST := """shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D noise_tex : repeat_enable;
uniform sampler2D light_tex : filter_linear, repeat_disable;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wpos.xz * 0.045;
	float n = texture(noise_tex, p + vec2(TIME * 0.006, TIME * 0.003)).r * texture(noise_tex, p * 2.3 - vec2(TIME * 0.009, 0.0)).r;
	ALBEDO = vec3(0.60, 0.66, 0.92);
	ALPHA = smoothstep(0.18, 0.5, n) * 0.30 * texture(light_tex, wpos.xz / 132.0 + 0.5).a;
}"""

var data: Dictionary
var _noise: NoiseTexture2D
var _frames := 0
var _span := 0.0
var _level := 0


func _init(town: Dictionary) -> void:
	data = town


func _ready() -> void:
	_noise = NoiseTexture2D.new()
	_noise.width = 256
	_noise.height = 256
	_noise.seamless = true
	_noise.noise = FastNoiseLite.new()
	_noise.noise.frequency = 0.018
	var halos: Array = []
	for l: Dictionary in data.lights:
		var at := Vector3(l.at[0], l.at[2], -l.at[1])
		var tone := Color(l.color[0], l.color[1], l.color[2])
		match l.kind:
			"fire":
				var brazier: bool = l.at[2] > 1.0
				_flame(at - Vector3.UP * (0.88 if brazier else 0.55), 1.9 if brazier else 1.6)
				halos.append([at - Vector3.UP * 0.4, tone, 2.6])
			"lamp":
				halos.append([at + Vector3.UP * 0.32, tone, 1.7])
			"candle":
				if l.energy < 50.0:
					halos.append([at - Vector3.UP * 0.08, tone, 0.55])
	_halos(halos)
	_mist()
	_petals()
	var width := get_window().size.x
	if width > 1700:
		get_viewport().scaling_3d_scale = 1700.0 / width


func _shader(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = code
	m.set_shader_parameter(&"noise_tex", _noise)
	m.set_shader_parameter(&"light_tex", LIGHT)
	return m


func _flame(at: Vector3, size: float) -> void:
	for i in 2:
		var f := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.center_offset = Vector3(0, 0.5, 0)
		f.mesh = quad
		f.scale = Vector3(size * (0.72 - i * 0.2), size * (1.0 - i * 0.3), 1.0)
		f.position = at
		f.material_override = _shader(FLAME)
		f.material_override.set_shader_parameter(&"seed", at.x * 0.37 + i * 0.41)
		add_child(f)
	var sparks := CPUParticles3D.new()
	sparks.position = at + Vector3.UP * 0.3
	sparks.amount = 14
	sparks.lifetime = 2.2
	sparks.mesh = QuadMesh.new()
	sparks.mesh.size = Vector2.ONE * 0.024
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color("ffb347")
	sparks.mesh.material = m
	sparks.direction = Vector3.UP
	sparks.spread = 22.0
	sparks.initial_velocity_min = 0.5
	sparks.initial_velocity_max = 1.4
	sparks.gravity = Vector3(0.15, 0.5, 0.0)
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 0.2
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0))
	sparks.scale_amount_curve = shrink
	add_child(sparks)


func _halos(list: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, Transform3D(Basis(), list[i][0]))
		mm.set_instance_color(i, list[i][1])
		mm.set_instance_custom_data(i, Color(list[i][2], 0, 0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = _shader(HALO)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## Mgła leży tylko w mrocznych strefach, więc na jasnym rynku nic nie kosztuje.
func _mist() -> void:
	const TILE := 8.0
	var map := LIGHT.get_image()
	if map.is_compressed():
		map.decompress()
	var spots: Array[Vector3] = []
	var half := int(data.ground / TILE / 2.0)
	for x in range(-half, half + 1):
		for z in range(-half, half + 1):
			var at := Vector2(x, z) * TILE
			for corner: Vector2 in [Vector2.ZERO, Vector2(3, 3), Vector2(-3, 3), Vector2(3, -3), Vector2(-3, -3)]:
				var uv: Vector2 = (at + corner) / float(data.ground) + Vector2.ONE * 0.5
				if uv.clamp(Vector2.ZERO, Vector2.ONE * 0.999) == uv and map.get_pixelv(Vector2i(uv * map.get_width())).a > 0.1:
					spots.append(Vector3(at.x, 0.7, at.y))
					break
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = PlaneMesh.new()
	many.mesh.size = Vector2.ONE * TILE
	many.instance_count = spots.size()
	for i in spots.size():
		many.set_instance_transform(i, Transform3D(Basis(), spots[i]))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = _shader(MIST)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_to_group(&"mist")
	add_child(node)


## Płatki wiśni opadające na rynek.
func _petals() -> void:
	var node := CPUParticles3D.new()
	node.position = Vector3(-3.0, 5.0, 4.0)
	node.amount = 36
	node.lifetime = 7.0
	node.preprocess = 7.0
	node.mesh = QuadMesh.new()
	node.mesh.size = Vector2(0.09, 0.06)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color("ffc4d6")
	node.mesh.material = m
	node.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	node.emission_box_extents = Vector3(12, 0.5, 10)
	node.direction = Vector3(1, -0.4, 0.3)
	node.spread = 25.0
	node.initial_velocity_min = 0.3
	node.initial_velocity_max = 0.8
	node.gravity = Vector3(0.02, -0.12, 0.0)
	node.particle_flag_rotate_y = true
	node.angle_max = 360.0
	node.angular_velocity_min = -120.0
	node.angular_velocity_max = 120.0
	add_child(node)


## Gdy gra nie nadąża, zmniejszamy rozdzielczość 3D i wyłączamy mgłę.
func _process(delta: float) -> void:
	_frames += 1
	_span += delta
	if _span < 2.5:
		return
	var fps := _frames / _span
	_frames = 0
	_span = 0.0
	if fps < 38.0 and _level < 4:
		_level += 1
		var view := get_viewport()
		match _level:
			1: view.scaling_3d_scale *= 0.8
			2:
				view.msaa_3d = Viewport.MSAA_DISABLED
				get_tree().call_group(&"mist", &"hide")
				get_tree().call_group(&"small_plants", &"hide")
			3: view.scaling_3d_scale *= 0.8
			4: view.scaling_3d_scale *= 0.8
