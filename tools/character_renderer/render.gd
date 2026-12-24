extends SceneTree
## Generuje warstwy postaci do assets/characters/. Uruchomienie opisuje README.md obok.

const Figure := preload("figure.gd")
const OUT := "res://assets/characters"
const SUPERSAMPLE := 4
const DIRECTIONS := 8
const IDLE_FRAMES := 4
const WALK_FRAMES := 8
const LAYERS: Array[String] = [
	"body",
	"outfit_traveler", "outfit_mage", "outfit_knight", "outfit_ranger",
	"hair_short", "hair_long", "hair_ponytail", "hair_bun", "hair_curly", "hair_mohawk",
]
# Rzut 2:1, czyli kamera 30 stopni nad poziomem.
const CAMERA_PITCH := PI / 6.0

var _figure: Node3D
var _camera: Camera3D
var _source: SubViewport
var _target: SubViewport
var _quad: ColorRect


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_source = SubViewport.new()
	_source.own_world_3d = true
	_source.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_source)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0, 1, 1)
	_source.add_child(environment)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_source.add_child(_camera)
	_figure = Figure.new()
	_source.add_child(_figure)

	_target = SubViewport.new()
	_target.transparent_bg = true
	_target.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_target)
	_quad = ColorRect.new()
	_quad.material = ShaderMaterial.new()
	(_quad.material as ShaderMaterial).shader = preload("resolve.gdshader")
	(_quad.material as ShaderMaterial).set_shader_parameter("source", _source.get_texture())
	_target.add_child(_quad)

	DirAccess.make_dir_recursive_absolute(OUT + "/world")
	DirAccess.make_dir_recursive_absolute(OUT + "/portrait")
	var only := OS.get_cmdline_user_args()
	for layer in LAYERS:
		if not only.is_empty() and not layer in only:
			continue
		# Klatki do gry: 12 kolumn (postój, chód), 8 wierszy (kierunki).
		_setup(Vector2i(192, 240), 2.0, 2.0)
		var world := Image.create_empty(192 * 12, 240 * DIRECTIONS, false, Image.FORMAT_RGBA8)
		for direction in DIRECTIONS:
			for frame in IDLE_FRAMES + WALK_FRAMES:
				var image := await _shoot(layer, direction, frame)
				world.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i(frame * 192, direction * 240))
		world.save_png("%s/world/%s.png" % [OUT, layer])
		# Duże klatki do kreatora: 4 kolumny, 2 wiersze, sam postój.
		_setup(Vector2i(480, 600), 5.0, 3.0)
		var portrait := Image.create_empty(480 * 4, 600 * 2, false, Image.FORMAT_RGBA8)
		for direction in DIRECTIONS:
			var image := await _shoot(layer, direction, 0)
			portrait.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i(direction % 4 * 480, direction / 4 * 600))
		portrait.save_png("%s/portrait/%s.png" % [OUT, layer])
		print("gotowe: ", layer)
	quit()


## density: ile pikseli grafiki przypada na piksel świata gry.
func _setup(size: Vector2i, density: float, outline: float) -> void:
	_source.size = size * SUPERSAMPLE
	_target.size = size
	_quad.size = size
	(_quad.material as ShaderMaterial).set_shader_parameter("out_size", Vector2(size))
	(_quad.material as ShaderMaterial).set_shader_parameter("outline", outline)
	# Postać ma ok. 1,7 jednostki, czyli 96 px świata; punkt między stopami
	# leży 14 px świata nad dolną krawędzią klatki.
	var world_px_per_unit := 96.0 / (1.70 * cos(CAMERA_PITCH))
	var height := size.y / density / world_px_per_unit
	_camera.size = height
	_camera.near = 0.1
	_camera.far = 20.0
	var basis := Basis(Vector3.RIGHT, -CAMERA_PITCH)
	var center := basis.y * (height * 0.5 - 14.0 / world_px_per_unit)
	_camera.transform = Transform3D(basis, center + basis.z * 8.0)


func _shoot(layer: String, direction: int, frame: int) -> Image:
	# Kierunek 0 patrzy w dół ekranu, kolejne idą zgodnie z ruchem wskazówek zegara.
	_figure.rotation.y = -direction * TAU / DIRECTIONS
	if frame < IDLE_FRAMES:
		_figure.pose(-1.0, float(frame) / IDLE_FRAMES)
	else:
		_figure.pose(float(frame - IDLE_FRAMES) / WALK_FRAMES, 0.0)
	var occluders := PackedStringArray()
	if layer != "body":
		occluders.append("body")
	if layer.begins_with("hair"):
		# Każdy strój ma podobny obrys, więc podróżnik zasłania włosy za wszystkie.
		occluders.append("outfit_traveler")
	_figure.show_layer(layer, occluders)
	_figure.update_occluders()
	await process_frame
	await process_frame
	RenderingServer.force_draw(false)
	return _target.get_texture().get_image()
