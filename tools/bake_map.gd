extends SceneTree
## Robi obraz mapy świata: zdjęcie całej gry z góry, pocięte na kwadraty (zob. scripts/ui/map_art.gd).
## Uruchamianie: godot --path . -s tools/bake_map.gd -- KATALOG [część części], potem tools/map_tiles.py KATALOG.

## Obraz liczymy dwa razy większy i zmniejszamy, żeby krawędzie były gładkie.
const FINE := 2
const OUTSIDE := MapArt.OUTSIDE

var _world: World
var _built := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var part := int(args[1]) if args.size() > 1 else 0
	var parts := int(args[2]) if args.size() > 2 else 1
	DirAccess.make_dir_recursive_absolute(args[0])
	WorldMap.build()
	_smooth_kinds()
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	for name_: String in ["Crowd", "Wilds", "GateWatch", "Doors", "HUD", "DungeonSites", "Atmosphere"]:
		main.get_node(name_).free()
	var player: Node2D = main.get_node("Player")
	player.visible = false
	player.process_mode = Node.PROCESS_MODE_DISABLED
	_world = main.get_node("World")
	_world.process_mode = Node.PROCESS_MODE_DISABLED
	var view := SubViewport.new()
	view.size = Vector2i.ONE * MapArt.SIDE * FINE
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	view.add_child(main)
	root.add_child(view)
	await process_frame
	await process_frame
	for chunk: Node in _world._loaded.values():
		chunk.free()
	_world._loaded.clear()
	(player.get_node("Camera") as Camera2D).enabled = false
	for sprite: Sprite2D in main.get_node("Town").find_children("*", "Sprite2D", true, false):
		sprite.texture = _smooth(sprite.texture)
	main.add_child(_shade())
	main.add_child(_frame())
	var number := 0
	for y in MapArt.GRID.y:
		for x in MapArt.GRID.x:
			var area := Rect2(MapArt.ORIGIN + Vector2(x, y) * MapArt.SIDE / MapArt.DENSITY, Vector2.ONE * MapArt.SIDE / MapArt.DENSITY)
			if not _touches(area):
				continue
			number += 1
			if number % parts != part:
				continue
			_fill(area)
			view.canvas_transform = Transform2D(0.0, Vector2.ONE * MapArt.DENSITY * FINE, 0.0, -area.position * MapArt.DENSITY * FINE)
			await process_frame
			view.render_target_update_mode = SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
			var image := view.get_texture().get_image()
			image.convert(Image.FORMAT_RGB8)
			image.resize(MapArt.SIDE, MapArt.SIDE, Image.INTERPOLATE_LANCZOS)
			image.save_png("%s/%d_%d.png" % [args[0], x, y])
	quit()


## Tekstury z mipmapami, bo przy takim zmniejszeniu zwykłe by migotały.
func _smooth_kinds() -> void:
	var names := {}
	for y in range(-20, 25):
		for x in range(-20, 30):
			for item: Array in WorldMap.items(Vector2i(x, y)):
				names[item[0]] = true
	for name_: String in names.keys() + ["drzewo_4", "drzewo_5", "drzewo_6"]:
		var kind: Dictionary = World._kind(name_)
		kind["texture"] = _smooth(kind["texture"])


static func _smooth(texture: Texture2D) -> Texture2D:
	var image := texture.get_image()
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _fill(area: Rect2) -> void:
	var near := area.grow_individual(900, 500, 900, 900)
	for key: Vector2i in _built.keys():
		if not near.has_point(_world._chunk_centre(key)):
			(_built[key] as Node).free()
			_world._loaded.erase(key)
			_built.erase(key)
	for y in range(-20, 25):
		for x in range(-20, 30):
			var key := Vector2i(x, y)
			if _built.has(key) or not _world._exists(key) or not near.has_point(_world._chunk_centre(key)):
				continue
			_world._build(key)
			_built[key] = _world._loaded[key]
			for light in (_built[key] as Node).find_children("*", "PointLight2D", true, false):
				light.free()


static func _corners(area: Rect2) -> PackedVector2Array:
	return PackedVector2Array([Travel.iso(area.position.x, area.position.y), Travel.iso(area.end.x, area.position.y),
			Travel.iso(area.end.x, area.end.y), Travel.iso(area.position.x, area.end.y)])


func _touches(area: Rect2) -> bool:
	var square := PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)])
	return not Geometry2D.intersect_polygons(square, _corners(Rect2(WorldMap.RECT))).is_empty()


## Cmentarze i bagna są na mapie ciemniejsze, tak jak w grze.
func _shade() -> Node2D:
	var full := WorldMap.FULL
	var image := Image.create_empty(full.size.x, full.size.y, false, Image.FORMAT_RGB8)
	for y in full.size.y:
		for x in full.size.x:
			image.set_pixel(x, y, Color.WHITE.lerp(Color(0.52, 0.50, 0.66), WorldMap.gloom(full.position.x + x + 0.5, full.position.y + y + 0.5)))
	var shade := Polygon2D.new()
	shade.polygon = _corners(Rect2(full))
	shade.uv = PackedVector2Array([Vector2.ZERO, Vector2(full.size.x, 0), Vector2(full.size), Vector2(0, full.size.y)])
	shade.texture = ImageTexture.create_from_image(image)
	shade.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	shade.z_index = 50
	var look := CanvasItemMaterial.new()
	look.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	shade.material = look
	return shade


## Wszystko poza granicą świata zakrywa jednolity kolor.
func _frame() -> Node2D:
	var holder := Node2D.new()
	holder.z_index = 60
	var r := Rect2(WorldMap.RECT)
	for side: Rect2 in [Rect2(r.position - Vector2(300, 300), Vector2(1000, 300)), Rect2(r.position.x - 300, r.end.y, 1000, 300),
			Rect2(r.position - Vector2(300, 300), Vector2(300, 1000)), Rect2(r.end.x, r.position.y - 300, 300, 1000)]:
		var cover := Polygon2D.new()
		cover.polygon = _corners(side)
		cover.color = OUTSIDE
		holder.add_child(cover)
	return holder
