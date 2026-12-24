class_name Combat
extends RefCounted
## Wspólne zasady walki: wzór na obrażenia, odległości na ziemi i zdarzenia, na które czekają inne systemy.

signal monster_killed(monster: Monster)
signal hero_died

## Rzut jest izometryczny, więc ten sam krok w pionie ekranu to większa odległość na ziemi.
const FLATTEN := 1.6

const WALLS := 1
const HEROES := 2
const MONSTERS := 4

## Podział doświadczenia: przyjmuje całość, rozdaje części drużynie i zwraca część gracza.
## Bez drużyny gracz dostaje wszystko.
static var share_xp := Callable()
## Własna obsługa śmierci gracza, np. w lochu. Bez niej gracz budzi się w najbliższym mieście.
## Scena, która ją ustawia, powinna ją wyczyścić przy wyjściu.
static var on_hero_death := Callable()

static var _bus: Combat


static func bus() -> Combat:
	if _bus == null:
		_bus = Combat.new()
	return _bus


## Wektor na ekranie przeliczony na odległość po ziemi.
static func ground(offset: Vector2) -> Vector2:
	return Vector2(offset.x, offset.y * FLATTEN)


static func distance(a: Vector2, b: Vector2) -> float:
	return ground(b - a).length()


## Obrażenia po pancerzu. Ten sam pancerz chroni słabiej przed wrogiem z wyższego poziomu.
static func reduced(amount: float, armor: float, attacker_level: int) -> int:
	return maxi(1, roundi(amount * (1.0 - armor / (armor + 70.0 + 14.0 * attacker_level))))


## Doświadczenie za potwora. Dużo słabsze potwory dają go mało.
static func xp_for(monster_level: int, hero_level: int, factor := 1.0) -> int:
	var gap := clampf(1.0 - (hero_level - monster_level - 3) * 0.2, 0.1, 1.0)
	return maxi(1, roundi((12.0 + 6.0 * monster_level) * factor * gap))


## Przyznaje doświadczenie graczowi i jego drużynie.
static func award_xp(amount: int) -> void:
	var own: int = share_xp.call(amount) if share_xp.is_valid() else amount
	Hero.current().progress.gain(own)


## Czy między punktami nie ma ściany.
static func clear_line(node: Node2D, from: Vector2, to: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(from, to, WALLS)
	return node.get_world_2d().direct_space_state.intersect_ray(query).is_empty()
