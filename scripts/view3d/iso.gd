extends RefCounted
## Przeliczanie między światem gry (piksele rzutu izometrycznego 2:1) a sceną 3D w metrach.
##
## Logika gry (ruch, walka, kolizje) działa w pikselach, a widok 3D tylko ją pokazuje. Kamera 3D ma ten sam
## rzut, więc punkt ziemi wypada na ekranie dokładnie tam, gdzie wypadałby w wersji 2D.

## Bok kafelka w metrach.
const CELL := 2.0817
## Kafelek, w którym leży środek sceny 3D (Popielny Rynek).
const HOME := Vector2(11, 11)
## Piksele świata na metr w poziomie ekranu i na metr wysokości.
const PIXELS := 43.478
const PIXELS_UP := 37.653


static func ground(at: Vector2, up := 0.0) -> Vector3:
	return Vector3((at.x / 128.0 + at.y / 64.0 - HOME.x) * CELL, up, (at.y / 64.0 - at.x / 128.0 - HOME.y) * CELL)


## Punkt widoczny w miejscu at, ale zawieszony na wysokości up (at jest już przesunięty w górę ekranu).
static func lifted(at: Vector2, up: float) -> Vector3:
	return ground(at + Vector2(0.0, up * PIXELS_UP), up)


static func screen(at: Vector3) -> Vector2:
	var cell := Vector2(at.x, at.z) / CELL + HOME
	return Vector2((cell.x - cell.y) * 64.0, (cell.x + cell.y) * 32.0 - at.y * PIXELS_UP)


## Miejsce podane jak w tools/blender3d/town.py: metry, x na wschód, y na północ.
static func town(x: float, y: float) -> Vector2:
	return screen(Vector3(x, 0.0, -y))


## Obrót modelu wokół osi pionowej dla kierunku na ekranie.
static func heading(way: Vector2) -> float:
	return atan2(way.x / 128.0 + way.y / 64.0, way.y / 64.0 - way.x / 128.0)


## Prędkość na ekranie przeliczona na metry na sekundę po ziemi.
static func speed(velocity: Vector2) -> float:
	return Vector2(velocity.x, velocity.y * 2.0).length() / PIXELS
