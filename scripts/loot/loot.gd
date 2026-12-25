class_name Loot
extends RefCounted
## Łupy z potworów, skrzyń i bossów: złoto i losowe przedmioty, które leżą na ziemi do podniesienia.

const GOLD_CHANCE := 0.5
const ITEM_CHANCE := 0.16
## Dopóki gracz nosi rzeczy startowe, łupy wypadają częściej i trafiają w puste miejsca.
const EARLY_CHANCE := 0.4
const EARLY_SLOTS: Array[String] = ["weapon", "chest", "helm", "shield", "gloves", "cloak", "boots"]
## Od tego poziomu część łupów jest dla innych ról (na sprzedaż).
const FOREIGN_LEVEL := 8
const FOREIGN_CHANCE := 0.2


## Łup po potworze. rank to numer klasy z Monsters.RANKS. Rodzic powinien sortować po Y, a at to miejsce we współrzędnych rodzica.
static func drop(parent: Node, at: Vector2, level: int, boss := false, rank := 0) -> void:
	if boss:
		for i in 4:
			_gold(parent, at, level, 3.0)
		for i in 3:
			_item(parent, at, level + 1, 1 + _rarity(level))
		_item(parent, at, level + 2, 3 if randf() < 0.35 else 2)
		return
	# klasa A i wyższe zawsze coś zostawiają
	for i in clampi(rank - 4, 0, 4):
		_gold(parent, at, level, 1.5)
		_item(parent, at, level, maxi(1 + int(rank >= 7), _rarity(level)))
	if randf() < GOLD_CHANCE:
		_gold(parent, at, level, 1.0)
	if randf() < (ITEM_CHANCE if _missing().is_empty() else EARLY_CHANCE):
		_item(parent, at, level, _rarity(level))


## Skrzynia zawsze ma złoto i co najmniej jeden przedmiot.
static func chest(parent: Node, at: Vector2, level: int) -> void:
	for i in 2:
		_gold(parent, at, level, 1.5)
	for i in 1 + int(randf() < 0.4):
		_item(parent, at, level, maxi(_rarity(level), _rarity(level)))


## Im wyższy poziom, tym częściej trafia się coś rzadkiego.
static func _rarity(level: int) -> int:
	var luck := randf() / (1.0 + level * 0.02)
	if luck < 0.02:
		return 3
	if luck < 0.12:
		return 2
	return 1 if luck < 0.42 else 0


static func _gold(parent: Node, at: Vector2, level: int, factor: float) -> void:
	var piece := LootPiece.new()
	var luck := 1.0 + 0.15 * Hero.current().rank("skarby")
	piece.gold = maxi(1, roundi((2.0 + level * 1.3) * factor * luck * randf_range(0.7, 1.3)))
	_place(parent, piece, at)


static func _item(parent: Node, at: Vector2, level: int, rarity: int) -> void:
	var piece := LootPiece.new()
	var role := CharacterAppearance.OUTFITS[CharacterAppearance.load_saved().values["outfit"]]
	var missing := _missing()
	if missing.is_empty() and level >= FOREIGN_LEVEL and randf() < FOREIGN_CHANCE:
		role = CharacterAppearance.OUTFITS.pick_random()
	piece.item = Items.roll(level, mini(rarity, 3), role, missing)
	_place(parent, piece, at)


## Pierwsze miejsce, na którym gracz nie ma nic albo ma rzecz startową, i nic lepszego nie czeka w plecaku.
static func _missing() -> String:
	var gear := Equipment.current()
	for slot in EARLY_SLOTS:
		var starting: Array = Items.STARTING.values().map(func(kit: Dictionary) -> String: return kit.get(slot, ""))
		var better := func(id: String) -> bool: return not id.is_empty() and id not in starting and Items.slot_of(id) == slot and gear.can_wear(id)
		var fits := Items.ALL.keys().any(func(id: String) -> bool: return Items.slot_of(id) == slot and gear.can_wear(id) and id not in Items.SIMPLE)
		if fits and not better.call(gear.worn.get(slot, "")) and not gear.bag.any(better):
			return slot
	return ""


## Rozrzuca łup wokół miejsca, ale nie za ścianę.
static func _place(parent: Node, piece: LootPiece, at: Vector2) -> void:
	var target := at
	var ground := parent as Node2D
	for attempt in 6:
		var way := at + Vector2.from_angle(randf() * TAU) * Vector2(1.0, 0.6) * randf_range(26.0, 78.0)
		if ground == null or Combat.clear_line(ground, ground.to_global(at), ground.to_global(way)):
			target = way
			break
	piece.position = at
	piece.landing = target
	# śmierć potwora bywa liczona w trakcie kroku fizyki
	parent.add_child.call_deferred(piece)
