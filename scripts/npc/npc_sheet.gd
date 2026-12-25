class_name NpcSheet
extends Sprite2D
## Duszek z arkusza assets/npc: 5 wierszy kierunków, pozostałe trzy to lustrzane odbicia.
## Punkt (0,0) jest między stopami, jak u gracza. Arkusze robi tools/bake_people.gd.

const ART := "res://assets/npc/"
## Tyle pikseli arkusza (przy gęstości 1) przechodzi koń w jednym cyklu kroku. Ludzie mają to w pliku arkusza.
const WALK_CYCLE := 88.0
const WHEEL_CYCLE := 26.0
## Głowa na arkuszu (przy gęstości 1): wielkość i odległość czubka od stóp.
const HEAD := Vector2(27, 29)
const HEAD_TOP := 105.0

static var _infos := {}
static var _textures := {}

## 0 patrzy w dół ekranu, kolejne kierunki idą zgodnie z ruchem wskazówek zegara.
var direction := 0:
	set(value):
		direction = posmod(value, 8)
		_show()

var reach := 0.0
var _wheels := false
var _cycle := WALK_CYCLE
var _phase := 0.0
var _moving := false


static func make(sheet: String) -> NpcSheet:
	var result := NpcSheet.new()
	if not _infos.has(sheet):
		_infos[sheet] = JSON.parse_string(FileAccess.get_file_as_string(ART + sheet + ".json"))
		_textures[sheet] = load(ART + sheet + ".png")
	var info: Dictionary = _infos[sheet]
	result.texture = _textures[sheet]
	result.centered = false
	result.hframes = int(info["columns"])
	result.vframes = 5
	result.offset = -Vector2(info["foot"][0], info["foot"][1])
	result.scale = Vector2.ONE * Character.WORLD_SCALE / float(info["density"])
	result.reach = float(info.get("reach", 0.0)) * Character.WORLD_SCALE
	result._wheels = result.hframes == 4
	result._cycle = WHEEL_CYCLE if result._wheels else float(info.get("cycle", WALK_CYCLE))
	return result


## Sama głowa, zwrócona twarzą do kamery: do leżenia na poduszce. Punkt (0,0) jest w środku głowy.
func head() -> Sprite2D:
	var frame := Vector2(texture.get_width() / float(hframes), texture.get_height() / 5.0)
	var density := Character.WORLD_SCALE / scale.x
	var result := Sprite2D.new()
	result.texture = texture
	result.region_enabled = true
	result.region_rect = Rect2(-offset.x - HEAD.x * 0.5 * density, -offset.y - HEAD_TOP * density, HEAD.x * density, HEAD.y * density).intersection(Rect2(Vector2.ZERO, frame))
	result.scale = scale
	return result


static func towards(velocity: Vector2) -> int:
	return posmod(roundi((velocity.angle() - PI / 2.0) / (TAU / 8.0)), 8)


## Przesuwa animację o drogę w pikselach świata. Zero oznacza postój.
func advance(distance: float) -> void:
	_moving = distance > 0.0
	if _moving:
		_phase = fposmod(_phase + distance / (_cycle * Character.WORLD_SCALE), 1.0)
	_show()


func _show() -> void:
	flip_h = direction > 4
	var row := 8 - direction if direction > 4 else direction
	var column := 0
	if _wheels:
		column = int(_phase * 4.0)
	elif _moving and hframes > 1:
		column = 1 + int(_phase * (hframes - 1))
	frame_coords = Vector2i(column, row)
