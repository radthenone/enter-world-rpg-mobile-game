extends SceneTree
## Robi arkusze assets/npc (mieszkańcy, straże, konie, pojazdy) z tych samych modeli co postać gracza.
## Uruchamianie: godot --path . -s tools/bake_people.gd -- KATALOG_Z_POJAZDAMI [nazwa...]
## (KATALOG_Z_POJAZDAMI robi tools/blender3d/vehicles.py). Arkusz: 5 wierszy kierunków, w kolumnach postój i krok.

const Doll := preload("res://scripts/figures/doll.gd")
const CREATURE := preload("res://scripts/figures/creature.gdshader")
const OUTLINE := preload("res://scripts/figures/outline.gdshader")
const OUT := "res://assets/npc/"
## Tyle razy większy obraz robimy przed zmniejszeniem.
const FINE := 2
## Piksele arkusza na metr przy gęstości 1 (świat ma 43,478, a duszki NPC są pomniejszane do 0,64).
const PIXELS := 43.478 / 0.64

## Stroje i kolory: [płeć, strój roli, twarz, oczy, usta, fryzura, włosy, cera, budowa, biust, kolor stroju, rzeczy].
## Rzecz to id przedmiotu albo [model, kolor 1, kolor 2, kolor 3].
const PEOPLE := {
	"mieszczanin": [1, 0, 0, 0, 3, 0, 1, 1, 2, 2, 3, {}],
	"mieszczka": [0, 0, 1, 1, 1, 9, 4, 0, 1, 2, 5, {}],
	"rzemieslnik": [1, 0, 2, 2, 5, 4, 2, 3, 4, 2, 6, {"chest": ["chest_leather", "8a5a38", "b0a8a0", "5a3a24"], "gloves": ["gloves_leather", "6a4630", "8c8a88", "3c281c"]}],
	"chlop": [1, 0, 3, 1, 1, 0, 2, 3, 3, 2, 4, {"helm": ["helm_bandana", "c9a24e", "8c8a88", "6a4a30"]}],
	"kupiec": [1, 1, 4, 2, 5, 0, 5, 1, 4, 2, 5, {"chest": ["chest_robe", "7a3f8c", "d8a840", "4a2a5a"], "amulet": ["amulet", "e8c050", "c03a4a", "4a3020"]}],
	"wedrowiec": [1, 3, 1, 3, 3, 2, 0, 2, 2, 2, 6, {"helm": ["helm_hood", "6a7a4c", "a8843c", "4a5638"], "cloak": ["cloak_long", "6a7a4c", "a8843c", "4a5638"], "weapon": ["stick", "8a6238", "a07a50", "8fd8ff"]}],
	"mnich": [1, 1, 0, 0, 0, 6, 0, 2, 3, 2, 6, {"chest": ["chest_robe", "8a5f3c", "d8c8a0", "5a3c28"], "helm": ["helm_hood", "8a5f3c", "d8c8a0", "5a3c28"]}],
	"panna": [0, 1, 2, 0, 2, 1, 3, 0, 1, 3, 2, {"chest": ["chest_robe", "e07a9a", "fff0e0", "b04a70"]}],
	"gospodyni": [0, 0, 3, 2, 1, 3, 1, 1, 3, 3, 1, {"helm": ["helm_bandana", "e8e0d0", "8c8a88", "b0a898"], "chest": ["chest_leather", "e0d4c0", "b0a8a0", "a08a70"]}],
	"staruszka": [0, 1, 4, 3, 1, 3, 5, 1, 2, 2, 2, {"cloak": ["cloak_long", "6a5a8c", "c8b8a0", "4a3a5a"], "weapon": ["stick", "8a6238", "a07a50", "8fd8ff"]}],
	"straznik": [1, 2, 1, 2, 6, 0, 0, 1, 3, 2, 3, {"helm": "helm_iron", "chest": ["chest_plate", "a8b0c0", "d0a040", "3a4a7c"], "shield": ["shield_kite", "3a4f94", "d8b050", "e8e0d0"], "weapon": "sword_guard"}],
	"karczmarz": [1, 0, 3, 2, 2, 4, 4, 1, 4, 2, 1, {"chest": ["chest_leather", "e8dcc4", "b0a8a0", "8a6a4c"]}],
	"mistrz": [1, 1, 4, 0, 3, 1, 5, 1, 3, 2, 3, {"chest": ["chest_robe", "2f4f8c", "e0b850", "20305a"], "cloak": ["cloak_fur", "2f4f8c", "e8e0d8", "20305a"], "amulet": ["amulet", "e8c050", "4a8fe0", "4a3020"]}],
	"krol": [1, 1, 4, 0, 6, 2, 5, 1, 4, 2, 3, {"helm": ["helm_crown", "e8c050", "c03a4a", "8a6a20"], "chest": ["chest_robe", "9a2436", "e8c050", "5a1420"], "cloak": ["cloak_fur", "9a2436", "f0e8dc", "5a1420"], "amulet": ["amulet", "e8c050", "c03a4a", "4a3020"]}],
	"krolowa": [0, 1, 2, 0, 1, 7, 3, 0, 1, 2, 2, {"helm": ["helm_crown", "e8c050", "c03a4a", "8a6a20"], "chest": ["chest_robe", "6a3a9a", "e8d080", "3a205a"], "cloak": ["cloak_fur", "6a3a9a", "f0e8dc", "3a205a"], "amulet": ["amulet", "e8c050", "4a8fe0", "4a3020"]}],
	"szambelan": [1, 1, 3, 2, 3, 0, 5, 1, 2, 2, 3, {"chest": ["chest_robe", "2a3a34", "d8b050", "18241f"], "amulet": ["amulet", "e8c050", "3ac06a", "4a3020"]}],
	"dworzanin": [1, 1, 0, 1, 1, 2, 3, 0, 1, 2, 2, {"chest": ["chest_robe", "3a7a8c", "f0e0b0", "1f4550"]}],
	"dama": [0, 1, 1, 2, 2, 8, 6, 0, 1, 2, 4, {"chest": ["chest_robe", "4f9a7c", "fff0d0", "2a5a46"], "amulet": ["amulet", "e8c050", "c03a4a", "4a3020"]}],
	"rycerz": [1, 2, 1, 0, 6, 1, 3, 1, 4, 2, 3, {"chest": ["chest_plate", "b8c0cc", "d8b050", "8a2430"], "cloak": ["cloak_long", "8a2430", "d8b050", "5a1420"], "weapon": "sword_guard"}],
	"kowal": [1, 2, 3, 1, 2, 4, 2, 3, 4, 2, 6, {"chest": ["chest_leather", "4a3226", "8c8a88", "2a1c14"], "gloves": ["gloves_leather", "4a3226", "8c8a88", "2a1c14"], "helm": ["helm_bandana", "8a2c24", "8c8a88", "5a1c18"]}],
	"urzednik": [1, 0, 2, 3, 0, 0, 4, 1, 1, 2, 3, {"chest": ["chest_leather", "2f6a5a", "e0c060", "1c4238"]}],
	"urzedniczka": [0, 0, 0, 3, 1, 9, 2, 0, 1, 2, 5, {"chest": ["chest_leather", "2f6a5a", "e0c060", "1c4238"]}],
	"kaplan": [1, 1, 4, 1, 0, 0, 5, 1, 2, 2, 6, {"chest": ["chest_robe", "e8e0d0", "d8b050", "a89a7c"], "amulet": ["amulet", "e8c050", "f0e8d0", "4a3020"]}],
	"kucharka": [0, 0, 4, 1, 1, 3, 4, 2, 3, 2, 1, {"helm": ["helm_bandana", "f0ece0", "8c8a88", "c0b8a8"], "chest": ["chest_leather", "f0e8d8", "b0a8a0", "a89a80"]}],
	"sluzaca": [0, 0, 1, 0, 2, 3, 1, 0, 1, 2, 3, {"chest": ["chest_leather", "3a4664", "e8e0d0", "222a40"]}],
	"gosc_1": [1, 0, 0, 2, 5, 0, 3, 1, 4, 2, 5, {"chest": ["chest_leather", "4f8a6c", "d8a840", "2a4a3a"]}],
	"gosc_2": [1, 0, 2, 1, 2, 4, 4, 2, 3, 2, 4, {}],
	"gosc_3": [0, 3, 1, 3, 3, 8, 7, 1, 1, 2, 1, {}],
	"jezdziec": [0, 3, 0, 1, 1, 2, 1, 1, 1, 2, 1, {"cloak": ["cloak_long", "8a4a5c", "d8b050", "5a3444"]}],
	"rycerz_konny": [1, 2, 1, 0, 6, 0, 3, 1, 4, 2, 3, {"helm": "helm_iron", "chest": ["chest_plate", "b8c0cc", "d8b050", "2f4f8c"], "cloak": ["cloak_long", "2f4f8c", "d8b050", "20305a"]}],
	"kareta_0": [1, 0, 0, 2, 0, 0, 1, 1, 3, 2, 3, {"cloak": ["cloak_long", "3a4f94", "d8b050", "20305a"]}],
	"dorozka_0": [1, 0, 3, 0, 3, 2, 5, 2, 3, 2, 0, {"helm": ["helm_bandana", "4a8a7c", "8c8a88", "2a4a44"]}],
	"dorozka_1": [0, 1, 2, 2, 1, 7, 7, 0, 1, 3, 2, {}],
	"woz_0": [1, 0, 2, 1, 1, 4, 2, 3, 3, 2, 4, {}],
}
## Pojazdy i konie: [szerokość, wysokość klatki, stopy nad dołem, cień: pół szerokości, pół długości].
const MODELS := {
	"kon_gniady": [200, 190, 48, 0.36, 0.95], "kon_siwy": [200, 190, 48, 0.36, 0.95],
	"jezdziec": [200, 230, 48, 0.38, 0.95], "rycerz_konny": [200, 230, 48, 0.38, 0.95],
	"kareta": [400, 330, 125, 0.85, 1.5], "dorozka": [340, 300, 105, 0.7, 1.2], "woz": [340, 300, 105, 0.7, 1.35],
}
const SEATED := ["gosc_1", "gosc_2", "gosc_3"]

var _view := SubViewport.new()
var _camera := Camera3D.new()
var _turn := Node3D.new()
var _vehicles := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_vehicles = args[0]
	var names: Array = args.slice(1) if args.size() > 1 else PEOPLE.keys().filter(func(id: String) -> bool: return not id.contains("_0") and id != "dorozka_1") + MODELS.keys()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.rotation = Vector3(deg_to_rad(-30.0), deg_to_rad(45.0), 0.0)
	_view.add_child(_camera)
	_view.add_child(_turn)
	root.add_child(_view)
	for id: String in names:
		for child in _turn.get_children():
			child.free()
		if MODELS.has(id):
			await _bake_model(id)
		else:
			await _bake_person(id)
	quit()


func _person(id: String, bare: bool) -> Doll:
	var spec: Array = PEOPLE[id]
	var doll := Doll.new()
	_turn.add_child(doll)
	doll.bare_hands = bare
	var worn := {}
	for slot: String in spec[11]:
		var thing: Variant = spec[11][slot]
		worn[slot] = thing if thing is String else {"model": thing[0], "colors": thing.slice(1), "plain": true, "keeps_hair": thing[0] in ["helm_bandana", "helm_hat"]}
	doll.dress({"sex": spec[0], "outfit": spec[1], "face": spec[2], "eyes": spec[3], "eye_color": spec[2] + spec[3], "mouth": spec[4], "hair": spec[5],
		"hair_color": spec[6], "skin": spec[7], "build": spec[8], "bust": spec[9], "primary": spec[10], "secondary": 0}, worn)
	return doll


func _pose(doll: Doll, id: String, at: float) -> void:
	var own := doll.style + id
	doll.anim.play(own if doll.anim.has_animation(own) else id)
	doll.anim.seek(at * doll.anim.current_animation_length, true)
	doll.anim.pause()


func _bake_person(id: String) -> void:
	var seated := id in SEATED
	var doll := _person(id, seated)
	if id == "staruszka":
		doll.scale = Vector3.ONE * 0.92
	_shade(0.34, 0.34)
	var pose := func(column: int) -> void:
		if seated:
			_pose(doll, "sit", 0.1)
		else:
			_pose(doll, "idle" if column == 0 else "walk", 0.1 if column == 0 else (column - 1) / 8.0)
	# miecz strażnika wystaje daleko na boki
	var size := Vector2i(168, 188) if id == "straznik" else Vector2i(124, 176)
	await _sheet(id, size, 40 if id == "straznik" else 28, 1.28, 1 if seated else 9, pose, {"cycle": 94})


func _bake_model(id: String) -> void:
	var frame: Array = MODELS[id]
	var file := GLTFDocument.new()
	var state := GLTFState.new()
	file.append_from_file(_vehicles.path_join(id + ".glb"), state)
	var model := file.generate_scene(state)
	_turn.add_child(model)
	var skin := ShaderMaterial.new()
	skin.shader = CREATURE
	skin.set_shader_parameter(&"painted", true)
	var line := ShaderMaterial.new()
	line.shader = OUTLINE
	skin.next_pass = line
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = skin
	_shade(frame[3], frame[4])
	var extra := {}
	var riders: Array[Doll] = []
	var pose: Callable
	if model.find_child("pudlo", true, false):
		var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_vehicles.path_join(id + ".json")))
		extra["reach"] = info["reach"] * PIXELS
		for i in info["seats"].size():
			var seat: Array = info["seats"][i]
			var man := _person("%s_%d" % [id, i], true)
			man.position = Vector3(seat[0], seat[2] + 0.09 - 0.52, -seat[1])
			_pose(man, "sit", 0.1)
		pose = func(column: int) -> void:
			for wheel: Node3D in model.find_children("kolo*", "", true, false):
				wheel.rotation.x = column * PI / 16.0
	else:
		if PEOPLE.has(id):
			riders.append(_person(id, true))
			riders[0].position = Vector3(0, 1.02, -0.05)
		pose = func(column: int) -> void:
			for i in 9:
				(model.find_child("f%d" % i, true, false) as Node3D).visible = i == column
			for man in riders:
				_pose(man, "ride", maxf(0.0, column - 1) / 8.0)
	await _sheet(id, Vector2i(frame[0], frame[1]), frame[2], 1.0, 4 if extra else 9, pose, extra)


## Miękki cień pod nogami.
func _shade(width: float, length: float) -> void:
	var fall := GradientTexture2D.new()
	fall.gradient = Gradient.new()
	fall.gradient.set_color(0, Color(0.05, 0.06, 0.15, 0.42))
	fall.gradient.set_color(1, Color(0.05, 0.06, 0.15, 0.0))
	fall.gradient.add_point(0.6, Color(0.05, 0.06, 0.15, 0.34))
	fall.fill = GradientTexture2D.FILL_RADIAL
	fall.fill_from = Vector2(0.5, 0.5)
	fall.fill_to = Vector2(1.0, 0.5)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.albedo_texture = fall
	var spot := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(width, length) * 2.3
	spot.mesh = plane
	spot.material_override = look
	spot.position.y = 0.01
	_turn.add_child(spot)


func _sheet(id: String, size: Vector2i, foot: int, density: float, columns: int, pose: Callable, extra: Dictionary) -> void:
	var metre := PIXELS * density
	_view.size = size * FINE
	_camera.size = size.y / metre
	# środek obrazu leży nad stopami
	_camera.position = _camera.basis.y * ((size.y / 2.0 - foot) / metre) + _camera.basis.z * 20.0
	var sheet := Image.create(size.x * columns, size.y * 5, false, Image.FORMAT_RGBA8)
	for row in 5:
		_turn.rotation.y = PI / 4.0 - row * PI / 4.0
		for column in columns:
			pose.call(column)
			await process_frame
			await RenderingServer.frame_post_draw
			var shot := _view.get_texture().get_image()
			shot.convert(Image.FORMAT_RGBA8)
			shot.resize(size.x, size.y, Image.INTERPOLATE_BILINEAR)
			_unblend(shot)
			sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, size), Vector2i(column * size.x, row * size.y))
	sheet.save_png(ProjectSettings.globalize_path(OUT + id + ".png"))
	var info := {"frame": [size.x, size.y], "foot": [size.x / 2, size.y - foot], "density": density, "columns": columns}
	info.merge(extra)
	var file := FileAccess.open(OUT + id + ".json", FileAccess.WRITE)
	file.store_string(JSON.stringify(info, "", false))
	print("gotowe ", id)


## Obraz z przezroczystym tłem ma kolory pomnożone przez alfę, a PNG chce czystych.
static func _unblend(image: Image) -> void:
	var data := image.get_data()
	for i in range(0, data.size(), 4):
		var alpha := data[i + 3]
		if alpha > 0 and alpha < 255:
			for k in 3:
				data[i + k] = mini(255, data[i + k] * 255 / alpha)
	image.set_data(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8, data)
