extends SceneTree
## Robi ikony przedmiotów (assets/items/<id>.png) z tych samych części, które widać na postaci.
## Uruchamianie: godot --path . -s tools/bake_icons.gd [-- id...]

const Doll := preload("res://scripts/figures/doll.gd")
const OUT := "res://assets/items/"
const SIDE := 160
const FINE := 3
## Modele, którym oś wychodzi do góry nogami albo tyłem do kamery.
const FLIPPED: Array[String] = ["shield_kite"]
const REVERSED: Array[String] = ["shield_wood"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.size = Vector2i(SIDE, SIDE) * FINE
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position.z = 10.0
	view.add_child(camera)
	var doll := Doll.new()
	doll.dress(CharacterAppearance.new().values, {})
	var thing := MeshInstance3D.new()
	thing.material_override = doll.skin
	view.add_child(thing)
	root.add_child(view)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var names: Array = OS.get_cmdline_user_args() if OS.get_cmdline_user_args() else Items.ALL.keys()
	for id: String in names:
		var item: Dictionary = Items.ALL[id]
		var model: String = item.get("model3d", item["model"])
		var arrays := _ring(item) if item["slot"] == "ring" else _part(doll, model, item)
		_place(arrays, item["slot"], model)
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		thing.mesh = mesh
		var box := mesh.get_aabb()
		thing.position = -box.get_center()
		camera.size = maxf(box.size.x, box.size.y) * 1.08
		# kontur ma stałą grubość na ekranie, więc małe rzeczy nie giną
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var shot := view.get_texture().get_image()
		shot.convert(Image.FORMAT_RGBA8)
		shot.resize(SIDE, SIDE, Image.INTERPOLATE_LANCZOS)
		_unblend(shot)
		shot.save_png(ProjectSettings.globalize_path(OUT + id + ".png"))
	doll.free()
	quit()


## Część w pozycji spoczynkowej, bez kości.
func _part(doll: Doll, model: String, item: Dictionary) -> Array:
	var arrays: Array = doll._join([[model] + Doll._item_colors(item)], {}).surface_get_arrays(0)
	arrays[Mesh.ARRAY_BONES] = null
	arrays[Mesh.ARRAY_WEIGHTS] = null
	if item["slot"] == "gloves":
		# wystarczy jedna rękawica
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in points.size():
			if points[i].x < 0.0:
				points[i] = Vector3(0.62, 1.3, 0.0)
		arrays[Mesh.ARRAY_VERTEX] = points
	return arrays


func _ring(item: Dictionary) -> Array:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hoop := TorusMesh.new()
	hoop.inner_radius = 0.36
	hoop.outer_radius = 0.5
	var gem := SphereMesh.new()
	gem.radius = 0.2
	gem.height = 0.34
	gem.radial_segments = 8
	gem.rings = 4
	var arrays: Array = []
	var colors := Doll._item_colors(item)
	var made := []
	for part: Array in [[hoop, Transform3D(Basis(Vector3.RIGHT, PI / 2.0 - 0.35), Vector3.ZERO), colors[0]], [gem, Transform3D(Basis(), Vector3(0, 0.52, 0.1)), colors[2] if item["rarity"] > 0 else colors[1]]]:
		var one := SurfaceTool.new()
		one.create_from(part[0], 0)
		var piece := one.commit_to_arrays()
		var tints := PackedColorArray()
		tints.resize(piece[Mesh.ARRAY_VERTEX].size())
		tints.fill(Color(part[2], 1.0))
		piece[Mesh.ARRAY_COLOR] = tints
		piece[Mesh.ARRAY_TEX_UV] = null
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, piece)
		made.append(mesh)
		tool.append_from(mesh, 0, part[1])
	arrays = tool.commit_to_arrays()
	var groups := PackedVector2Array()
	groups.resize(arrays[Mesh.ARRAY_VERTEX].size())
	arrays[Mesh.ARRAY_TEX_UV2] = groups
	groups.fill(Vector2.ONE * 0.002)
	arrays[Mesh.ARRAY_TEX_UV] = groups
	return arrays


## Obraca przedmiot tak, żeby na ikonie było widać jego kształt.
func _place(arrays: Array, slot: String, model: String) -> void:
	var turn := Basis(Vector3.RIGHT, 0.2) * Basis(Vector3.UP, -0.45)
	if slot in ["weapon", "shield"]:
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var axes := _axes(points)
		# najdłuższa oś idzie w górę, najcieńsza do kamery
		var frame := Basis(axes[0].cross(axes[2]), axes[0], axes[2]).transposed()
		if model in FLIPPED:
			frame = Basis(Vector3.BACK, PI) * frame
		if model in REVERSED:
			frame = Basis(Vector3.UP, PI) * frame
		turn = (Basis(Vector3.BACK, -PI / 4.0) if slot == "weapon" else Basis(Vector3.UP, -0.3)) * frame
	elif slot == "gloves":
		turn = Basis(Vector3.BACK, PI / 2.0 - 0.35) * Basis(Vector3.RIGHT, 0.6)
	elif slot == "cloak":
		turn = Basis(Vector3.UP, PI + 0.5)
	var spots: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in spots.size():
		spots[i] = turn * spots[i]
		normals[i] = turn * normals[i]
	arrays[Mesh.ARRAY_VERTEX] = spots
	arrays[Mesh.ARRAY_NORMAL] = normals


## Główne osie chmury punktów, od najdłuższej, liczone metodą Jacobiego.
func _axes(points: PackedVector3Array) -> Array[Vector3]:
	var middle := Vector3.ZERO
	for point in points:
		middle += point / points.size()
	var m := [[0.0, 0.0, 0.0], [0.0, 0.0, 0.0], [0.0, 0.0, 0.0]]
	for point in points:
		var d := point - middle
		for i in 3:
			for j in 3:
				m[i][j] += d[i] * d[j]
	var by := func(v: Vector3) -> Vector3:
		return Vector3(m[0][0] * v.x + m[0][1] * v.y + m[0][2] * v.z, m[1][0] * v.x + m[1][1] * v.y + m[1][2] * v.z, m[2][0] * v.x + m[2][1] * v.y + m[2][2] * v.z)
	var first := Vector3(0.3, 0.8, 0.5).normalized()
	for i in 60:
		first = by.call(first).normalized()
	var second := first.cross(Vector3(0.9, 0.1, 0.4)).normalized()
	for i in 60:
		second = by.call(second)
		second = (second - first * second.dot(first)).normalized()
	return [first, second, first.cross(second)]


static func _unblend(image: Image) -> void:
	var data := image.get_data()
	for i in range(0, data.size(), 4):
		var alpha := data[i + 3]
		if alpha > 0 and alpha < 255:
			for k in 3:
				data[i + k] = mini(255, data[i + k] * 255 / alpha)
	image.set_data(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8, data)
