class_name Figures
extends SubViewport
## Wspólna scena 3D dla wszystkich postaci i potworów. Każda widoczna postać ma w niej swoją kratkę, a jej duszek
## w świecie 2D pokazuje tylko tę kratkę. Dzięki temu świat zostaje lekki, a postacie są żywymi modelami.

## Bok kratki w pikselach i w metrach świata.
const SIDE := 320
const SPAN := 3.3
const COLUMNS := 4
const MAX_ROWS := 6
## Gdzie w kratce stoją stopy (od lewej i od góry).
const FEET := Vector2(0.5, 0.74)
## Piksele świata na metr.
const PIXELS := 43.478

## Ustawienie kamery, ten sam rzut co w świecie: obrót 45°, pochylenie 30°.
static var VIEW := Basis.from_euler(Vector3(deg_to_rad(-30.0), deg_to_rad(45.0), 0.0))

static var _shared: Figures

var _camera := Camera3D.new()
## Numer kratki -> postać.
var _taken := {}
var _rows := 1


static func shared(tree: SceneTree) -> Figures:
	if not is_instance_valid(_shared):
		_shared = Figures.new()
		tree.root.add_child.call_deferred(_shared)
	return _shared


func _init() -> void:
	name = "Figures"
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	gui_disable_input = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.basis = VIEW
	_camera.near = 0.5
	_camera.far = 60.0
	add_child(_camera)
	_resize(1)


## Zajmuje wolną kratkę. Zwraca -1, gdy wszystkie są zajęte.
func take(figure: Figure) -> int:
	for cell in COLUMNS * MAX_ROWS:
		if not _taken.has(cell):
			_taken[cell] = figure
			if cell / COLUMNS >= _rows:
				_resize(cell / COLUMNS + 1)
			render_target_update_mode = SubViewport.UPDATE_ALWAYS
			return cell
	return -1


func release(cell: int) -> void:
	_taken.erase(cell)
	if _taken.is_empty():
		render_target_update_mode = SubViewport.UPDATE_DISABLED


func region(cell: int) -> Rect2:
	return Rect2(cell % COLUMNS * SIDE, cell / COLUMNS * SIDE, SIDE, SIDE)


## Miejsce stóp postaci w scenie 3D.
func spot(cell: int) -> Vector3:
	var at := (Vector2(cell % COLUMNS, cell / COLUMNS) + FEET - Vector2(COLUMNS, _rows) / 2.0) * SPAN
	return _camera.basis.x * at.x - _camera.basis.y * at.y


func _resize(rows: int) -> void:
	_rows = rows
	size = Vector2i(COLUMNS, rows) * SIDE
	_camera.size = rows * SPAN
	_camera.position = _camera.basis.z * 30.0
	for cell: int in _taken:
		(_taken[cell] as Figure).settle()
