class_name StallPost
extends Node2D
## Stragan z kupcem, klientką i szyldem. Wieczorem oboje idą do domu, a zostaje dzwonek: budzi kupca, żeby nocą też
## dało się handlować i oddać mu misję. Ustawia go Crowd.

## Obudzony kupiec wraca do łóżka po tylu sekundach, jeśli gracz odszedł.
const PATIENCE := 25.0
const AWAY := 110.0
const SLEEPY: Array[String] = ["Kto tam? Środek nocy! No dobrze, już schodzę.", "Aaa… Już, już. Byle szybko.",
	"Pali się? Nie? To czego dzwonisz? Pokaż, co masz."]

var cell := Vector2.ZERO
var kind := ""
var who := {}
## Zwraca HomeWays miasta albo null.
var ways: Callable

var _merchant: Resident
var _client: Resident
var _bell: Node2D
var _open := false
var _patience := 0.0
## Kupcy nie zwijają straganów w tej samej chwili.
var _habit := 0.0


static func make(stall: Dictionary, town_ways: Callable) -> StallPost:
	var result := StallPost.new()
	result.cell = stall["cell"]
	result.kind = stall["kind"]
	result.who = Errands.giver("kupiec_" + result.kind, stall["town"], stall["town"], result.cell)
	result.ways = town_ways
	result._habit = 0.4 + absi(hash(result.cell)) % 40 * 0.01
	result.y_sort_enabled = true
	return result


func _ready() -> void:
	var board := SignBoard.new()
	board.kind = "targ"
	board.text = Shops.KINDS[kind]["name"]
	board.position = Travel.iso(cell.x, cell.y) + Vector2(0, -104)
	add_child(board)
	_open = _is_time()
	if _open:
		_merchant = _person(Shops.KINDS[kind]["look"], _place(), Vector2(1, 1), true)
		_client = _person(_client_look(), _client_place(), Vector2(-1, -1), false)
	else:
		_hang_bell()


func _is_time() -> bool:
	return DayTime.outside() >= _habit


func _place() -> Vector2:
	return cell + Vector2(0.95, 0.25)


func _client_place() -> Vector2:
	return cell + Vector2(1.6, 0.95)


func _client_look() -> String:
	return ["gospodyni", "mieszczka", "rzemieslnik"][absi(hash(cell)) % 3]


func _person(look: String, at: Vector2, way: Vector2, merchant: bool) -> Resident:
	var someone := Resident.make(look)
	someone.position = Travel.iso(at.x, at.y)
	someone.face(NpcSheet.towards(Travel.iso(way.x, way.y)))
	someone.add_body()
	if merchant:
		someone.shop = kind
		someone.hire(who)
	add_child(someone)
	return someone


func _hang_bell() -> void:
	_bell = Node2D.new()
	var spot := TalkSpot.make("Zadzwoń", _ring)
	spot.position = Travel.iso(_place().x, _place().y)
	_bell.add_child(spot)
	var badge := QuestBadge.make(who)
	badge.position += spot.position
	_bell.add_child(badge)
	add_child(_bell)


func _take_bell() -> void:
	if _bell:
		_bell.queue_free()
		_bell = null


func _ring(hud: TalkHud) -> void:
	_take_bell()
	_merchant = _person(Shops.KINDS[kind]["look"], _place(), Vector2(1, 1), true)
	_merchant.appear()
	_patience = PATIENCE
	hud.say(IndoorLines.title(who["role"]), SLEEPY.pick_random())


## Woła Crowd co chwilę.
func update(player: Vector2, delta: float) -> void:
	var open := _is_time()
	if open and not _open:
		_take_bell()
		if _merchant == null:
			_merchant = _arrive(Shops.KINDS[kind]["look"], _place(), Vector2(1, 1), true)
		_client = _arrive(_client_look(), _client_place(), Vector2(-1, -1), false)
	elif not open and _open:
		_send_home(_client)
		_client = null
		# kto właśnie stoi przy ladzie, zdąży dokończyć zakupy
		_patience = PATIENCE * 0.4
	_open = open
	if not open and _merchant:
		_patience = _patience - delta if player.distance_to(_merchant.position) > AWAY else maxf(_patience, 4.0)
		if _patience <= 0.0:
			_send_home(_merchant)
			_merchant = null
			_hang_bell()


## Przychodzi od najbliższych drzwi i staje na swoim miejscu.
func _arrive(look: String, at: Vector2, way: Vector2, merchant: bool) -> Resident:
	var someone := _person(look, at, way, merchant)
	var town: HomeWays = ways.call()
	var path := town.from_door(at) if town else PackedVector2Array()
	someone.appear()
	if not path.is_empty():
		someone.drop_body()
		someone.travel(path, func() -> void:
			someone.add_body()
			someone.face(NpcSheet.towards(Travel.iso(way.x, way.y))))
	return someone


func _send_home(someone: Resident) -> void:
	if someone == null:
		return
	someone.retire()
	var town: HomeWays = ways.call()
	someone.go_home(town.to_door(WorldMap.cell_of(someone.position)) if town else PackedVector2Array())
