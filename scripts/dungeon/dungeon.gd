class_name Dungeon
extends Node2D
## Jeden poziom lochu: rysuje go z danych DungeonLevel, wpuszcza potwory i pilnuje schodów, skrzyń i bossa.

const PLAYER := preload("res://scenes/player.tscn")
const HUD := preload("res://scenes/hud.tscn")
const LOOT := "res://scripts/loot/loot.gd"
## Podłoga to płat 8x8 kafelków, który się powtarza. Rysujemy ją kawałkami tej wielkości.
const PATCH := 8
## Wysokości ścian w pikselach grafiki i zapas wokół rysunku, jak w tools/blender/dungeon.py.
const HIGH_PX := 228
const LOW_PX := 54
const MARGIN := 20
const HIGH_VARIANTS := 4
const LOW_VARIANTS := 2
## Potwory pojawiają się dopiero, gdy bohater jest w pobliżu.
const WAKE := 820.0
const FIRE_REACH := 150.0

const LIQUID_SHADER := """
shader_type canvas_item;
uniform sampler2D waves : repeat_enable, filter_linear;
uniform vec4 deep : source_color;
uniform vec4 bright : source_color;
uniform float glow;
void fragment() {
	vec2 drift = vec2(TIME * 0.018, TIME * 0.011);
	float a = texture(waves, UV * 1.7 + drift).r;
	float b = texture(waves, UV * 2.3 - drift.yx + a * 0.12).r;
	float crest = smoothstep(0.5, 0.86, a * 0.55 + b * 0.6);
	float shore = COLOR.r;
	COLOR = vec4(mix(deep.rgb, bright.rgb, crest) * mix(0.45, 1.0, shore), 1.0);
	if (glow > 0.0) {
		COLOR.rgb *= 1.0 + 0.25 * sin(TIME * 1.4 + a * 6.0);
	}
}
"""

var level: DungeonLevel

var _run := DungeonRun.current()
var _theme: Dictionary
var _player: Player
var _hud: DungeonHud
var _grid := AStarGrid2D.new()
var _asleep: Array[Dictionary] = []
var _wake_left := 0.0
var _time := 0.0
var _random := RandomNumberGenerator.new()


static func spot(cell: Vector2i) -> Vector2:
	return Travel.iso(cell.x + 0.5, cell.y + 0.5)


func _ready() -> void:
	y_sort_enabled = true
	if _run.active.is_empty():
		# scena uruchomiona wprost z edytora
		_run.active = _run.sites[0]
		_run.depth = maxi(1, _run.depth)
	_theme = DungeonThemes.ALL[_run.theme_at(_run.depth)]
	level = DungeonLevel.make(_run.active["id"], _run.depth, _run.theme_at(_run.depth))
	_random.seed = hash([_run.active["id"], _run.depth, "widok"])
	RenderingServer.set_default_clear_color(Color(0.015, 0.012, 0.02))
	var dark := CanvasModulate.new()
	dark.color = _theme["dark"] if not DungeonLevel.is_rest(level.depth) else (_theme["dark"] as Color).lerp(Color(0.8, 0.7, 0.65), 0.45)
	add_child(dark)
	_add_floor()
	_add_walls()
	_prepare_paths()
	_add_player()
	_add_stairs()
	for item: Array in level.props:
		_put(item[0], spot(item[1]))
	for i in level.chests.size():
		_add_chest(i)
	_hud = DungeonHud.new()
	_hud.dungeon = self
	add_child(_hud)
	if DungeonLevel.is_rest(level.depth):
		_add_camp()
	for i in level.packs.size():
		if not _run.is_done("pack%d" % i):
			_asleep.append(level.packs[i].merged({"id": i}))
	if level.depth == DungeonLevel.LAST:
		if _run.active.get("beaten", false):
			_add_portal()
		else:
			_add_boss()
	Combat.on_hero_death = _on_hero_death
	_run.reach_level()


func _exit_tree() -> void:
	Combat.on_hero_death = Callable()


func _process(delta: float) -> void:
	_time += delta
	var flames := get_tree().get_nodes_in_group(&"flame")
	for i in flames.size():
		var flame: PointLight2D = flames[i]
		flame.energy = float(flame.get_meta(&"energy")) * (1.0 + 0.09 * sin(_time * 7.0 + i * 2.1) + 0.05 * sin(_time * 17.0 + i))
	_wake_left -= delta
	if _wake_left > 0.0:
		return
	_wake_left = 0.25
	for pack: Dictionary in _asleep.duplicate():
		if Combat.distance(spot(pack["cell"]), _player.position) < WAKE:
			_asleep.erase(pack)
			_wake(pack)
	if DungeonLevel.is_rest(level.depth) and Combat.distance(spot(level.campfire), _player.position) < FIRE_REACH:
		_warm_up()


# ---------- podłoga i ściany ----------

func _add_floor() -> void:
	var look: Texture2D = load(DungeonArt.PATH % (level.theme + "_podloga"))
	var liquid: ShaderMaterial
	if not _theme["liquid"].is_empty():
		liquid = _liquid_material()
	for y in range(0, level.size, PATCH):
		for x in range(0, level.size, PATCH):
			var area := Rect2i(x, y, PATCH, PATCH)
			_add_patch(area, DungeonLevel.FLOOR, look, null)
			if liquid:
				_add_patch(area, DungeonLevel.LIQUID, look, liquid)


func _add_patch(area: Rect2i, kind: int, look: Texture2D, material_: Material) -> void:
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			if level.at(Vector2i(x, y)) != kind:
				continue
			var first := points.size()
			for corner: Vector2i in [Vector2i(x, y), Vector2i(x + 1, y), Vector2i(x + 1, y + 1), Vector2i(x, y + 1)]:
				points.append(Travel.iso(corner.x, corner.y))
				uvs.append(Vector2(corner) / PATCH)
				var shade := _corner_shade(corner, kind)
				colors.append(Color(shade, shade, shade))
			indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
	if points.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var patch := MeshInstance2D.new()
	patch.mesh = mesh
	patch.texture = look
	patch.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	patch.material = material_
	patch.z_index = -3
	add_child(patch)
	if kind == DungeonLevel.LIQUID and _theme["liquid"][2] > 0.0:
		var middle := Vector2.ZERO
		for point in points:
			middle += point / points.size()
		Atmosphere.light(self, middle, Color(1.0, 0.42, 0.12), 0.9, 1.6)


## Podłoga ciemnieje przy ścianach, a ciecz przy brzegu.
func _corner_shade(corner: Vector2i, kind: int) -> float:
	var other := 0
	for step: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i.ZERO]:
		var near := level.at(corner + step)
		if (near == DungeonLevel.VOID) if kind == DungeonLevel.FLOOR else (near != kind):
			other += 1
	return 1.0 if other == 0 else (0.5 if kind == DungeonLevel.FLOOR else 0.0)


func _liquid_material() -> ShaderMaterial:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.03
	noise.fractal_octaves = 3
	var waves := ImageTexture.create_from_image(noise.get_seamless_image(128, 128))
	var shader := Shader.new()
	shader.code = LIQUID_SHADER
	if _theme["liquid"][2] > 0.0:
		# lawa świeci sama, więc mrok jej nie przyciemnia
		shader.code = LIQUID_SHADER.replace("canvas_item;", "canvas_item;\nrender_mode unshaded;")
	var result := ShaderMaterial.new()
	result.shader = shader
	result.set_shader_parameter(&"waves", waves)
	result.set_shader_parameter(&"deep", _theme["liquid"][0])
	result.set_shader_parameter(&"bright", _theme["liquid"][1])
	result.set_shader_parameter(&"glow", _theme["liquid"][2])
	return result


func _add_walls() -> void:
	var tiles := TileSet.new()
	tiles.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	tiles.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	tiles.tile_size = Vector2i(256, 128)
	tiles.add_physics_layer()
	tiles.set_physics_layer_collision_layer(0, Combat.WALLS)
	tiles.set_physics_layer_collision_mask(0, 0)
	_add_wall_source(tiles, "sciana", HIGH_PX, HIGH_VARIANTS)
	_add_wall_source(tiles, "murek", LOW_PX, LOW_VARIANTS)
	var walls := TileMapLayer.new()
	walls.y_sort_enabled = true
	walls.position = Vector2(-64, 0)
	walls.scale = Vector2(0.5, 0.5)
	walls.tile_set = tiles
	var pool := StaticBody2D.new()
	for y in range(-1, level.size + 1):
		for x in range(-1, level.size + 1):
			var cell := Vector2i(x, y)
			if level.is_wall(cell):
				var low := level.is_low(cell)
				var variant := 0
				if low:
					variant = _random.randi() % LOW_VARIANTS
				elif _random.randf() < 0.42:
					variant = _random.randi_range(1, HIGH_VARIANTS - 1)
				walls.set_cell(cell, 1 if low else 0, Vector2i(variant, 0))
			elif level.at(cell) == DungeonLevel.LIQUID:
				pool.add_child(World._collision(World._box(Vector2(x + 0.5, y + 0.5), Vector2(0.5, 0.5))))
	add_child(walls)
	add_child(pool)


func _add_wall_source(tiles: TileSet, part: String, height: int, variants: int) -> void:
	var source := TileSetAtlasSource.new()
	source.texture = load(DungeonArt.PATH % ("%s_%s" % [level.theme, part]))
	source.texture_region_size = Vector2i(256 + 2 * MARGIN, 128 + height + 2 * MARGIN)
	tiles.add_source(source)
	for i in variants:
		var at := Vector2i(i, 0)
		source.create_tile(at)
		var data := source.get_tile_data(at, 0)
		data.texture_origin = Vector2i(0, height / 2)
		data.add_collision_polygon(0)
		data.set_collision_polygon_points(0, 0, PackedVector2Array([Vector2(0, -64), Vector2(128, 0), Vector2(0, 64), Vector2(-128, 0)]))


# ---------- ścieżki ----------

func _prepare_paths() -> void:
	add_to_group(&"nav_grid")
	_grid.region = Rect2i(0, 0, level.size, level.size)
	_grid.cell_shape = AStarGrid2D.CELL_SHAPE_ISOMETRIC_DOWN
	_grid.cell_size = Vector2(128, 64)
	_grid.offset = Vector2(0, 32)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for y in level.size:
		for x in level.size:
			if not level.is_open(Vector2i(x, y)):
				_grid.set_point_solid(Vector2i(x, y))


func paths() -> AStarGrid2D:
	return _grid


func path_between(from: Vector2, to: Vector2) -> PackedVector2Array:
	return _grid.get_point_path(_open_cell(from), _open_cell(to), true)


## Komórka pod punktem albo najbliższa wolna obok.
func _open_cell(at: Vector2) -> Vector2i:
	var cell := Vector2i(WorldMap.cell_of(at).floor())
	if level.is_open(cell):
		return cell
	var best := level.start
	var nearest := INF
	for y in range(-2, 3):
		for x in range(-2, 3):
			var near := cell + Vector2i(x, y)
			var away := spot(near).distance_squared_to(at)
			if level.is_open(near) and away < nearest:
				best = near
				nearest = away
	return best


# ---------- bohater, schody, skrzynie ----------

func _put(name_: String, at: Vector2) -> Node2D:
	var node := DungeonArt.prop(name_)
	node.position = at
	add_child(node)
	return node


func _add_player() -> void:
	_player = PLAYER.instantiate()
	_player.position = Travel.iso(level.up.x + 1, level.up.y + 2.3)
	if _run.arrived == "up" and level.depth != DungeonLevel.LAST:
		_player.position = Travel.iso(level.down.x - 1.1, level.down.y + 1)
	add_child(_player)
	var camera: Camera2D = _player.get_node(^"Camera")
	camera.zoom = Vector2(1.7, 1.7)
	camera.reset_smoothing.call_deferred()
	Atmosphere.light(_player, Vector2(0, -28), _theme["hero"], 1.0, 2.1).name = "HeroLight"
	_add_motes()
	var hud: CanvasLayer = HUD.instantiate()
	add_child(hud)


func _add_stairs() -> void:
	var up := Vector2(level.up.x + 1, level.up.y)
	var stairs := StaticBody2D.new()
	stairs.position = Travel.iso(up.x, up.y)
	stairs.add_child(DungeonArt.sprite("schody_gora"))
	stairs.add_child(World._collision(World._box(Vector2(0, -0.1), Vector2(0.85, 0.75))))
	Atmosphere.light(stairs, Vector2(0, -50), Color(0.65, 0.8, 1.0), 0.9, 1.1)
	add_child(stairs)
	Travel.trigger(self, Travel.iso(up.x, up.y + 0.95), 14.0, _go_up)
	if level.depth == DungeonLevel.LAST:
		return
	var down := Vector2(level.down.x + 1, level.down.y + 1)
	var hole := StaticBody2D.new()
	hole.position = Travel.iso(down.x, down.y)
	var look := DungeonArt.sprite("schody_dol")
	look.z_index = -1
	hole.add_child(look)
	for side: Rect2 in [Rect2(0, -0.92, 1.0, 0.1), Rect2(0, 0.92, 1.0, 0.1), Rect2(0.92, 0, 0.1, 0.9)]:
		hole.add_child(World._collision(World._box(side.position, side.size)))
	Atmosphere.light(hole, Vector2(20, 0), Color(1.0, 0.45, 0.25), 0.8, 1.0)
	add_child(hole)
	Travel.trigger(self, Travel.iso(down.x - 0.3, down.y), 16.0, _go_down)


func _go_up() -> void:
	if level.depth == 1:
		_run.leave(get_tree())
	else:
		_run.arrived = "up"
		_run.go(get_tree(), level.depth - 1)


func _go_down() -> void:
	_run.arrived = "down"
	_run.go(get_tree(), level.depth + 1)


func _add_chest(index: int) -> void:
	var at := spot(level.chests[index])
	var key := "chest%d" % index
	if _run.is_done(key):
		_put("skrzynia_otwarta", at)
		return
	var chest := _put("skrzynia", at)
	var glow := Atmosphere.light(chest, Vector2(0, -16), Color(1.0, 0.8, 0.4), 0.6, 0.6)
	Travel.trigger(self, at + Vector2(0, 8), 46.0, func() -> void:
		if _run.is_done(key):
			return
		_run.mark_done(key)
		glow.queue_free()
		(chest.get_node(^"Sprite") as Sprite2D).replace_by(DungeonArt.sprite("skrzynia_otwarta"))
		Fx.ring(chest, at, 60, Color("ffd75a"))
		_drop(at + Travel.iso(0.3, 1.0), false))


func _drop(at: Vector2, rich: bool) -> void:
	if ResourceLoader.exists(LOOT):
		load(LOOT).call(&"drop", self, at, _run.monster_level(), rich)


# ---------- strefa spokoju ----------

func _add_camp() -> void:
	_put("ognisko", spot(level.campfire))
	_add_portal()


## Ogień leczy i odnawia manę wszystkim przy obozie.
func _warm_up() -> void:
	for friend in Fighter.in_circle(Fighter.HEROES, spot(level.campfire), FIRE_REACH * 1.5):
		if friend.life < friend.max_life or friend.mana < friend.max_mana:
			friend.heal(friend.max_life * 0.06)
			friend.mana = minf(friend.max_mana, friend.mana + friend.max_mana * 0.06)
			friend.changed.emit()


func _add_portal() -> void:
	var at := spot(level.portal)
	_put("portal", at)
	var veil := Polygon2D.new()
	var points := PackedVector2Array()
	for i in 24:
		points.append(Vector2.from_angle(TAU * i / 24.0) * Vector2(24, 44))
	veil.polygon = points
	veil.position = at + Vector2(0, -62)
	veil.color = Color(0.4, 0.62, 1.0, 0.75)
	veil.material = Fx.unshaded(true)
	add_child(veil)
	var tween := veil.create_tween().set_loops()
	tween.tween_property(veil, "scale", Vector2(0.86, 0.94), 0.9).set_trans(Tween.TRANS_SINE)
	tween.tween_property(veil, "scale", Vector2.ONE, 0.9).set_trans(Tween.TRANS_SINE)
	Travel.trigger(self, at + Travel.iso(0, 0.45), 18.0, _ask_to_leave)


func _ask_to_leave() -> void:
	var text := "Portal prowadzi przed wejście do lochu."
	if DungeonLevel.is_rest(level.depth):
		text += "\nGdy wrócisz, możesz zacząć od tego obozu."
	DungeonPanel.open(self, "Portal na powierzchnię", text, [["Wyjdź z lochu", func() -> void: _run.leave(get_tree())]])


# ---------- potwory i boss ----------

func _wake(pack: Dictionary) -> void:
	var kinds: Array = _theme["monsters"]
	var random := RandomNumberGenerator.new()
	random.seed = hash([_run.active["id"], level.depth, pack["id"]])
	var kind: String = kinds[random.randi() % kinds.size()]
	var left := {"count": 0}
	var places: Array[Vector2] = []
	for y in range(-1, 2):
		for x in range(-1, 2):
			if level.is_open(pack["cell"] + Vector2i(x, y)):
				places.append(spot(pack["cell"] + Vector2i(x, y)))
	for i in int(pack["count"]):
		var options := {"tint": _tint_of(kind), "zone": "loch"}
		var monster_level := _run.monster_level()
		if pack["elite"] and i == 0:
			options.merge({"name": "Czempion: " + String(Monsters.ALL[kind]["name"]), "size": 1.3, "life": 2.6, "damage": 1.25,
				"xp": 3.0, "tint": "ffd070"}, true)
			monster_level += 1
		var at := places[random.randi() % places.size()] + Vector2(random.randf_range(-14, 14), random.randf_range(-8, 8))
		var monster := Monster.spawn(self, kind, monster_level, at, options)
		left["count"] += 1
		monster.died.connect(func(_monster: Monster) -> void:
			left["count"] -= 1
			if left["count"] == 0:
				_run.mark_done("pack%d" % pack["id"]))


## Odcień krainy na zwykłym kolorze potwora.
func _tint_of(kind: String) -> String:
	return (Color(Monsters.ALL[kind].get("tint", "ffffff")) * Color(_theme["tint"])).to_html(false)


func _add_boss() -> void:
	var options: Dictionary = _run.active["boss_options"].duplicate()
	options["zone"] = "loch"
	var boss := Monster.spawn(self, _run.active["boss_kind"], _run.monster_level(), spot(level.boss), options)
	Atmosphere.light(boss, Vector2(0, -50), Color(options["tint"]), 0.9, 1.8)
	_hud.watch_boss(boss)
	boss.died.connect(_on_boss_died)


func _on_boss_died(boss: Monster) -> void:
	_run.active["beaten"] = true
	_run.finish()
	_hud.announce("Zwycięstwo", "%s nie żyje" % _run.active["boss"])
	for side: float in [-1.0, 1.0]:
		_drop(boss.position + Vector2(side * 70.0, 20), true)
	_add_portal.call_deferred()


## Po śmierci bohater budzi się w ostatnim obozie albo na początku lochu.
func _on_hero_death() -> void:
	var back := mini(_run.checkpoint(_run.active["id"]), level.depth)
	_player.fighter.revive()
	_run.arrived = "down"
	_run.go(get_tree(), back)


## Kurz, śnieg albo iskry wokół bohatera.
func _add_motes() -> void:
	var motes := CPUParticles2D.new()
	motes.amount = 46
	motes.lifetime = 6.0
	motes.preprocess = 6.0
	motes.local_coords = false
	motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	motes.emission_rect_extents = Vector2(480, 290)
	motes.spread = 40.0
	motes.gravity = Vector2.ZERO
	motes.direction = Vector2(-0.3, 1) if level.theme == "lod" else Vector2(0.3, -1)
	motes.initial_velocity_min = 6.0
	motes.initial_velocity_max = 24.0
	motes.scale_amount_min = 1.0
	motes.scale_amount_max = 2.2
	motes.color = _theme["motes"]
	motes.material = Fx.unshaded(false)
	motes.z_index = 5
	_player.add_child(motes)
